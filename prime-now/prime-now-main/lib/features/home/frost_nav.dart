import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hugeicons/hugeicons.dart';

import '../addmoney/frost/frost_add_data.dart';
import '../addmoney/frost/frost_add_widgets.dart';
import '../transfer/frost/frost_transfer_money.dart' show fmtTaka;
import '../../design_system/design_system.dart';

/// The dark Home's bottom navigation (Figma "Build" 270:29020 closed,
/// 270:29047 open).
///
/// Closed: a floating navy pill with Home (active, a blue pill with its
/// label), Scan & Pay and More.
///
/// Open (More): the pill grows into a dark panel showing the chosen
/// service; Home and Scan become round buttons, More turns blue and a Search
/// bubble flows out of it. Above the buttons a wheel of glass service icons
/// fans out along an arc, in a soft dark frosted shape that hugs the icons.
/// Drag the wheel sideways (or tap an icon) to turn it; the icon in the
/// middle is the service the panel shows. The page behind blurs.
class FrostNav extends StatefulWidget {
  const FrostNav({super.key, required this.onTap, this.controller, this.scanActive = false});

  /// Taps on things that don't navigate yet.
  final ValueChanged<String> onTap;

  /// Lets the page behind open the services panel on a chosen service.
  final FrostNavController? controller;

  /// The Scan tab is showing: the blue active pill sits on Scan, not Home.
  final bool scanActive;

  @override
  State<FrostNav> createState() => _FrostNavState();
}

/// Opens the [FrostNav] services panel from outside (the Home cards): the
/// card's service is turned to the middle of the wheel and the panel opens
/// the same way More opens it.
class FrostNavController {
  _FrostNavState? _state;

  /// Opens the panel on the service called [name] (a name in [frostServices]);
  /// any other name, like "More", opens it on the service already in the middle.
  void openService(String name) => _state?._openOn(name);
}

/// One service on the wheel. Demo list until the services are decided; it
/// repeats icons on purpose to show a wheel longer than the screen.
class FrostService {
  const FrostService(this.name, this.icon, {this.bleed = const Rect.fromLTWH(0, 0, 48, 48)});

  final String name;

  /// A glass icon in assets/home_frost (its 48pt frame, exported at 2–3×).
  final String icon;

  /// Where the icon's glow reaches past its 48pt frame (Figma render bounds).
  final Rect bleed;
}

const _topup = Rect.fromLTWH(-10.95, -6.5, 66.14, 62.61);
const _pay = Rect.fromLTWH(-5.15, -6.44, 54.45, 55.57);
const _more = Rect.fromLTWH(-2.17, -.69, 50.17, 48.69);

const frostServices = [
  FrostService('Card payment', 'ic_card_payment.png'),
  FrostService('Payments', 'ic_payments.png', bleed: _pay),
  FrostService('Fund Transfer', 'ic_transfer.png'),
  FrostService('Top up', 'ic_topup.png', bleed: _topup),
  FrostService('Tracker', 'ic_more.png', bleed: _more),
  FrostService('Bill pay', 'ic_payments.png', bleed: _pay),
  FrostService('Add money', 'ic_topup.png', bleed: _topup),
  FrostService('Cards', 'ic_card_payment.png'),
];

// ── Figma values ────────────────────────────────────────────────────────────

const _blue = Color(0xFF9DB8FF); // active pill, More + Search
const _ink = Color(0xFF0A1440); // text and icons on blue
const _round = Color(0xFF2B2D35); // Home / Scan when open
const _pillFill = Color(0xB8121832); // #121832 at 72%
const _panelFill = Color(0xE6101114); // #101114 at 90%
const _rim = Color(0x21FFFFFF); // white 13%

/// Closed pill and open panel sizes.
const _pillW = 203.0, _pillH = 62.0, _pillR = 30.0;
const _panelW = 316.0, _panelH = 544.0, _panelR = 38.0;

/// The wheel: where an icon sits for its distance (in slots) from the
/// middle, measured off the Figma arc. Index = |slot|.
/// Five slots show at a time: the middle (60), its neighbours (48) and the
/// outer pair (40). Slot 3 is just past the edge, where an icon has blurred,
/// darkened and faded out, still inside the panel.
const _dx = [0.0, 67.5, 126.5, 158.0];
const _dy = [0.0, 12.0, 33.0, 52.0]; // down from the middle icon
const _size = [60.0, 48.0, 40.0, 34.0];
// The colour icon inside each glass circle, in proportion (28 in 60).
const _glyph = [28.0, 22.4, 18.67, 15.87];
const _tilt = [0.0, 30.0, 45.0, 55.0]; // degrees, away from the middle
const _fade = [1.0, 1.0, 1.0, 0.0];

/// The middle icon's centre is this far above the buttons' centre.
const _wheelRise = 106.0;

