import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../brand/brand_config.dart';

/// The three looks of [PNAmbient].
enum PNAmbientStyle {
  /// Pastel colours that swirl like marbled liquid or smoke, over the whole
  /// screen (`shaders/ambient_liquid.frag`).
  liquid('shaders/ambient_liquid.frag'),

  /// Four soft colour points that drift and melt into each other: a moving
  /// mesh gradient (`shaders/ambient_mesh.frag`).
  mesh('shaders/ambient_mesh.frag'),

  /// One ribbon of colour folding slowly across the top of a near-white,
  /// grainy screen (`shaders/ambient_silk.frag`).
  silk('shaders/ambient_silk.frag'),

  /// Dark: broad beams of blue light drifting across deep navy, behind the
  /// dark Home's hero (`shaders/ambient_hero.frag`).
  hero('shaders/ambient_hero.frag');

  const PNAmbientStyle(this.asset);

  final String asset;
}

/// The colours of a [PNAmbient]. Each colour's alpha is how much of it the
/// background shows; [strength] fades the whole thing toward [base].
@immutable
class PNAmbientPalette {
  const PNAmbientPalette({required this.base, required this.colors, this.strength = 1});

  /// The near-white the colours sit on.
  final Color base;

  /// Four colours (Silk uses the first three: ribbon light, ribbon deep,
  /// bloom).
  final List<Color> colors;
  final double strength;

  /// Lavender, periwinkle, peach and butter on a lavender-white.
  static const liquid = PNAmbientPalette(
    base: Color(0xFFF4F1FB),
    colors: [Color(0xFFA993F4), Color(0xF29DB2F6), Color(0xE6F5B9A6), Color(0xE6F2DC8C)],
    strength: 1,
  );

  /// The brand's two mark colours, a white point and a little of a deeper
  /// shade, on a cool white.
  static PNAmbientPalette mesh(BrandConfig brand) => PNAmbientPalette(
    base: const Color(0xFFF6F8FC),
    colors: [
      brand.markTop,
      brand.markBottom.withValues(alpha: .85),
      const Color(0xFFFFFFFF),
      Color.lerp(brand.markBottom, const Color(0xFF0A0F3C), .45)!.withValues(alpha: .35),
    ],
    strength: .8,
  );

  /// A ribbon in the brand's colours with a bloom of its light tone.
  static PNAmbientPalette silk(BrandConfig brand) => PNAmbientPalette(
    base: const Color(0xFFF8F8FA),
    colors: [
      brand.markTop,
      Color.lerp(brand.markBottom, const Color(0xFF0A0F3C), .3)!,
      brand.markTop.withValues(alpha: .8),
      const Color(0x00000000),
    ],
    strength: 1,
  );

  /// Beam light, beam deep, top glow and bottom shade on navy (the dark
  /// Home's hero). Dark on purpose: white text sits on it.
  static const hero = PNAmbientPalette(
    base: Color(0xFF0B1330),
    colors: [Color(0xFF6A9CFF), Color(0xFF2450B8), Color(0x9922356B), Color(0xCC040716)],
  );

  /// [style]'s palette for [brand], made [readable] for dark text (the hero
  /// is dark and keeps its colours).
  static PNAmbientPalette of(PNAmbientStyle style, BrandConfig brand) => switch (style) {
    PNAmbientStyle.liquid => liquid.readable(),
    PNAmbientStyle.mesh => mesh(brand).readable(),
    PNAmbientStyle.silk => silk(brand).readable(),
    PNAmbientStyle.hero => hero,
  };

  /// The darkest a colour may look on screen (relative luminance): dark text
  /// (#474747 and darker) stays at 4.5:1 or more anywhere on the background,
  /// whatever the brand's colours.
  static const double floor = .5;

