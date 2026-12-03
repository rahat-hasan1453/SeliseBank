import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../design_system/design_system.dart';

/// The two My Cards looks, picked from the section's Edit button.
enum FrostCardStyle {
  wallet('Wallet', 'Cards in a frosted pocket'),
  tilted('Tilted cards', 'Swipe tilted cards');

  const FrostCardStyle(this.label, this.hint);
  final String label;
  final String hint;
}

/// One card in the tilted look.
class _Tilt {
  const _Tilt({required this.tag, required this.number, required this.glowA, required this.glowB, this.amount});

  final String tag;
  final String number;
  final Color glowA; // radial at the top-left third
  final Color glowB; // radial at the right edge
  final double? amount; // null: the account balance
}

/// The card colours (glow A, glow B): Home's Debit and Credit cards, then a
/// third design a replacement card can take.
const frostCardLooks = [
  (Color(0xFF7A5CE0), Color(0xFF2A8C8C)), // Aurora: Home's Debit card
  (Color(0xFFA8445F), Color(0xFF5A1A2C)), // Ruby: Home's Credit card
  (Color(0xFFC08A3E), Color(0xFF5C3A12)), // Gold
];

final _cards = [
  _Tilt(tag: 'Debit card', number: 'VISA 0989', glowA: frostCardLooks[0].$1, glowB: frostCardLooks[0].$2),
  _Tilt(
    tag: 'Credit card',
    number: 'VISA 5678',
    glowA: frostCardLooks[1].$1,
    glowB: frostCardLooks[1].$2,
    amount: 150000,
  ),
];

/// The tilted cards' art, flat and at any [width]: the dark surface, both
/// glows, the sheen and the white rim, with [child] laid on top. Card details
/// and the Block flow use it, so every screen shows Home's cards.
class FrostCardArt extends StatelessWidget {
  const FrostCardArt({super.key, required this.look, required this.width, this.child});

  /// Index into [frostCardLooks].
  final int look;
  final double width;
  final Widget? child;

  /// Width / height (Figma's 322×204).
  static const ratio = _cardW / _cardH;

