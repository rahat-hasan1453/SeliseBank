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
import 'frost_add_source_steps.dart';
import '../../transfer/frost/frost_form.dart';
import 'frost_add_widgets.dart';

/// Which hub key opened Add money.
enum FrostAddSource { savedCard, ownBank, otherBank }

enum _Step { number, cardSec, gateway, cards, amount, review, done }

/// Add money in the frost look: saved card → amount → review → verify
/// (OTP + hold) → done. Spec in docs/add-money-spec/.
class FrostAddMoneyPage extends StatefulWidget {
  const FrostAddMoneyPage({super.key, this.cardNo, this.amount = 0, this.source = FrostAddSource.savedCard});

  final FrostAddSource source;

  /// A card chosen in the services panel: the flow starts at the amount.
  final String? cardNo;

  /// A quick amount chosen in the panel.
  final int amount;

  static Future<void> open(
    BuildContext context, {
    String? cardNo,
    int amount = 0,
    FrostAddSource source = FrostAddSource.savedCard,
  }) {
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => FrostAddMoneyPage(cardNo: cardNo, amount: amount, source: source),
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
  late _Step _step = switch (widget.source) {
    FrostAddSource.ownBank => _Step.number,
    FrostAddSource.otherBank => _Step.gateway,
    _ => _card == null ? _Step.cards : _Step.amount,
  };
  FrostAccount? _to;
  bool _isAccount = false, _saveCard = true;
  int _gate = 0;
  final _no = TextEditingController(), _exp = TextEditingController(), _cvv = TextEditingController();
  late final _gateAmt = TextEditingController(text: widget.amount > 0 ? '${widget.amount}' : '2000');

  List<_Step> get _path => switch (widget.source) {
    FrostAddSource.ownBank => [_Step.number, if (!_isAccount) _Step.cardSec, _Step.amount, _Step.review],
    FrostAddSource.otherBank => const [_Step.gateway],
    _ => const [_Step.cards, _Step.amount, _Step.review],
  };

  bool get _secOk => RegExp(r'^(0[1-9]|1[0-2])\d{2}$').hasMatch(_exp.text) && _cvv.text.length == 3;
  int get _gateAmount => int.tryParse(_gateAmt.text) ?? 0;

  @override
  void dispose() {
    for (final c in [_no, _exp, _cvv, _gateAmt]) {
      c.dispose();
    }
    super.dispose();
  }

  /// "Yes, that's mine": the typed number becomes the source.
  void _mine() {
    final n = _no.text;
    _card = FrostSavedCard(
      brand: _isAccount ? 'account' : 'mastercard',
      no: n.substring(n.length - 4),
      type: _isAccount ? 'Savings account' : 'Credit card',
      from: const Color(0xFF3A3D48),
      to: const Color(0xFF16171C),
    );
    _go(_isAccount ? _Step.amount : _Step.cardSec);
  }
  late int _amount = widget.amount;
  String _ref = '';
  DateTime _when = DateTime.now();

  bool get _amountOk => _to != null && _amount > 0 && _amount <= frostTopUpMax;

  void _go(_Step s) {
    FocusScope.of(context).unfocus();
    setState(() => _step = s);
  }

  void _back() {
    final i = _path.indexOf(_step);
    i <= 0 || _step == _Step.done ? Navigator.of(context).pop() : _go(_path[i - 1]);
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
    if (_step == _Step.done && widget.source == FrostAddSource.otherBank) {
      final to = frostAccounts.first;
      return FrostDoneScreen(
        title: '৳${fmtTaka(_gateAmount)} added to ${to.name}',
        sub: '${frostStamp(_when)} · Ref $_ref',
        rows: [
          ('From', FrostAddGatewayStep.options[_gate].$1),
          ('To', to.label),
          ('Added fees', 'No charge'),
        ],
        onDone: () => Navigator.of(context).pop(),
      );
    }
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
    final path = _path, past = path.indexOf(_step);
    return PopScope(
      canPop: past == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: FrostFlowShell(
        title: 'Add money',
        closes: past == 0,
        onLeading: _back,
        trail: [
          for (final s in path.take(past))
            s == _Step.amount
                ? FrostTrailChip(label: '৳${fmtTaka(_amount)}', onTap: () => _go(s))
                : s == _Step.cardSec
                ? FrostTrailChip(label: 'Expiry & CVV', onTap: () => _go(s))
                : FrostTrailChip(label: card!.shortLabel, leading: FrostCardBadge(card), onTap: () => _go(path.first)),
          FrostTrailChip.now(label: _label(_step)),
          for (final s in path.skip(past + 1)) FrostTrailChip.next(label: _label(s)),
          FrostTrailChip.next(label: widget.source == FrostAddSource.otherBank ? 'Pay' : 'Verify'),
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
          _Step.number => null,
          _Step.cardSec => FrostCta(label: 'Continue', enabled: _secOk, onTap: () => _go(_Step.amount)),
          _Step.gateway => FrostCta(
            label: 'Continue to ${FrostAddGatewayStep.options[_gate].$1}',
            enabled: _gateAmount > 0,
            onTap: () => setState(() {
              _when = DateTime.now();
              _ref = 'ADD${_when.millisecondsSinceEpoch % 100000000}';
              _step = _Step.done;
            }),
          ),
          _Step.amount => FrostCta(label: 'Review', blue: true, enabled: _amountOk, onTap: () => _go(_Step.review)),
          _ => FrostCta(label: 'Confirm & verify', blue: true, onTap: _confirm),
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: switch (_step) {
            _Step.number => FrostAddNumberStep(
              key: const ValueKey('number'),
              account: _isAccount,
              number: _no,
              onAccount: (v) => setState(() {
                _isAccount = v;
                _no.clear();
              }),
              onChanged: () => setState(() {}),
              onMine: _mine,
            ),
            _Step.cardSec => FrostAddCardSecStep(
              key: const ValueKey('sec'),
              last4: card!.no,
              expiry: _exp,
              cvv: _cvv,
              save: _saveCard,
              onSave: (v) => setState(() => _saveCard = v),
              onChanged: () => setState(() {}),
            ),
            _Step.gateway => FrostAddGatewayStep(
              key: const ValueKey('gate'),
              amount: _gateAmt,
              to: frostAccounts.first.label,
              pick: _gate,
              onPick: (i) => setState(() => _gate = i),
            ),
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

String _label(_Step s) => switch (s) {
  _Step.number => 'Card number',
  _Step.cardSec => 'Expiry and CVV',
  _Step.gateway => 'Pay with',
  _Step.cards => 'Card',
  _Step.amount => 'Amount',
  _ => 'Review',
};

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
