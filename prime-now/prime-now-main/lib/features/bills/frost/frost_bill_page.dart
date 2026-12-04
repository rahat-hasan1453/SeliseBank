import 'package:flutter/material.dart';

import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import '../../transfer/frost/frost_send_from_sheet.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import '../../transfer/frost/frost_verify_sheet.dart';
import '../../../design_system/design_system.dart';
import 'frost_bill_data.dart';
import 'frost_bill_details_step.dart';
import 'frost_bill_done_step.dart';
import 'frost_bill_main_steps.dart';
import 'frost_bill_pick_step.dart';
import 'frost_bill_widgets.dart';
import '../../history/frost_history_data.dart';
import '../../history/frost_ledger.dart';

enum _Step { pick, account, bill, note, review, done }

/// Bill Payment in the frost look, on main's steps: biller → account number →
/// "Your Oct bill" → note → ready to pay → verify (OTP + hold) → done.
class FrostBillPage extends StatefulWidget {
  const FrostBillPage({super.key, this.category = 0});

  /// Index into [frostBillCats] shown first.
  final int category;

  static Future<void> open(BuildContext context, {String? category}) {
    final i = frostBillCats.indexWhere((c) => c.name == category);
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => FrostBillPage(category: i < 0 ? 0 : i),
        transitionsBuilder: (_, a, _, child) {
          final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: c,
            child: SlideTransition(position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(c), child: child),
          );
        },
      ),
    );
  }

  @override
  State<FrostBillPage> createState() => _FrostBillPageState();
}

class _FrostBillPageState extends State<FrostBillPage> {
  static const _path = [_Step.pick, _Step.account, _Step.bill, _Step.note, _Step.review];

  _Step _step = _Step.pick;
  late int _cat = widget.category;
  FrostBiller? _biller;
  FrostAccount _from = frostAccounts.first;
  final _d = FrostBillDetails();
  final _acct = TextEditingController(), _note = TextEditingController();
  int _amount = 0, _sur = 0;
  String _ref = '';
  DateTime _when = DateTime.now();

  int get _total => _amount + _sur;

  @override
  void dispose() {
    _acct.dispose();
    _note.dispose();
    super.dispose();
  }

  void _go(_Step s) {
    FocusScope.of(context).unfocus();
    setState(() => _step = s);
  }

  void _back() {
    final i = _path.indexOf(_step);
    i <= 0 || _step == _Step.done ? Navigator.of(context).pop() : _go(_path[i - 1]);
  }

  void _pick(FrostBiller b, String customer) {
    _biller = b;
    _acct.text = customer;
    _go(_Step.account);
  }

  /// The bill is looked up for the account and month.
  void _fetch() {
    _d.customer = _acct.text;
    _amount = frostBillAmount(_biller!, _d.customer);
    _sur = frostBillSurcharge(_amount, _d.period);
    _go(_Step.bill);
  }

