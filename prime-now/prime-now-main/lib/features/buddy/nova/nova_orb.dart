import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';

/// The Hero tag shared by the nav's chat button and the chat sheet, so the
/// orb flies between them.
const kNovaHeroTag = 'nova-orb';

/// The orb's flight path: a gentle arc, not a straight line.
RectTween novaRectTween(Rect? begin, Rect? end) => MaterialRectArcTween(begin: begin, end: end);

/// What the assistant is doing; the orb's face and ring follow it.
enum NovaMood { idle, active, thinking, typing, happy, surprised, sad, success, error, offline, asleep }

/// The assistant's orb: a dark glass ball ringed by soft bands of light that
/// drift on their own, with a face. Every value eases to the mood's target on
/// a spring, so moods morph into each other rather than switch.
///
/// [size] is the ball's diameter; the glow, sparks and badges draw outside it.
class NovaOrb extends StatefulWidget {
  const NovaOrb({super.key, this.mood = NovaMood.idle, this.size = 68, this.gaze});

  final NovaMood mood;
  final double size;

  /// Where the eyes look (icon units, +y is down), e.g. at the text field
  /// while you type. Null: it glances around on its own.
  final Offset? gaze;

  @override
  State<NovaOrb> createState() => _NovaOrbState();
}

// The face and ring, as numbers a spring can move. Units: the 128×128 icon.
const _base = <String, double>{
  'ew': 9, 'eh': 25, 'cl': 52.5, 'cr': 74.5, 'eo': 1, 'd3': 0, 'wave': 0, 'bounce': 0, //
  'happy': 0, 'sad': 0, 'xe': 0, 'tear': 0, 'tick': 0, 'marks': 0, 'bok': 0, 'ber': 0, 'boff': 0,
  'flow': .35, 'swirl': 1, 'glow': 1, 'pulse': 0, 'float': 2.5, 'hop': 0, 'scale': 1, 'sat': 1, 'spark': 0, 'look': 1,
};

const _moods = <NovaMood, Map<String, double>>{
  NovaMood.idle: {},
  NovaMood.active: {'eh': 27, 'tick': 1, 'spark': 1, 'flow': .6, 'glow': 1.2},
  NovaMood.thinking: {
    'ew': 8, 'eh': 8, 'cl': 53, 'cr': 75, 'd3': 4, 'wave': 2.5, //
    'flow': 1.6, 'swirl': 1.8, 'pulse': 1, 'glow': 1.4, 'look': 0,
  },
  NovaMood.typing: {'ew': 9, 'eh': 9, 'cl': 52, 'cr': 76, 'd3': 4.5, 'bounce': 5, 'flow': .9, 'swirl': 1.3, 'glow': 1.2, 'look': 0},
  NovaMood.happy: {'eh': 4, 'eo': 0, 'happy': 1, 'hop': 4, 'flow': .6, 'glow': 1.2, 'look': 0},
  NovaMood.surprised: {'ew': 10, 'eh': 30, 'cl': 51.5, 'marks': 1, 'scale': 1.08, 'flow': .5, 'look': 0},
  NovaMood.sad: {
    'eh': 4, 'eo': 0, 'sad': 1, 'tear': 1, 'float': 1.2, 'flow': .12, 'swirl': .6, 'glow': .7, 'scale': .97, 'look': 0, //
  },
  NovaMood.success: {'eh': 4, 'eo': 0, 'happy': 1, 'hop': 3, 'bok': 1, 'flow': .7, 'glow': 1.2, 'look': 0},
  NovaMood.error: {'eh': 4, 'eo': 0, 'xe': 1, 'ber': 1, 'flow': .1, 'swirl': .5, 'glow': .8, 'float': 1, 'look': 0},
  NovaMood.offline: {'sat': .12, 'flow': 0, 'swirl': .2, 'glow': .4, 'float': 0, 'boff': 1, 'look': 0},
  // A person has the chat: eyes shut to thin lines, the ring dim and slow.
  NovaMood.asleep: {'eh': 3, 'sat': .35, 'flow': .05, 'swirl': .3, 'glow': .5, 'float': 1, 'look': 0},
};

