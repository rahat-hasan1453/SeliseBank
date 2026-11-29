import 'package:flutter/material.dart';

import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_send_from_sheet.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import '../../transfer/frost/frost_verify_sheet.dart';
import '../../../design_system/design_system.dart';
import 'frost_bill_amount_review.dart';
import 'frost_bill_data.dart';
import 'frost_bill_details_step.dart';
import 'frost_bill_done_step.dart';
import 'frost_bill_pick_step.dart';
import 'frost_bill_widgets.dart';

enum _Step { pick, details, amount, done }

/// Bill Payment in the frost look: biller → details → amount → review →
/// verify (OTP + hold) → done. Spec in docs/bill-payment-spec/.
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
  _Step _step = _Step.pick;
  late int _cat = widget.category;
  FrostBiller? _biller;
  FrostAccount? _from;
  final _d = FrostBillDetails();
  int _amount = 0, _sur = 0;
  String _ref = '';
  DateTime _when = DateTime.now();

  int get _total => _amount + _sur;
  bool get _detailsOk => _from != null && _d.customerOk && _d.mobileOk;

  void _go(_Step s) => setState(() => _step = s);

  void _back() {
    switch (_step) {
      case _Step.pick || _Step.done:
        Navigator.of(context).pop();
      case _Step.details:
        _go(_Step.pick);
      case _Step.amount:
        _go(_Step.details);
    }
  }

  void _pick(FrostBiller b, String customer) => setState(() {
    _biller = b;
    _d.customer = customer;
    _step = _Step.details;
  });

  Future<void> _pickFrom() async {
    final a = await showSendFromSheet(context, need: _total, current: _from);
    if (a != null && mounted) setState(() => _from = a);
  }

  /// "Fetch bill": the bill is looked up and the amount step shows it.
  void _details() {
    FocusScope.of(context).unfocus();
    setState(() {
      _amount = frostBillAmount(_biller!, _d.customer);
      _sur = frostBillSurcharge(_amount, _d.period);
      _step = _Step.amount;
    });
  }

  Future<void> _toVerify() async {
    if (_total > _from!.balance) {
      showPNToast(context, 'More than your balance, pick another account');
      await _pickFrom();
      return;
    }
    await _confirm();
  }

  Future<void> _confirm() async {
    final ok = await showFrostVerifySheet(context);
    if (ok != true || !mounted) return;
    setState(() {
      _when = DateTime.now();
      _ref = 'BILL${_when.millisecondsSinceEpoch % 100000000}';
      _step = _Step.done;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_step == _Step.done) {
      return FrostBillDoneStep(
        biller: _biller!,
        from: _from!,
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
    final past = _step.index;
    return PopScope(
      canPop: _step == _Step.pick,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: FrostFlowShell(
        title: _step == _Step.pick ? 'Bill payment' : frostBillCats[_cat].name,
        closes: _step == _Step.pick,
        onLeading: _back,
        trail: [
          if (b != null && past >= 1)
            FrostTrailChip(
              label: b.name.split(' ').take(2).join(' '),
              leading: FrostBillerLogo(b, size: 22),
              onTap: () => _go(_Step.pick),
            ),
          if (past >= 2) FrostTrailChip(label: _d.customer, onTap: () => _go(_Step.details)),
          FrostTrailChip.now(
            label: switch (_step) {
              _Step.pick => 'Biller',
              _Step.details => 'Bill details',
              _ => 'Amount',
            },
          ),
        ],
        cta: switch (_step) {
          _Step.pick || _Step.done => null,
          _Step.details => FrostCta(label: 'Fetch bill', enabled: _detailsOk, onTap: _details),
          _Step.amount => FrostCta(label: 'Confirm & verify', blue: true, onTap: _toVerify),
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
            _Step.details => FrostBillDetailsStep(
              key: const ValueKey('details'),
              biller: b!,
              details: _d,
              from: _from,
              onFrom: _pickFrom,
              onChanged: () => setState(() {}),
            ),
            _ => FrostBillAmountStep(
              key: const ValueKey('amount'),
              cat: _cat,
              biller: b!,
              details: _d,
              amount: _amount,
              surcharge: _sur,
              from: _from!,
            ),
          },
        ),
      ),
    );
  }
}
