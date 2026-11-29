import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';

/// The art inside the dark Home's frosted cards, drawn from the Figma paths
/// (Homepage 270:28718). Figma draws them as blurred vectors; flutter_svg
/// can't blur, so they are painted here with a [MaskFilter] blur. They are
/// still, so each card's art is rasterised once ([RepaintBoundary]).
///
/// Figma also lays a fine grain over the dark bolts; it is left out (it
/// doesn't show at this size on the dark sheet).
enum FrostShape {
  /// The jagged "Vector 25" bolt.
  bolt,

  /// The curved "shader" streak.
  streak,

  /// A plain ellipse (tint glows).
  ellipse,

  /// A plain rectangle (the sheen band).
  band;

  /// The shape in a 1×1 box.
  Path unit() => switch (this) {
    FrostShape.bolt => _scaled(
      const [
        (21, 79.5), (55.5, 22.5), (55.5, 0), (195.5, 0), (195.5, 230), (7, 230), (78.5, 172), //
        (26.5, 152), (83.5, 109.5), (0, 125), (51, 75.5),
      ],
      195.5,
      230,
    ),
    FrostShape.streak =>
      Path()
        ..moveTo(0, 133.875 / 153)
        ..cubicTo(57.9 / 193, 57.375 / 153, 135.1 / 193, 9.5625 / 153, 1, 0)
        ..cubicTo(144.75 / 193, 28.6875 / 153, 86.85 / 193, 76.5 / 153, 57.9 / 193, 1)
        ..close(),
    FrostShape.ellipse => Path()..addOval(const Rect.fromLTWH(0, 0, 1, 1)),
    FrostShape.band => Path()..addRect(const Rect.fromLTWH(0, 0, 1, 1)),
  };

  static Path _scaled(List<(double, double)> pts, double w, double h) {
    final p = Path()..moveTo(pts.first.$1 / w, pts.first.$2 / h);
    for (final (x, y) in pts.skip(1)) {
      p.lineTo(x / w, y / h);
    }
    return p..close();
  }
}

/// One piece of art: [shape] sized [size], rotated [angle] degrees about its
/// centre, which sits at [center] in the card.
@immutable
class FrostPiece {
  FrostPiece({
    required this.shape,
    required Offset center,
    required Size size,
    this.angle = 0,
    this.color,
    this.gradient,
    this.sigma = 0,
    this.opacity = 1,
  }) : cx = center.dx,
       cy = center.dy,
       w = size.width,
       h = size.height;

  /// Figma places a rotated piece by its rotated bounding box ([left], [top],
  /// [boxW] × [boxH]); the piece itself ([w] × [h]) is centred in it.
  const FrostPiece.inBox({
    required this.shape,
    required double left,
    required double top,
    required double boxW,
    required double boxH,
    required this.w,
    required this.h,
    this.angle = 0,
    this.color,
    this.gradient,
    this.sigma = 0,
    this.opacity = 1,
  }) : cx = left + boxW / 2,
       cy = top + boxH / 2;

  final FrostShape shape;
  final double cx, cy, w, h;
  Offset get center => Offset(cx, cy);
  Size get size => Size(w, h);
  final double angle;
  final Color? color;

  /// Laid over the piece's own unrotated box.
  final Gradient? gradient;
  final double sigma;
  final double opacity;

  // ── The pieces the Figma cards use ────────────────────────────────────

  /// The dark bolt of the quick actions and Income vs Expense (#0C101F 60%).
  static FrostPiece darkBolt({
    required double left,
    required double top,
    required double boxW,
    required double boxH,
    required double w,
    required double h,
    double sigma = 12,
  }) => FrostPiece.inBox(
    shape: FrostShape.bolt,
    left: left,
    top: top,
    boxW: boxW,
    boxH: boxH,
    w: w,
    h: h,
    angle: 23.73,
    color: const Color(0x990C101F),
    sigma: sigma,
  );

  /// The blue streak (#5AA2FF → #1E6FD9 → clear, 40%), 193×153 at 15°.
  static FrostPiece blueStreak({required double left, required double top, double sigma = 6.45}) => FrostPiece.inBox(
    shape: FrostShape.streak,
    left: left,
    top: top,
    boxW: 226.02,
    boxH: 197.74,
    w: 193,
    h: 153,
    angle: 15,
    gradient: const LinearGradient(
      begin: Alignment(1, -1),
      end: Alignment(-.54, 1.46),
      colors: [Color(0xFF5AA2FF), Color(0xD91E6FD9), Color(0x001E6FD9)],
      stops: [0, .55, 1],
    ),
    sigma: sigma,
    opacity: .4,
  );

