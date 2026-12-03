import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../brand/brand_config.dart';
import '../../design_system/design_system.dart';

/// The launch animation. Brand colour blooms and swirls in, the bank's mark
/// draws itself, the wordmark is written in, then the splash's background fades
/// away over [child] (the app's first screen), which is built a moment
/// earlier, hidden, so its first heavy frames don't land mid-fade. A screen
/// that wants to finish the hand-off (the landing's logo rising into place)
/// reads [AppSplash.revealOf]. A tap skips ahead to the fade.
///
/// With reduced motion the logo shows whole and the app follows a moment
/// later.
class AppSplash extends StatefulWidget {
  const AppSplash({super.key, required this.child});

  final Widget child;

  /// The navy the splash starts on; the native launch screens use it too, so
  /// opening the app doesn't flash white.
  static const base = Color(0xFF0A3478);

  /// How long [revealOf] runs, from the start of the splash's fade.
  static const revealMs = 1600;

  /// 0 → 1 over [revealMs] from the moment the splash starts fading; always 1
  /// when there's no splash above [context].
  static Animation<double> revealOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Reveal>()?.reveal ?? kAlwaysCompleteAnimation;

  @override
  State<AppSplash> createState() => _AppSplashState();
}

class _AppSplashState extends State<AppSplash> with TickerProviderStateMixin {
  static const _ms = 4400 + AppSplash.revealMs;
  static const _fadeAt = 4400 / _ms;
  static const _goneAt = 4900 / _ms;
  static const _logoDoneAt = 3900 / _ms;

  static const _mark = 'assets/brand/ncc/mark.png';
  static const _word = 'assets/brand/ncc/ncc.png';
  static const _script = 'assets/brand/ncc/always.png';

  // Sky, rose, pale blue and deep navy, each already mixed into the navy: the
  // mesh shows a colour at full strength near its point, so these keep it dark.
  static const _palette = PNAmbientPalette(
    base: AppSplash.base,
    colors: [Color(0xFF277AC2), Color(0xFF64376A), Color(0xFF36629C), Color(0xFF04143A)],
  );

  // Holds the progress; [_ticker] moves it.
  late final AnimationController _c =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: _ms),
      )..addListener(() {
        if (!_done && _c.value >= _goneAt) setState(() => _done = true);
      });
  bool _done = false;
  bool _started = false;

  // Each frame moves the animation on by at most 50 ms. The first frames of
  // a cold start (and Home building under the fade) can take far longer;
  // counting that time would skip the drawing before it is ever seen.
  late final _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  void _tick(Duration elapsed) {
    final dt = math.min((elapsed - _last).inMicroseconds, 50000);
    _last = elapsed;
    _c.value = math.min(1, _c.value + dt / (_ms * 1000));
    if (_c.value >= 1) _ticker.stop();
  }

  Animation<double> _seg(int from, int to, [Curve curve = Curves.linear]) => CurvedAnimation(
    parent: _c,
    curve: Interval(from / _ms, to / _ms, curve: curve),
  );

  late final _bloom = _seg(200, 2000, Curves.ease);
  late final _draw = _seg(900, 2300, const Cubic(.5, 0, .3, 1));
  late final _ncc = _seg(2150, 2750, Curves.easeOut);
  late final _always = _seg(2650, 3850, const Cubic(.45, .05, .55, .95));
  late final _out = _seg(4400, 4900, Curves.easeInOut);
  late final _reveal = _seg(4400, _ms);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    for (final a in [_mark, _word, _script]) {
      precacheImage(AssetImage(a), context);
    }
    // A one-off intro, not a decorative loop: the app's Medium motion (which
    // sets disableAnimations app-wide) still plays it; only the phone's
    // Reduce Motion or the app's Off skip to the finished logo.
    _reduce =
        PNMotion.level == MotionLevel.off ||
        View.of(context).platformDispatcher.accessibilityFeatures.disableAnimations;
    if (_reduce) _c.value = _logoDoneAt;
    _ticker.start();
  }

  bool _reduce = false;

  void _skip() {
    if (_c.value < _fadeAt) _c.value = _fadeAt;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final fading = _c.value >= _fadeAt;
        return Stack(
          fit: StackFit.expand,
          children: [
            // Kept first in the stack, so it keeps its state when the splash leaves. Built once the logo is still,
            // under the opaque splash, so its first frames are paid for before anything moves.
            if (_c.value >= _logoDoneAt) _Reveal(reveal: _reveal, child: widget.child),
            if (!_done)
              IgnorePointer(
                ignoring: fading,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _skip,
                  child: Opacity(opacity: 1 - _out.value, child: _screen()),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _screen() {
    return MediaQuery(
      // Lets the background swirl under Medium motion too (see _reduce).
      data: MediaQuery.of(context).copyWith(disableAnimations: _reduce),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: ColoredBox(
          color: AppSplash.base,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Opacity(
                opacity: _bloom.value,
                child: Transform.scale(
                  scale: .85 + .15 * _bloom.value,
                  child: const PNAmbient(style: PNAmbientStyle.mesh, palette: _palette, speed: 3),
                ),
              ),
              Align(
                alignment: const Alignment(0, -.08),
                child: Semantics(
                  image: true,
                  label: Brand.app,
                  child: ExcludeSemantics(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // the landing's logo size and spacing, so the hand-off lines up exactly
                        _sweep(_draw.value, Image.asset(_mark, width: 90)),
                        const SizedBox(height: 22),
                        SizedBox(
                          width: 236,
                          height: 60,
                          child: Stack(
                            children: [
                              Positioned(left: 0, top: 0, width: 125, child: _wipe(_ncc.value, Image.asset(_word))),
                              Positioned(
                                left: 110.5,
                                top: 0,
                                width: 125.5,
                                child: _wipe(_always.value, Image.asset(_script)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Reveals the mark as a clockwise sweep from its centre, two sectors at
  /// once (its two swooshes are 180° twins), so each swoosh draws from its
  /// tail. [t] runs 0 → 1.
  static Widget _sweep(double t, Widget child) {
    const soft = .044; // 8° of soft edge
    final a = t * (1 + soft) - soft;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => SweepGradient(
        // 160° from 3 o'clock: where the swooshes' tails sit.
        startAngle: 160 * math.pi / 180,
        endAngle: 340 * math.pi / 180,
        tileMode: TileMode.repeated,
        colors: const [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF)],
        stops: [0, a.clamp(0, 1), (a + soft).clamp(0, 1), 1],
      ).createShader(r),
      child: child,
    );
  }

  /// Reveals [child] left to right behind a soft edge, like a pen writing it.
  static Widget _wipe(double t, Widget child) {
    final p = t * 1.12;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => LinearGradient(
        colors: const [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
        stops: [(p - .1).clamp(0, 1), p.clamp(0, 1)],
      ).createShader(r),
      child: child,
    );
  }
}

class _Reveal extends InheritedWidget {
  const _Reveal({required this.reveal, required super.child});
  final Animation<double> reveal;

  @override
  bool updateShouldNotify(_Reveal old) => old.reveal != reveal;
}
