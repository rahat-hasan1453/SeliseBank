import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import '../../home/frost_cards_tilted.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import '../../transfer/frost/frost_verify_sheet.dart';
import 'frost_card_block_page.dart';
import 'frost_card_data.dart';
import 'frost_card_widgets.dart';

/// Card details, from the wallet button in Home's card pocket.
///
/// Navigation follows the PrimeNOW UX Figma ("Card Reissue - Success",
/// first screen): the card, then Block · Card Info · More, the linked
/// account, holder name and date of issue. The layout is the app's own frost
/// look: the cards swipe, the details sit in one glass card, and a blocked
/// card trades Block for Unblock.
class FrostCardDetailsPage extends StatefulWidget {
  const FrostCardDetailsPage({super.key, this.initial = 0});

  /// Which card shows first (0: the one on Home's pocket).
  final int initial;

  static Future<void> open(BuildContext context, {int initial = 0}) => Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      settings: const RouteSettings(name: frostCardDetailsRoute),
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, _, _) => FrostCardDetailsPage(initial: initial),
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
  State<FrostCardDetailsPage> createState() => _FrostCardDetailsPageState();
}

class _FrostCardDetailsPageState extends State<FrostCardDetailsPage> {
  final _store = FrostCardStore.instance;
  late final _pager = PageController(viewportFraction: .86, initialPage: widget.initial);
  late int _index = widget.initial;

  /// Card Info: number, expiry and CVV shown. Hidden again on swipe.
  bool _revealed = false;

  FrostPayCard get _card => _store.cards[_index];

  @override
  void initState() {
    super.initState();
    _store.addListener(_changed);
  }

  @override
  void dispose() {
    _store.removeListener(_changed);
    _pager.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  Future<void> _block() => FrostCardBlockPage.open(context, _card);

  Future<void> _unblock() async {
    final ok = await showPNAlert(
      context,
      title: 'Unblock this card?',
      message: 'Shops, ATMs and online payments work again right away.',
      confirmLabel: 'Unblock',
    );
    if (ok != true || !mounted) return;
    final verified = await showFrostVerifySheet(context, verb: 'unblock');
    if (verified != true || !mounted) return;
    _store.unblock(_card);
    showPNToast(context, '${_card.title} unblocked');
  }

  void _more() {
    showModalBottomSheet<void>(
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
              Text('More', style: PNFrost.style(18, FontWeight.w700)),
              const SizedBox(height: 12),
              FrostOption(
                title: 'Change PIN',
                sub: 'Set a new 4-digit card PIN',
                leading: const HugeIcon(icon: HugeIcons.strokeRoundedLockPassword, size: 22, color: PNFrost.text),
                dim: _card.status != FrostCardStatus.active,
                onTap: () {
                  Navigator.pop(c);
                  showPNToast(context, 'Change PIN');
                },
              ),
              const SizedBox(height: 8),
              FrostOption(
                title: 'Contact support',
                sub: 'Talk to us about this card',
                leading: const HugeIcon(icon: HugeIcons.strokeRoundedCustomerSupport, size: 22, color: PNFrost.text),
                onTap: () {
                  Navigator.pop(c);
                  showPNToast(context, 'Contact support');
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final card = _card;
    final width = MediaQuery.sizeOf(context).width * .86 - 12;
    return FrostFlowShell(
      title: 'Card details',
      onLeading: () => Navigator.of(context).pop(),
      child: ListView(
        padding: const EdgeInsets.only(top: 18, bottom: 32),
        children: [
          SizedBox(
            height: width / FrostCardArt.ratio,
            child: PageView.builder(
              controller: _pager,
              itemCount: _store.cards.length,
              onPageChanged: (i) => setState(() {
                _index = i;
                _revealed = false;
              }),
              itemBuilder: (_, i) => Center(
                child: FrostCardFace(card: _store.cards[i], width: width, revealed: _revealed && i == _index),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _Dots(count: _store.cards.length, index: _index),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: switch (card.status) {
              FrostCardStatus.active => [
                FrostRoundAction(
                  icon: HugeIcons.strokeRoundedCreditCardNotAccept,
                  label: 'Block',
                  danger: true,
                  onTap: _block,
                ),
                FrostRoundAction(
                  icon: _revealed ? HugeIcons.strokeRoundedViewOff : HugeIcons.strokeRoundedView,
                  label: _revealed ? 'Hide info' : 'Card info',
                  onTap: () => setState(() => _revealed = !_revealed),
                ),
                FrostRoundAction(icon: HugeIcons.strokeRoundedMoreHorizontal, label: 'More', onTap: _more),
              ],
              FrostCardStatus.blocked => [
                FrostRoundAction(icon: HugeIcons.strokeRoundedSquareUnlock02, label: 'Unblock', onTap: _unblock),
                const FrostRoundAction(icon: HugeIcons.strokeRoundedView, label: 'Card info', onTap: null),
                FrostRoundAction(icon: HugeIcons.strokeRoundedMoreHorizontal, label: 'More', onTap: _more),
              ],
              FrostCardStatus.blockedForGood => [
                const FrostRoundAction(icon: HugeIcons.strokeRoundedCreditCardNotAccept, label: 'Blocked', onTap: null),
                const FrostRoundAction(icon: HugeIcons.strokeRoundedView, label: 'Card info', onTap: null),
                FrostRoundAction(icon: HugeIcons.strokeRoundedMoreHorizontal, label: 'More', onTap: _more),
              ],
            },
          ),
          if (card.status != FrostCardStatus.active)
            Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 0), child: _StatusNote(card)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
            child: FrostOption(
              title: '${card.linkedName} •• ${card.linkedNo}',
              sub: 'Linked account',
              leading: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(12)),
                child: const Center(
                  child: HugeIcon(icon: HugeIcons.strokeRoundedBank, size: 20, color: PNFrost.text),
                ),
              ),
              trailing: const HugeIcon(icon: HugeIcons.strokeRoundedArrowUpRight01, size: 18, color: PNFrost.textMuted),
              onTap: () => showPNToast(context, '${card.linkedName} •• ${card.linkedNo}'),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: FrostCard(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: _Kv('Card holder name', card.holderName)),
                      Expanded(child: _Kv('Date of issue', card.issued)),
                    ],
                  ),
                  const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: frostHairline),
                  Row(
                    children: [
                      Expanded(child: _Kv('Card network', card.network)),
                      Expanded(child: _Kv('Card type', card.title)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Kv extends StatelessWidget {
  const _Kv(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
      const SizedBox(height: 3),
      Text(value, style: PNFrost.style(15, FontWeight.w600)),
    ],
  );
}

/// Why the card is stopped, under the actions.
class _StatusNote extends StatelessWidget {
  const _StatusNote(this.card);

  final FrostPayCard card;

  @override
  Widget build(BuildContext context) {
    final temp = card.status == FrostCardStatus.blocked;
    final text = temp
        ? 'Blocked for now (${card.blockReason}). Unblock it anytime.'
        : card.replacementOrdered
        ? 'Blocked for good. Your replacement card arrives in 2–3 working days.'
        : 'Blocked for good. Get a new card from Contact support.';
    return FrostCard(
      tint: const Color(0xFFFF8A8A),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          HugeIcon(
            icon: temp || !card.replacementOrdered
                ? HugeIcons.strokeRoundedSquareLock02
                : HugeIcons.strokeRoundedTruckDelivery,
            size: 18,
            color: const Color(0xFFFFB3B3),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft)),
          ),
        ],
      ),
    );
  }
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < count; i++)
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: i == index ? 18 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: i == index ? PNFrost.text : const Color(0x40FFFFFF),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
    ],
  );
}
