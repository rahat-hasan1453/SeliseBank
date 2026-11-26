import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/pn_theme.dart';

/// One donut slice: relative [value], lit [color] and the [deep] end of its gradient.
typedef PNDonutSlice = ({double value, Color color, Color deep});

/// Category donut with a slight 3D finish: flat-ended sectors with ~2° gaps
/// and small rounded corners, a darker side wall offset below, a top-left
/// sheen and a soft drop shadow. [center] sits in the hole.
class PNDonut extends StatelessWidget {
  const PNDonut({
    super.key,
    required this.slices,
    required this.diameter,
    this.inner = .64,
    this.outer = 1,
    this.shadow = true,
    this.center,
    this.semanticLabel,
  });

  final List<PNDonutSlice> slices;
  final double diameter;

  /// Hole radius as a fraction of the full radius.
  final double inner;

  /// Ring outer edge as a fraction of the full radius (< 1 for an inner ring
  /// stacked inside another donut).
  final double outer;

  /// Soft drop shadow under the ring.
  final bool shadow;
  final Widget? center;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Semantics(
      label: semanticLabel,
      image: true,
      child: SizedBox.square(
        dimension: diameter,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _DonutPainter(
                    slices: slices,
                    inner: inner,
                    outer: outer,
                    shadow: shadow,
                    dark: c.isDark,
                    track: c.isDark ? Colors.white.withValues(alpha: .12) : const Color(0x14381F99),
                  ),
                ),
              ),
            ),
            if (center != null)
              SizedBox.square(
                dimension: diameter * inner * .92,
                child: Center(
                  child: FittedBox(fit: BoxFit.scaleDown, child: center),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.slices,
    required this.inner,
    required this.outer,
    required this.shadow,
    required this.dark,
    required this.track,
  });

  final List<PNDonutSlice> slices;
  final double inner;
  final double outer;
  final bool shadow;
  final bool dark;

  /// Ring colour when there is nothing to show.
  final Color track;

  static const _gap = 2 * math.pi / 180; // 2° between sectors
  static const _corner = 3.0;

  @override
  void paint(Canvas canvas, Size size) {
    final d = size.shortestSide;
    // Leave room under the ring for the side wall.
    final wall = math.max(3.0, d * .045);
    final center = Offset(size.width / 2, size.height / 2 - wall / 2);
    final fullR = d / 2 - wall / 2;
    final outerR = fullR * outer;
    final innerR = fullR * inner;
    final ringRect = Rect.fromCircle(center: center, radius: outerR);
    final hole = innerR / outerR;

    final total = slices.fold<double>(0, (s, x) => s + math.max(0, x.value));
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(ringRect)
      ..addOval(Rect.fromCircle(center: center, radius: innerR));

    if (total <= 0) {
      canvas.drawPath(ring, Paint()..color = track);
      return;
    }

    final visible = slices.where((s) => s.value > 0).toList();
    final gap = visible.length > 1 ? _gap : 0.0;
    final sectors = <(Path, PNDonutSlice)>[];
    var a = -math.pi / 2;
    for (final s in visible) {
      final sweep = s.value / total * 2 * math.pi;
      sectors.add((_sector(center, outerR, innerR, a + gap / 2, sweep - gap), s));
      a += sweep;
    }

    // Soft drop shadow under the whole ring.
    if (shadow) {
      canvas.drawPath(
        ring.shift(Offset(0, d * .05)),
        Paint()
          ..color = Colors.black.withValues(alpha: dark ? .4 : .14)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, d * .04),
      );
    }

    // Side wall: a darker copy offset below gives the ring thickness. Inside
    // the hole it shows at the top edge as the inner wall.
    for (final (p, s) in sectors) {
      _fill(canvas, p.shift(Offset(0, wall)), Paint()..color = Color.lerp(s.color, Colors.black, .48)!);
    }

    // Top faces: lit top-left, deeper toward the bottom-right.
    for (final (p, s) in sectors) {
      _fill(
        canvas,
        p,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [s.color, Color.lerp(s.color, s.deep, .38)!],
          ).createShader(ringRect),
      );
    }

    // Inner-wall shadow: darkens the hole edge of each face slightly.
    canvas.save();
    canvas.clipPath(ring);
    canvas.drawCircle(
      center,
      innerR + (outerR - innerR) * .3,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = (outerR - innerR) * .6
        ..shader = RadialGradient(
          colors: [Colors.black.withValues(alpha: .22), Colors.transparent],
          stops: [hole, hole + (1 - hole) * .45],
        ).createShader(ringRect),
    );

    // Sheen from the top-left.
    canvas.drawRect(
      ringRect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.4, -.72),
          radius: .8,
          colors: [
            Colors.white.withValues(alpha: dark ? .5 : .55),
            Colors.white.withValues(alpha: .08),
            Colors.white.withValues(alpha: 0),
          ],
          stops: const [0, .45, 1],
        ).createShader(ringRect),
    );
    canvas.restore();
  }

  /// Fills [p] and strokes it with a round join so its corners read as ~3px radii.
  void _fill(Canvas canvas, Path p, Paint paint) {
    canvas.drawPath(p, paint..style = PaintingStyle.fill);
    canvas.drawPath(
      p,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = _corner * 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  /// Annular sector inset by [_corner] on every side; the round-join stroke in
  /// [_fill] grows it back out with rounded corners.
  Path _sector(Offset c, double outerR, double innerR, double start, double sweep) {
    final ro = outerR - _corner;
    final ri = innerR + _corner;
    final ao = _corner / ro;
    final ai = _corner / ri;
    final so = sweep - ao * 2;
    final si = sweep - ai * 2;
    if (so <= 0 || si <= 0) {
      // Too thin for corners: a plain wedge line along the middle.
      final mid = start + sweep / 2;
      return Path()
        ..moveTo(c.dx + math.cos(mid) * ri, c.dy + math.sin(mid) * ri)
        ..lineTo(c.dx + math.cos(mid) * ro, c.dy + math.sin(mid) * ro);
    }
    return Path()
      ..arcTo(Rect.fromCircle(center: c, radius: ro), start + ao, so, true)
      ..arcTo(Rect.fromCircle(center: c, radius: ri), start + ai + si, -si, false)
      ..close();
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.slices != slices ||
      old.inner != inner ||
      old.outer != outer ||
      old.shadow != shadow ||
      old.dark != dark ||
      old.track != track;
}
