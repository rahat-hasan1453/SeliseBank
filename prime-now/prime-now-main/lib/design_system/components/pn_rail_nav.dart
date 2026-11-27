import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../theme/pn_theme.dart';
import 'pn_arc_menu.dart' show PNArcItem, PNArcRow;
import 'pn_pressable.dart';

/// Home's navigation as a slim frosted rail on the right edge, instead of a
/// tab bar: every app is an icon, with Analytics and QR pinned at the bottom.
///
/// The rail is [PNRailNav.width] wide, flush with the right and bottom edges,
/// and its top curves from the right edge into its left side. [top] is where
/// it starts: Home moves it up as the panel scrolls, so the rail grows and
/// shows more icons. Icons that don't fit are reached by holding or dragging on
/// the rail: every app fans out on an arc, slide to one and release.
///
/// Fills its parent; only the rail (and, while it's up, the dial) take touches.
class PNRailNav extends StatefulWidget {
  const PNRailNav({
    super.key,
    required this.items,
    required this.pinned,
    required this.top,
    required this.onSelect,
    required this.onPinned,
    required this.onEdit,
    required this.onUp,
    this.showUp = false,
  });

  /// The apps, top to bottom. The ones that fit show on the rail.
  final List<PNArcItem> items;

  /// Always on the rail, below a divider (Analytics, QR).
  final List<PNArcItem> pinned;

  /// The rail's top edge, in this widget's coordinates.
  final double top;

  /// Show the back-to-top button (Home is scrolled down).
  final bool showUp;

  final ValueChanged<int> onSelect;
  final ValueChanged<int> onPinned;

  /// The Edit icon, which only appears once every app fits.
  final VoidCallback onEdit;
  final VoidCallback onUp;

  static const double width = 44, pitch = 42, button = 36, iconSize = 22;

  /// The top-left curve is as big as the rail is wide, so it runs from the right edge to the rail's left side.
  static const double _radius = width, _padTop = 10, _dividerH = 9;

  /// How many apps fit on a rail of [railHeight] (and whether Edit fits too).
  static int fit(
    double railHeight, {
    required int pinned,
    required bool showUp,
    required double bottomPad,
    required int total,
  }) {
    final used = _padTop + bottomPad + (showUp ? pitch : 0) + _dividerH + pinned * pitch;
    return ((railHeight - used) / pitch).floor().clamp(0, total + 1);
  }

  @override
  State<PNRailNav> createState() => _PNRailNavState();
}

class _PNRailNavState extends State<PNRailNav> {
  final _root = GlobalKey();
  Timer? _hold, _markTimer;
  int? _down;
  Offset _downAt = Offset.zero, _last = Offset.zero;
  bool _dial = false;
  int _sel = 0;
  double _fy = 0;
  int? _active;
  int _fitting = 0;

  @override
  void dispose() {
    _hold?.cancel();
    _markTimer?.cancel();
    super.dispose();
  }

  double _localY(Offset global) {
    final box = _root.currentContext?.findRenderObject() as RenderBox?;
    return box == null ? global.dy : box.globalToLocal(global).dy;
  }

