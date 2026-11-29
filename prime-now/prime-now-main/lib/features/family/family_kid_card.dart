import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../card/card_state.dart';

/// A child's debit card: the kids' mascot art (Read/KidsCard.svg), with the
/// chip and Mastercard in the art. On the full face: a dark status pill
/// (top left) and the NOW mark (bottom left). Blocked: 75% desaturated under
/// a light veil. Scales with [width]; the parent's card is [PocketCard].
class KidCardArt extends StatelessWidget {
  const KidCardArt({super.key, required this.width, this.blocked = false, this.overlays = true});

  final double width;
  final bool blocked;

  /// The pill and the NOW mark (off on the small Settings thumbnail).
  final bool overlays;

  /// The art's own proportions (890 × 588).
  static const aspect = 890 / 588;

  @override
  Widget build(BuildContext context) {
    final h = width / aspect;
    final k = width / 354;
    final r = BorderRadius.circular(h * 14 / 102.7);
    Widget art = Image.asset('assets/card/kids_card_face.png', width: width, height: h, fit: BoxFit.cover);
    if (blocked) {
      art = Stack(
        children: [
          ColorFiltered(colorFilter: const ColorFilter.matrix(_desaturate75), child: art),
          Positioned.fill(child: ColoredBox(color: Colors.white.withValues(alpha: .12))),
        ],
      );
    }
    return SizedBox(
      width: width,
      height: h,
      child: CustomPaint(
        foregroundPainter: _Rim(radius: h * 14 / 102.7, stroke: (width / 206).clamp(.75, 2)),
        child: ClipRRect(
          borderRadius: r,
          child: Stack(
            children: [
              art,
              if (overlays) ...[
                Positioned(
                  left: 14 * k,
                  top: 13 * k,
                  child: _StatusPill(blocked: blocked),
                ),
                Positioned(
                  left: 18 * k,
                  bottom: 18 * k,
                  child: PNLogoMark(width: width * .11, color: Colors.white),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 75% desaturated (the blocked look, as on the parent's card).
const _desaturate75 = <double>[
  0.25 + 0.75 * 0.2126, 0.75 * 0.7152, 0.75 * 0.0722, 0, 0, //
  0.75 * 0.2126, 0.25 + 0.75 * 0.7152, 0.75 * 0.0722, 0, 0, //
  0.75 * 0.2126, 0.75 * 0.7152, 0.25 + 0.75 * 0.0722, 0, 0, //
  0, 0, 0, 1, 0, //
];

/// The kids' card pill: dark glass (white 5% under #0E0E0E 44%), chip text
/// in green (Active) or red (Blocked).
class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.blocked});
  final bool blocked;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(40),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        color: Color.alphaBlend(const Color(0x700E0E0E), Colors.white.withValues(alpha: .05)),
        child: Text(
          blocked ? 'Blocked' : 'Active',
          style: PNTypography.chip.copyWith(color: blocked ? PNPalette.dangerDarkText : PNPalette.neon),
        ),
      ),
    ),
  );
}

/// The SVG's rim: a thin top-to-bottom gradient, #D1F2B6 → #69858C.
class _Rim extends CustomPainter {
  _Rim({required this.radius, required this.stroke});
  final double radius;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFD1F2B6), Color(0xFF69858C)],
      ).createShader(rect);
    canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(stroke / 2), Radius.circular(radius)), p);
  }

  @override
  bool shouldRepaint(_Rim old) => old.radius != radius || old.stroke != stroke;
}

/// Card number, expiry, CVV and name, under the kids' card (the art has no
/// room for them). Hidden while the card is blocked.
class KidCardDetails extends StatelessWidget {
  const KidCardDetails({super.key, required this.card, required this.revealed});
  final CardController card;
  final bool revealed;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final digits = card.number.replaceAll(' ', '');
    final last4 = digits.length >= 4 ? digits.substring(digits.length - 4) : digits;
    final rows = <(String, String, bool)>[
      ('Card number', revealed ? card.number : '•••• •••• •••• $last4', false),
      ('Expiry date', revealed ? card.expiry : '••/••', false),
      ('CVV', revealed ? card.cvv : '•••', revealed),
      ('Name on card', card.holder, false),
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.white.withValues(alpha: .06),
        border: Border.all(color: Colors.white.withValues(alpha: .1)),
      ),
      child: Column(
        children: [
          for (final (i, (k, v, green)) in rows.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Text(k, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
                  const Spacer(),
                  Text(
                    v,
                    style: PNTypography.bodySemi.copyWith(
                      color: green ? PNPalette.neon : c.textPrimary,
                      fontSize: 14,
                      letterSpacing: .5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
