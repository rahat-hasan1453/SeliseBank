import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import 'business_mode.dart';

/// The business's rubber-stamp seal, painted (never an image): two lime
/// rings, the name and "BUSINESS •" set around the circle, the initials in
/// the middle, slightly rotated.
class BusinessSeal extends StatelessWidget {
  const BusinessSeal({super.key, required this.size, this.alpha = .9, this.angle = -.16, this.name});

  final double size;

  /// The ink's opacity (the faint seal behind module headers: .22).
  final double alpha;
  final double angle;

  /// The business's name; the open business's by default.
  final String? name;

  @override
  Widget build(BuildContext context) {
    final n = name ?? businessName;
    return Semantics(
      label: '$n seal',
      child: ExcludeSemantics(
        child: Transform.rotate(
          angle: angle,
          child: SizedBox(
            width: size,
            height: size,
            child: CustomPaint(painter: _SealPainter(name: n, alpha: alpha, scale: size / 136)),
          ),
        ),
      ),
    );
  }
}

String initialsOf(String name) =>
    name.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join();

class _SealPainter extends CustomPainter {
  _SealPainter({required this.name, required this.alpha, required this.scale});

  final String name;
  final double alpha;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final ink = PNPalette.neon.withValues(alpha: alpha);
    final ring = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(c, r - 2 * scale, ring..strokeWidth = 3 * scale);
    canvas.drawCircle(c, r - 30 * scale, ring..strokeWidth = 1.5 * scale);
    final text = '${name.toUpperCase()} • BUSINESS • ';
    final step = 2 * math.pi / text.length;
    // Long names set smaller, so the ring still holds them.
    final fit = math.min(1.0, 30 / text.length);
    for (var i = 0; i < text.length; i++) {
      final tp = TextPainter(
        text: TextSpan(
          text: text[i],
          style: PNTypography.caption1Semi.copyWith(color: ink, fontSize: 12.5 * scale * fit, letterSpacing: 0),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final a = -math.pi / 2 + i * step;
      canvas
        ..save()
        ..translate(c.dx + (r - 16 * scale) * math.cos(a), c.dy + (r - 16 * scale) * math.sin(a))
        ..rotate(a + math.pi / 2);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
    final mid = TextPainter(
      text: TextSpan(
        text: initialsOf(name),
        style: PNTypography.greeting.copyWith(color: ink, fontSize: 30 * scale),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    mid.paint(canvas, c - Offset(mid.width / 2, mid.height / 2));
  }

  @override
  bool shouldRepaint(_SealPainter old) => old.name != name || old.alpha != alpha || old.scale != scale;
}

/// Under every module's title in business mode: you're in business.
class BusinessChip extends StatelessWidget {
  const BusinessChip({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: .22)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PNIcon(PNGlyph.briefcase, size: 13, color: PNPalette.neon, stroke: 2.2),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              '$businessName · Business',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption1Semi.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Behind a module's header in business mode: a faint seal, half off the
/// top-right edge. It never sits behind text.
class BusinessMotif extends StatelessWidget {
  const BusinessMotif({super.key});

  @override
  Widget build(BuildContext context) {
    // The flow hero sits 40pt above the screen.
    final top = MediaQuery.paddingOf(context).top;
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            right: -38,
            top: top + 6,
            child: const BusinessSeal(size: 120, alpha: .22, angle: -.2),
          ),
        ],
      ),
    );
  }
}

/// "⇄ Personal": back to the personal Home (solid dark glass, 40pt).
class ToPersonalButton extends StatelessWidget {
  const ToPersonalButton({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: 'Switch to Personal',
    child: Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xE6111820),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: .3)),
        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(0, 4))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PNIcon(PNGlyph.exchange, size: 15, color: Colors.white, stroke: 2.2),
          const SizedBox(width: 7),
          Text('Personal', style: PNTypography.bodyMedium.copyWith(color: Colors.white)),
        ],
      ),
    ),
  );
}
