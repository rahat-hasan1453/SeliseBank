import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import 'frost_amount_step.dart';
import 'frost_bank_directory.dart';
import 'frost_done_step.dart';
import 'frost_flow_shell.dart';
import 'frost_form.dart';
import 'frost_other_steps.dart';
import 'frost_review_step.dart';
import 'frost_transfer_data.dart';
import 'frost_transfer_money.dart';
import 'frost_verify_sheet.dart';
import 'frost_who_step.dart';

/// Which hub key opened the flow.
enum FrostTransferMode { own, otherBank, wallet }

enum _Step { bank, details, wallet, number, who, amount, review, done }

/// Fund Transfer in the frost look (Figma "Selise Banking App" › Fund transfer).
///
/// Own bank: Who → How much → Review → Verify → Done.
/// Other bank: Bank → Account details → How much → Review → Verify → Done.
/// Wallet: Wallet → Number → How much → Review → Verify → Done.
class FrostTransferPage extends StatefulWidget {
  const FrostTransferPage({super.key, this.title = 'My bank accounts', this.mode = FrostTransferMode.own, this.to});

  final String title;
  final FrostTransferMode mode;

  /// A saved beneficiary: the flow starts at How much?, and their chip at
  /// the head of the trail goes back to where they were picked.
  final FrostPerson? to;

