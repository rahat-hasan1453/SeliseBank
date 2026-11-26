import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/pn_theme.dart';
import '../tokens/pn_palette.dart';
import '../tokens/pn_tokens.dart';
import 'pn_glass.dart';
import 'pn_icons.dart';
import 'pn_pressable.dart';

/// Floating dock: Scan QR · separator · Prime NOW AI (logo + sparkle),
/// plus up to two pinned [extra] apps. Light = violet CTA gradient; dark = glass.
class PNDock extends StatelessWidget {
  const PNDock({
    super.key,
    required this.onScan,
    required this.onAssistant,
    this.extra = const [],
    this.highlight = false,
    this.assistantIcon,
  });

  final VoidCallback onScan;
  final VoidCallback onAssistant;
  final List<Widget> extra;

  /// Lilac ring while editing / a drag hovers the dock.
  final bool highlight;

  /// Replaces the default logo + sparkle mark.
  final Widget? assistantIcon;

  @override
  Widget build(BuildContext context) {
    final pn = context.pn;
    final c = pn.colors;
    final r = BorderRadius.circular(PNRadius.xl);

    Widget slot({required Widget child, required VoidCallback onTap, required String label}) => PNPressable(
      onTap: onTap,
      scale: .9,
      semanticLabel: label,
      child: SizedBox(width: 58, height: 50, child: Center(child: child)),
    );

    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          slot(
            onTap: onScan,
            label: 'Scan QR',
            child: PNIcon(PNGlyph.scan, size: 24, color: c.dockFg),
          ),
          Container(width: 1, height: 23, color: c.dockSeparator),
          slot(
            onTap: onAssistant,
            label: 'Prime NOW assistant',
            child:
                assistantIcon ??
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ColorFiltered(
                      colorFilter: ColorFilter.mode(c.dockFg, BlendMode.srcIn),
                      child: Image.asset(pn.logo, width: 32, height: 20),
                    ),
                    Positioned(right: -7, top: -6, child: _Sparkle(color: c.dockFg)),
                  ],
                ),
          ),
          if (extra.isNotEmpty) Container(width: 1, height: 23, color: c.dockSeparator),
          ...extra.map((w) => SizedBox(width: 54, height: 50, child: Center(child: w))),
        ],
      ),
    );

    final body = SizedBox(height: PNSize.dockHeight, child: row);
    final ring = highlight
        ? [BoxShadow(color: (c.isDark ? PNPalette.lilac : PNPalette.violet).withValues(alpha: .35), spreadRadius: 2)]
        : const <BoxShadow>[];

    if (c.dockGradient != null) {
      return CustomPaint(
        painter: PNOuterShadowPainter(
          radius: r,
          shadows: const [BoxShadow(color: Color(0x524100F5), offset: Offset(0, 8), blurRadius: 22)],
        ),
        foregroundPainter: PNRimPainter(radius: r, strong: const Color(0x61FFFFFF), weak: const Color(0x1FFFFFFF)),
        child: AnimatedContainer(
          duration: PNMotion.base,
          decoration: BoxDecoration(gradient: c.dockGradient, borderRadius: r, boxShadow: ring),
          child: body,
        ),
      );
    }
    final glass = CustomPaint(
      foregroundPainter: PNRimPainter(radius: r, strong: const Color(0xBFFFFFFF), weak: const Color(0x40999999)),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: PNBlur.dock, sigmaY: PNBlur.dock),
          child: ColoredBox(color: c.dockFill, child: body),
        ),
      ),
    );
    return AnimatedContainer(
      duration: PNMotion.base,
      decoration: BoxDecoration(borderRadius: r, boxShadow: ring),
      child: glass,
    );
  }
}

class _Sparkle extends StatelessWidget {
  const _Sparkle({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => ClipPath(
    clipper: _StarClipper(),
    child: Container(width: 8, height: 8, color: color),
  );
}

class _StarClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) {
    // polygon(50% 0,62% 38%,100% 50%,62% 62%,50% 100%,38% 62%,0 50%,38% 38%)
    const pts = [(.5, 0.0), (.62, .38), (1.0, .5), (.62, .62), (.5, 1.0), (.38, .62), (0.0, .5), (.38, .38)];
    final p = Path()..moveTo(pts[0].$1 * s.width, pts[0].$2 * s.height);
    for (final pt in pts.skip(1)) {
      p.lineTo(pt.$1 * s.width, pt.$2 * s.height);
    }
    return p..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
