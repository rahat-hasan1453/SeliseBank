import 'package:flutter/material.dart';

import '../theme/pn_theme.dart';
import '../tokens/pn_palette.dart';
import '../tokens/pn_tokens.dart';
import '../tokens/pn_typography.dart';
import 'pn_button.dart';
import 'pn_chip.dart';
import 'pn_pressable.dart';

/// White profile disc with initials (or photo) and translucent ring.
class PNAvatar extends StatelessWidget {
  const PNAvatar({super.key, required this.initials, this.size = PNSize.avatar, this.image});

  final String initials;
  final double size;
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, Color(0xFFECE8F7)],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: .7), width: size > 60 ? 4 : 2),
        image: image == null ? null : DecorationImage(image: image!, fit: BoxFit.cover),
        boxShadow: const [BoxShadow(color: Color(0x24000000), offset: Offset(0, 4), blurRadius: 12.5)],
      ),
      child: image != null
          ? null
          : Text(
              initials,
              style: PNTypography.avatar.copyWith(color: PNPalette.ink, fontSize: size * .3),
            ),
    );
  }
}

/// ৳ pill in the header — opens Balance & QR.
class PNTakaButton extends StatelessWidget {
  const PNTakaButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    return PNPressable(
      onTap: onPressed,
      scale: .94,
      semanticLabel: 'Balance, account number and QR',
      child: PNHeaderGlass(
        width: 69,
        height: PNSize.headerButton,
        child: Text(
          '৳',
          style: PNTypography.taka.copyWith(
            color: dark ? PNPalette.neonPale : Colors.white,
            shadows: const [Shadow(color: Color(0x40000000), offset: Offset(0, 1.6), blurRadius: 4.9)],
          ),
        ),
      ),
    );
  }
}

/// "Hi! Mariah!" — Poppins 28 Bold (light) / Outfit 30 Bold with neon stroke (dark).
class PNGreeting extends StatelessWidget {
  const PNGreeting(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    final style = (dark ? PNTypography.greetingDark : PNTypography.greeting).copyWith(
      color: Colors.white,
      shadows: const [Shadow(color: Color(0x1F000000), offset: Offset(0, 1), blurRadius: 4)],
    );
    return Text(text, style: style, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center);
  }
}

/// Prime NOW debit card (305×208, r16). Shown peeking under the body edge on Home.
class PNDebitCard extends StatelessWidget {
  const PNDebitCard({super.key, this.status = 'Active', this.holder, this.last4, this.onTap});

  final String? status;
  final String? holder;
  final String? last4;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final logo = context.pn.logo;
    final card = Container(
      width: 305,
      height: 208,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(PNRadius.md),
        gradient: const LinearGradient(
          begin: Alignment(-1, -.12),
          end: Alignment(1, .12),
          colors: [
            Color(0xFF5A3487),
            Color(0xFF40226B),
            Color(0xFF2F1650),
            Color(0xFF311851),
            Color(0xFF3F2368),
            Color(0xFF5C3890),
            Color(0xFF6A43A0),
          ],
          stops: [0, .18, .38, .52, .72, .9, 1],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: .16)),
        boxShadow: const [BoxShadow(color: Color(0x0D000000), offset: Offset(0, 1), blurRadius: 4)],
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-1, -1),
                  radius: .9,
                  colors: [Color(0x29FFFFFF), Color(0x00FFFFFF)],
                ),
              ),
            ),
          ),
          if (status != null) Positioned(left: 14, top: 13, child: PNChip(status!, kind: PNChipKind.status)),
          // Mastercard mark, vertical: orange over red, overlap #FF5A00.
          Positioned(
            right: 14,
            top: 12,
            child: SizedBox(
              width: 40,
              height: 65,
              child: Stack(
                children: [
                  Positioned(top: 25, child: _disc(PNPalette.mcRed)),
                  Positioned(top: 0, child: _disc(PNPalette.mcOrange)),
                  Positioned(
                    top: 25,
                    child: ClipOval(clipper: _OverlapClipper(), child: _disc(PNPalette.mcOverlap)),
                  ),
                ],
              ),
            ),
          ),
          Positioned(left: 22, bottom: 22, child: Image.asset(logo, width: 46, height: 29)),
          if (holder != null)
            Positioned(
              left: 22,
              bottom: 64,
              child: Text(
                holder!.toUpperCase(),
                style: PNTypography.caption1Semi.copyWith(color: Colors.white.withValues(alpha: .9)),
              ),
            ),
          if (last4 != null)
            Positioned(
              right: 22,
              bottom: 24,
              child: Text('•• $last4', style: PNTypography.bodySemi.copyWith(color: Colors.white)),
            ),
        ],
      ),
    );
    return onTap == null ? card : PNPressable(onTap: onTap, scale: .98, child: card);
  }

  static Widget _disc(Color c) => Container(
    width: 40,
    height: 40,
    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
  );
}

class _OverlapClipper extends CustomClipper<Rect> {
  // Lens shared by the two discs: the red disc's area that lies inside the orange disc.
  @override
  Rect getClip(Size size) => const Rect.fromLTWH(0, -25, 40, 40);

  @override
  bool shouldReclip(covariant CustomClipper<Rect> oldClipper) => false;
}
