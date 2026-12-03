import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import '../../home/frost_cards_tilted.dart';
import 'frost_card_data.dart';

/// Pieces shared by Card details, Block card and the new card set-up.

/// Home's card art at full size with its face: kind and status at the top,
/// the balance, the number, then holder, expiry and CVV. Balance, number, expiry and CVV stay
/// masked until [revealed]. A blocked card is dimmed with a lock.
class FrostCardFace extends StatelessWidget {
  const FrostCardFace({
    super.key,
    required this.card,
    required this.width,
    this.revealed = false,
    this.look,
    this.name,
  });

  final FrostPayCard card;
  final double width;
  final bool revealed;

  /// Overrides the art (the set-up preview shows the design being picked).
  final int? look;

  /// Overrides the printed name (the set-up preview).
  final String? name;

  @override
  Widget build(BuildContext context) {
    final k = width / 342;
    final stopped = card.status != FrostCardStatus.active && look == null;
    final soft = PNFrost.style(9 * k, FontWeight.w600, color: const Color(0xB3FFFFFF), tracking: 1);
    final face = FrostCardArt(
      look: look ?? card.look,
      width: width,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20 * k, 16 * k, 20 * k, 16 * k),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(card.kind, style: PNFrost.style(14 * k, FontWeight.w700)),
                SizedBox(width: 8 * k),
                if (look == null) FrostCardStatusChip(card.status, scale: k),
                const Spacer(),
                SvgPicture.asset('assets/home_frost/cards/visa.svg', width: 51 * k, height: 16.4 * k),
              ],
            ),
            // The balance, as Home's card tile shows it (not on the new-card preview).
            // Masked like the number until Card info reveals it.
            if (look == null) ...[
              SizedBox(height: 14 * k),
              Text(card.balanceLabel, style: soft),
              SizedBox(height: 2 * k),
              Text(
                revealed ? pnTaka(card.balance.toDouble(), decimals: false) : '৳ ••••••',
                style: PNFrost.style(24 * k, FontWeight.w600, tracking: -.24 * k),
              ),
            ],
            const Spacer(),
            Text(
              look != null
                  ? '•••• •••• •••• ••••'
                  : revealed
                  ? card.number
                  : card.masked,
              style: PNFrost.style(19 * k, FontWeight.w600, tracking: 1.6 * k),
            ),
            SizedBox(height: 14 * k),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    name ?? card.holder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNFrost.style(12 * k, FontWeight.w600, color: const Color(0xE6FFFFFF), tracking: 1.2 * k),
                  ),
                ),
                _Field(label: 'VALID THRU', value: revealed ? card.expiry : '••/••', soft: soft, k: k),
                SizedBox(width: 18 * k),
                _Field(label: 'CVV', value: revealed ? card.cvv : '•••', soft: soft, k: k),
              ],
            ),
          ],
        ),
      ),
    );
    if (!stopped) return face;
    return Stack(
      children: [
        ColorFiltered(
          colorFilter: const ColorFilter.matrix(<double>[
            .5, .4, .1, 0, 0, //
            .3, .6, .1, 0, 0,
            .3, .4, .3, 0, 0,
            0, 0, 0, .55, 0,
          ]),
          child: face,
        ),
        Positioned.fill(
          child: Align(
            alignment: const Alignment(.8, -.05), // the empty right side, clear of the balance
            child: Container(
              width: 52 * k,
              height: 52 * k,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0x99040716),
                border: Border.all(color: const Color(0x33FFFFFF)),
              ),
              child: Center(
                child: HugeIcon(icon: HugeIcons.strokeRoundedSquareLock02, size: 24 * k, color: PNFrost.text),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value, required this.soft, required this.k});

  final String label;
  final String value;
  final TextStyle soft;
  final double k;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label, style: soft),
      SizedBox(height: 2 * k),
      Text(value, style: PNFrost.style(13 * k, FontWeight.w600, tracking: .5 * k)),
    ],
  );
}