/// Sideways drag that turns the wheel by one slot.
const _slotDrag = 67.5;

double _lerpTable(List<double> t, double s) {
  final a = s.abs().clamp(0.0, t.length - 1.0);
  final i = a.floor().clamp(0, t.length - 2);
  return lerpDouble(t[i], t[i + 1], a - i)!;
}

class _FrostNavState extends State<FrostNav> with TickerProviderStateMixin {
  late final _open = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  late final _spin = AnimationController.unbounded(vsync: this, value: 2);

  /// 0 = Home is the active tab, 1 = Scan is.
  late final _tab = AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: widget.scanActive ? 1 : 0);
  int _selected = 2;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _spin.addListener(() {
      final i = _spin.value.round().clamp(0, frostServices.length - 1);
      if (i != _selected) {
        HapticFeedback.selectionClick();
        setState(() => _selected = i);
      }
    });
  }

  @override
  void didUpdateWidget(FrostNav old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._state = null;
      widget.controller?._state = this;
    }
    if (old.scanActive != widget.scanActive) {
      _tab.animateTo(widget.scanActive ? 1 : 0, curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    _open.dispose();
    _spin.dispose();
    _tab.dispose();
    super.dispose();
  }

  bool get _isOpen => _open.status == AnimationStatus.forward || _open.status == AnimationStatus.completed;

  void _toggle() {
    HapticFeedback.lightImpact();
    if (_isOpen) {
      _open.animateBack(0, duration: const Duration(milliseconds: 360), curve: Curves.easeInCubic);
    } else {
      _open.animateTo(1, curve: Curves.linear);
    }
  }

  void _close() {
    if (_isOpen) _toggle();
  }

  /// A Home card was tapped: turn its service to the middle and open the panel.
  void _openOn(String name) {
    final i = frostServices.indexWhere((x) => x.name.toLowerCase() == name.toLowerCase());
    if (i >= 0) {
      _spin.stop();
      _spin.value = i.toDouble();
      setState(() => _selected = i);
    }
    if (!_isOpen) _toggle();
  }

  void _spinTo(double target) {
    final t = target.roundToDouble().clamp(0.0, frostServices.length - 1.0);
    _spin.animateWith(
      SpringSimulation(const SpringDescription(mass: 1, stiffness: 220, damping: 26), _spin.value, t, _spin.velocity),
    );
  }

  void _openSearch() {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: const Duration(milliseconds: 280),
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (context, a, _) => FadeTransition(
          opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
          child: const FrostSearchScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final cx = size.width / 2;
        // The pill sits low, just above the home indicator.
        final pillBottom = size.height - math.max(mq.padding.bottom - 16, 10.0);
        final b = pillBottom - 5; // the buttons' bottom edge, same open or closed
        final geo = _NavGeometry(cx: cx, buttonsBottom: b);

        return AnimatedBuilder(
          animation: Listenable.merge([_open, _spin, _tab]),
          builder: (context, _) {
            final v = _open.value;
            // Phases of the open animation (reversed on close).
            final morph = Curves.easeOutCubic.transform(_interval(v, 0, .7));
            final content = Curves.easeOut.transform(_interval(v, .35, 1));
            final dim = Curves.easeOut.transform(_interval(v, 0, .6));
            final open = v > 0;

            final shell = Rect.lerp(geo.pill, geo.panel, morph)!;
            final radius = lerpDouble(_pillR, _panelR, morph)!;

            return Stack(
              children: [
                // A dark, blurred fade from the screen's bottom edge up to
                // the middle of the pill, so content scrolling under the
                // nav goes quiet (like an iOS tab bar).
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: size.height - (pillBottom - _pillH / 2),
                  child: const IgnorePointer(child: _BottomFade()),
                ),
                // The page blurs and dims behind the open panel.
                if (open)
                  Positioned.fill(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _close,
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 14 * dim, sigmaY: 14 * dim),
                        child: ColoredBox(color: Colors.black.withValues(alpha: .35 * dim)),
                      ),
                    ),
                  ),
                // The shell: the pill growing into the panel.
                Positioned.fromRect(
                  rect: shell,
                  child: _Shell(
                    radius: radius,
                    fill: Color.lerp(_pillFill, _panelFill, morph)!,
                    child: open
                        ? Opacity(
                            opacity: content,
                            child: OverflowBox(
                              alignment: Alignment.bottomCenter,
                              minWidth: _panelW,
                              maxWidth: _panelW,
                              minHeight: _panelH,
                              maxHeight: _panelH,
                              child: _PanelBody(title: frostServices[_selected].name, onTap: widget.onTap),
                            ),
                          )
                        : null,
                  ),
                ),
                // The frosted, scalloped shape hugging the wheel and buttons:
                // what's under it (the favourites) blurs (Figma background
                // blur 30), then the soft dark fill and the rim go on top.
                if (open)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ClipPath(
                        clipper: _HaloClip(geo),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 15 * content, sigmaY: 15 * content),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                if (open)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _HaloPainter(geo: geo, reveal: content),
                      ),
                    ),
                  ),
                // The wheel stays inside the panel, its far edges melting
                // away.
                if (open)
                  Positioned.fromRect(
                    rect: geo.panel,
                    child: IgnorePointer(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(_panelR),
                        child: ShaderMask(
                          blendMode: BlendMode.dstIn,
                          shaderCallback: const LinearGradient(
                            colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
                            stops: [0, .05, .95, 1],
                          ).createShader,
                          child: Stack(children: _wheel(geo, v, geo.panel.topLeft)),
                        ),
                      ),
                    ),
                  ),
                if (open)
                  // Drag anywhere along the arc to turn the wheel.
                  Positioned(
                    left: geo.panel.left,
                    width: geo.panel.width,
                    top: geo.wheelCenter.dy - 50,
                    height: 110,
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onHorizontalDragStart: (_) => _spin.stop(),
                      onHorizontalDragUpdate: (d) =>
                          _spin.value = (_spin.value - d.delta.dx / _slotDrag).clamp(-.4, frostServices.length - .6),
                      onHorizontalDragEnd: (d) =>
                          _spinTo(_spin.value - d.velocity.pixelsPerSecond.dx / _slotDrag * .18),
                      onTapUp: (d) => _tapWheel(geo, d.localPosition + Offset(geo.panel.left, geo.wheelCenter.dy - 50)),
                    ),
                  ),
                ..._buttons(geo, morph, content),
              ],
            );
          },
        );
      },
    );
  }

  static double _interval(double v, double a, double b) => ((v - a) / (b - a)).clamp(0.0, 1.0);

  /// Where service [i] sits on the arc for the wheel turned to [spin].
  Offset _slotCenter(_NavGeometry geo, int i, double spin) {
    final s = i - spin;
    return geo.wheelCenter + Offset(_lerpTable(_dx, s) * s.sign, _lerpTable(_dy, s));
  }

  void _tapWheel(_NavGeometry geo, Offset p) {
    var best = -1;
    var bestD = double.infinity;
    for (var i = 0; i < frostServices.length; i++) {
      final s = i - _spin.value;
      if (s.abs() > 2.4) continue;
      final d = (_slotCenter(geo, i, _spin.value) - p).distance;
      if (d < _lerpTable(_size, s) / 2 + 6 && d < bestD) {
        best = i;
        bestD = d;
      }
    }
    if (best < 0) return;
    if (best == _selected) {
      widget.onTap(frostServices[best].name);
    } else {
      HapticFeedback.selectionClick();
      _spinTo(best.toDouble());
    }
  }

  /// The wheel's icons, laid out relative to [origin] (the panel's corner).
  List<Widget> _wheel(_NavGeometry geo, double v, Offset origin) {
    final items = <Widget>[];
    // Draw the outer ones first so the middle sits on top.
    final order = List.generate(frostServices.length, (i) => i)
      ..sort((a, b) => (b - _spin.value).abs().compareTo((a - _spin.value).abs()));
    for (final i in order) {
      final s = i - _spin.value;
      if (s.abs() > 3) continue;
      // Each icon rises out of the More button in turn, middle first.
      final delay = (s.abs() * .08).clamp(0.0, .3);
      final t = Curves.easeOutBack.transform(_interval(v, .15 + delay, .75 + delay * .5));
      final home = _slotCenter(geo, i, _spin.value);
      final c = Offset.lerp(geo.moreOpen.center, home, t)! - origin;
      final d = _lerpTable(_size, s) * lerpDouble(.4, 1, t)!;
      final g = _lerpTable(_glyph, s) * lerpDouble(.4, 1, t)!;
      final tilt = _lerpTable(_tilt, s) * s.sign * math.pi / 180;
      final opacity = (_lerpTable(_fade, s) * _interval(v, .1 + delay, .45 + delay)).clamp(0.0, 1.0);
      // Past the outer slot an icon blurs and darkens as it fades, like
      // content going under the tab bar.
      final out = (s.abs() - 2).clamp(0.0, 1.0);
      Widget icon = Transform.rotate(
        angle: tilt,
        child: _GlassIcon(service: frostServices[i], glyph: g),
      );
      if (out > 0) {
        final k = 1 - .7 * out;
        icon = ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 5 * out, sigmaY: 5 * out),
          child: ColorFiltered(
            colorFilter: ColorFilter.matrix([k, 0, 0, 0, 0, 0, k, 0, 0, 0, 0, 0, k, 0, 0, 0, 0, 0, 1, 0]),
            child: icon,
          ),
        );
      }
      items.add(
        Positioned(
          left: c.dx - d / 2,
          top: c.dy - d / 2,
          width: d,
          height: d,
          child: IgnorePointer(
            child: Opacity(opacity: opacity, child: icon),
          ),
        ),
      );
    }
    return items;
  }

  List<Widget> _buttons(_NavGeometry geo, double m, double c) {
    final tab = _tab.value;
    final home = Rect.lerp(Rect.lerp(geo.homeClosed, geo.homeClosedIdle, tab), geo.homeOpen, m)!;
    final scan = Rect.lerp(Rect.lerp(geo.scanClosed, geo.scanClosedActive, tab), geo.scanOpen, m)!;
    final more = Rect.lerp(geo.moreClosed, geo.moreOpen, m)!;
    final search = Rect.lerp(geo.moreClosed, geo.searchOpen, m)!;
    final homeFill = Color.lerp(Color.lerp(_blue, _round.withValues(alpha: 0), tab), _round, m)!;
    final scanFill = Color.lerp(Color.lerp(_round.withValues(alpha: 0), _blue, tab), _round, m)!;
    // Icon and label ink while the tab is the active one (closed only).
    final scanInk = tab * (1 - m);

    return [
      // More + Search share one flowing blue surface.
      Positioned.fill(
        child: IgnorePointer(
          child: CustomPaint(
            painter: _FluidPainter(more: more, search: search, opacity: m),
          ),
        ),
      ),
      Positioned.fromRect(
        rect: home,
        child: _NavButton(
          fill: homeFill,
          semanticLabel: 'Home',
          onTap: () {
            // From the open panel too: switch to Home and close it in one tap.
            widget.onTap('Home');
            _close();
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _CrossIcon(from: 'nav_home_solid.svg', to: 'nav_home.svg', t: math.max(m, tab)),
              if (m < 1 && tab < 1)
                Flexible(
                  child: ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: (1 - m) * (1 - tab),
                      child: Opacity(
                        opacity: (1 - m) * (1 - tab),
                        child: Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text('Home', maxLines: 1, style: _label(_ink)),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      Positioned.fromRect(
        rect: scan,
        child: _NavButton(
          fill: scanFill,
          semanticLabel: 'Scan and pay',
          onTap: () {
            widget.onTap('Scan & Pay');
            _close();
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset(
                'assets/home_frost/nav_scan.svg',
                width: 22,
                height: 22,
                colorFilter: scanInk > 0 ? ColorFilter.mode(Color.lerp(Colors.white, _ink, scanInk)!, BlendMode.srcIn) : null,
              ),
              if (scanInk > 0)
                Flexible(
                  child: ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: scanInk,
                      child: Opacity(
                        opacity: scanInk,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text('Scan', maxLines: 1, style: _label(_ink)),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      if (m > 0)
        Positioned.fromRect(
          rect: search,
          child: _NavButton(
            semanticLabel: 'Search services',
            onTap: _openSearch,
            child: Center(
              child: Opacity(
                opacity: c,
                child: SvgPicture.asset('assets/home_frost/nav_search.svg', width: 22, height: 22),
              ),
            ),
          ),
        ),
      Positioned.fromRect(
        rect: more,
        child: _NavButton(
          semanticLabel: _isOpen ? 'Close services' : 'More services',
          onTap: _toggle,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _CrossIcon(from: 'nav_grid.svg', to: 'nav_grid_solid.svg', t: m),
              if (m > 0)
                Flexible(
                  child: ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: m,
                      child: Opacity(
                        opacity: m,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: Text('More', maxLines: 1, style: _label(_ink)),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ];
  }

  static TextStyle _label(Color c) => PNFrost.style(15, FontWeight.w600, color: c, tracking: -.1);
}

/// The fade under the nav: a blur that is full at the screen's bottom edge
/// and melts away toward the top (the blurred backdrop masked by a
/// gradient, so there is no hard line), under a gradient from the canvas at
/// 85% to clear.
class _BottomFade extends StatelessWidget {
  const _BottomFade();

  static const _mask = LinearGradient(
    begin: Alignment.bottomCenter,
    end: Alignment.topCenter,
    colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
    stops: [0, .35, 1],
  );

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: _mask.createShader,
        child: ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10, tileMode: TileMode.mirror),
            child: const SizedBox.expand(),
          ),
        ),
      ),
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Color(0xD9040716), Color(0x8C040716), Color(0x00040716)],
            stops: [0, .45, 1],
          ),
        ),
      ),
    ],
  );
}

/// Every rect the nav animates between, from the screen's centre line [cx]
/// and the buttons' bottom edge [buttonsBottom] (the same open or closed).
class _NavGeometry {
  _NavGeometry({required this.cx, required this.buttonsBottom});

  final double cx;
  final double buttonsBottom;

  double get _top => buttonsBottom - 52;
  double get _pillLeft => cx - _pillW / 2;
  double get _panelLeft => cx - _panelW / 2;

  Rect get pill => Rect.fromLTWH(_pillLeft, buttonsBottom + 5 - _pillH, _pillW, _pillH);
  Rect get panel => Rect.fromLTWH(_panelLeft, buttonsBottom + 19 - _panelH, _panelW, _panelH);

  Rect _btn(double left, double w) => Rect.fromLTWH(left, _top, w, 52);

  Rect get homeClosed => _btn(_pillLeft + 5, 97);
  Rect get scanClosed => _btn(_pillLeft + 102, 48);
  // Scan active: the wide pill moves to Scan and Home shrinks to an icon.
  Rect get homeClosedIdle => _btn(_pillLeft + 5, 48);
  Rect get scanClosedActive => _btn(_pillLeft + 53, 97);
  Rect get moreClosed => _btn(_pillLeft + 150, 48);
  Rect get homeOpen => _btn(_panelLeft + 28, 48);
  Rect get scanOpen => _btn(_panelLeft + 90, 48);
  Rect get moreOpen => _btn(_panelLeft + 152, 92);
  Rect get searchOpen => _btn(_panelLeft + 238, 52);

  Offset get wheelCenter => Offset(cx, _top + 26 - _wheelRise);
}

/// A Figma nav icon cross-fading from its closed look [from] to its open
/// look [to] as the panel opens ([t] 0 → 1).
class _CrossIcon extends StatelessWidget {
  const _CrossIcon({required this.from, required this.to, required this.t});

  final String from;
  final String to;
  final double t;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 22,
    child: Stack(
      children: [
        if (t < 1) Opacity(opacity: 1 - t, child: SvgPicture.asset('assets/home_frost/$from', width: 22, height: 22)),
        if (t > 0) Opacity(opacity: t, child: SvgPicture.asset('assets/home_frost/$to', width: 22, height: 22)),
      ],
    ),
  );
}

/// The pill / panel surface: navy glass, white rim, a 1pt top highlight and
/// a deep soft shadow (Figma).
class _Shell extends StatelessWidget {
  const _Shell({required this.radius, required this.fill, this.child});

  final double radius;
  final Color fill;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: br,
        boxShadow: const [BoxShadow(color: Color(0x8C000000), offset: Offset(0, 14), blurRadius: 34)],
      ),
      child: ClipRRect(
        borderRadius: br,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: br,
              border: Border.all(color: _rim),
            ),
            child: child ?? const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.child, required this.onTap, required this.semanticLabel, this.fill});

  final Widget child;
  final VoidCallback onTap;
  final String semanticLabel;
  final Color? fill;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: semanticLabel,
    child: DecoratedBox(
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(26)),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 13), child: child),
    ),
  );
}

