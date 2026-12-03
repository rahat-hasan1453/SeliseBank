import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import '../../transfer/frost/frost_verify_sheet.dart';
import 'frost_card_data.dart';
import 'frost_card_setup_page.dart';
import 'frost_card_widgets.dart';

enum _Step { form, review, done }

/// Block card, in the order of the PrimeNOW UX Figma ("Card Reissue -
/// Success" and "Card Reissue - Insufficient Balance"):
///
/// 1. Block: the card, Temporary / Permanent, the reason. Permanent offers a
///    re-issue: the balance is checked, the ৳575 fee shown (or "Insufficient
///    Balance"), and the new card is set up in three steps (design, delivery,
///    activation) before Continue unlocks.
/// 2. Review: block details and re-issue details.
/// 3. Verify: the OTP sheet (six digits, then hold).
/// 4. Done: "Card blocked", the details, back to Home.
///
/// Laid out the app's frost way: one glass section per question, reasons as
/// chips, the trail of steps at the top.
class FrostCardBlockPage extends StatefulWidget {
  const FrostCardBlockPage({super.key, required this.card});

  final FrostPayCard card;

  static Future<void> open(BuildContext context, FrostPayCard card) => Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      settings: const RouteSettings(name: frostCardBlockRoute),
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, _, _) => FrostCardBlockPage(card: card),
      transitionsBuilder: (_, a, _, child) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: c,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, .04), end: Offset.zero).animate(c),
            child: child,
          ),
        );
      },
    ),
  );

  @override
  State<FrostCardBlockPage> createState() => _FrostCardBlockPageState();
}

enum _Balance { unchecked, checking, ok, low }

class _FrostCardBlockPageState extends State<FrostCardBlockPage> {
  FrostPayCard get _card => widget.card;

  _Step _step = _Step.form;
  bool? _permanent;
  String? _reason;
  bool _reissue = false;
  _Balance _balance = _Balance.unchecked;
  FrostNewCard? _newCard;
  DateTime _when = DateTime.now();
  Timer? _timer;
  final _scroll = ScrollController();

  bool get _started => _permanent != null;
  bool get _orders => _permanent == true && _reissue;

  bool get _canContinue =>
      _permanent != null && _reason != null && (!_orders || (_balance == _Balance.ok && _newCard != null));

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _pickType(bool permanent) {
    if (_permanent == permanent) return;
    setState(() {
      _permanent = permanent;
      _reason = null;
      if (!permanent) {
        _reissue = false;
        _balance = _Balance.unchecked;
      }
    });
  }