  /// This palette with each colour lifted toward white, only as far as it
  /// takes for the colour as the background shows it to reach [floor].
  PNAmbientPalette readable() {
    Color shown(Color c) => Color.lerp(base, c.withValues(alpha: 1), c.a * strength)!;
    return PNAmbientPalette(
      base: base,
      strength: strength,
      colors: [
        for (final c in colors)
          () {
            var k = c;
            for (var i = 0; i < 40 && shown(k).computeLuminance() < floor; i++) {
              k = Color.lerp(k, const Color(0xFFFFFFFF), .05)!.withValues(alpha: c.a);
            }
            return k;
          }(),
      ],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PNAmbientPalette &&
      other.base == base &&
      other.strength == strength &&
      _sameColors(other.colors, colors);

  static bool _sameColors(List<Color> a, List<Color> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(base, strength, Object.hashAll(colors));
}

/// A full-screen background of soft colour that moves slowly, for glass to sit
/// on: the cards' blur picks up the colours under them, so the screen feels
/// alive. Drawn by a fragment shader on the GPU.
///
/// It stands still (on one frame of the loop) when [animate] is false or the
/// platform asks to reduce motion, and pauses on its own when the route is
/// covered (TickerMode) or the app is in the background (no frames). Until
/// the shader loads it draws a still gradient of the same colours.
class PNAmbient extends StatefulWidget {
  const PNAmbient({super.key, required this.style, required this.palette, this.animate = true, this.speed = 1});

  final PNAmbientStyle style;
  final PNAmbientPalette palette;
  final bool animate;

  /// 1 is the designed pace (a loop takes tens of seconds).
  final double speed;

  /// Where the loop rests when it stands still: a frame where every style
  /// shows its colours well.
  static const double stillTime = 18;

  @override
  State<PNAmbient> createState() => _PNAmbientState();
}

class _PNAmbientState extends State<PNAmbient> with SingleTickerProviderStateMixin {
  static final _programs = <PNAmbientStyle, Future<ui.FragmentProgram>>{};

  ui.FragmentShader? _shader;
  late final Ticker _ticker = createTicker(_tick);
  final _time = ValueNotifier<double>(PNAmbient.stillTime);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final style = widget.style;
    _programs.putIfAbsent(style, () => ui.FragmentProgram.fromAsset(style.asset)).then((p) {
      if (!mounted || widget.style != style) return;
      setState(() {
        _shader?.dispose();
        _shader = p.fragmentShader();
      });
    }, onError: (Object e) => debugPrint('PNAmbient: ${style.asset} did not load: $e'));
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    _time.value += dt * widget.speed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(PNAmbient old) {
    super.didUpdateWidget(old);
    if (old.style != widget.style) {
      _shader?.dispose();
      _shader = null;
      _load();
    }
    _sync();
  }

  bool get _moving => widget.animate && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  void _sync() {
    if (_moving && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!_moving && _ticker.isActive) {
      _ticker.stop();
      _time.value = PNAmbient.stillTime;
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
    return RepaintBoundary(
      child: CustomPaint(
        painter: shader == null
            ? _StillPainter(widget.palette)
            : _AmbientPainter(shader: shader, style: widget.style, palette: widget.palette, time: _time),
        size: Size.infinite,
      ),
    );
  }
}

class _AmbientPainter extends CustomPainter {
  _AmbientPainter({required this.shader, required this.style, required this.palette, required this.time})
    : super(repaint: time);

  final ui.FragmentShader shader;
  final PNAmbientStyle style;
  final PNAmbientPalette palette;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    var i = 0;
    void set(double v) => shader.setFloat(i++, v);
    void color(Color c) {
      set(c.r);
      set(c.g);
      set(c.b);
      set(c.a);
    }

    set(size.width);
    set(size.height);
    set(time.value);
    set(palette.strength);
    color(palette.base);
    // Silk takes three colours and then where its ribbon sits.
    final count = style == PNAmbientStyle.silk ? 3 : 4;
    for (var k = 0; k < count; k++) {
      color(k < palette.colors.length ? palette.colors[k] : const Color(0x00000000));
    }
    if (style == PNAmbientStyle.silk) {
      set(.55);
      set(.27);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = shader);
  }

  @override
  bool shouldRepaint(_AmbientPainter old) => old.shader != shader || old.palette != palette || old.style != style;
}

/// The base with the colours as soft corner glows: what shows for the first
/// frame or two, until the shader is ready.
class _StillPainter extends CustomPainter {
  const _StillPainter(this.palette);

  final PNAmbientPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = palette.base);
    const spots = [Alignment(-.8, -.7), Alignment(.9, -.2), Alignment(-.6, .6), Alignment(.7, .9)];
    for (var k = 0; k < palette.colors.length && k < spots.length; k++) {
      final c = palette.colors[k];
      final glow = c.withValues(alpha: c.a * palette.strength * .7);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            center: spots[k],
            radius: .9,
            colors: [glow, glow.withValues(alpha: 0)],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_StillPainter old) => old.palette != palette;
}