/// The blue More pill and Search bubble as one liquid surface (Figma "Fluid
/// button surface", 138×52): a stadium on the left, the bubble's circle on
/// the right, and between them a neck pinched 8pt top and bottom. While the
/// panel opens the bubble slides out of the pill and the pinch deepens.
class _FluidPainter extends CustomPainter {
  const _FluidPainter({required this.more, required this.search, required this.opacity});

  final Rect more;
  final Rect search;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final paint = Paint()..color = _blue.withValues(alpha: opacity);
    final top = more.top, h = more.height, r = h / 2;
    final l = more.left;
    final c = search.center.dx; // the bubble's centre
    final neckL = c - 46; // where the pill's straight top meets the neck
    if (neckL < l + r) {
      // Early on the bubble is still inside the pill: one stadium.
      final p = Path()
        ..addRRect(RRect.fromLTRBR(l, top, math.max(more.right, search.right), top + h, Radius.circular(r)));
      canvas.drawPath(p, paint);
      return;
    }
    final d = 8 * opacity; // the pinch
    final p = Path()
      ..moveTo(l + r, top)
      ..lineTo(neckL, top)
      ..cubicTo(neckL + 11, top, neckL + 14, top + d, neckL + 23, top + d)
      ..cubicTo(neckL + 32, top + d, neckL + 35, top, c, top)
      ..arcToPoint(Offset(c, top + h), radius: Radius.circular(r))
      ..cubicTo(neckL + 35, top + h, neckL + 32, top + h - d, neckL + 23, top + h - d)
      ..cubicTo(neckL + 14, top + h - d, neckL + 11, top + h, neckL, top + h)
      ..lineTo(l + r, top + h)
      ..arcToPoint(Offset(l + r, top), radius: Radius.circular(r))
      ..close();
    canvas.drawPath(p, paint);
  }

  @override
  bool shouldRepaint(_FluidPainter old) => old.more != more || old.search != search || old.opacity != opacity;
}