  /// Re-issue on: the linked account is checked for the fee first.
  void _toggleReissue(bool on) {
    _timer?.cancel();
    if (!on) {
      setState(() {
        _reissue = false;
        if (_balance != _Balance.low) _balance = _Balance.unchecked;
      });
      return;
    }
    setState(() {
      _reissue = true;
      _balance = _Balance.checking;
    });
    _timer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      final low = _card.linkedBalance < frostReissueFee;
      setState(() {
        _balance = low ? _Balance.low : _Balance.ok;
        if (low) _reissue = false;
      });
      _reveal();
    });
  }

  /// Brings what just opened under the re-issue switch into view.
  void _reveal() => Future.delayed(const Duration(milliseconds: 300), () {
    if (mounted && _scroll.hasClients) {
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  });

  Future<void> _setUp() async {
    final made = await FrostCardSetupPage.open(context, card: _card, current: _newCard);
    if (made != null && mounted) setState(() => _newCard = made);
  }

  Future<void> _close() async {
    if (_step == _Step.review) return setState(() => _step = _Step.form);
    if (!_started) return Navigator.of(context).pop();
    final stop = await showPNAlert(
      context,
      title: 'Stop now?',
      message: 'Your card isn’t blocked yet. Your answers won’t be kept.',
      cancelLabel: 'Keep going',
      confirmLabel: 'Stop',
      destructive: true,
    );
    if (stop == true && mounted) Navigator.of(context).pop();
  }

  Future<void> _confirm() async {
    final ok = await showFrostVerifySheet(context, verb: 'block');
    if (ok != true || !mounted) return;
    FrostCardStore.instance.block(_card, permanent: _permanent!, reason: _reason!, replacement: _orders);
    setState(() {
      _when = DateTime.now();
      _step = _Step.done;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_step == _Step.done) return _done();
    final form = _step == _Step.form;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: FrostFlowShell(
        title: 'Block card',
        closes: form,
        onLeading: _close,
        trail: [
          if (form)
            const FrostTrailChip.now(label: 'Block')
          else
            FrostTrailChip(
              label: _permanent! ? 'Permanent' : 'Temporary',
              onTap: () => setState(() => _step = _Step.form),
            ),
          if (form) const FrostTrailChip.next(label: 'Review') else const FrostTrailChip.now(label: 'Review'),
          const FrostTrailChip.next(label: 'Verify'),
        ],
        cta: form
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_orders && _balance == _Balance.ok && _newCard == null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        'Set up your new card details to continue',
                        style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted),
                      ),
                    ),
                  FrostCta(label: 'Continue', enabled: _canContinue, onTap: () => setState(() => _step = _Step.review)),
                ],
              )
            : FrostCta(label: 'Block card', onTap: _confirm),
        child: AnimatedSwitcher(duration: const Duration(milliseconds: 260), child: form ? _form() : _review()),
      ),
    );
  }

  // ── 1. Block ──

  Widget _form() {
    final reasons = _permanent == true ? frostPermReasons : frostTempReasons;
    return ListView(
      key: const ValueKey('form'),
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        FrostCard(child: FrostCardRow(card: _card)),
        const SizedBox(height: 24),
        const FrostH1('How do you want to block it?', sub: 'Your card will be blocked based on the option you pick.'),
        const SizedBox(height: 14),
        _TypeTile(
          title: 'Temporary',
          line: 'Pause the card. Unblock it anytime from Card details.',
          icon: HugeIcons.strokeRoundedSquareLock02,
          selected: _permanent == false,
          onTap: () => _pickType(false),
        ),
        const SizedBox(height: 10),
        _TypeTile(
          title: 'Permanent',
          line: 'The card is blocked for good and can’t be used again.',
          icon: HugeIcons.strokeRoundedCreditCardNotAccept,
          selected: _permanent == true,
          danger: true,
          onTap: () => _pickType(true),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _permanent == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 26),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FrostLabel('Reason for block'),
                      const SizedBox(height: 10),
                      FrostChoice(
                        options: reasons,
                        value: _reason,
                        onPick: (r) {
                          final first = _reason == null;
                          setState(() => _reason = r);
                          if (first && _permanent == true) _reveal();
                        },
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'This helps us understand your request.',
                        style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
                      ),
                    ],
                  ),
                ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _permanent == true && _reason != null
              ? Padding(padding: const EdgeInsets.only(top: 26), child: _reissueBlock())
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  Widget _reissueBlock() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const FrostLabel('Replacement'),
      const SizedBox(height: 10),
      FrostCard(
        padding: const EdgeInsets.fromLTRB(16, 6, 10, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Re-issue card', style: PNFrost.style(15, FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        'Request a new or replacement card',
                        style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  value: _reissue,
                  onChanged: _balance == _Balance.checking ? null : _toggleReissue,
                  activeTrackColor: const Color(0xFF4C7DFF),
                ),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 240),
              alignment: Alignment.topCenter,
              child: switch (_balance) {
                _Balance.checking => Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 10),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF9DB8FF)),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Checking your account balance…',
                        style: PNFrost.style(13, FontWeight.w500, color: PNFrost.textSoft),
                      ),
                    ],
                  ),
                ),
                _Balance.ok when _reissue => Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 10, right: 6),
                  child: Text.rich(
                    TextSpan(
                      style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textSoft),
                      children: [
                        const TextSpan(text: 'A re-issue fee of '),
                        TextSpan(
                          text: '৳$frostReissueFee',
                          style: PNFrost.style(12.5, FontWeight.w700, color: const Color(0xFF9DB8FF)),
                        ),
                        TextSpan(text: ' will be taken from ${_card.linkedName} •• ${_card.linkedNo}.'),
                      ],
                    ),
                  ),
                ),
                _ => const SizedBox(width: double.infinity),
              },
            ),
          ],
        ),
      ),
      if (_balance == _Balance.low) ...[
        const SizedBox(height: 10),
        FrostWarn(
          'Insufficient balance. Your ${_card.linkedName} balance is lower than the ৳$frostReissueFee re-issue fee. '
          'Add money to place a re-issue request now, or contact the bank later. You can still block the card.',
        ),
      ],
      if (_orders && _balance == _Balance.ok) ...[
        const SizedBox(height: 10),
        _newCard == null ? _setUpRow() : _newCardSummary(_newCard!),
      ],
    ],
  );

  Widget _setUpRow() => FrostCard(
    padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('New card details', style: PNFrost.style(15, FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                'Design, delivery and activation',
                style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
              ),
            ],
          ),
        ),
        FrostPillButton(label: 'Set up', icon: HugeIcons.strokeRoundedEdit02, onTap: _setUp),
      ],
    ),
  );

  Widget _newCardSummary(FrostNewCard n) => FrostCard(
    padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('New card details', style: PNFrost.style(15, FontWeight.w600))),
            FrostPillButton(label: 'Edit', icon: HugeIcons.strokeRoundedEdit02, onTap: _setUp),
          ],
        ),
        const SizedBox(height: 12),
        _SummaryRow(
          leading: FrostMiniCard(look: n.design),
          title: 'Name on card',
          value: n.nameOnCard,
        ),
        _SummaryRow(
          leading: const _RowIcon(HugeIcons.strokeRoundedLocation01),
          title: 'Delivery address',
          value: n.address,
        ),
        _SummaryRow(
          leading: const _RowIcon(HugeIcons.strokeRoundedCreditCardPos),
          title: 'Card activation',
          value: n.activation,
        ),
      ],
    ),
  );

  // ── 2. Review ──

  Widget _review() {
    final n = _newCard;
    return ListView(
      key: const ValueKey('review'),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        const FrostH1('Check and block', sub: 'Tap Permanent or Temporary above to change your answers.'),
        const SizedBox(height: 18),
        FrostCard(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: Column(
            children: [
              FrostCardRow(
                card: _card,
                trailing: Text(
                  _permanent! ? 'Permanent' : 'Temporary',
                  style: PNFrost.style(
                    13,
                    FontWeight.w700,
                    color: _permanent! ? const Color(0xFFFF9A9A) : const Color(0xFF9DB8FF),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              frostHairline,
              FrostLine('Card network', _card.network),
              FrostLine('Reason', _reason!),
            ],
          ),
        ),
        if (_permanent!) ...[
          const SizedBox(height: 12),
          FrostCard(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: Column(
              children: [
                FrostLine('Re-issue card', _orders ? 'Yes' : 'No', accent: _orders),
                if (_orders && n != null) ...[
                  FrostLine('Re-issue fee', '৳$frostReissueFee'),
                  FrostLine('Paid from', '${_card.linkedName} •• ${_card.linkedNo}'),
                  frostHairline,
                  FrostLine('Name on card', n.nameOnCard),
                  FrostLine('Deliver to', n.address),
                  FrostLine('Card activation', n.activation),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          const FrostWarn('Your card stops working as soon as you confirm. A permanent block can’t be undone.'),
        ],
      ],
    );
  }

  // ── 4. Done ──

  Widget _done() {
    final n = _newCard;
    return FrostDoneScreen(
      title: 'Card blocked',
      sub: _orders
          ? 'Your replacement card request has been submitted.\n${frostStamp(_when)}'
          : _permanent!
          ? 'It can’t be used again.\n${frostStamp(_when)}'
          : 'Unblock it anytime from Card details.\n${frostStamp(_when)}',
      rows: [
        ('Card', '${_card.title} •• ${_card.last4}'),
        ('Block', _permanent! ? 'Permanent' : 'Temporary'),
        ('Reason', _reason!),
        if (_permanent!) ('Re-issue card', _orders ? 'Yes' : 'No'),
        if (_orders) ('Re-issue fee', '৳$frostReissueFee'),
        if (_orders && n != null) ('Deliver to', n.address),
        if (_orders) ('Arrives', 'In 2–3 working days'),
      ],
      doneLabel: 'Back to Home',
      // Past Block and Card details.
      onDone: () =>
          Navigator.of(context)
              .popUntil((r) => r.settings.name != frostCardBlockRoute && r.settings.name != frostCardDetailsRoute),
    );
  }
}

/// A block type: icon tile, title, one line, and the round mark.
class _TypeTile extends StatelessWidget {
  const _TypeTile({
    required this.title,
    required this.line,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.danger = false,
  });

  final String title;
  final String line;
  final List<List<dynamic>> icon;
  final bool selected;
  final bool danger;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tint = danger ? const Color(0xFFFF9A9A) : const Color(0xFF9DB8FF);
    return PNPressable(
      onTap: onTap,
      semanticLabel: title,
      child: FrostCard(
        tint: selected ? tint : null,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: tint.withValues(alpha: .14), borderRadius: BorderRadius.circular(13)),
              child: Center(
                child: HugeIcon(icon: icon, size: 21, color: tint),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: PNFrost.style(15.5, FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(line, style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textSoft)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            FrostRadio(on: selected, color: tint),
          ],
        ),
      ),
    );
  }
}

class _RowIcon extends StatelessWidget {
  const _RowIcon(this.icon);

  final List<List<dynamic>> icon;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 54,
    height: 34,
    child: Center(
      child: HugeIcon(icon: icon, size: 20, color: PNFrost.textSoft),
    ),
  );
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.leading, required this.title, required this.value});

  final Widget leading;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        leading,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
              const SizedBox(height: 2),
              Text(value, style: PNFrost.style(14, FontWeight.w600)),
            ],
          ),
        ),
      ],
    ),
  );
}