  /// Opens the flow over the current screen.
  static Future<void> open(
    BuildContext context, {
    String title = 'My bank accounts',
    FrostTransferMode mode = FrostTransferMode.own,
    FrostPerson? to,
  }) {
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => FrostTransferPage(title: title, mode: mode, to: to),
        transitionsBuilder: (_, a, _, child) {
          final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  State<FrostTransferPage> createState() => _FrostTransferPageState();
}

class _FrostTransferPageState extends State<FrostTransferPage> {
  late FrostTransferMode _mode = widget.mode;
  late _Step _step = _path.first;
  late FrostPerson? _to = widget.to;
  FrostInst? _bank, _wallet;
  final _acct = TextEditingController(), _name = TextEditingController(), _number = TextEditingController();
  FrostBranch? _branch;
  bool _beftn = false;
  int _amount = 0;
  FrostAccount? _from;
  String _note = '';
  String _ref = '';
  DateTime _when = DateTime.now();

  List<_Step> get _path => widget.to != null
      ? const [_Step.amount, _Step.review]
      : switch (_mode) {
          FrostTransferMode.own => const [_Step.who, _Step.amount, _Step.review],
          FrostTransferMode.otherBank => const [_Step.bank, _Step.details, _Step.amount, _Step.review],
          FrostTransferMode.wallet => const [_Step.wallet, _Step.number, _Step.amount, _Step.review],
        };

  int _fee(int amount) =>
      _beftn && _mode == FrostTransferMode.otherBank ? 0 : (_to?.fee(amount) ?? transferFee(amount));
  int get _need => _amount + _fee(_amount);
  bool get _canReview => _amount > 0 && _from != null && _need <= _from!.balance;
  bool get _detailsOk => _branch != null && _acct.text.length >= 10 && _name.text.trim().isNotEmpty;
  bool get _numberOk => RegExp(r'^01[3-9]\d{8}$').hasMatch(_number.text);

  @override
  void dispose() {
    _acct.dispose();
    _name.dispose();
    _number.dispose();
    super.dispose();
  }

  void _go(_Step s) {
    FocusScope.of(context).unfocus();
    setState(() => _step = s);
  }

  void _back() {
    final i = _path.indexOf(_step);
    if (_step == _Step.done || i <= 0) {
      Navigator.of(context).pop();
    } else {
      _go(_path[i - 1]);
    }
  }

  void _toAmount(FrostPerson p) {
    _to = p;
    _go(_Step.amount);
  }

  Future<void> _pickSpeed() async {
    final v = await showModalBottomSheet<bool>(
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
              Text('How fast?', style: PNFrost.style(18, FontWeight.w700)),
              const SizedBox(height: 12),
              FrostOption(
                title: 'Instant · NPSB',
                sub: 'Arrives in seconds',
                trailing: Text('৳10', style: PNFrost.style(14, FontWeight.w600)),
                selected: !_beftn,
                onTap: () => Navigator.pop(c, false),
              ),
              const SizedBox(height: 8),
              FrostOption(
                title: 'Next working day · BEFTN',
                sub: 'Arrives by the next working day',
                trailing: Text('Free', style: PNFrost.style(14, FontWeight.w600)),
                selected: _beftn,
                onTap: () => Navigator.pop(c, true),
              ),
            ],
          ),
        ),
      ),
    );
    if (v != null) setState(() => _beftn = v);
  }

  Future<void> _confirm() async {
    final ok = await showFrostVerifySheet(context);
    if (ok != true || !mounted) return;
    setState(() {
      _when = DateTime.now();
      _ref = 'TRX${_when.millisecondsSinceEpoch % 10000000000}';
      _step = _Step.done;
    });
  }

  /// "Repeat": the same person, a fresh amount.
  void _repeat() => setState(() {
    _amount = 0;
    _note = '';
    _step = _Step.amount;
  });

  FrostTrailChip _doneChip(_Step s) {
    final to = _to;
    return switch (s) {
      _Step.bank => FrostTrailChip(
        label: _bank!.label,
        leading: FrostMono(_bank!.mono, _bank!.color, size: 22),
        onTap: () => _go(s),
      ),
      _Step.wallet => FrostTrailChip(
        label: _wallet!.name,
        leading: FrostMono(_wallet!.mono, _wallet!.color, size: 22),
        onTap: () => _go(s),
      ),
      _Step.details ||
      _Step.number => FrostTrailChip(label: '··${to!.account.substring(to.account.length - 4)}', onTap: () => _go(s)),
      _Step.who => FrostTrailChip(
        label: to!.short,
        leading: FrostAvatar(person: to, size: 22),
        onTap: () => _go(s),
      ),
      _ => FrostTrailChip(label: '৳${fmtTaka(_amount)}', onTap: () => _go(s)),
    };
  }

  static String _nowLabel(_Step s) => switch (s) {
    _Step.bank => 'Bank',
    _Step.details => 'Details',
    _Step.wallet => 'Wallet',
    _Step.number => 'Number',
    _Step.who => 'To who?',
    _Step.amount => 'How much?',
    _ => 'Review',
  };

  static String _nextLabel(_Step s) => s == _Step.amount ? 'Amount' : _nowLabel(s);

  @override
  Widget build(BuildContext context) {
    final to = _to;
    if (_step == _Step.done) {
      return FrostDoneStep(
        to: to!,
        from: _from!,
        amount: _amount,
        fee: _fee(_amount),
        reference: _ref,
        when: _when,
        onDone: () => Navigator.of(context).pop(),
        onRepeat: _repeat,
      );
    }
    final path = _path, i = path.indexOf(_step);
    return PopScope(
      canPop: i == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: FrostFlowShell(
        title: widget.title,
        closes: i == 0,
        onLeading: _back,
        trail: [
          if (widget.to != null)
            FrostTrailChip(
              label: widget.to!.short,
              leading: FrostAvatar(person: widget.to!, size: 22),
              onTap: () => Navigator.of(context).pop(),
            ),
          for (final s in path.take(i)) _doneChip(s),
          FrostTrailChip.now(label: _nowLabel(_step)),
          for (final s in path.skip(i + 1)) FrostTrailChip.next(label: _nextLabel(s)),
          const FrostTrailChip.next(label: 'Verify'),
        ],
        cta: switch (_step) {
          _Step.details => FrostCta(
            label: 'Continue',
            enabled: _detailsOk,
            onTap: () {
              final n = _name.text.trim();
              _toAmount(
                FrostPerson(
                  name: n,
                  short: n.split(' ').first,
                  account: _acct.text,
                  bank: _bank!.name,
                  branch: _branch!.text,
                ),
              );
            },
          ),
          _Step.number => FrostCta(
            label: 'Continue',
            enabled: _numberOk,
            onTap: () {
              final no = _number.text;
              final label = '${no.substring(0, 5)} ${no.substring(5)}';
              _toAmount(
                FrostPerson(name: label, short: '··${no.substring(7)}', account: no, bank: _wallet!.name, wallet: true),
              );
            },
          ),
          _Step.amount => FrostCta(label: 'Review', enabled: _canReview, onTap: () => _go(_Step.review)),
          _Step.review => FrostCta(label: 'Confirm & verify', blue: true, onTap: _confirm),
          _ => null,
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: switch (_step) {
            _Step.bank => FrostBankPickStep(
              key: const ValueKey('bank'),
              onPick: (b) {
                if (b != _bank) {
                  _branch = null;
                  _acct.clear();
                }
                _bank = b;
                _go(_Step.details);
              },
            ),
            _Step.details => FrostAccountDetailsStep(
              key: const ValueKey('details'),
              bank: _bank!,
              account: _acct,
              name: _name,
              branch: _branch,
              onBranch: (b) => setState(() => _branch = b),
              onChanged: () => setState(() {}),
              onChangeBank: () => _go(_Step.bank),
            ),
            _Step.wallet => FrostWalletPickStep(
              key: const ValueKey('wallet'),
              onPick: (w) {
                _wallet = w;
                _go(_Step.number);
              },
              onBank: () => setState(() {
                _mode = FrostTransferMode.otherBank;
                _step = _Step.bank;
              }),
            ),
            _Step.number => FrostWalletNumberStep(
              key: const ValueKey('number'),
              wallet: _wallet!,
              number: _number,
              onChanged: () => setState(() {}),
              onContact: _toAmount,
            ),
            _Step.who => FrostWhoStep(key: const ValueKey('who'), onPick: _toAmount),
            _Step.amount => FrostAmountStep(
              key: const ValueKey('amount'),
              amount: _amount,
              from: _from,
              note: _note,
              fee: _fee,
              onAmount: (v) => setState(() => _amount = v),
              onFrom: (a) => setState(() => _from = a),
              onNote: (n) => setState(() => _note = n),
            ),
            _ => FrostReviewStep(
              key: const ValueKey('review'),
              to: to!,
              from: _from!,
              amount: _amount,
              note: _note,
              fee: _fee(_amount),
              speed: _mode == FrostTransferMode.otherBank
                  ? (_beftn ? 'Next working day · BEFTN' : 'Instant · NPSB')
                  : null,
              onSpeed: _mode == FrostTransferMode.otherBank ? _pickSpeed : null,
            ),
          },
        ),
      ),
    );
  }
}