class _NovaOrbState extends State<NovaOrb> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _f = _Frame();
  final _v = <String, double>{for (final k in _base.keys) k: 0};
  late Map<String, double> _target = _targetFor(widget.mood);
  final _rnd = math.Random();
  Duration _last = Duration.zero;
  double _nextBlink = 2.5, _nextGaze = 1.5, _blinkV = 0, _blinkTo = 0, _blinkUntil = 0, _tgx = 0, _tgy = 0, _gvx = 0, _gvy = 0;

  static Map<String, double> _targetFor(NovaMood m) => {..._base, ..._moods[m]!};

  @override
  void initState() {
    super.initState();
    _f.p.addAll(_target);
    _ticker.start();
  }

  @override
  void didUpdateWidget(NovaOrb old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood) _target = _targetFor(widget.mood);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _f.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = math.min(.033, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (dt <= 0) return;
    final f = _f, p = f.p;
    f.t += dt;
    for (final k in _base.keys) {
      final a = 120 * (_target[k]! - p[k]!) - 16 * _v[k]!;
      _v[k] = _v[k]! + a * dt;
      p[k] = p[k]! + _v[k]! * dt;
    }
    f.phase += p['flow']! * dt * 1.2;
    f.swirl += (.35 + p['flow']! * .9) * dt;
    // Blinks and glances: only with open eyes, now and then.
    if (f.t > _nextBlink && p['eo']! > .9 && p['d3']! < .5) {
      _blinkTo = 1;
      _blinkUntil = f.t + .11;
      _nextBlink = f.t + 2.6 + _rnd.nextDouble() * 2.8;
    }
    if (_blinkTo == 1 && f.t > _blinkUntil) _blinkTo = 0;
    _blinkV += (900 * (_blinkTo - f.blink) - 60 * _blinkV) * dt;
    f.blink += _blinkV * dt;
    if (widget.gaze case final g?) {
      _tgx = g.dx;
      _tgy = g.dy;
      _nextGaze = f.t + .6; // glance around again soon after
    } else if (f.t > _nextGaze) {
      _tgx = (_rnd.nextDouble() * 2 - 1) * 6;
      _tgy = (_rnd.nextDouble() * 2 - 1) * 3;
      _nextGaze = f.t + 1.8 + _rnd.nextDouble() * 2.6;
    }
    _gvx += (60 * (_tgx - f.gx) - 11 * _gvx) * dt;
    f.gx += _gvx * dt;
    _gvy += (60 * (_tgy - f.gy) - 11 * _gvy) * dt;
    f.gy += _gvy * dt;
    f.ping();
  }

  @override
  Widget build(BuildContext context) {
    // The orb is the chat's main motion, like Home's hero: it stands still
    // only for the phone's Reduce Motion or the app's Motion: Off, not for
    // the app's Medium (which stops only decorative loops).
    final still = View.of(context).platformDispatcher.accessibilityFeatures.disableAnimations ||
        PNMotion.level == MotionLevel.off;
    if (still && _ticker.isActive) {
      _ticker.stop();
      _f.p.addAll(_target);
    } else if (!still && !_ticker.isActive) {
      _ticker.start();
    }
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _OrbPainter(_f, Brand.current.assistantRing),
        ),
      ),
    );
  }
}