  @override
  Widget build(BuildContext context) {
    final k = width / _cardW;
    final br = BorderRadius.circular(26 * k);
    final (a, b) = frostCardLooks[look];
    return SizedBox(
      width: width,
      height: width / ratio,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: br,
              child: FittedBox(
                fit: BoxFit.fill,
                child: SizedBox(
                  width: _cardW,
                  height: _cardH,
                  child: CustomPaint(painter: _Surface(a, b)),
                ),
              ),
            ),
          ),
          if (child != null) Positioned.fill(child: child!),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: br,
                  border: Border.all(color: const Color(0xBFFFFFFF), width: math.max(.6, 1.2 * k)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Figma frame 374:6355 is 402 wide. Its 55pt of empty space above the
// cards is dropped here, so every top below is Figma's minus 55.
const _frameW = 402.0;
const _cardW = 322.0, _cardH = 204.0;
const _bboxW = 355.663, _bboxH = 234.559; // the tilted card's bounds
const _cardLeft = 22 + (_bboxW - _cardW) / 2; // the front card, untilted
const _cardTop = (_bboxH - _cardH) / 2;
const _pitch = 364.0 - 22; // the next card sits 342 to the right
const _drop = 89.0 - 55; // and 34 lower
const _tileTop = 157.0 - 55;

/// rotate(6deg) skewX(16deg) scaleY(.96) (Figma's tilt, around the centre).
final _tilt = Matrix4.rotationZ(6 * math.pi / 180)
  ..multiply(Matrix4.skewX(16 * math.pi / 180))
  ..multiply(Matrix4.diagonal3Values(1, .96, 1));

/// Figma "My Cards – tilted cards (concept)" (374:6355): tilted cards behind
/// a frosted balance tile with four actions and page dots. Swipe the cards
/// to move between them.
class FrostTiltedCards extends StatefulWidget {
  const FrostTiltedCards({
    super.key,
    required this.balance,
    required this.hidden,
    required this.onToggleHidden,
    required this.onOpen,
    required this.onInsights,
    required this.onEdit,
  });

  final double balance;
  final bool hidden;
  final VoidCallback onToggleHidden;

  /// Opens Card details on the card that was tapped (0 Debit, 1 Credit).
  final ValueChanged<int> onOpen;

  /// Card insights on the card in front (its index).
  final ValueChanged<int> onInsights;
  final VoidCallback onEdit;

  @override
  State<FrostTiltedCards> createState() => _FrostTiltedCardsState();
}

class _FrostTiltedCardsState extends State<FrostTiltedCards> {
  PageController? _pc;
  double _viewport = 0;

  @override
  void dispose() {
    _pc?.dispose();
    super.dispose();
  }

  /// A page is one card pitch (342pt) of drag, whatever the screen width.
  PageController _controller(double w) {
    if (_pc == null || _viewport != w) {
      final page = _pc != null && _pc!.hasClients ? _pc!.page!.round() : 0;
      _pc?.dispose();
      _pc = PageController(viewportFraction: _pitch / w, initialPage: page);
      _viewport = w;
    }
    return _pc!;
  }

  double get _page {
    final pc = _pc;
    if (pc == null || !pc.hasClients || !pc.position.haveDimensions) return 0;
    return pc.page ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final pc = _controller(w);
        final x = (w - _frameW) / 2;
        return SizedBox(
          height: _tileTop + 198,
          child: AnimatedBuilder(
            animation: pc,
            builder: (context, _) {
              final p = _page;
              final cur = p.round().clamp(0, _cards.length - 1);
              // The farthest card paints first.
              final order = List.generate(_cards.length, (i) => i)
                ..sort((a, b) => (b - p).abs().compareTo((a - p).abs()));
              final cards = Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final i in order)
                    Positioned(
                      left: x + _cardLeft + _pitch * (i - p),
                      top: _cardTop + _drop * (i - p).abs().clamp(0.0, 1.0),
                      width: _cardW,
                      height: _cardH,
                      child: Opacity(
                        opacity: 1 - .2 * (i - p).abs().clamp(0.0, 1.0),
                        child: Transform(
                          alignment: Alignment.center,
                          transform: _tilt,
                          child: _Card(card: _cards[i]),
                        ),
                      ),
                    ),
                ],
              );
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: ClipRect(clipper: const _Band(-1000, _tileTop), child: cards),
                  ),
                  // The tile's frost: the same cards blurred, only under the
                  // tile. No backdrop, so its edges melt into the page.
                  Positioned.fill(
                    child: ClipRect(
                      clipper: const _Band(_tileTop, 1000),
                      child: ExcludeSemantics(
                        child: ImageFiltered(
                          imageFilter: ui.ImageFilter.blur(sigmaX: 11, sigmaY: 11, tileMode: TileMode.decal),
                          child: cards,
                        ),
                      ),
                    ),
                  ),
                  // The swipe area: the cards above the tile.
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: _tileTop,
                    child: Semantics(
                      label: 'Cards, ${_cards[cur].tag}',
                      child: PageView.builder(
                        controller: pc,
                        itemCount: _cards.length,
                        // A tap on a card opens its details.
                        itemBuilder: (_, i) => GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => widget.onOpen(i),
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ),
                  Positioned(left: 0, right: 0, top: _tileTop, child: _tile(cur)),
                ],
              );
            },
          ),
        );
      },
    );
  }

  /// Figma "Balance tile": full width over the blurred cards, with a soft
  /// white glow from the top centre. Its shadow is left out so the tile
  /// blends into the page.
  Widget _tile(int cur) {
    final card = _cards[cur];
    final amount = card.amount ?? widget.balance;
    return CustomPaint(
      painter: const _TileGlow(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
        child: Column(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => widget.onOpen(cur),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Column(
                  key: ValueKey('$cur${widget.hidden}'),
                children: [
                    Text(card.number, style: PNFrost.style(12, FontWeight.w600, tracking: -.12)),
                    const SizedBox(height: 4),
                    Text(
                      widget.hidden ? '৳ ••••••' : pnTaka(amount, decimals: false),
                      style: PNFrost.style(28, FontWeight.w600, tracking: -.28),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            FrostCardActions(
              hidden: widget.hidden,
              onToggleHidden: widget.onToggleHidden,
              onOpen: () => widget.onOpen(cur),
              onInsights: () => widget.onInsights(cur),
              onEdit: widget.onEdit,
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < _cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    width: i == cur ? 29 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == cur ? Colors.white : const Color(0x66FFFFFF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Figma "Card / Debit", "Card / Credit": 322×204, r26, a 1.2pt white 75%
/// border, a dark surface lit by two radial glows, a diagonal sheen, a
/// frosted tag and (debit) the VISA mark.
class _Card extends StatelessWidget {
  const _Card({required this.card});

  final _Tilt card;

  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(26);
    return Container(
      foregroundDecoration: BoxDecoration(
        borderRadius: br,
        border: Border.all(color: const Color(0xBFFFFFFF), width: 1.2),
      ),
      child: ClipRRect(
        borderRadius: br,
        child: CustomPaint(
          painter: _Surface(card.glowA, card.glowB),
          child: Stack(
            children: [
              Positioned(
                left: 18,
                top: 18,
                height: 30,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: const Color(0x66000000), borderRadius: BorderRadius.circular(15)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    child: Center(widthFactor: 1, child: Text(card.tag, style: PNFrost.style(13, FontWeight.w600))),
                  ),
                ),
              ),
              Positioned(
                left: 251.2,
                top: 21.85,
                width: 51.3,
                height: 18.7,
                child: Center(
                  child: Transform.rotate(
                    angle: -2.54 * math.pi / 180,
                    child: SvgPicture.asset('assets/home_frost/cards/visa.svg', width: 51.0141, height: 16.4283),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A CSS elliptical radial-gradient: centre [c], radii [rx] × [ry].
Shader _oval(Offset c, double rx, double ry, List<Color> colors, List<double> stops) {
  final m = Matrix4.translationValues(c.dx, c.dy, 0)
    ..multiply(Matrix4.diagonal3Values(rx / ry, 1, 1))
    ..multiply(Matrix4.translationValues(-c.dx, -c.dy, 0));
  return ui.Gradient.radial(c, ry, colors, stops, TileMode.clamp, m.storage);
}

/// #0B0C12, glow B at the right edge, glow A at the top (each fading out by
/// 70% of its radius), then the 130° sheen: white 13% between 30% and 56%.
class _Surface extends CustomPainter {
  const _Surface(this.a, this.b);

  final Color a, b;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(r, Paint()..color = const Color(0xFF0B0C12));
    canvas.drawRect(
      r,
      Paint()..shader = _oval(const Offset(322, 51), 193.2, 163.2, [b, b.withValues(alpha: 0)], const [0, .7]),
    );
    canvas.drawRect(
      r,
      Paint()..shader = _oval(const Offset(112.7, 0), 225.4, 183.6, [a, a.withValues(alpha: 0)], const [0, .7]),
    );
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-.899, -1.191), // 130deg across 322×204
          end: Alignment(.899, 1.191),
          colors: [Color(0x00FFFFFF), Color(0x21FFFFFF), Color(0x00FFFFFF)],
          stops: [.3, .42, .56],
        ).createShader(r),
    );
  }

  @override
  bool shouldRepaint(_Surface old) => old.a != a || old.b != b;
}

/// The tile's fill: radial white 8% at the top centre, clear by 90%.
class _TileGlow extends CustomPainter {
  const _TileGlow();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / _frameW;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = _oval(
          Offset(size.width / 2, 0),
          321.6 * sx,
          118.8,
          const [Color(0x14FFFFFF), Color(0x00FFFFFF)],
          const [0, .899],
        ),
    );
  }

  @override
  bool shouldRepaint(_TileGlow old) => false;
}

/// Clips to the horizontal band between [top] and [bottom], any width.
class _Band extends CustomClipper<Rect> {
  const _Band(this.top, this.bottom);

  final double top, bottom;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-1000, top, size.width + 1000, bottom);

  @override
  bool shouldReclip(_Band old) => old.top != top || old.bottom != bottom;
}

/// The card actions from Figma's balance tile: the eye pill (hide / show
/// balance), open card, card insights and edit card style. Both My Cards
/// styles use it.
class FrostCardActions extends StatelessWidget {
  const FrostCardActions({
    super.key,
    required this.hidden,
    required this.onToggleHidden,
    required this.onOpen,
    required this.onInsights,
    required this.onEdit,
  });

  final bool hidden;
  final VoidCallback onToggleHidden;
  final VoidCallback onOpen;
  final VoidCallback onInsights;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      _Action(
        icon: 'eye',
        label: hidden ? 'Show balance' : 'Hide balance',
        width: 98,
        strong: true,
        onTap: onToggleHidden,
      ),
      const SizedBox(width: 14),
      _Action(icon: 'wallet', label: 'Open card', onTap: onOpen),
      const SizedBox(width: 14),
      _Action(icon: 'graph', label: 'Card insights', onTap: onInsights),
      const SizedBox(width: 14),
      _Action(icon: 'edit', label: 'Edit card style', onTap: onEdit),
    ],
  );
}

/// A tile action: 48 high, fully round, white 4% (12% when [strong]), with
/// a glass rim and a 24pt white icon from Figma.
class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap, this.width = 48, this.strong = false});

  final String icon;
  final String label;
  final VoidCallback onTap;
  final double width;
  final bool strong;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: CustomPaint(
      foregroundPainter: const FrostPillRim(),
      child: Container(
        width: width,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: strong ? const Color(0x1FFFFFFF) : const Color(0x0AFFFFFF),
          borderRadius: BorderRadius.circular(100),
        ),
        child: SvgPicture.asset(
          'assets/home_frost/cards/$icon.svg',
          width: 24,
          height: 24,
          colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
        ),
      ),
    ),
  );
}

/// Light catching the top-left and bottom-right of a pill (the Home's glass
/// rim, on a rounded rectangle).
/// The glass rim of the tile actions: a 1px stroke, bright at the top-left
/// and bottom-right corners. [radius] defaults to fully round.
class FrostPillRim extends CustomPainter {
  const FrostPillRim({this.radius});

  final double? radius;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(r.deflate(.5), Radius.circular(radius ?? size.height / 2)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x2EFFFFFF), Color(0x08FFFFFF), Color(0x08FFFFFF), Color(0x38FFFFFF)],
          stops: [0, .4, .6, 1],
        ).createShader(r),
    );
  }

  @override
  bool shouldRepaint(FrostPillRim old) => old.radius != radius;
}

