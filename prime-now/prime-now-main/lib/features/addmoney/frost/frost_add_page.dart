import 'package:flutter/material.dart';

import '../../../brand/brand_config.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import '../../transfer/frost/frost_verify_sheet.dart';
import 'frost_add_amount_step.dart';
import 'frost_add_data.dart';
import 'frost_add_done_step.dart';
import 'frost_add_gateway_page.dart';
import 'frost_add_review_step.dart';
import 'frost_add_source_page.dart';
import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_form.dart';
import 'frost_add_widgets.dart';
import '../../history/frost_history_data.dart';
import '../../history/frost_ledger.dart';

/// Which hub key opened Add money.
enum FrostAddSource { savedCard, ownBank, otherBank }

enum _Step { details, review, done }

/// Add money in the frost look. From NCC Bank: two steps, Details (From, To and
/// the amount; From can add an account or card on its own page) and Review,
/// then verify (OTP + hold) and done. From another bank (Figma 500:4841): To and
/// the amount, then Proceed opens the external payment page and the card
/// bank's OTP. Spec in docs/add-money-spec/.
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
  final _accounts = List<FrostSavedCard>.of(frostSavedAccounts);
  late FrostSavedCard? _card = _cards.where((c) => c.no == widget.cardNo).firstOrNull;

  /// The kind of source (the radios): an account, or a card. A card picked in
  /// the panel starts on Card.
  late bool _account = _card == null;
  _Step _step = _Step.details;
  bool get _other => widget.source == FrostAddSource.otherBank;

  /// From another bank the money lands in the main account unless changed.
  late FrostAccount? _to = _other ? frostAccounts.first : null;

  /// What the payment page was paid with ("VISA ••1111").
  String _paidWith = '';

  List<_Step> get _path => _other ? const [_Step.details] : const [_Step.details, _Step.review];

  /// Switching the radios clears a From of the other kind.
  void _setKind(bool account) => setState(() {
    _account = account;
    if (_card != null && _card!.isAccount != account) _card = null;
  });

  /// The From input: your accounts (or cards), and a button to add another on
  /// its own page.
  Future<void> _pickFrom() async {
    final r = await showFrostFromSheet(
      context,
      account: _account,
      sources: _account ? _accounts : _cards,
      current: _card,
    );
    if (!mounted || r == null) return;
    if (r is FrostSavedCard) {
      setState(() => _card = r);
      return;
    }
    final added = await FrostAddSourcePage.open(context, account: _account);
    if (added == null || !mounted) return;
    setState(() {
      (_account ? _accounts : _cards).add(added);
      _card = added;
    });
  }

  late int _amount = widget.amount;
  String _ref = '';
  DateTime _when = DateTime.now();

  bool get _amountOk => _other
      ? _to != null && _amount >= frostGatewayMin && _amount <= frostGatewayMax
      : _card != null && _to != null && _amount > 0 && _amount <= frostTopUpMax;

  /// Proceed: the external payment page, then done once its OTP is submitted.
  Future<void> _proceed() async {
    FocusScope.of(context).unfocus();
    final paid = await FrostAddGatewayPage.open(context, amount: _amount);
    if (paid == null || !mounted) return;
    setState(() {
      _paidWith = paid;
      _when = DateTime.now();
      _ref = 'ADD${_when.millisecondsSinceEpoch % 100000000}';
      _book();
      _step = _Step.done;
    });
  }

  /// The money lands in the account it was added to.
  void _book() {
    final to = _to;
    if (to == null) return;
    final c = _card;
    FrostLedger.instance.receive(
      account: to.no,
      title: _other ? 'Add money · $_paidWith' : 'Add money · ${c?.shortLabel ?? 'account'}',
      sub: 'To ${to.name} ••${to.no}',
      amount: _amount,
      type: HType.addMoney,
      method: _other || (c != null && !c.isAccount) ? HMethod.card : HMethod.other,
      when: _when,
      id: _ref,
    );
  }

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
      _book();
      _step = _Step.done;
    });
  }

  @override
  Widget build(BuildContext context) {
    final card = _card;
    if (_step == _Step.done && _other) {
      final to = _to!;
      return FrostDoneScreen(
        title: '৳${fmtTaka(_amount)} added to ${to.name}',
        sub: '${frostStamp(_when)} · Ref $_ref',
        rows: [
          ('From', _paidWith),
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
        title: _other ? 'Add money - from Another Bank' : 'Add money - from $kBrandBankShort',
        closes: past == 0,
        onLeading: _back,
        trail: [
          for (final s in path.take(past))
            FrostTrailChip(
              label: '${card!.shortLabel} · ৳${fmtTaka(_amount)}',
              leading: FrostCardBadge(card),
              onTap: () => _go(s),
            ),
          FrostTrailChip.now(label: _label(_step)),
          for (final s in path.skip(past + 1)) FrostTrailChip.next(label: _label(s)),
          FrostTrailChip.next(label: _other ? 'Pay' : 'Verify'),
        ],
        cta: switch (_step) {
          _Step.details when _other => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: Text(
                  'You will be temporarily redirected to an external secure payment page.',
                  textAlign: TextAlign.center,
                  style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textSoft),
                ),
              ),
              FrostCta(label: 'Proceed', blue: true, enabled: _amountOk, onTap: _proceed),
            ],
          ),
          _Step.details => FrostCta(label: 'Review', blue: true, enabled: _amountOk, onTap: () => _go(_Step.review)),
          _ => FrostCta(label: 'Confirm & verify', blue: true, onTap: _confirm),
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: switch (_step) {
            _Step.details => FrostAddAmountStep(
              key: const ValueKey('details'),
              card: card,
              to: _to,
              amount: _amount,
              onAmount: (v) => setState(() => _amount = v),
              onTo: (a) => setState(() => _to = a),
              onFrom: _pickFrom,
              account: _account,
              onKind: _setKind,
              gateway: _other,
            ),
            _ => FrostAddReviewStep(key: const ValueKey('review'), card: card!, to: _to!, amount: _amount),
          },
        ),
      ),
    );
  }
}

String _label(_Step s) => switch (s) {
  _Step.details => 'Details',
  _ => 'Review',
};