/// The animated values, shared with the painter (it repaints on [ping]).
class _Frame extends ChangeNotifier {
  final p = <String, double>{};
  double t = 0, phase = 0, swirl = 0, blink = 0, gx = 0, gy = 0;
  void ping() => notifyListeners();
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.f, this.ring) : super(repaint: f);
  final _Frame f;

  /// The ring's two brand colours: the main one (blue) and the accent (red).
  final (Color, Color) ring;

  static const _eye = Color(0xFFEAF2FF);
  static const _mark = Color(0xFF29B6FF);
  static const _grey = Color(0xFF7C8AA8);

  double _(String k) => f.p[k]!;

  @override
  void paint(Canvas canvas, Size size) {
    final t = f.t, sat = _('sat').clamp(0.0, 1.0);
    Color g(Color c) => Color.lerp(_grey, c, sat)!;
    // The ball is 86 of the icon's 128 units.
    final s = size.width / 86;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(s);
    final fy = math.sin(t * 1.7) * _('float') - (math.sin(t * 5)).abs() * _('hop');
    canvas.translate(0, fy);
    canvas.scale(_('scale'));
    canvas.translate(-64, -64);
    const c = Offset(64, 64);
    final pulse = _('pulse') * (.5 + .5 * math.sin(t * 4));

    // Halo.
    final glowA = (.12 * _('glow') + pulse * .25).clamp(0.0, 1.0);
    canvas.drawCircle(
      c,
      66,
      Paint()
        ..shader = ui.Gradient.radial(c, 66, [g(ring.$1).withValues(alpha: glowA), g(ring.$1).withValues(alpha: 0)], [.45, 1]),
    );

    // The ball, and colour drifting inside it.
    canvas.drawCircle(
      c,
      41,
      Paint()
        ..shader = ui.Gradient.radial(const Offset(52, 46), 46, [
          g(const Color(0xFF233F86)),
          const Color(0xFF091631),
          const Color(0xFF030918),
        ], [0, .6, 1]),
    );
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: 41)));
    for (final (k, col, a) in [(0.0, ring.$1, .18), (2.1, ring.$2, .12), (4.2, const Color(0xFF7A5CFF), .14)]) {
      final b = Offset(64 + math.sin(f.swirl * .4 + k) * 18, 70 + math.cos(f.swirl * .33 + k) * 14);
      canvas.drawCircle(
        b,
        26,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(b, 26, [g(col).withValues(alpha: a), g(col).withValues(alpha: 0)]),
      );
    }
    canvas.restore();

    // The ring: four soft bands, each swaying and breathing on its own.
    final bands = [
      (ring.$1, Color.lerp(ring.$1, const Color(0xFF253EAE), .7)!),
      (ring.$2, Color.lerp(ring.$2, const Color(0xFFB0102E), .3)!),
      (Color.lerp(ring.$1, const Color(0xFF0050FF), .3)!, ring.$1),
      (const Color(0xFF7A5CFF), ring.$2),
    ];
    for (var i = 0; i < bands.length; i++) {
      _band(canvas, i, g(bands[i].$1), g(bands[i].$2), sat);
    }

    // Glass highlight.
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: 35),
      3.6,
      .9,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: .18),
    );

    // Sparks rise while listening.
    final spark = _('spark');
    if (spark > .01) {
      for (var i = 0; i < 16; i++) {
        final l = (t * .55 + i / 16) % 1;
        canvas.drawCircle(
          Offset(64 + math.sin(i * 12.9) * (14 + i % 5 * 3) + math.sin(t * 2 + i) * 2, 30 - l * 24),
          .8 + (i % 3) * .5,
          Paint()
            ..color = (i % 3 == 0 ? const Color(0xFFC9B8FF) : const Color(0xFF9DD8FF)).withValues(
              alpha: (spark * math.sin(l * math.pi)).clamp(0.0, 1.0),
            ),
        );
      }
    }

    _face(canvas, t, g);
    canvas.restore();
  }

  void _band(Canvas canvas, int i, Color a, Color b, double sat) {
    final k = i * 1.7, w = f.swirl, sw = _('swirl');
    final rot = math.sin(w * .5 + k) * .6 + math.sin(w * .23 + k * 2) * .4 + i * 1.57;
    final rx = 44 + math.sin(w * .8 + k) * 2.2 * sw, ry = 42 + math.cos(w * .7 + k * 1.3) * 2.6 * sw;
    canvas.save();
    canvas.translate(64 + math.sin(w * .6 + k) * 1.6 * sw, 64 + math.cos(w * .5 + k) * 1.4 * sw);
    canvas.rotate(rot);
    canvas.scale(1, ry / rx);
    final rect = Rect.fromCircle(center: Offset.zero, radius: rx);
    final shader = SweepGradient(
      colors: [a.withValues(alpha: 0), a, b, b.withValues(alpha: 0), b.withValues(alpha: 0)],
      stops: const [0, .12, .38, .62, 1],
      transform: GradientRotation(f.phase * (i.isOdd ? -1 : 1) + k),
    ).createShader(rect);
    final lw = (5 + math.sin(w + k) * 1.8) * _('glow');
    final alpha = .5 + .5 * sat;
    canvas.drawCircle(
      Offset.zero,
      rx,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = lw * 2
        ..shader = shader
        ..blendMode = BlendMode.plus
        ..color = Colors.white.withValues(alpha: .6 * alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.drawCircle(
      Offset.zero,
      rx,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = lw
        ..shader = shader
        ..blendMode = BlendMode.plus
        ..color = Colors.white.withValues(alpha: alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
    );
    canvas.restore();
  }

  void _face(Canvas canvas, double t, Color Function(Color) g) {
    final look = _('look'), lx = f.gx * look, ly = f.gy * look;
    final eye = Paint()..color = g(_eye);
    canvas.save();
    canvas.translate(64 + lx, 63.5 + ly);
    canvas.rotate(lx * .025);
    canvas.translate(-64, -63.5);
    final eh = _('eh') * (1 - .88 * f.blink.clamp(0.0, 1.0));
    double wv(int i) => math.sin(t * 6 - i * 1.1) * _('wave') - math.max(0, math.sin(t * 9 - i * .9)) * _('bounce');
    final eo = _('eo').clamp(0.0, 1.0);
    if (eo > .01) {
      final ep = Paint()..color = g(_eye).withValues(alpha: eo);
      void pill(double cx, double cy, double w) {
        final h = math.max(.5, eh);
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, cy), width: w, height: h), Radius.circular(math.min(w, h) / 2)),
          ep,
        );
      }

      pill(_('cl'), 63.5 + wv(0), _('ew') * (1 + lx * .02));
      pill(_('cr'), 63.5 + wv(2), _('ew') * (1 - lx * .02));
    }
    if (_('d3') > .05) canvas.drawCircle(Offset(64, 63.5 + wv(1)), _('d3'), eye);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = g(_eye);
    void morph(double v, double cy, double width, Path path) {
      if (v < .02) return;
      canvas.save();
      canvas.translate(0, cy);
      canvas.scale(1, math.max(.05, v));
      canvas.translate(0, -cy);
      canvas.drawPath(path, stroke..strokeWidth = width..color = g(_eye).withValues(alpha: v.clamp(0.0, 1.0)));
      canvas.restore();
    }

    morph(_('happy'), 61, 5, Path()
      ..moveTo(47, 64)
      ..quadraticBezierTo(53, 54, 59, 64)
      ..moveTo(69, 64)
      ..quadraticBezierTo(75, 54, 81, 64));
    morph(_('sad'), 66, 4.5, Path()
      ..moveTo(47, 63)
      ..quadraticBezierTo(53, 70, 59, 63)
      ..moveTo(69, 63)
      ..quadraticBezierTo(75, 70, 81, 63));
    morph(_('xe'), 62.5, 5, Path()
      ..moveTo(48, 55)
      ..lineTo(59, 70)
      ..moveTo(59, 55)
      ..lineTo(48, 70)
      ..moveTo(70, 55)
      ..lineTo(81, 70)
      ..moveTo(81, 55)
      ..lineTo(70, 70));
    canvas.restore();

    final tear = _('tear');
    if (tear > .02) {
      final l = t * .6 % 1;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(91, 90 + l * 9), width: 8, height: 11),
        Paint()..color = const Color(0xFF25B8FF).withValues(alpha: (tear * (1 - l)).clamp(0.0, 1.0)),
      );
    }
    final mark = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final tick = _('tick');
    if (tick > .02) {
      canvas.drawLine(
        const Offset(64, 29),
        const Offset(64, 22),
        mark
          ..strokeWidth = 3
          ..color = _mark.withValues(alpha: (tick * (.55 + .45 * math.sin(t * 5))).clamp(0.0, 1.0)),
      );
    }
    final marks = _('marks');
    if (marks > .02) {
      mark
        ..strokeWidth = 3.5
        ..color = _mark.withValues(alpha: (marks * (.6 + .4 * math.sin(t * 8))).clamp(0.0, 1.0));
      canvas.drawLine(const Offset(61, 39), const Offset(64, 30), mark);
      canvas.drawLine(const Offset(75, 42), const Offset(82, 34), mark);
    }
    _badge(canvas, _('bok'), const Color(0xFF078DFF), const Color(0xFFBCEAFF), (c, p) {
      c.drawPath(
        Path()
          ..moveTo(90, 91)
          ..lineTo(94, 95)
          ..lineTo(102, 86),
        p..strokeWidth = 3,
      );
    });
    _badge(canvas, _('ber'), const Color(0xFFF02F4B), const Color(0xFFFFD0D7), (c, p) {
      c.drawLine(const Offset(96, 84), const Offset(96, 93), p..strokeWidth = 3.2);
      c.drawCircle(const Offset(96, 98), 1.6, Paint()..color = Colors.white);
    });
    _badge(canvas, _('boff'), const Color(0xFF64748B), null, (c, p) {
      c.drawLine(const Offset(90, 97), const Offset(102, 85), p..strokeWidth = 2.5..color = const Color(0xFFDCE6F8));
    });
  }

  void _badge(Canvas canvas, double v, Color fill, Color? rim, void Function(Canvas, Paint) mark) {
    if (v < .02) return;
    canvas.save();
    canvas.translate(96, 91);
    canvas.scale(math.max(0, v));
    canvas.translate(-96, -91);
    const o = Offset(96, 91);
    canvas.drawCircle(o, 12, Paint()..color = fill);
    if (rim != null) {
      canvas.drawCircle(
        o,
        12,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = rim,
      );
    }
    mark(
      canvas,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OrbPainter old) => old.ring != ring;
}
