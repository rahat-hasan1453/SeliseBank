import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/pn_theme.dart';
import '../tokens/pn_tokens.dart';
import 'pn_glass.dart';

/// Real Apple Liquid Glass for floating controls (header capsule, avatar ring,
/// Dock, sheets). On iOS it hosts a SwiftUI `.glassEffect()` platform view
/// (`ios/Runner/AppDelegate.swift`, iOS 26+, ultraThinMaterial before);
/// elsewhere it falls back to the in-house glass: backdrop blur, translucent
/// tint, one light rim and a soft top highlight.
///
/// [child] is drawn by Flutter on top of the material; don't paint fills or
/// frost over it. Keep these out of long scrolling lists — each one is a
/// native view.
class PNNativeGlass extends StatelessWidget {
  const PNNativeGlass({
    super.key,
    required this.child,
    this.radius,
    this.tint,
    this.variant = PNGlassVariant.regular,
    this.interactive = false,
    this.overlay = false,
    this.width,
    this.height,
  });

  /// Corner radius; null = capsule (fully rounded).
  final double? radius;

  /// Glass tint, e.g. Prime NOW violet. Keep alpha ≈ .25–.4 so the glass
  /// still bends and shows its rim; higher reads as a flat fill.
  final Color? tint;

  /// [PNGlassVariant.clear] for large shelves that should show the content
  /// behind them (Dock); [PNGlassVariant.regular] for controls and sheets.
  final PNGlassVariant variant;

  /// iOS 26 press response (`Glass.interactive()`) on tappable controls.
  final bool interactive;

  /// Glass that lives in an overlay (menu, sheet). It stays native while
  /// [cover] is in effect; everything underneath switches to Flutter glass.
  final bool overlay;
  final double? width;
  final double? height;
  final Widget child;

  /// Allows tests to force the fallback path.
  @visibleForTesting
  static bool? debugForceFallback;

  static bool get _native => debugForceFallback != true && !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static final _covers = ValueNotifier<int>(0);

  /// Call while a blurred overlay is open. Native views can't be blurred by a
  /// Flutter backdrop (they show as sharp rectangles through it), so glass
  /// under the overlay draws the in-house fallback until [uncover].
  ///
  /// Both are usually called from initState/dispose, so the change is applied
  /// in a microtask, outside the build and finalize phases.
  static void cover() => scheduleMicrotask(() => _covers.value++);
  static void uncover() => scheduleMicrotask(() => _covers.value = (_covers.value - 1).clamp(0, 1 << 30));

  @override
  Widget build(BuildContext context) {
    if (!_native || overlay) return _build(context, native: _native);
    return ValueListenableBuilder(
      valueListenable: _covers,
      builder: (context, covers, _) => _build(context, native: covers == 0),
    );
  }

  Widget _build(BuildContext context, {required bool native}) {
    return SizedBox(
      width: width,
      height: height,
      child: LayoutBuilder(
        builder: (context, box) {
          final r = radius ?? (box.maxHeight.isFinite ? box.maxHeight / 2 : 999);
          final dark = context.pn.isDark;
          // Glass style Clear turns every regular glass clear.
          final variant = GlassLook.current == GlassLook.clear ? PNGlassVariant.clear : this.variant;
          final material = native
              ? IgnorePointer(
                  child: UiKitView(
                    // Creation params are fixed; a theme or style change needs a new view.
                    key: ValueKey((dark, variant, tint, interactive, radius)),
                    viewType: 'pn/glass',
                    creationParams: <String, Object?>{
                      'radius': radius ?? -1,
                      'tint': tint?.toARGB32(),
                      'variant': variant.name,
                      'interactive': interactive,
                      'dark': dark,
                    },
                    creationParamsCodec: const StandardMessageCodec(),
                  ),
                )
              : _Fallback(radius: BorderRadius.circular(r), tint: tint, clear: variant == PNGlassVariant.clear);
          return Stack(
            fit: StackFit.passthrough,
            children: [
              Positioned.fill(child: material),
              child,
            ],
          );
        },
      ),
    );
  }
}

/// Apple's two Liquid Glass materials.
enum PNGlassVariant { regular, clear }

class _Fallback extends StatelessWidget {
  const _Fallback({required this.radius, this.tint, this.clear = false});

  final BorderRadius radius;
  final Color? tint;
  final bool clear;

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    final base = tint ?? Colors.white.withValues(alpha: clear ? (dark ? .06 : .3) : (dark ? .14 : .5));
    return CustomPaint(
      foregroundPainter: PNRimPainter(
        radius: radius,
        strong: Colors.white.withValues(alpha: dark ? .6 : .95),
        weak: Colors.white.withValues(alpha: dark ? .14 : .45),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: clear ? 8 : 20, sigmaY: clear ? 8 : 20),
          child: ColoredBox(
            color: base,
            child: DecoratedBox(
              // Inner top highlight: light from above.
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: [
                    Colors.white.withValues(alpha: dark ? .18 : .35),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}

/// Keeps [PNNativeGlass.cover] in effect while it is mounted. Put it in any
/// overlay with a blurred backdrop (menus, sheets, alerts).
class PNNativeGlassCover extends StatefulWidget {
  const PNNativeGlassCover({super.key, required this.child});
  final Widget child;

  @override
  State<PNNativeGlassCover> createState() => _PNNativeGlassCoverState();
}

class _PNNativeGlassCoverState extends State<PNNativeGlassCover> {
  @override
  void initState() {
    super.initState();
    PNNativeGlass.cover();
  }

  @override
  void dispose() {
    PNNativeGlass.uncover();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