/// The backdrop behind the wheel (Figma "Union", 314×196): a dome whose top
/// bulges over each icon slot (centre, neighbours, outer ones) and comes
/// down the sides, joined to a 96pt band behind the buttons. Its top is 46pt
/// above the middle icon's centre.
Path _haloShape(_NavGeometry geo) {
  final o = Offset(geo.cx - 157, geo.wheelCenter.dy - 46);
  // The right half, from the top centre (Figma "Subtract"); the left half is
  // its mirror image.
  Path half(double sx) {
    double x(double v) => o.dx + 157 + sx * v;
    double y(double v) => o.dy + v;
    return Path()
      ..moveTo(x(0), y(0))
      ..lineTo(x(.5084), y(0))
      ..cubicTo(x(12.9333), y(.0001), x(24.1989), y(4.9007), x(32.4307), y(12.8506))
      ..cubicTo(x(38.4483), y(18.6620), x(48.9374), y(20.6579), x(56.9105), y(17.9922))
      ..cubicTo(x(60.8962), y(16.6596), x(65.1669), y(15.9375), x(69.6084), y(15.9375))
      ..cubicTo(x(84.2922), y(15.9375), x(97.1074), y(23.8334), x(103.9353), y(35.5596))
      ..cubicTo(x(107.9763), y(42.4995), x(119.4701), y(47.9063), x(127.5783), y(47.9063))
      ..cubicTo(x(143.1625), y(47.9063), x(155.9171), y(59.8685), x(156.9347), y(75))
      ..cubicTo(x(156.9781), y(75.6455), x(157), y(76.2968), x(157), y(76.9531))
      ..lineTo(x(157), y(145))
      ..cubicTo(x(157), y(151.6274), x(151.5581), y(157), x(144.8452), y(157))
      ..lineTo(x(0), y(157))
      ..close();
  }

  final band = Path()..addRect(Rect.fromLTWH(o.dx, o.dy + 100, 314, 96));
  return Path.combine(PathOperation.union, Path.combine(PathOperation.union, half(1), half(-1)), band);
}

