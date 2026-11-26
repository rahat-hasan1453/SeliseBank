import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';

/// One pattern for every change on My Profile (name, email, address): the
/// current value as a quiet locked card, a green ↓ in the gap, then the new
/// value (a card, or the field it's typed in). Adding (nothing on file)
/// shows only the new one.
///
/// Both cards are the app's clear glass; green is only on the new card's
/// edge, its glyph and the ↓ disc.
class ChangeCards extends StatelessWidget {
  const ChangeCards({super.key, this.current, required this.next});

  /// The value being replaced; null when adding.
  final CurrentValueCard? current;

  /// The new value: a [NewValueCard], or the field it's typed in.
  final Widget next;

  static const _gap = 18.0;

  @override
  Widget build(BuildContext context) {
    if (current == null) return next;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        current!,
        const SizedBox(height: _gap),
        // The ↓ centred in the gap, drawn over both edges.
        Stack(
          clipBehavior: Clip.none,
          children: [
            next,
            const Positioned(
              top: -(_gap + _Arrow.size) / 2,
              left: 0,
              right: 0,
              child: Center(child: _Arrow()),
            ),
          ],
        ),
      ],
    );
  }
}

/// The frame both cards share: 14 × 12 inside, a 36pt glyph tile, the tag
/// over the value, and a trailing glyph.
class _Frame extends StatelessWidget {
  const _Frame({
    required this.tile,
    required this.tag,
    required this.body,
    required this.trailing,
    required this.fill,
    this.border,
    this.dashed,
  });
  final Widget tile;
  final Widget tag;
  final Widget body;
  final Widget? trailing;
  final Color fill;
  final Color? border;
  final Color? dashed;

  static const radius = 18.0;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      constraints: const BoxConstraints(minHeight: 66),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: fill,
        border: border == null ? null : Border.all(color: border!, width: 1.2),
      ),
      child: Row(
        children: [
          tile,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [tag, const SizedBox(height: 4), body],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ],
      ),
    );
    if (dashed == null) return box;
    return CustomPaint(
      foregroundPainter: _DashedBorder(color: dashed!, radius: radius),
      child: box,
    );
  }
}

/// Settings' clear glass (white ~11% on the dark theme): the cards look
/// like the app's other cards, not a darker panel.
Color _glass(PNColors c, {bool quiet = false}) =>
    Colors.white.withValues(alpha: c.isDark ? (quiet ? .07 : .11) : (quiet ? .4 : .55));

/// "CURRENT EMAIL" / "NEW ADDRESS": small tracked caps, muted.
Widget _tag(BuildContext context, String tag) => Text(
  tag.toUpperCase(),
  style: PNTypography.caption3Semi.copyWith(color: context.pn.colors.textSecondary, letterSpacing: 1),
);

/// "CURRENT EMAIL": dashed edge, the value in regular weight and a lock (it
/// isn't edited here).
class CurrentValueCard extends StatelessWidget {
  const CurrentValueCard({super.key, required this.tag, required this.value, required this.glyph});
  final String tag;
  final String value;
  final PNGlyph glyph;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final soft = c.textSecondary;
    return Semantics(
      label: '$tag: $value',
      excludeSemantics: true,
      child: _Frame(
        fill: _glass(c, quiet: true),
        dashed: c.textPrimary.withValues(alpha: .3),
        tile: _Tile(glyph: glyph, fill: c.textPrimary.withValues(alpha: .08), color: soft),
        tag: _tag(context, tag),
        body: Text(value, style: PNTypography.body.copyWith(color: soft, fontSize: 14, height: 1.35)),
        trailing: PNIcon(PNGlyph.lock, size: 15, color: soft),
      ),
    );
  }
}

/// "NEW ADDRESS": a green edge, the green glyph tile and tag pill, the value
/// in white semibold and a pen. Tapping it changes the new value.
class NewValueCard extends StatelessWidget {
  const NewValueCard({super.key, required this.tag, required this.value, required this.glyph, required this.onEdit});
  final String tag;
  final String value;
  final PNGlyph glyph;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final g = c.accentWord;
    return PNPressable(
      onTap: onEdit,
      scale: .98,
      semanticLabel: '$tag: $value, Change',
      child: _Frame(
        fill: _glass(c),
        border: g.withValues(alpha: .6),
        tile: _Tile(glyph: glyph, fill: c.textPrimary.withValues(alpha: .1), color: g),
        tag: _tag(context, tag),
        body: Text(value, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15, height: 1.35)),
        trailing: PNIcon(PNGlyph.edit, size: 16, color: c.textPrimary),
      ),
    );
  }
}

/// The ↓ between the cards: a solid green disc with an ink arrow.
class _Arrow extends StatelessWidget {
  const _Arrow();
  static const size = 26.0;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.pn.colors.accentWord,
        border: Border.all(color: Colors.white.withValues(alpha: .35), width: 1.5),
      ),
      child: const Center(child: PNIcon(PNGlyph.arrowDown, size: 13, color: PNPalette.ink, stroke: 2.4)),
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.glyph, required this.fill, required this.color});
  final PNGlyph glyph;
  final Color fill;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), color: fill),
    child: Center(child: PNIcon(glyph, size: 17, color: color)),
  );
}

/// A dashed rounded-rect hairline.
class _DashedBorder extends CustomPainter {
  const _DashedBorder({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final rect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)).deflate(.6);
    for (final m in (Path()..addRRect(rect)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 8) {
        canvas.drawPath(m.extractPath(d, d + 4.5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => old.color != color || old.radius != radius;
}
