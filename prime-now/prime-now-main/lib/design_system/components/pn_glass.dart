import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/pn_theme.dart';
import '../tokens/pn_tokens.dart';

/// Liquid Glass surface: backdrop blur + translucent fill + specular highlight
/// (one light source, top-left) + lensing rim. Base material for widgets,
/// folders, menus, alerts, header controls and the dark dock.
class PNGlass extends StatelessWidget {
  const PNGlass({
    super.key,
    required this.child,
    this.radius = const BorderRadius.all(Radius.circular(PNRadius.card)),
    this.blur = PNBlur.glass,
    this.fill,
    this.color,
    this.padding,
    this.shadow = true,
    this.rim = true,
    this.specular = true,
    this.width,
    this.height,
  });

  final Widget child;
  final BorderRadius radius;
  final double blur;

  /// Overrides the theme glass gradient.
  final Gradient? fill;

  /// Flat fill instead of a gradient.
  final Color? color;
  final EdgeInsetsGeometry? padding;
  final bool shadow;
  final bool rim;
  final bool specular;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    // Inside an already-frosted surface a second backdrop blur only adds
    // blocky grain; the plate, rim and sheen carry the frost on their own.
    final noBlur = (MediaQuery.maybeHighContrastOf(context) ?? false) || PNFrostedSurface.of(context);

    Widget body = DecoratedBox(
      decoration: BoxDecoration(gradient: color == null ? (fill ?? c.glassFill) : null, color: color),
      child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
    );

    if (specular) {
      // passthrough: under tight constraints the fill covers the whole box,
      // not just the child's natural size.
      body = Stack(
        fit: StackFit.passthrough,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(-.72, -1),
                    radius: .9,
                    colors: [c.glassSpecular, c.glassSpecular.withValues(alpha: 0)],
                  ),
                ),
              ),
            ),
          ),
          body,
        ],
      );
    }

    body = ClipRRect(
      borderRadius: radius,
      child: blur > 0 && !noBlur
          ? BackdropFilter(
              filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
              child: body,
            )
          : body,
    );

    if (rim) {
      body = CustomPaint(
        foregroundPainter: PNRimPainter(radius: radius, strong: c.glassRimStrong, weak: c.glassRimWeak),
        child: body,
      );
    }

    if (shadow) {
      body = CustomPaint(
        painter: PNOuterShadowPainter(radius: radius, shadows: c.glassShadow),
        child: body,
      );
    }

    return SizedBox(width: width, height: height, child: body);
  }
}

/// Marks a subtree that already sits on a backdrop-blurred surface (the Home
/// content panel, a sheet). [PNGlass] and [PNGlassIcon] inside it skip their
/// own blur, like Apple's widgets: one smooth frost, not blur on blur.
class PNFrostedSurface extends InheritedWidget {
  const PNFrostedSurface({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<PNFrostedSurface>() != null;

  @override
  bool updateShouldNotify(PNFrostedSurface old) => false;
}

/// iOS Liquid Glass edge: a single 1px line that catches light at the top-left
/// and, more softly, the bottom-right corner, fading to a faint hairline on the
/// sides (no second inner stroke).
class PNRimPainter extends CustomPainter {
  PNRimPainter({required this.radius, required this.strong, required this.weak});

  final BorderRadius radius;
  final Color strong;
  final Color weak;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          strong,
          weak,
          weak,
          strong.withValues(alpha: strong.a * .7),
        ],
        stops: const [0, .3, .7, 1],
      ).createShader(rect);
    canvas.drawRRect(radius.toRRect(rect).deflate(.5), edge);
  }

  @override
  bool shouldRepaint(PNRimPainter old) => old.strong != strong || old.weak != weak || old.radius != radius;
}

/// Paints box shadows only *outside* the shape, so translucent glass is not
/// darkened from beneath (matches CSS box-shadow behaviour).
class PNOuterShadowPainter extends CustomPainter {
  PNOuterShadowPainter({required this.radius, required this.shadows});

  final BorderRadius radius;
  final List<BoxShadow> shadows;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = radius.toRRect(Offset.zero & size);
    canvas.save();
    canvas.clipPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect((Offset.zero & size).inflate(80)),
        Path()..addRRect(rrect),
      ),
    );
    for (final s in shadows) {
      canvas.drawRRect(rrect.shift(s.offset).inflate(s.spreadRadius), s.toPaint());
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PNOuterShadowPainter old) => old.shadows != shadows || old.radius != radius;
}
