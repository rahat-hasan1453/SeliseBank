import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/pn_theme.dart';
import '../tokens/pn_palette.dart';

/// One shared clock for every liquid icon tile on a screen: a 6s loop that
/// the blobs read to drift. Only ticks in Colorful and when motion is
/// allowed; it stops with its route (TickerMode) when Home is covered.
class PNLiquidClock extends StatefulWidget {
  const PNLiquidClock({super.key, required this.child});

  final Widget child;

  static const period = Duration(seconds: 6);

  /// The loop (0 → 1), or null when tiles should stay still.
  static Animation<double>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_LiquidScope>()?.animation;

  @override
  State<PNLiquidClock> createState() => _PNLiquidClockState();
}

class _PNLiquidClockState extends State<PNLiquidClock> with SingleTickerProviderStateMixin {
  late final _loop = AnimationController(vsync: this, duration: PNLiquidClock.period);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final on = context.pn.colors.liquidIcons && !still;
    if (on && !_loop.isAnimating) {
      _loop.repeat();
    } else if (!on && _loop.isAnimating) {
      _loop.stop();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _LiquidScope(animation: _loop.isAnimating ? _loop : null, child: widget.child);
}

class _LiquidScope extends InheritedWidget {
  const _LiquidScope({required this.animation, required super.child});

  final Animation<double>? animation;

  @override
  bool updateShouldNotify(_LiquidScope old) => old.animation != animation;
}

/// The colour cloud inside a liquid tile: a radial gradient (inner → outer →
/// clear), inset ~8%, blurred and clipped by the tile. It drifts ±8% and
/// breathes 1.0–1.12 with [PNLiquidClock], each tile on its own phase; with
/// no clock (Reduce Motion, previews) it holds still.
class PNLiquidBlob extends StatefulWidget {
  const PNLiquidBlob({super.key, required this.color, required this.size});

  final PNLiquidColor color;
  final double size;

  @override
  State<PNLiquidBlob> createState() => _PNLiquidBlobState();
}

class _PNLiquidBlobState extends State<PNLiquidBlob> {
  /// Each tile starts somewhere else in the loop, so they don't move in sync.
  late final double _phase = (identityHashCode(this) % 997) / 997;

  Widget _blob(double t) {
    final s = widget.size;
    final a = 2 * math.pi * (t + _phase);
    final dx = .08 * s * math.sin(a);
    final dy = .08 * s * math.cos(a * 2) * .6;
    final scale = 1.06 + .06 * math.sin(a + 1.3);
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..translateByDouble(dx, dy, 0, 1)
        ..scaleByDouble(scale, scale, 1, 1),
      child: _cloud,
    );
  }

  /// Built once; its own RepaintBoundary keeps the blurred picture cached so
  /// each frame only moves it.
  late final Widget _cloud = RepaintBoundary(child: _paintedCloud);

  late final Widget _paintedCloud = Padding(
    padding: EdgeInsets.all(widget.size * .08),
    child: Opacity(
      opacity: .9,
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(
          sigmaX: widget.size * .13 / 2,
          sigmaY: widget.size * .13 / 2,
          tileMode: TileMode.decal,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(-.2, -.3),
              radius: .72,
              colors: [widget.color.inner, widget.color.outer, widget.color.outer.withValues(alpha: 0)],
              stops: const [0, .76, 1],
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final clock = PNLiquidClock.of(context);
    final cloud = RepaintBoundary(
      // Still (Reduce Motion, previews): centred, the same on every tile.
      child: clock == null
          ? Transform.scale(scale: 1.06, child: _cloud)
          : AnimatedBuilder(animation: clock, builder: (_, _) => _blob(clock.value)),
    );
    // Toned down where the skin shares its colours (Pink).
    final fade = context.pn.colors.liquidOpacity;
    return fade < 1 ? Opacity(opacity: fade, child: cloud) : cloud;
  }
}

/// A white glyph with a soft glow in [color] behind it.
class PNGlowGlyph extends StatelessWidget {
  const PNGlowGlyph({super.key, required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      ExcludeSemantics(
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 2, sigmaY: 2, tileMode: TileMode.decal),
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(color.withValues(alpha: .8), BlendMode.srcIn),
            child: child,
          ),
        ),
      ),
      child,
    ],
  );
}