/// Clips the frost to the dome.
class _HaloClip extends CustomClipper<Path> {
  const _HaloClip(this.geo);

  final _NavGeometry geo;

  @override
  Path getClip(Size size) => _haloShape(geo);

  @override
  bool shouldReclip(_HaloClip old) => old.geo.panel != geo.panel;
}

/// The dome filled #0D0D0D at 70% and blurred soft (Figma layer blur 44),
/// and the arc: the top of a 340×184 ellipse whose rim runs through the
/// icons, dashed 3/5, white 16% fading out within its top 23%.
class _HaloPainter extends CustomPainter {
  const _HaloPainter({required this.geo, required this.reveal});

  final _NavGeometry geo;
  final double reveal;

  @override
  void paint(Canvas canvas, Size size) {
    if (reveal <= 0) return;
    final ring = Rect.fromLTWH(geo.cx - 170, geo.wheelCenter.dy + 3, 340, 184);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: .16 * reveal),
          const Color(0x00999999),
        ],
        stops: const [0, .2265],
      ).createShader(ring);
    // Only the top of the ring shows; dash just that part.
    for (final m in (Path()..addOval(ring)).computeMetrics()) {
      for (double t = 0; t < m.length; t += 8) {
        final seg = m.extractPath(t, math.min(t + 3, m.length));
        if (seg.getBounds().top > ring.top + 46) continue;
        canvas.drawPath(seg, paint);
      }
    }
    canvas.drawPath(
      _haloShape(geo),
      Paint()
        ..color = const Color(0xFF0D0D0D).withValues(alpha: .7 * reveal)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
    );
  }

  @override
  bool shouldRepaint(_HaloPainter old) => old.reveal != reveal || old.geo.panel != geo.panel;
}

