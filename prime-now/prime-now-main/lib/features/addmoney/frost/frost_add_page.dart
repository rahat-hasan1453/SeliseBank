import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import '../../transfer/frost/frost_verify_sheet.dart';
import 'frost_add_amount_step.dart';
import 'frost_add_cards_step.dart';
import 'frost_add_data.dart';
import 'frost_add_done_step.dart';
import 'frost_add_review_step.dart';
import 'frost_add_widgets.dart';

enum _Step { cards, amount, review, done }

/// Add money in the frost look: saved card → amount → review → verify
/// (OTP + hold) → done. Spec in docs/add-money-spec/.
class FrostAddMoneyPage extends StatefulWidget {
  const FrostAddMoneyPage({super.key, this.cardNo, this.amount = 0});

  /// A card chosen in the services panel: the flow starts at the amount.
  final String? cardNo;

  /// A quick amount chosen in the panel.
  final int amount;

  static Future<void> open(BuildContext context, {String? cardNo, int amount = 0}) {
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => FrostAddMoneyPage(cardNo: cardNo, amount: amount),
        transitionsBuilder: (_, a, _, child) {
          final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: c,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(c),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  State<FrostAddMoneyPage> createState() => _FrostAddMoneyPageState();
}

class _FrostAddMoneyPageState extends State<FrostAddMoneyPage> {
  final _cards = List<FrostSavedCard>.of(frostSavedCards);
  late FrostSavedCard? _card = _cards.where((c) => c.no == widget.cardNo).firstOrNull;
  late _Step _step = _card == null ? _Step.cards : _Step.amount;
  FrostAccount? _to;
  late int _amount = widget.amount;
  String _ref = '';
  DateTime _when = DateTime.now();

  bool get _amountOk => _to != null && _amount > 0 && _amount <= frostTopUpMax;

  void _go(_Step s) => setState(() => _step = s);

  void _back() {
    switch (_step) {
      case _Step.cards || _Step.done:
        Navigator.of(context).pop();
      case _Step.amount:
        _go(_Step.cards);
      case _Step.review:
        _go(_Step.amount);
    }
  }

  Future<void> _confirm() async {
    final ok = await showFrostVerifySheet(context);
    if (ok != true || !mounted) return;
    setState(() {
      _when = DateTime.now();
      _ref = 'ADD${_when.millisecondsSinceEpoch % 100000000}';
      _step = _Step.done;
    });
  }

  @override
  Widget build(BuildContext context) {
    final card = _card;
    if (_step == _Step.done) {
      return FrostAddDoneStep(
        card: card!,
        to: _to!,
        amount: _amount,
        reference: _ref,
        when: _when,
        onDone: () => Navigator.of(context).pop(),
      );
    }
    final past = _step.index;
    return PopScope(
      canPop: _step == _Step.cards,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: FrostFlowShell(
        title: 'Add money',
        closes: _step == _Step.cards,
        onLeading: _back,
        trail: [
          if (card != null && past >= 1)
            FrostTrailChip(label: card.shortLabel, leading: FrostCardBadge(card), onTap: () => _go(_Step.cards)),
          if (past >= 2) FrostTrailChip(label: '৳${fmtTaka(_amount)}', onTap: () => _go(_Step.amount)),
          FrostTrailChip.now(
            label: switch (_step) {
              _Step.cards => 'Card',
              _Step.amount => 'Amount',
              _ => 'Review',
            },
          ),
        ],
        cta: switch (_step) {
          _Step.cards => Row(
            children: [
              Expanded(
                child: _Pill(
                  icon: HugeIcons.strokeRoundedAdd01,
                  label: 'Add card',
                  onTap: () => showPNToast(context, 'Add card form opens'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Pill(
                  icon: HugeIcons.strokeRoundedClock01,
                  label: 'History',
                  onTap: () => showPNToast(context, 'Add money history opens'),
                ),
              ),
            ],
          ),
          _Step.amount => FrostCta(label: 'Review', blue: true, enabled: _amountOk, onTap: () => _go(_Step.review)),
          _ => FrostCta(label: 'Confirm & verify', blue: true, onTap: _confirm),
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: switch (_step) {
            _Step.cards => FrostAddCardsStep(
              key: const ValueKey('cards'),
              cards: _cards,
              onPick: (c) => setState(() {
                _card = c;
                _step = _Step.amount;
              }),
              onDelete: (c) {
                setState(() => _cards.remove(c));
                showPNToast(context, '${c.label} removed');
              },
            ),
            _Step.amount => FrostAddAmountStep(
              key: const ValueKey('amount'),
              card: card!,
              to: _to,
              amount: _amount,
              onAmount: (v) => setState(() => _amount = v),
              onTo: (a) => setState(() => _to = a),
            ),
            _ => FrostAddReviewStep(key: const ValueKey('review'), card: card!, to: _to!, amount: _amount),
          },
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.onTap});

  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 48,
      decoration: BoxDecoration(
        color: const Color(0x12FFFFFF),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          HugeIcon(icon: icon, size: 17, color: PNFrost.text),
          const SizedBox(width: 6),
          Text(label, style: PNFrost.style(14, FontWeight.w600)),
        ],
      ),
    ),
  );
}
