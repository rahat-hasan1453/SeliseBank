import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../brand/brand_config.dart';
import '../../design_system/design_system.dart';
import '../login/login_screens.dart' show comingSoon;
import '../splash/app_splash.dart';
import 'fuse_journey.dart';

/// Welcome: the pillar landing (Version 1 of design/ncc-splash/pillar-splash.html). "Log in" slides the whole
/// landing up off the login page under it, its soft blue tail sweeping up the screen; Back slides it down again.
/// The landing and transition copy design/ncc-splash/login.html; the login page is Figma "Login · 3 Login"
/// (472:3464). Drawn for 402 × 874.
///
/// shortcut: on other heights the landing stacks up from the bottom (as its sliders did), so on phones under
/// ~800pt tall the logo rises under the status bar; scale the layout if small phones matter.
class WelcomeLogin extends StatefulWidget {
  const WelcomeLogin({super.key, required this.onCreate, required this.onLogIn, this.onLogoHold});

  /// "Create account", and Register on the login page.
  final VoidCallback onCreate;

  /// The login page's Log In and Face ID.
  final VoidCallback onLogIn;

  /// The logo held: the Demo sheet. Null: the logo is just the logo.
  final VoidCallback? onLogoHold;

  @override
  State<WelcomeLogin> createState() => _WelcomeLoginState();
}

/// Welcome in front of the app's Home: Log In goes straight to it; Create account (and Register) runs the
/// [FuseJourney] first, and its Home gets the intro reveal.
class WelcomeGate extends StatefulWidget {
  const WelcomeGate({super.key, required this.home});

  /// Home: `intro` true when it follows the journey; `pending` the skipped steps still to finish;
  /// `resume` opens the journey at a step (null: start over).
  final Widget Function(bool intro, Set<String> pending, void Function(String? step) resume) home;

  @override
  State<WelcomeGate> createState() => _WelcomeGateState();
}

enum _Gate { welcome, journey, home }

class _WelcomeGateState extends State<WelcomeGate> {
  var _at = _Gate.welcome;
  var _fromJourney = false;

  /// The account steps skipped in the journey, shared with it.
  final _skipped = <String>{};
  String? _resumeAt;

  void _to(_Gate g) => setState(() => _at = g);

  void _resume(String? step) {
    if (step == null) _skipped.clear();
    _resumeAt = step;
    _to(_Gate.journey);
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: PNMotion.base,
    child: switch (_at) {
      _Gate.home => KeyedSubtree(key: const ValueKey('home'), child: widget.home(_fromJourney, _skipped, _resume)),
      _Gate.journey => FuseJourney(
        key: const ValueKey('journey'),
        skipped: _skipped,
        resumeAt: _resumeAt,
        onDone: () {
          _fromJourney = true;
          _to(_Gate.home);
        },
        // closing with steps still to finish goes back to Home, not the welcome
        onExit: () => _to(_skipped.isEmpty ? _Gate.welcome : _Gate.home),
      ),
      _Gate.welcome => WelcomeLogin(
        key: const ValueKey('welcome'),
        onCreate: () {
          _resumeAt = null;
          _to(_Gate.journey);
        },
        onLogIn: () => _to(_Gate.home),
      ),
    },
  );
}

const _font = 'Urbanist';
const _ink = Color(0xFF14161C);
const _blue = Color(0xFF1461B0);
const _line = Color(0xFFE3E5EA);
const _muted = Color(0xFF5B606B);
const _pillar = 'assets/brand/ncc/pillar.png';

/// The landing is one sheet: the screen, then this much soft tail below it, off screen until it moves.
const _tailLen = 626.0;

TextStyle _t(double size, {FontWeight weight = FontWeight.w400, Color color = _ink, double? line}) => TextStyle(
  fontFamily: _font,
  fontSize: size,
  fontWeight: weight,
  color: color,
  height: line == null ? null : line / size,
  leadingDistribution: TextLeadingDistribution.even,
);

/// A CSS blur radius as Flutter's blurRadius (CSS's sigma is half the radius; Flutter's is 0.57735 r + 0.5).
double _css(double r) => (r / 2 - .5) / .57735;

/// Eases in and out, so fades show no bands (login.html's smootherstep).
double _smooth(double x) => x * x * x * (x * (6 * x - 15) + 10);

/// Peak alpha at a radial gradient's centre, eased to nothing at its rim (login.html's puff()), at [_tenths].
List<Color> _puff(double peak, [int r = 0, int g = 0, int b = 0]) => [
  for (var i = 0; i <= 10; i++) Color.fromRGBO(r, g, b, peak * (1 - _smooth(i / 10))),
];
const _tenths = [0.0, .1, .2, .3, .4, .5, .6, .7, .8, .9, 1.0];

