import 'package:flutter/material.dart';

import 'frost_amount_step.dart';
import 'frost_done_step.dart';
import 'frost_flow_shell.dart';
import 'frost_review_step.dart';
import 'frost_transfer_data.dart';
import 'frost_transfer_money.dart';
import 'frost_verify_sheet.dart';
import 'frost_who_step.dart';

enum _Step { who, amount, review, done }

/// Fund Transfer · My bank accounts, in the frost look
/// (Figma "Selise Banking App" › Fund transfer, 336:5449).
///
/// Steps: Who → How much → Review → Verify → Done. Built one step at a time
/// (see docs/fund-transfer-spec/PLAN.md); Who and How much are in.
class FrostTransferPage extends StatefulWidget {
  const FrostTransferPage({super.key, this.title = 'My bank accounts'});

  final String title;

  /// Opens the flow over the current screen.
  static Future<void> open(BuildContext context, {String title = 'My bank accounts'}) {
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => FrostTransferPage(title: title),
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
  _Step _step = _Step.who;
  FrostPerson? _to;
  int _amount = 0;
  FrostAccount? _from;
  String _note = '';
  String _ref = '';
  DateTime _when = DateTime.now();

  int get _need => _amount + transferFee(_amount);
  bool get _canReview => _amount > 0 && _from != null && _need <= _from!.balance;

  void _go(_Step s) => setState(() => _step = s);

  void _back() {
    switch (_step) {
      case _Step.who:
        Navigator.of(context).pop();
      case _Step.amount:
        _go(_Step.who);
      case _Step.review:
        _go(_Step.amount);
      case _Step.done:
        Navigator.of(context).pop();
    }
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

  @override
  Widget build(BuildContext context) {
    final to = _to;
    if (_step == _Step.done) {
      return FrostDoneStep(
        to: to!,
        from: _from!,
        amount: _amount,
        reference: _ref,
        when: _when,
        onDone: () => Navigator.of(context).pop(),
        onRepeat: _repeat,
      );
    }
    return PopScope(
      canPop: _step == _Step.who,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: FrostFlowShell(
        title: widget.title,
        closes: _step == _Step.who,
        onLeading: _back,
        trail: [
          if (to != null && _step != _Step.who)
            FrostTrailChip(
              label: to.short,
              leading: FrostAvatar(person: to, size: 22),
              onTap: () => _go(_Step.who),
            ),
          if (_step == _Step.review)
            FrostTrailChip(label: '৳${fmtTaka(_amount)}', onTap: () => _go(_Step.amount)),
          FrostTrailChip.now(
            label: switch (_step) {
              _Step.who => 'To who?',
              _Step.amount => 'How much?',
              _Step.review || _Step.done => 'Review',
            },
          ),
        ],
        cta: switch (_step) {
          _Step.who => null,
          _Step.amount => FrostCta(label: 'Review', enabled: _canReview, onTap: () => _go(_Step.review)),
          _Step.review || _Step.done => FrostCta(label: 'Confirm & verify', blue: true, onTap: _confirm),
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: switch (_step) {
            _Step.who => FrostWhoStep(
              key: const ValueKey('who'),
              onPick: (p) => setState(() {
                _to = p;
                _step = _Step.amount;
              }),
            ),
            _Step.amount => FrostAmountStep(
              key: const ValueKey('amount'),
              amount: _amount,
              from: _from,
              note: _note,
              onAmount: (v) => setState(() => _amount = v),
              onFrom: (a) => setState(() => _from = a),
              onNote: (n) => setState(() => _note = n),
            ),
            _Step.review || _Step.done => FrostReviewStep(
              key: const ValueKey('review'),
              to: to!,
              from: _from!,
              amount: _amount,
              note: _note,
            ),
          },
        ),
      ),
    );
  }
}