  Future<void> _pickMonth() async {
    final p = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: const Color(0xFF0E1533),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Bill month', style: PNFrost.style(18, FontWeight.w700)),
              const SizedBox(height: 12),
              for (var i = 0; i < frostBillPeriods.length; i++) ...[
                FrostOption(
                  title: frostBillPeriods[i],
                  sub: i < 1 ? 'Overdue · 5% late fee' : null,
                  selected: i == _d.period,
                  onTap: () => Navigator.pop(c, i),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
    if (p == null || !mounted) return;
    _d.period = p;
    _fetch();
  }

  Future<void> _pickFrom() async {
    final a = await showSendFromSheet(context, need: _total, current: _from);
    if (a != null && mounted) setState(() => _from = a);
  }

  Future<void> _pay() async {
    if (_total > _from.balance) {
      showPNToast(context, 'More than your balance, pick another account');
      await _pickFrom();
      return;
    }
    final ok = await showFrostVerifySheet(context, verb: 'pay');
    if (ok != true || !mounted) return;
    setState(() {
      _d.remarks = _note.text;
      _when = DateTime.now();
      _ref = 'BILL${_when.millisecondsSinceEpoch % 100000000}';
      FrostLedger.instance.pay(
        account: _from.no,
        title: _biller!.name,
        sub: 'Bill · ${_d.customer}',
        amount: _total,
        type: HType.payment,
        when: _when,
        id: _ref,
      );
      _step = _Step.done;
    });
  }

  static String _label(_Step s) => switch (s) {
    _Step.pick => 'Biller',
    _Step.account => 'Account',
    _Step.bill => 'Bill',
    _Step.note => 'Note',
    _ => 'Review',
  };

  FrostTrailChip _doneChip(_Step s) => switch (s) {
    _Step.pick => FrostTrailChip(
      label: _biller!.name.split(' ').take(2).join(' '),
      leading: FrostBillerLogo(_biller!, size: 22),
      onTap: () => _go(s),
    ),
    _Step.account => FrostTrailChip(label: _d.customer, onTap: () => _go(s)),
    _Step.bill => FrostTrailChip(label: '৳${fmtTaka(_total)}', onTap: () => _go(s)),
    _ => FrostTrailChip(label: _note.text.isEmpty ? 'No note' : _note.text, onTap: () => _go(s)),
  };

  @override
  Widget build(BuildContext context) {
    if (_step == _Step.done) {
      return FrostBillDoneStep(
        biller: _biller!,
        from: _from,
        customer: _d.customer,
        period: _d.period,
        total: _total,
        reference: _ref,
        when: _when,
        alreadySaved: frostSavedBills.any((s) => frostBillCats[s.cat].billers[s.biller] == _biller && s.customer == _d.customer),
        onDone: () => Navigator.of(context).pop(),
      );
    }
    final b = _biller;
    final i = _path.indexOf(_step);
    // The trail folds the earliest answers once it gets long, so "now" stays in view.
    final done = [for (final s in _path.take(i)) _doneChip(s)];
    return PopScope(
      canPop: i == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: FrostFlowShell(
        title: _step == _Step.pick ? 'Bill payment' : frostBillCats[_cat].name,
        closes: i == 0,
        onLeading: _back,
        trail: [
          if (done.length > 2) ...[
            done.first,
            FrostTrailChip(label: '+${done.length - 1}', onTap: () => _go(_path[1])),
          ] else
            ...done,
          FrostTrailChip.now(label: _label(_step)),
          for (final s in _path.skip(i + 1)) FrostTrailChip.next(label: _label(s)),
          const FrostTrailChip.next(label: 'Verify'),
        ],
        cta: switch (_step) {
          _Step.account => FrostCta(
            label: 'Continue',
            enabled: RegExp(r'^\d{6,12}$').hasMatch(_acct.text),
            onTap: _fetch,
          ),
          _Step.bill => FrostCta(label: 'Yes, pay ৳${fmtTaka(_total)}', onTap: () => _go(_Step.note)),
          _Step.note => Row(
            children: [
              Expanded(
                child: FrostCta(
                  label: 'Skip',
                  enabled: true,
                  onTap: () {
                    _note.clear();
                    _go(_Step.review);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FrostCta(label: 'Continue', enabled: _note.text.isNotEmpty, onTap: () => _go(_Step.review)),
              ),
            ],
          ),
          _Step.review => FrostCta(label: 'Pay ৳${fmtTaka(_total)}', onTap: _pay),
          _ => null,
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: switch (_step) {
            _Step.pick => FrostBillPickStep(
              key: const ValueKey('pick'),
              cat: _cat,
              onCat: (i) => setState(() => _cat = i),
              onPick: _pick,
            ),
            _Step.account => FrostBillAccountStep(
              key: const ValueKey('account'),
              biller: b!,
              number: _acct,
              onChanged: () => setState(() {}),
            ),
            _Step.bill => FrostBillFetchStep(
              key: const ValueKey('bill'),
              biller: b!,
              details: _d,
              amount: _total,
              onMonth: _pickMonth,
              onChangeAccount: () => _go(_Step.account),
            ),
            _Step.note => FrostBillNoteStep(key: const ValueKey('note'), note: _note, onChanged: () => setState(() {})),
            _ => FrostBillReadyStep(
              key: const ValueKey('review'),
              biller: b!,
              details: _d,
              total: _total,
              note: _note.text,
              from: _from,
              onBiller: () => _go(_Step.pick),
              onAccount: () => _go(_Step.account),
              onMonth: _pickMonth,
              onNote: () => _go(_Step.note),
              onFrom: _pickFrom,
            ),
          },
        ),
      ),
    );
  }
}