  /// The red streak of Fund Transfer (#FF3B3B → #D7262E → clear, 90%).
  static const redStreak = FrostPiece.inBox(
    shape: FrostShape.streak,
    left: 43,
    top: -29,
    boxW: 96.05,
    boxH: 92.4,
    w: 96,
    h: 70,
    angle: -165,
    gradient: LinearGradient(
      begin: Alignment(1, -1),
      end: Alignment(-.39, 1.61),
      colors: [Color(0xFFFF3B3B), Color(0xD9D7262E), Color(0x00D7262E)],
      stops: [0, .55, 1],
    ),
    sigma: 23.1,
    opacity: .9,
  );

  /// A tint glow: an ellipse of [color], sigma 30.
  static FrostPiece glow({required Rect rect, required Color color}) =>
      FrostPiece(shape: FrostShape.ellipse, center: rect.center, size: rect.size, color: color, sigma: 30);

  /// The white sheen band across a bank card (45% in the middle, sigma 9).
  static const sheen = FrostPiece.inBox(
    shape: FrostShape.band,
    left: -202,
    top: -195,
    boxW: 383.16,
    boxH: 492.27,
    w: 150,
    h: 486.02,
    angle: 31.73,
    gradient: LinearGradient(colors: [Color(0x00FFFFFF), Color(0x73FFFFFF), Color(0x00FFFFFF)]),
    sigma: 9,
  );
}

/// Paints [pieces] in order, clipped by the parent.
class FrostArt extends StatelessWidget {
  const FrostArt({super.key, required this.pieces});

  final List<FrostPiece> pieces;

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _ArtPainter(pieces), size: Size.infinite));
}

class _ArtPainter extends CustomPainter {
  const _ArtPainter(this.pieces);

  final List<FrostPiece> pieces;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in pieces) {
      final box = Offset.zero & p.size;
      final path = p.shape.unit().transform(Matrix4.diagonal3Values(p.size.width, p.size.height, 1).storage);
      final paint = Paint()..isAntiAlias = true;
      if (p.gradient != null) {
        // With a shader, the paint's alpha is the piece's opacity.
        paint
          ..shader = p.gradient!.createShader(box)
          ..color = Color.fromRGBO(0, 0, 0, p.opacity);
      } else {
        final c = p.color ?? const Color(0x00000000);
        paint.color = c.withValues(alpha: c.a * p.opacity);
      }
      if (p.sigma > 0) paint.maskFilter = MaskFilter.blur(BlurStyle.normal, p.sigma);

      canvas.save();
      canvas.translate(p.center.dx, p.center.dy);
      canvas.rotate(p.angle * math.pi / 180);
      canvas.translate(-p.size.width / 2, -p.size.height / 2);
      canvas.drawPath(path, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.pieces != pieces;
}

/// The dark frosted card: navy 40% under a white 12.8% → 2.4% sheen, a soft
/// shadow, and [art] clipped inside. No backdrop blur: under it is the flat
/// sheet, so a blur wouldn't show.
class FrostCard extends StatelessWidget {
  const FrostCard({
    super.key,
    required this.radius,
    this.height,
    this.art = const [],
    this.padding,
    this.child,
  });

  final double radius;
  final double? height;
  final List<FrostPiece> art;
  final EdgeInsetsGeometry? padding;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(radius);
    return Container(
      height: height,
      decoration: BoxDecoration(color: PNFrost.cardBase, borderRadius: br, boxShadow: PNFrost.cardShadow),
      child: ClipRRect(
        borderRadius: br,
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: PNFrost.cardSheen),
          child: Stack(
            fit: StackFit.passthrough,
            children: [
              if (art.isNotEmpty) Positioned.fill(child: IgnorePointer(child: FrostArt(pieces: art))),
              Padding(padding: padding ?? EdgeInsets.zero, child: child ?? const SizedBox.shrink()),
            ],
          ),
        ),
      ),
    );
  }
}

/// A dashed line, white 0 → 16% → 0 along it, at 60%: the "stitch" between
/// sections (horizontal) and down the sides of the card pocket (vertical).
class FrostStitch extends StatelessWidget {
  const FrostStitch({super.key, this.vertical = false, this.length});

  final bool vertical;
  final double? length;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: vertical ? 1 : length ?? double.infinity,
    height: vertical ? length : 1,
    child: CustomPaint(painter: _StitchPainter(vertical)),
  );
}

class _StitchPainter extends CustomPainter {
  const _StitchPainter(this.vertical);

  final bool vertical;

  @override
  void paint(Canvas canvas, Size size) {
    final len = vertical ? size.height : size.width;
    final paint = Paint()
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
        end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
        colors: const [Color(0x00FFFFFF), Color(0x18FFFFFF), Color(0x00FFFFFF)],
      ).createShader(Offset.zero & size);
    for (double d = 0; d < len; d += 8) {
      final e = math.min(d + 4, len);
      canvas.drawLine(vertical ? Offset(.5, d) : Offset(d, .5), vertical ? Offset(.5, e) : Offset(e, .5), paint);
    }
  }

  @override
  bool shouldRepaint(_StitchPainter old) => old.vertical != vertical;
}