/// A CSS radial-gradient with its own x and y radii.
Shader _ellipse(Offset c, double rx, double ry, List<Color> colors, List<double> stops) => ui.Gradient.radial(
  Offset.zero,
  1,
  colors,
  stops,
  TileMode.clamp,
  (Matrix4.diagonal3Values(rx, ry, 1)..setTranslationRaw(c.dx, c.dy, 0)).storage,
);

/// A CSS linear-gradient at [deg] across [s] (0deg points up, 90deg right).
Shader _angled(Size s, double deg, List<Color> colors, List<double> stops) {
  final a = deg * math.pi / 180, d = Offset(math.sin(a), -math.cos(a));
  final half = (s.width * d.dx.abs() + s.height * d.dy.abs()) / 2;
  final c = s.center(Offset.zero);
  return ui.Gradient.linear(c - d * half, c + d * half, colors, stops);
}

/// CSS saturate().
List<double> _saturate(double s) => [
  .213 + .787 * s, .715 - .715 * s, .072 - .072 * s, 0, 0, //
  .213 - .213 * s, .715 + .285 * s, .072 - .072 * s, 0, 0,
  .213 - .213 * s, .715 - .715 * s, .072 + .928 * s, 0, 0,
  0, 0, 0, 1, 0,
];

/// CSS brightness(1.5): the top light's strength of 150%.
const _bright = <double>[1.5, 0, 0, 0, 0, 0, 1.5, 0, 0, 0, 0, 0, 1.5, 0, 0, 0, 0, 0, 1, 0];

// Iconsax paths, as in login.html.
const _chevron = '<path d="M15 19.92 8.48 13.4c-.77-.77-.77-2.03 0-2.8L15 4.08"/>';
const _eyeSlash =
    '<path d="M14.53 9.47 9.47 14.53A3.58 3.58 0 0 1 12 8.42c.99 0 1.88.4 2.53 1.05Z"/>'
    '<path d="M17.82 5.77C16.07 4.45 14.07 3.73 12 3.73c-3.53 0-6.82 2.08-9.11 5.68-.9 1.41-.9 3.78 0 5.19.79 1.24 1.71 2.31 2.71 3.17"/>'
    '<path d="M8.42 19.53c1.14.48 2.35.74 3.58.74 3.53 0 6.82-2.08 9.11-5.68.9-1.41.9-3.78 0-5.19-.33-.52-.69-1.01-1.06-1.47"/>'
    '<path d="M15.51 12.7a3.57 3.57 0 0 1-2.82 2.82"/><path d="M9.47 14.53 2 22"/><path d="M22 2l-7.47 7.47"/>';
const _eye =
    '<path d="M15.58 12a3.58 3.58 0 1 1-7.16 0 3.58 3.58 0 0 1 7.16 0Z"/>'
    '<path d="M12 20.27c3.53 0 6.82-2.08 9.11-5.68.9-1.41.9-3.78 0-5.19C18.82 5.8 15.53 3.72 12 3.72S5.18 5.8 2.89 9.4c-.9 1.41-.9 3.78 0 5.19 2.29 3.6 5.58 5.68 9.11 5.68Z"/>';
const _faceId =
    '<path d="M3 8V6.5A3.5 3.5 0 0 1 6.5 3H8"/><path d="M16 3h1.5A3.5 3.5 0 0 1 21 6.5V8"/>'
    '<path d="M21 16v1.5a3.5 3.5 0 0 1-3.5 3.5H16"/><path d="M8 21H6.5A3.5 3.5 0 0 1 3 17.5V16"/>'
    '<path d="M8.5 9v1.5"/><path d="M15.5 9v1.5"/><path d="M12 9v4h-1"/><path d="M9 16.2c1.8 1.3 4.2 1.3 6 0"/>';
const _tick = '<path d="M5.5 10.2l3 3 6-6.4"/>';

Widget _svg(String paths, double size, Color color, double stroke, {int box = 24}) => SvgPicture.string(
  '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $box $box" fill="none" stroke="#000" stroke-width="$stroke" '
  'stroke-linecap="round" stroke-linejoin="round">$paths</svg>',
  width: size,
  height: size,
  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
);