/// "Change widget view": the sheet behind My Cards' Edit button. Each style
/// shows as a live, scaled-down preview built by [preview]; tap one to pick
/// it, then Apply. Returns the picked style, or null if dismissed.
Future<FrostCardStyle?> showFrostCardStyleSheet(
  BuildContext context,
  FrostCardStyle current,
  Widget Function(FrostCardStyle) preview,
) {
  return showGeneralDialog<FrostCardStyle>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (_, _, _) => _StyleSheet(current: current, preview: preview),
    transitionBuilder: (_, a, _, child) {
      final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return Stack(
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: c,
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: const IgnorePointer(child: ColoredBox(color: Color(0x73000000))), // taps reach the barrier
              ),
            ),
          ),
          SlideTransition(
            position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(c),
            child: child,
          ),
        ],
      );
    },
  );
}

const _blue = Color(0xFF9DB8FF);

class _StyleSheet extends StatefulWidget {
  const _StyleSheet({required this.current, required this.preview});

  final FrostCardStyle current;
  final Widget Function(FrostCardStyle) preview;

  @override
  State<_StyleSheet> createState() => _StyleSheetState();
}

class _StyleSheetState extends State<_StyleSheet> {
  late FrostCardStyle _sel = widget.current;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    const styles = FrostCardStyle.values;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(0, 10, 0, 16 + bottom),
          decoration: const BoxDecoration(
            color: Color(0xFF0F1530),
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
            border: Border(top: BorderSide(color: Color(0x26FFFFFF))),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(color: const Color(0x40FFFFFF), borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Change widget view', style: PNFrost.style(22, FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      'Pick how My Cards looks on Home.',
                      style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: SizedBox(
                  height: 200,
                  child: Row(
                    children: [
                      for (final st in styles) ...[
                        if (st.index > 0) const SizedBox(width: 12),
                        Expanded(
                          child: _Preview(
                            style: st,
                            selected: st == _sel,
                            inUse: st == widget.current,
                            onTap: () => setState(() => _sel = st),
                            child: widget.preview(st),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0x0FFFFFFF),
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(color: const Color(0x14FFFFFF)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < styles.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == _sel.index ? _blue : const Color(0x40FFFFFF),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: PNPressable(
                  onTap: () => Navigator.of(context).pop(_sel),
                  semanticLabel: 'Apply',
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: _blue, borderRadius: BorderRadius.circular(26)),
                    child: Text('Apply', style: PNFrost.style(15, FontWeight.w600, color: const Color(0xFF0B1A5C))),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One style option: a labelled frame holding a live preview of that style
/// (scaled down, not interactive), outlined and ticked when selected.
class _Preview extends StatelessWidget {
  const _Preview({
    required this.style,
    required this.selected,
    required this.inUse,
    required this.onTap,
    required this.child,
  });

  final FrostCardStyle style;
  final bool selected;
  final bool inUse;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: '${style.label}${selected ? ', selected' : ''}',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A0F1F),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: selected ? _blue : const Color(0x1FFFFFFF), width: selected ? 2 : 1),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 10, 0),
                          child: Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: inUse ? const Color(0xFF5BD68A) : const Color(0x40FFFFFF),
                                ),
                              ),
                              const SizedBox(width: 7),
                              Expanded(child: Text(style.label, style: PNFrost.style(13, FontWeight.w600))),
                              if (inUse)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0x1F5BD68A),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: const Color(0x665BD68A)),
                                  ),
                                  child: Text(
                                    'In use',
                                    style: PNFrost.style(10.5, FontWeight.w600, color: const Color(0xFF5BD68A)),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: IgnorePointer(
                            child: ExcludeSemantics(
                              child: FittedBox(
                                child: SizedBox(width: _frameW, height: 300, child: child),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -4,
                bottom: -4,
                child: AnimatedScale(
                  scale: selected ? 1 : 0,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: _blue,
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF0F1530), width: 2),
                    ),
                    child: const Center(
                      child: HugeIcon(icon: HugeIcons.strokeRoundedTick02, size: 14, color: Color(0xFF0B1A5C)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Text(style.hint, style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
        ),
      ],
    ),
  );
}