/// "Active" (green dot), "Blocked" or "Blocked for good" (red dot).
class FrostCardStatusChip extends StatelessWidget {
  const FrostCardStatusChip(this.status, {super.key, this.scale = 1});

  final FrostCardStatus status;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final (label, dot) = switch (status) {
      FrostCardStatus.active => ('Active', const Color(0xFF7BE89A)),
      FrostCardStatus.blocked => ('Blocked', const Color(0xFFFF8A8A)),
      FrostCardStatus.blockedForGood => ('Blocked for good', const Color(0xFFFF8A8A)),
    };
    final k = scale;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8 * k, vertical: 3 * k),
      decoration: BoxDecoration(
        color: const Color(0x33000000),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x26FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6 * k,
            height: 6 * k,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          SizedBox(width: 5 * k),
          Text(label, style: PNFrost.style(10.5 * k, FontWeight.w600)),
        ],
      ),
    );
  }
}

/// A small copy of the card (the row at the top of Block and Review).
class FrostMiniCard extends StatelessWidget {
  const FrostMiniCard({super.key, required this.look});

  final int look;

  @override
  Widget build(BuildContext context) => FrostCardArt(look: look, width: 54);
}

/// The card's row: mini card, "Debit card", "•••• 5678", optional trailing.
class FrostCardRow extends StatelessWidget {
  const FrostCardRow({super.key, required this.card, this.trailing});

  final FrostPayCard card;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      FrostMiniCard(look: card.look),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(card.title, style: PNFrost.style(15, FontWeight.w600)),
            const SizedBox(height: 2),
            Text(
              '•••• ${card.last4}',
              style: PNFrost.style(12.5, FontWeight.w500, color: PNFrost.textMuted, tracking: 1),
            ),
          ],
        ),
      ),
      ?trailing,
    ],
  );
}

/// A 56pt glass circle with a label under it (Card details' actions).
class FrostRoundAction extends StatelessWidget {
  const FrostRoundAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final off = onTap == null;
    final tint = danger ? const Color(0xFFFF9A9A) : PNFrost.text;
    return Opacity(
      opacity: off ? .35 : 1,
      child: PNPressable(
        onTap: onTap,
        semanticLabel: label,
        child: SizedBox(
          width: 84,
          child: Column(
            children: [
              CustomPaint(
                foregroundPainter: const FrostPillRim(),
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: danger ? const Color(0x1FFF6B6B) : const Color(0x14FFFFFF),
                  ),
                  child: Center(
                    child: HugeIcon(icon: icon, size: 24, color: tint),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(label, style: PNFrost.style(12.5, FontWeight.w600, color: tint)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A small pill button inside a card ("Set up", "Edit").
class FrostPillButton extends StatelessWidget {
  const FrostPillButton({super.key, required this.label, required this.icon, required this.onTap});

  final String label;
  final List<List<dynamic>> icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0x269DB8FF),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0x809DB8FF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          HugeIcon(icon: icon, size: 15, color: const Color(0xFFDCE4FF)),
          const SizedBox(width: 6),
          Text(label, style: PNFrost.style(13, FontWeight.w600, color: const Color(0xFFDCE4FF))),
        ],
      ),
    ),
  );
}

/// The blue round option mark used in single-choice rows.
class FrostRadio extends StatelessWidget {
  const FrostRadio({super.key, required this.on, this.color = const Color(0xFF9DB8FF)});

  final bool on;
  final Color color;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 180),
    width: 22,
    height: 22,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: on ? color : const Color(0x66FFFFFF), width: 1.5),
    ),
    child: Center(
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: on ? 11 : 0,
        height: on ? 11 : 0,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
    ),
  );
}

/// Label / value on one line, value right-aligned (review and done cards).
class FrostLine extends StatelessWidget {
  const FrostLine(this.label, this.value, {super.key, this.accent = false});

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: PNFrost.style(13.5, FontWeight.w600, color: accent ? const Color(0xFF9DB8FF) : PNFrost.text),
          ),
        ),
      ],
    ),
  );
}

const frostHairline = Divider(height: 1, thickness: 1, color: Color(0x14FFFFFF));