class _WelcomeLoginState extends State<WelcomeLogin> with TickerProviderStateMixin {
  // One 1.1 s timeline drives both ways: the sheet's travel, and within it the fades and the form's stagger.
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100), value: 1)
        // the copy goes live again as soon as it's fully in, while the page still settles: its glass button only
        // blurs what's behind it when live, and that small change shouldn't land after the page has stopped
        ..addListener(() => _stillCopy.allowSnapshotting = _c.isAnimating && _copy < 1)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed && !_login) {
            _still.allowSnapshotting = false;
            _beam.repeat(); // the light breathes again once the live landing is back
          }
        });

  // The pillar's top light breathes on its own 3.2 s loop.
  late final _beam = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));

  // While the landing moves (or is away) it's drawn from pictures taken as it starts, so its blurs, masks and glass
  // cost nothing per frame. The art's picture lasts until Back settles; the copy's is retaken each way, so a
  // pressed Log in isn't kept in it.
  final _still = SnapshotController();
  final _stillCopy = SnapshotController();

  bool _login = false;
  bool _reduce = false;
  bool _started = false;
  bool _hidden = true;
  bool _remember = false;

  static const _ease = Cubic(.4, 0, .2, 1);
  static const _rise = Cubic(.2, .7, .2, 1);

  // The hand-off from the splash (see AppSplash.revealOf), in ms from the start of its fade: the logo waits where
  // the splash drew it while the splash's background fades, rises into place, then the pillar, the copy and the
  // buttons come in after it.
  late Animation<double> _logoUp, _artIn, _textIn, _btnIn;

  /// The logo's height: the 90px-wide mark (265 × 166), the 22px gap and the 60px wordmark.
  static const _logoH = 90 * 166 / 265 + 22 + 60;

  Animation<double> _part(Animation<double> reveal, int from, int to, [Curve curve = Curves.easeOutCubic]) =>
      CurvedAnimation(
        parent: reveal,
        curve: Interval(from / AppSplash.revealMs, to / AppSplash.revealMs, curve: curve),
      );

  /// Fades [child] in with [a] while it rises [by] px into place. Only the wrapper rebuilds each frame.
  Widget _enter(Animation<double> a, Widget child, {double by = 16}) => AnimatedBuilder(
    animation: a,
    child: child,
    builder: (context, child) => Opacity(
      opacity: a.value,
      child: Transform.translate(offset: Offset(0, by * (1 - a.value)), child: child),
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    precacheImage(const AssetImage(_pillar), context);
    // As the splash: the app's Medium motion still plays it; the phone's Reduce Motion or the app's Off don't.
    _reduce =
        PNMotion.level == MotionLevel.off ||
        View.of(context).platformDispatcher.accessibilityFeatures.disableAnimations;
    if (!_reduce) _beam.repeat();
    final reveal = _reduce ? kAlwaysCompleteAnimation : AppSplash.revealOf(context);
    _logoUp = _part(reveal, 300, 1300, const Cubic(.37, 0, .63, 1)); // sine in-out: no sudden middle
    _artIn = _part(reveal, 550, 1400, Curves.easeOut);
    _textIn = _part(reveal, 900, 1500);
    _btnIn = _part(reveal, 1000, AppSplash.revealMs);
  }

  @override
  void dispose() {
    _c.dispose();
    _beam.dispose();
    _still.dispose();
    _stillCopy.dispose();
    super.dispose();
  }

  void _show(bool login) {
    if (!login) FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _login = login);
    if (_reduce) {
      _c.value = 1;
    } else {
      _beam.stop(); // held still, so the pictures match the live landing at both ends
      _still.allowSnapshotting = true;
      _c.forward(from: 0);
    }
  }

  /// The landing's logo, copy and buttons: they fade as the page starts to move, so they don't stream past the top;
  /// coming back, they fade in once it has nearly settled.
  double get _copy => _login ? 1 - _at(0, 200, Curves.easeOut) : _at(550, 400, Curves.ease);

  /// Progress through the part of the timeline [from] ms in, [ms] long.
  double _at(double from, double ms, [Curve curve = Curves.linear]) =>
      curve.transform(((_c.value * 1100 - from) / ms).clamp(0.0, 1.0));

  /// A login page piece: rises in 14px as the landing leaves, [i] × 50 ms after the one before; fades as it returns.
  /// Only the fade and rise rebuild each frame, not the piece.
  Widget _item(int i, Widget child) => AnimatedBuilder(
    animation: _c,
    child: child,
    builder: (context, child) {
      final v = _login ? _at(300 + 50.0 * i, 500, _rise) : 1 - _at(0, 200, Curves.ease);
      return Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, _login ? 14 * (1 - v) : 0), child: child),
      );
    },
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_login,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _show(false);
    },
    child: Scaffold(
      backgroundColor: Colors.white,
      resizeToAvoidBottomInset: false, // the keyboard shortens only the login form (see _page), never the landing
      body: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth, h = box.maxHeight, dy = h - 874;
          // built once here, not every frame; only the wrappers below move them
          final art = SnapshotWidget(
            controller: _still,
            child: Stack(
              children: [
                const Positioned.fill(child: CustomPaint(painter: _Draw(_tail))),
                Positioned(left: 0, top: 0, width: w, height: h, child: _art(w, dy)),
              ],
            ),
          );
          final content = SnapshotWidget(controller: _stillCopy, child: _content(dy));
          final page = _page();
          // the colour mark, large and blurred, half off the top-left corner
          final mark = Positioned(
            left: -102,
            top: -9,
            width: 312,
            height: 312 * 166 / 265,
            child: FadeTransition(
              opacity: _artIn,
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6, tileMode: TileMode.decal),
                child: Image.asset('assets/brand/ncc/mark_color.png', fit: BoxFit.cover),
              ),
            ),
          );
          return AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final travel = _ease.transform(_c.value);
              final dark = _login ? _c.value > .5 : _c.value < .5;
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: dark ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
                child: Stack(
                  children: [
                    mark,
                    // a little of the landing's blue stays at the top of the login page
                    const Positioned(left: 0, right: 0, top: 0, height: 360, child: CustomPaint(painter: _Draw(_glow))),
                    Positioned.fill(
                      child: ExcludeFocus(
                        excluding: !_login,
                        child: ExcludeSemantics(
                          excluding: !_login,
                          child: IgnorePointer(ignoring: !_login, child: page),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      top: 0,
                      width: w,
                      height: h + _tailLen,
                      child: Transform.translate(
                        offset: Offset(0, -(h + _tailLen) * (_login ? travel : 1 - travel)),
                        child: IgnorePointer(
                          ignoring: _login,
                          child: ExcludeSemantics(
                            excluding: _login,
                            child: Stack(
                              children: [
                                Positioned.fill(child: art),
                                Positioned(
                                  left: 0,
                                  top: 0,
                                  width: w,
                                  height: h,
                                  child: Opacity(
                                    // never quite 0 while it's a picture (1/255 can't be seen), so Back takes the
                                    // picture on its first frame, off screen, rather than mid-slide
                                    opacity: _stillCopy.allowSnapshotting ? math.max(_copy, 1 / 255) : _copy,
                                    child: content,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    ),
  );

  // ---------- the landing ----------

  Widget _art(double w, double dy) => RepaintBoundary(
    child: ClipRect(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          const Positioned.fill(child: CustomPaint(painter: _Draw(_landBg))),
          // a wash under the pillar so its glow melts into the blue
          Positioned(
            left: -40,
            right: -40,
            top: 200 + dy,
            height: 420,
            child: FadeTransition(
              opacity: _artIn,
              child: const CustomPaint(painter: _Draw(_wash)),
            ),
          ),
          Positioned(
            left: (w - 790) / 2,
            top: 230 + dy,
            width: 790,
            height: 358,
            child: _enter(_artIn, _pillarArt(), by: 24),
          ),
          // darkens the bottom so text and buttons read over the pillar
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 340,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Color(0xFF041640), Color.fromRGBO(4, 22, 64, .92), Color.fromRGBO(4, 22, 64, 0)],
                  stops: [0, .3, 1],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  /// Drawn twice, blurred at the base and sharp at the top, crossfaded with masks; light rises off its top edge.
  Widget _pillarArt() {
    const w = 790.0, h = w * 416 / 917; // the artwork's own shape
    Widget mask(Widget child, bool down, List<double> stops, List<double> alpha) => ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => LinearGradient(
        begin: down ? Alignment.topCenter : Alignment.centerLeft,
        end: down ? Alignment.bottomCenter : Alignment.centerRight,
        stops: stops,
        colors: [for (final a in alpha) Color.fromRGBO(0, 0, 0, a)],
      ).createShader(r),
      child: child,
    );
    final img = Image.asset(_pillar, width: w, height: h, fit: BoxFit.fill);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          top: 0,
          width: w,
          height: h,
          child: ClipRect(
            child: mask(
              mask(
                ImageFiltered(
                  imageFilter: ui.ImageFilter.compose(
                    outer: ColorFilter.matrix(_saturate(1.2)),
                    inner: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14, tileMode: TileMode.decal),
                  ),
                  child: img,
                ),
                true,
                const [.619, .8192, 1],
                const [0, 1, 0],
              ),
              false,
              const [.08, .3, .7, .92],
              const [0, 1, 1, 0],
            ),
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          width: w,
          height: h,
          child: mask(
            mask(img, true, const [0, .22, .74, .96], const [0, 1, 1, 0]),
            false,
            const [.04, .26, .74, .96],
            const [0, 1, 1, 0],
          ),
        ),
        // 56% × 46% of the pillar, its bottom 9px below the rim (128/416 down the artwork)
        Positioned(
          left: w * .22,
          top: 358 * 128 / 416 + 9 - 358 * .46,
          width: w * .56,
          height: 358 * .46,
          child: RepaintBoundary(
            child: CustomPaint(painter: _Beam(_beam, still: _reduce)),
          ),
        ),
      ],
    );
  }

  Widget _content(double dy) {
    const shadow = [Shadow(color: Color.fromRGBO(4, 20, 60, .6), offset: Offset(0, 2), blurRadius: 13)]; // 16px
    final logo = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset('assets/brand/ncc/mark.png', width: 90),
        const SizedBox(height: 22),
        SizedBox(
          width: 236,
          height: 60,
          child: Stack(
            children: [
              Positioned(left: 0, top: 0, width: 125, child: Image.asset('assets/brand/ncc/ncc.png')),
              Positioned(left: 110.5, top: 0, width: 125.5, child: Image.asset('assets/brand/ncc/always.png')),
            ],
          ),
        ),
      ],
    );
    final shadowed = Stack(
      children: [
        // drop-shadow(0 4px 18px rgba(4,20,60,.45))
        Transform.translate(
          offset: const Offset(0, 4),
          child: ImageFiltered(
            imageFilter: ui.ImageFilter.blur(sigmaX: 9, sigmaY: 9, tileMode: TileMode.decal),
            child: ColorFiltered(
              colorFilter: const ColorFilter.mode(Color.fromRGBO(4, 20, 60, .45), BlendMode.srcIn),
              child: logo,
            ),
          ),
        ),
        logo,
      ],
    );
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 160 + dy,
          child: Align(
            alignment: Alignment.topCenter,
            child: AnimatedBuilder(
              animation: _logoUp,
              child: widget.onLogoHold == null
                  ? Semantics(image: true, label: Brand.app, child: shadowed)
                  // PNPressable dims what it can't act on, so only with a hold
                  : PNPressable(onLongPress: widget.onLogoHold, semanticLabel: Brand.app, child: shadowed),
              // starts where the splash centres the same logo (Alignment(0, -.08)), so the hand-off has no jump
              builder: (context, child) => Transform.translate(
                offset: Offset(0, ((874 + dy - _logoH) / 2 * .92 - (160 + dy)) * (1 - _logoUp.value)),
                child: child,
              ),
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          top: 612 + dy,
          child: _enter(
            _textIn,
            Column(
              children: [
                Text(
                  'Banking, always with you',
                  textAlign: TextAlign.center,
                  style: _t(
                    26,
                    weight: FontWeight.w700,
                    color: Colors.white,
                    line: 32,
                  ).copyWith(letterSpacing: -.3, shadows: shadow),
                ),
                const SizedBox(height: 8),
                Text(
                  'Transfers, bills, top-ups and cards in one app.',
                  textAlign: TextAlign.center,
                  style: _t(
                    15,
                    color: const Color.fromRGBO(255, 255, 255, .82),
                    line: 15 * 1.45,
                  ).copyWith(shadows: shadow),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 48,
          child: _enter(
            _btnIn,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PNPressable(
                  semanticLabel: 'Create $_nccAccount',
                  onTap: widget.onCreate,
                  child: Container(
                    height: 54,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(27),
                      boxShadow: [
                        BoxShadow(
                          color: const Color.fromRGBO(2, 10, 40, .45),
                          offset: const Offset(0, 12),
                          blurRadius: _css(30),
                        ),
                        BoxShadow(color: const Color.fromRGBO(90, 170, 255, .35), blurRadius: _css(24)),
                      ],
                    ),
                    child: Text(
                      'Create $_nccAccount',
                      style: _t(16, weight: FontWeight.w700, color: _blue),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                PNPressable(
                  semanticLabel: 'Log in',
                  onTap: () => _show(true),
                  child: CustomPaint(
                    painter: const _OuterShadow(),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(27),
                      child: BackdropFilter(
                        filter: ui.ImageFilter.compose(
                          outer: ColorFilter.matrix(_saturate(1.4)),
                          inner: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                        ),
                        child: Container(
                          height: 56,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(255, 255, 255, .14),
                            border: Border.all(color: const Color.fromRGBO(255, 255, 255, .3)),
                            borderRadius: BorderRadius.circular(27),
                          ),
                          child: Text(
                            'Log in',
                            style: _t(16, weight: FontWeight.w700, color: Colors.white),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ---------- the login page ----------

  Widget _page() => Stack(
    children: [
      Positioned.fill(
        // the keyboard shortens just the form, so it can scroll clear of it
        child: Builder(
          builder: (context) => Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
            child: _form(),
          ),
        ),
      ),
      Positioned(
        left: 16,
        top: 58,
        child: _item(
          0,
          PNPressable(
            semanticLabel: 'Back',
            onTap: () => _show(false),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: const Color.fromRGBO(255, 255, 255, .7),
                shape: BoxShape.circle,
                border: Border.all(color: _line),
              ),
              child: Center(child: _svg(_chevron, 22, _ink, 1.8)),
            ),
          ),
        ),
      ),
    ],
  );

  /// The title, fields and actions, scrolling when the keyboard leaves too little room.
  Widget _form() => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 216, 24, 32),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _item(
          0,
          Column(
            children: [
              Text(
                'Welcome to',
                style: _t(
                  28,
                  weight: FontWeight.w600,
                  color: const Color.fromRGBO(7, 42, 78, .4),
                  line: 30,
                ).copyWith(letterSpacing: -.3),
              ),
              // the name in NCC blue, turning red over its last half
              ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (r) =>
                    _angled(r.size, 89.2068, const [Color(0xFF125DAA), Color(0xFFEE2930)], const [.53014, .99768]),
                child: Text(
                  Brand.app,
                  // ExtraBold in Figma; Bold until Urbanist ExtraBold is bundled
                  style: _t(28, weight: FontWeight.w800, color: Colors.white, line: 30).copyWith(letterSpacing: -.3),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 40),
        _item(1, const _Field(hint: 'User ID', autofill: AutofillHints.username)),
        const SizedBox(height: 16),
        _item(
          2,
          _Field(
            hint: 'Password',
            autofill: AutofillHints.password,
            obscure: _hidden,
            trailing: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: PNPressable(
                semanticLabel: _hidden ? 'Show password' : 'Hide password',
                onTap: () => setState(() => _hidden = !_hidden),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(child: _svg(_hidden ? _eyeSlash : _eye, 24, const Color(0xFF9AA0AA), 1.5)),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _item(
          3,
          SizedBox(
            height: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Semantics(
                  checked: _remember,
                  child: PNPressable(
                    semanticLabel: 'Remember Me',
                    onTap: () => setState(() => _remember = !_remember),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: _remember ? _blue : null,
                            border: Border.all(color: _remember ? _blue : const Color(0xFFD3D6DC), width: 1.5),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: _remember
                              ? OverflowBox(
                                  maxWidth: 18,
                                  maxHeight: 18,
                                  child: _svg(_tick, 18, Colors.white, 2, box: 20),
                                )
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Text('Remember Me', style: _t(16, color: _muted, line: 19)),
                      ],
                    ),
                  ),
                ),
                _link('Forgot ID/Password?', 15, () => comingSoon(context)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 32),
        _item(
          4,
          Row(
            children: [
              Expanded(
                child: PNPressable(
                  semanticLabel: 'Log In',
                  onTap: widget.onLogIn,
                  child: Container(
                    height: 58,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _blue,
                      borderRadius: BorderRadius.circular(29),
                      boxShadow: [
                        BoxShadow(
                          color: const Color.fromRGBO(20, 97, 176, .24),
                          offset: const Offset(0, 10),
                          blurRadius: _css(24),
                        ),
                      ],
                    ),
                    child: Text(
                      'Log In',
                      style: _t(18, weight: FontWeight.w700, color: Colors.white),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              PNPressable(
                semanticLabel: 'Log in with Face ID',
                onTap: widget.onLogIn,
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: _line),
                  ),
                  child: Center(child: _svg(_faceId, 28, const Color(0xFF2A2E36), 1.5)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 36),
        _item(
          5,
          SizedBox(
            height: 16,
            child: Row(
              children: [
                const Expanded(
                  child: ColoredBox(color: _line, child: SizedBox(height: 1)),
                ),
                const SizedBox(width: 16),
                Text('OR', style: _t(13, color: const Color(0xFF8A8F99), line: 16)),
                const SizedBox(width: 16),
                const Expanded(
                  child: ColoredBox(color: _line, child: SizedBox(height: 1)),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),
        _item(
          6,
          Text.rich(
            TextSpan(
              text: 'New to ${Brand.app}? ',
              children: [
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: _link('Register', 16, widget.onCreate),
                ),
              ],
            ),
            textAlign: TextAlign.center,
            style: _t(16, weight: FontWeight.w500, line: 19),
          ),
        ),
      ],
    ),
  );

  /// A bold blue link, underlined 1px thick and 3px under the baseline as in CSS: Flutter draws the underline at
  /// the font's own spot (just under the baseline), so it's drawn on a see-through copy, shifted down.
  Widget _link(String text, double size, VoidCallback onTap) {
    final style = _t(size, weight: FontWeight.w700, color: _blue, line: (size * 1.2).roundToDouble());
    return PNPressable(
      semanticLabel: text,
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Text(text, style: style),
          Positioned.fill(
            child: Transform.translate(
              offset: const Offset(0, 2.7),
              child: ExcludeSemantics(
                child: Text(
                  text,
                  style: style.copyWith(
                    color: const Color(0x00000000),
                    decoration: TextDecoration.underline,
                    decorationColor: _blue,
                    decorationThickness: 1 / (.025 * size), // Urbanist's underline is .025em thick
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A text field: 56px including its 1px border, which turns blue with a soft ring while typing.
class _Field extends StatefulWidget {
  const _Field({required this.hint, required this.autofill, this.obscure = false, this.trailing});
  final String hint;
  final String autofill;
  final bool obscure;
  final Widget? trailing;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  bool _focus = false;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onFocusChange: (f) => setState(() => _focus = f),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 56,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _focus ? _blue : _line),
        boxShadow: [BoxShadow(color: _focus ? const Color(0x1F1461B0) : const Color(0x001461B0), spreadRadius: 3)],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              obscureText: widget.obscure,
              autofillHints: [widget.autofill],
              cursorColor: _blue,
              keyboardAppearance: Brightness.light,
              style: _t(16, weight: FontWeight.w500),
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: _t(16, weight: FontWeight.w500, color: _muted),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isCollapsed: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              ),
            ),
          ),
          ?widget.trailing,
        ],
      ),
    ),
  );
}

/// A painter that draws from its size alone.
class _Draw extends CustomPainter {
  const _Draw(this.draw);
  final void Function(Canvas canvas, Size size) draw;

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);

  @override
  bool shouldRepaint(_Draw old) => false;
}

/// Version 1's screen: a blue bloom up and to the left over a 170deg navy gradient.
void _landBg(Canvas canvas, Size s) {
  final r = Offset.zero & s;
  canvas.drawRect(
    r,
    Paint()
      ..shader = _angled(s, 170, const [Color(0xFF0F4A9A), Color(0xFF0A3478), Color(0xFF051A47)], const [0, .5, 1]),
  );
  canvas.drawRect(
    r,
    Paint()
      ..shader = _ellipse(
        Offset(s.width * .35, s.height * .26),
        s.width * .6,
        s.height * .34,
        const [Color.fromRGBO(46, 139, 212, .55), Color.fromRGBO(46, 139, 212, 0)],
        const [0, .7],
      ),
  );
}

/// The login page's faint blue glow, down from the top centre.
void _glow(Canvas canvas, Size s) => canvas.drawRect(
  Offset.zero & s,
  Paint()..shader = _ellipse(Offset(s.width / 2, 0), s.width * 1.3, s.height, _puff(.16, 61, 149, 219), _tenths),
);

void _wash(Canvas canvas, Size s) => canvas.drawRect(
  Offset.zero & s,
  Paint()
    ..shader = _ellipse(
      Offset(s.width / 2, s.height * .55),
      s.width / 2,
      s.height / 2,
      const [Color.fromRGBO(46, 139, 255, .42), Color.fromRGBO(46, 139, 255, 0)],
      const [0, .7],
    ),
);

/// The sheet under the landing: carries on from its bottom colour and turns sky blue, so it fades off the white
/// page as clean blue. Its edge fades out between 38 and 416px below the screen along a 174deg slope (the right
/// side leads a little); two faint bumps keep it from looking ruled.
void _tail(Canvas canvas, Size s) {
  final h = s.height - _tailLen, r = Offset.zero & s;
  canvas.saveLayer(r, Paint());
  canvas.drawRect(
    r,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(0, s.height),
        const [Color(0xFF041640), Color(0xFF041640), Color(0xFF0B3A85), Color(0xFF1F67B8), Color(0xFF3D95DB)],
        [0, h / s.height, (h + 136) / s.height, (h + 276) / s.height, (h + 416) / s.height],
      ),
  );
  canvas.saveLayer(r, Paint()..blendMode = BlendMode.dstIn);
  const d = Offset(.104528, .994522); // along 174deg, a point's place on the gradient line is d · p
  canvas.drawRect(
    r,
    Paint()
      ..shader = ui.Gradient.linear(
        d * (h + 38),
        d * (h + 416),
        [for (var i = 0; i <= 12; i++) Color.fromRGBO(0, 0, 0, 1 - _smooth(i / 12))],
        [for (var i = 0; i <= 12; i++) i / 12],
      ),
  );
  canvas.drawRect(r, Paint()..shader = _ellipse(Offset(s.width * .3, h + 276), 300, 180, _puff(.45), _tenths));
  canvas.drawRect(r, Paint()..shader = _ellipse(Offset(s.width * .76, h + 201), 240, 150, _puff(.3), _tenths));
  canvas.restore();
  canvas.restore();
}

/// Light rising off the pillar's top edge, breathing: an even sheet of light plus a brighter centre and a flare on
/// the rim, blurred, brightened, its ends softened, screened over the pillar.
class _Beam extends CustomPainter {
  _Beam(this.t, {required this.still}) : super(repaint: t);
  final Animation<double> t;
  final bool still;

  @override
  void paint(Canvas canvas, Size s) {
    // keyframes: dim and low at 0% and 100%, bright and tall at 50%, ease-in-out each way
    final v = t.value, p = Curves.easeInOut.transform(v < .5 ? v * 2 : 2 - v * 2);
    final r = Offset.zero & s;
    canvas.save();
    canvas.translate(0, s.height);
    canvas.scale(1, still ? 1 : .82 + .26 * p); // from its bottom
    canvas.translate(0, -s.height);
    canvas.clipRect(r); // the mask covers the box only, so the blur's spill above and below is cut, as in CSS
    // opacity .45 × 1.5 ↔ 1.5, capped at 1
    canvas.saveLayer(
      r,
      Paint()
        ..blendMode = BlendMode.screen
        ..color = Color.fromRGBO(0, 0, 0, still ? 1 : .675 + .325 * p),
    );
    canvas.saveLayer(
      r,
      Paint()
        ..imageFilter = ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6, tileMode: TileMode.decal)
        ..colorFilter = const ColorFilter.matrix(_bright),
    );
    canvas.drawRect(
      r,
      Paint()
        ..shader = ui.Gradient.linear(
          r.bottomLeft,
          r.topLeft,
          const [Color.fromRGBO(150, 205, 255, .5), Color.fromRGBO(46, 139, 255, .22), Color.fromRGBO(46, 139, 255, 0)],
          const [0, .4, .85],
        ),
    );
    canvas.drawRect(
      r,
      Paint()
        ..shader = _ellipse(
          r.bottomCenter,
          s.width * .45,
          s.height * .9,
          const [Color.fromRGBO(170, 215, 255, .45), Color.fromRGBO(170, 215, 255, 0)],
          const [0, .8],
        ),
    );
    // the flare on the rim: 18px tall, with its own blur and pulse (opacity .6 ↔ 1, scaleX .94 ↔ 1.02)
    final f = Rect.fromLTWH(0, s.height - 18, s.width, 18);
    canvas.save();
    canvas.translate(f.center.dx, 0);
    canvas.scale(still ? 1 : .94 + .08 * p, 1);
    canvas.translate(-f.center.dx, 0);
    canvas.saveLayer(
      f.inflate(12),
      Paint()
        ..imageFilter = ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3, tileMode: TileMode.decal)
        ..color = Color.fromRGBO(0, 0, 0, still ? 1 : .6 + .4 * p),
    );
    canvas.drawOval(
      f,
      Paint()
        ..shader = _ellipse(
          f.center,
          f.width / 2,
          f.height / 2,
          const [
            Color.fromRGBO(220, 240, 255, .95),
            Color.fromRGBO(150, 205, 255, .75),
            Color.fromRGBO(150, 205, 255, 0),
          ],
          const [0, .6, 1],
        ),
    );
    canvas.restore();
    canvas.restore();
    canvas.restore(); // blur + brightness
    canvas.drawRect(
      r,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ui.Gradient.linear(
          r.centerLeft,
          r.centerRight,
          const [Color(0x00000000), Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
          const [0, .07, .93, 1],
        ),
    );
    canvas.restore(); // screen + opacity
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Beam old) => old.still != still || old.t != t;
}

/// The see-through Log in button's shadow, outside it only (as CSS draws box-shadow), so it can't darken the glass.
class _OuterShadow extends CustomPainter {
  const _OuterShadow();

  @override
  void paint(Canvas canvas, Size s) {
    final rr = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(27));
    canvas.save();
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect((Offset.zero & s).inflate(60))
        ..addRRect(rr),
    );
    canvas.drawRRect(
      rr.shift(const Offset(0, 10)),
      Paint()
        ..color = const Color.fromRGBO(2, 10, 40, .4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13), // 26px
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OuterShadow old) => false;
}

/// "NCC Account": the bank's short name without "Bank".
final _nccAccount = '${kBrandBankShort.replaceAll(' Bank', '')} Account';
