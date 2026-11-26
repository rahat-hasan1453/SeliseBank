import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// A surface whose gradient moves like fabric: [colors] carried by soft,
/// slow folds with a faint sheen on the crests (`shaders/fabric.frag`).
/// Draws the still gradient until the shader loads, when [animate] is
/// false, or when the platform asks to reduce motion.
class PNFabric extends StatefulWidget {
  const PNFabric({
    super.key,
    required this.colors,
    required this.fallback,
    required this.borderRadius,
    this.animate = true,
    this.child,
  });

  /// Gradient start and end.
  final (Color, Color) colors;

  /// The still gradient (shader not ready, or motion off).
  final Gradient fallback;
  final BorderRadius borderRadius;
  final bool animate;
  final Widget? child;

  @override
  State<PNFabric> createState() => _PNFabricState();
}

class _PNFabricState extends State<PNFabric> with SingleTickerProviderStateMixin {
  static Future<ui.FragmentProgram>? _program;
  ui.FragmentShader? _shader;
  late final Ticker _ticker = createTicker((d) => _time.value = d.inMicroseconds / 1e6);
  final _time = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _program ??= ui.FragmentProgram.fromAsset('shaders/fabric.frag');
    _program!.then((p) {
      if (mounted) setState(() => _shader = p.fragmentShader());
    }, onError: (_) {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(PNFabric old) {
    super.didUpdateWidget(old);
    _sync();
  }

  bool get _moving => widget.animate && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  void _sync() {
    if (_moving && !_ticker.isActive) {
      _ticker.start();
    } else if (!_moving && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shader?.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    if (shader == null || !_moving) {
      return DecoratedBox(
        decoration: BoxDecoration(gradient: widget.fallback, borderRadius: widget.borderRadius),
        child: widget.child,
      );
    }
    return CustomPaint(
      painter: _FabricPainter(shader: shader, time: _time, colors: widget.colors, radius: widget.borderRadius),
      child: widget.child,
    );
  }
}

class _FabricPainter extends CustomPainter {
  _FabricPainter({required this.shader, required this.time, required this.colors, required this.radius})
    : super(repaint: time);

  final ui.FragmentShader shader;
  final ValueNotifier<double> time;
  final (Color, Color) colors;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    final (a, b) = colors;
    var i = 0;
    void set(double v) => shader.setFloat(i++, v);
    set(size.width);
    set(size.height);
    set(time.value);
    for (final c in [a, b]) {
      set(c.r);
      set(c.g);
      set(c.b);
      set(c.a);
    }
    canvas.drawRRect(radius.toRRect(Offset.zero & size), Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_FabricPainter old) => old.shader != shader || old.colors != colors || old.radius != radius;
}