  void _mark(int i) {
    setState(() => _active = i);
    _markTimer?.cancel();
    _markTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _active = null);
    });
  }

  void _startDial() {
    if (_dial || _down == null) return;
    _hold?.cancel();
    HapticFeedback.mediumImpact();
    setState(() => _dial = true);
    _moveDial();
  }

  void _moveDial() {
    final y = _localY(_last);
    final span = math.max(PNRailNav.pitch, math.min(_fitting, widget.items.length) * PNRailNav.pitch);
    final k = ((y - (widget.top + PNRailNav._padTop)) / span * (widget.items.length - 1)).round();
    final sel = k.clamp(0, widget.items.length - 1);
    if (sel != _sel) HapticFeedback.selectionClick();
    setState(() {
      _sel = sel;
      _fy = y;
    });
  }

  void _pick(int i) {
    _mark(i);
    widget.onSelect(i);
  }

  void _pointerDown(PointerDownEvent e, int fit) {
    final i = (e.localPosition.dy / PNRailNav.pitch).floor();
    final onIcon = i >= 0 && i < math.min(fit, widget.items.length + 1);
    _down = onIcon ? i : null;
    _downAt = _last = e.position;
    if (onIcon && i < widget.items.length && i < fit) {
      _hold = Timer(const Duration(milliseconds: 280), _startDial);
    }
  }

  void _pointerMove(PointerMoveEvent e) {
    _last = e.position;
    if (_down == null) return;
    if (!_dial && (e.position - _downAt).distance > 8) {
      _startDial();
    } else if (_dial) {
      _moveDial();
    }
  }

  void _pointerUp(PointerUpEvent e, int fit) {
    _hold?.cancel();
    final i = _down;
    _down = null;
    if (_dial) {
      final sel = _sel;
      setState(() => _dial = false);
      _pick(sel);
    } else if (i != null) {
      if (i < fit && i < widget.items.length) {
        _pick(i);
      } else if (i == widget.items.length && i < fit + 1) {
        widget.onEdit();
      }
    }
  }

  void _pointerCancel() {
    _hold?.cancel();
    _down = null;
    if (_dial) setState(() => _dial = false);
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    final fg = dark ? const Color(0xEBFFFFFF) : const Color(0xFF141B34);
    final glass = dark ? const Color(0x29FFFFFF) : const Color(0xB3FFFFFF);
    final line = dark ? const Color(0x4DFFFFFF) : const Color(0x40141B34);
    final bottomPad = math.max(24.0, MediaQuery.paddingOf(context).bottom + 10);

    return LayoutBuilder(
      builder: (context, box) {
        final railH = math.max(0.0, box.maxHeight - widget.top);
        final slots = PNRailNav.fit(
          railH,
          pinned: widget.pinned.length,
          showUp: widget.showUp,
          bottomPad: bottomPad,
          total: widget.items.length,
        );
        final fit = math.min(slots, widget.items.length);
        // Edit shows only when every app fits and there's room for one more.
        final showEdit = slots > widget.items.length;
        _fitting = fit;

        Widget icon(PNArcItem item, {bool active = false, bool dashed = false, bool ring = false}) => Center(
          child: Container(
            width: PNRailNav.button,
            height: PNRailNav.button,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? const Color(0xFFF0685C) : null,
              border: ring ? Border.all(color: line) : null,
            ),
            child: HugeIcon(icon: item.icon, size: PNRailNav.iconSize, color: active ? Colors.white : fg),
          ),
        );

        final rail = Positioned(
          right: 0,
          top: widget.top,
          bottom: 0,
          width: PNRailNav.width,
          child: ClipRRect(
            borderRadius: const BorderRadius.only(topLeft: Radius.circular(PNRailNav._radius)),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
              child: ColoredBox(
                color: glass,
                child: Padding(
                  padding: EdgeInsets.only(top: PNRailNav._padTop, bottom: bottomPad),
                  child: Column(
                    children: [
                      Expanded(
                        child: Listener(
                          behavior: HitTestBehavior.opaque,
                          onPointerDown: (e) => _pointerDown(e, fit),
                          onPointerMove: _pointerMove,
                          onPointerUp: (e) => _pointerUp(e, fit),
                          onPointerCancel: (_) => _pointerCancel(),
                          child: ClipRect(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.start,
                              children: [
                                for (var i = 0; i < fit; i++)
                                  SizedBox(
                                    height: PNRailNav.pitch,
                                    child: Semantics(
                                      button: true,
                                      label: widget.items[i].label,
                                      excludeSemantics: true,
                                      child: icon(widget.items[i], active: _active == i),
                                    ),
                                  ),
                                if (showEdit)
                                  SizedBox(
                                    height: PNRailNav.pitch,
                                    child: Semantics(
                                      button: true,
                                      label: 'Edit',
                                      excludeSemantics: true,
                                      child: Center(
                                        child: Container(
                                          width: PNRailNav.button,
                                          height: PNRailNav.button,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(color: line),
                                          ),
                                          child: HugeIcon(
                                            icon: HugeIcons.strokeRoundedEdit02,
                                            size: PNRailNav.iconSize,
                                            color: fg,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (widget.showUp)
                        SizedBox(
                          height: PNRailNav.pitch,
                          child: PNPressable(
                            onTap: widget.onUp,
                            scale: .9,
                            semanticLabel: 'Back to top',
                            child: Center(
                              child: Container(
                                width: PNRailNav.button,
                                height: PNRailNav.button,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: line),
                                ),
                                child: HugeIcon(
                                  icon: HugeIcons.strokeRoundedArrowUp01,
                                  size: PNRailNav.iconSize,
                                  color: fg,
                                ),
                              ),
                            ),
                          ),
                        ),
                      Container(width: 22, height: 1, margin: const EdgeInsets.symmetric(vertical: 4), color: line),
                      for (var i = 0; i < widget.pinned.length; i++)
                        SizedBox(
                          height: PNRailNav.pitch,
                          child: PNPressable(
                            onTap: () => widget.onPinned(i),
                            scale: .9,
                            semanticLabel: widget.pinned[i].label,
                            child: icon(widget.pinned[i]),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );

        return Stack(key: _root, children: [rail, if (_dial) _dialLayer(box.biggest)]);
      },
    );
  }

  /// While held: every app fans out on an arc beside the rail; the one under
  /// the finger sits in a white chip. Nothing here takes touches.
  Widget _dialLayer(Size size) {
    final fy = _fy.clamp(100.0, math.max(100.0, size.height - 120));
    final rows = <Widget>[];
    for (var i = 0; i < widget.items.length; i++) {
      final d = i - _sel;
      final ad = d.abs();
      if (ad > 4) continue;
      rows.add(
        Positioned(
          right: PNRailNav.width + 30 - 3.0 * d * d,
          top: fy + d * 46 - PNArcRow.iconSize / 2,
          height: PNArcRow.iconSize,
          child: Opacity(
            opacity: math.max(0.0, 1 - ad * .22),
            child: Transform.scale(
              scale: 1 - ad * .08,
              alignment: Alignment.centerRight,
              child: PNArcRow(item: widget.items[i], selected: d == 0, onTap: () {}),
            ),
          ),
        ),
      );
    }
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: .3))),
            ...rows,
          ],
        ),
      ),
    );
  }
}