/// A service on the wheel: a white 10% glass circle with the service's 3D
/// glass icon [glyph] pt across.
class _GlassIcon extends StatelessWidget {
  const _GlassIcon({required this.service, required this.glyph});

  final FrostService service;
  final double glyph;

  @override
  Widget build(BuildContext context) {
    // The exported icon is its 48pt frame with the glyph 28pt across.
    final k = glyph / 28;
    return DecoratedBox(
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x1AF6F6F6)),
      child: LayoutBuilder(
        builder: (context, box) {
          final c = box.biggest.center(Offset.zero);
          final frame = Rect.fromCenter(center: c, width: 48 * k, height: 48 * k);
          final b = service.bleed;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: frame.left + b.left * k,
                top: frame.top + b.top * k,
                width: b.width * k,
                height: b.height * k,
                child: Image.asset('assets/home_frost/${service.icon}', fit: BoxFit.fill),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── Panel ───────────────────────────────────────────────────────────────────

/// What the open panel shows for the chosen service. Every service shows
/// the Fund Transfer layout for now; the real per-service content comes
/// later.
class _PanelBody extends StatelessWidget {
  const _PanelBody({required this.title, required this.onTap});

  final String title;
  final ValueChanged<String> onTap;

  static const _optionInk = Color(0xFFE8ECF8);

  @override
  Widget build(BuildContext context) {
    Widget option(List<List<dynamic>> icon, String label) => Expanded(
      child: PNPressable(
        onTap: () => onTap(label),
        semanticLabel: label,
        child: Container(
          height: 88,
          decoration: BoxDecoration(color: const Color(0xFF28292A), borderRadius: BorderRadius.circular(14)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              HugeIcon(icon: icon, size: 22, color: _optionInk),
              const SizedBox(height: 8),
              Text(label, maxLines: 1, style: PNFrost.style(13.5, FontWeight.w600, color: _optionInk)),
            ],
          ),
        ),
      ),
    );

    Widget pill(List<List<dynamic>> icon, String label, {double h = 40, double r = 19, Widget? lead}) => PNPressable(
      onTap: () => onTap(label),
      semanticLabel: label,
      child: Container(
        height: h,
        padding: EdgeInsets.only(left: lead == null ? 14 : 4, right: 12),
        decoration: BoxDecoration(
          color: const Color(0x0FFFFFFF),
          borderRadius: BorderRadius.circular(r),
          border: Border.all(color: const Color(0x1AFFFFFF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            lead ?? HugeIcon(icon: icon, size: 16, color: const Color(0xE0FFFFFF)),
            const SizedBox(width: 6),
            Text(label, style: PNFrost.style(12.5, FontWeight.w600, color: const Color(0xE0FFFFFF))),
            if (lead != null) ...[
              const SizedBox(width: 6),
              HugeIcon(icon: icon, size: 13, color: const Color(0x99FFFFFF)),
            ],
          ],
        ),
      ),
    );

    Widget avatar(String name, Color c) => Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      child: Text(name[0], style: PNFrost.style(11, FontWeight.w700)),
    );

    // A soft light behind the content (Figma 338×416): #262626 at the bottom
    // fading to clear blue at the top, at 60%.
    const glow = Positioned(
      left: -11,
      top: 53,
      width: 338,
      height: 416,
      child: IgnorePointer(
        child: Opacity(
          opacity: .6,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Color(0xFF262626), Color(0xFF262626), Color(0x00515D99)],
                stops: [0, .35, 1],
              ),
            ),
          ),
        ),
      ),
    );

    return Stack(clipBehavior: Clip.none, children: [glow, _content(option, pill, avatar)]);
  }

  /// The Add money service: the saved cards, Add card / History and the quick
  /// amounts. Taps send "addmoney:…" keys that Home routes into the flow.
  List<Widget> _addMoney(
    ValueChanged<String> onTap,
    Widget Function(List<List<dynamic>>, String, {double h, double r, Widget? lead}) pill,
  ) {
    Widget option(Widget lead, String label, String key) => Expanded(
      child: PNPressable(
        onTap: () => onTap(key),
        semanticLabel: label,
        child: Container(
          height: 88,
          decoration: BoxDecoration(color: const Color(0xFF28292A), borderRadius: BorderRadius.circular(14)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(height: 28, child: Center(child: lead)),
              const SizedBox(height: 6),
              Text(label, maxLines: 1, style: PNFrost.style(13.5, FontWeight.w600, color: _optionInk)),
            ],
          ),
        ),
      ),
    );
    Widget icon(List<List<dynamic>> i) => HugeIcon(icon: i, size: 22, color: _optionInk);
    final visa = frostSavedCards[0], master = frostSavedCards[1];
    return [
      const SizedBox(height: 5),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: Container(
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(color: const Color(0xFF1F1F20), borderRadius: BorderRadius.circular(22)),
          child: Column(
            children: [
              Row(
                children: [
                  option(FrostCardBadge(visa), visa.shortLabel, 'addmoney:card:${visa.no}'),
                  const SizedBox(width: 8),
                  option(FrostCardBadge(master), master.shortLabel, 'addmoney:card:${master.no}'),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  option(icon(HugeIcons.strokeRoundedCreditCard), 'Saved cards', 'addmoney:cards'),
                  const SizedBox(width: 8),
                  option(icon(HugeIcons.strokeRoundedAdd01), 'Add card', 'addmoney:add'),
                ],
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: Row(children: [pill(HugeIcons.strokeRoundedClock01, 'History')]),
      ),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Text('Quick amounts', style: PNFrost.style(12, FontWeight.w400, color: const Color(0x80FFFFFF))),
      ),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final v in frostPanelQuick)
              PNPressable(
                onTap: () => onTap('addmoney:amount:$v'),
                semanticLabel: 'Add ৳${fmtTaka(v)}',
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0x0FFFFFFF),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0x1AFFFFFF)),
                  ),
                  child: Text(
                    '৳${fmtTaka(v)}',
                    style: PNFrost.style(12.5, FontWeight.w600, color: const Color(0xE0FFFFFF)),
                  ),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  Widget _content(
    Widget Function(List<List<dynamic>>, String) option,
    Widget Function(List<List<dynamic>>, String, {double h, double r, Widget? lead}) pill,
    Widget Function(String, Color) avatar,
  ) {
    const people = [
      ('Sonia', Color(0xFF8E5BD8)),
      ('Minhaz', Color(0xFF2F8F7A)),
      ('Sarah', Color(0xFFC8574F)),
      ('Emily', Color(0xFF3E6FD8)),
      ('Savings', Color(0xFF2F7F5F)),
      ('Rafi', Color(0xFFB8743A)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 46,
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 27,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Text(
                    title,
                    key: ValueKey(title),
                    textAlign: TextAlign.center,
                    style: PNFrost.style(16, FontWeight.w600),
                  ),
                ),
              ),
              Positioned(
                right: 22,
                top: 26,
                child: PNPressable(
                  onTap: () => onTap('Filter'),
                  semanticLabel: 'Filter',
                  child: const HugeIcon(icon: HugeIcons.strokeRoundedFilterHorizontal, size: 20, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
        // Everything under the title scrolls inside the panel: it slides up
        // from under the wheel and is cut off sharply 16pt below the title.
        const SizedBox(height: 16),
        Expanded(
          child: ClipRect(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              // Room to bring the last row up past the wheel and buttons.
              padding: const EdgeInsets.only(bottom: 210),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: title == 'Add money'
                    ? _addMoney(onTap, pill)
                    : [
                        const SizedBox(height: 5), // 21 below the header in all
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 13),
                          child: Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1F1F20),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    option(HugeIcons.strokeRoundedArrowDataTransferHorizontal, 'Own accounts'),
                                    const SizedBox(width: 8),
                                    option(HugeIcons.strokeRoundedBank, 'My bank accounts'),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    option(HugeIcons.strokeRoundedBuilding03, 'Other banks'),
                                    const SizedBox(width: 8),
                                    option(HugeIcons.strokeRoundedWallet02, 'MFS wallets'),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 13),
                          child: Row(
                            children: [
                              pill(HugeIcons.strokeRoundedClock01, 'History'),
                              const SizedBox(width: 8),
                              pill(HugeIcons.strokeRoundedCalendar03, 'Scheduled transfers'),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Favourites',
                                  style: PNFrost.style(12, FontWeight.w400, color: const Color(0x80FFFFFF)),
                                ),
                              ),
                              PNPressable(
                                onTap: () => onTap('See all favourites'),
                                semanticLabel: 'See all favourites',
                                child: Text('See all', style: PNFrost.style(12, FontWeight.w600, color: _blue)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final (name, c) in people)
                                pill(HugeIcons.strokeRoundedArrowRight01, name, h: 34, r: 16, lead: avatar(name, c)),
                              pill(HugeIcons.strokeRoundedAdd01, 'Add', h: 34, r: 16),
                            ],
                          ),
                        ),
                      ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ── Search ──────────────────────────────────────────────────────────────────

/// Full-screen service search, opened from the Search bubble.
class FrostSearchScreen extends StatefulWidget {
  const FrostSearchScreen({super.key});

  @override
  State<FrostSearchScreen> createState() => _FrostSearchScreenState();
}

class _FrostSearchScreenState extends State<FrostSearchScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final found = frostServices
        .where((s) => s.name.toLowerCase().contains(_query.toLowerCase()))
        .fold<Map<String, FrostService>>({}, (m, s) => m..putIfAbsent(s.name, () => s))
        .values
        .toList();
    return Scaffold(
      backgroundColor: PNFrost.canvas.withValues(alpha: .96),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: const Color(0x0FFFFFFF),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const Color(0x1AFFFFFF)),
                      ),
                      child: Row(
                        children: [
                          const HugeIcon(icon: HugeIcons.strokeRoundedSearch01, size: 20, color: Color(0x99FFFFFF)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              autofocus: true,
                              onChanged: (q) => setState(() => _query = q),
                              cursorColor: _blue,
                              style: PNFrost.style(15, FontWeight.w500),
                              decoration: InputDecoration(
                                isCollapsed: true,
                                border: InputBorder.none,
                                hintText: 'Search services',
                                hintStyle: PNFrost.style(15, FontWeight.w500, color: const Color(0x66FFFFFF)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  PNPressable(
                    onTap: () => Navigator.of(context).pop(),
                    semanticLabel: 'Close search',
                    child: Text('Cancel', style: PNFrost.style(15, FontWeight.w600, color: _blue)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                children: [
                  for (final s in found)
                    PNPressable(
                      onTap: () => Navigator.of(context).pop(),
                      semanticLabel: s.name,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            SizedBox.square(dimension: 44, child: _GlassIcon(service: s, glyph: 22)),
                            const SizedBox(width: 12),
                            Text(s.name, style: PNFrost.style(15, FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
