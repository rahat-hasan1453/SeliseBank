import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../tokens/pn_palette.dart';

/// One entry on [PNArcMenu]'s wheel: a Huge Icons stroke-rounded glyph and its name.
@immutable
class PNArcItem {
  const PNArcItem({required this.icon, required this.label});

  /// A `HugeIcons.strokeRounded…` constant.
  final List<List<dynamic>> icon;
  final String label;
}

/// The More menu: a wheel of apps on the right edge that grows out of the
/// More button ([anchor]). The selected app sits just above the nav bar, in
/// thumb reach; the rest fan upward along the arc, smaller and fainter the
/// further they are. Drag to turn it (it snaps, with a haptic tick); tap an
/// app to open it; tap outside to close.
///
/// Fills its parent. [progress] runs 0 (closed, inside More) → 1 (open);
/// it may overshoot 1 for a springy settle.
class PNArcMenu extends StatefulWidget {
  const PNArcMenu({
    super.key,
    required this.items,
    required this.progress,
    required this.anchor,
    required this.onSelect,
    required this.onDismiss,
  });

  final List<PNArcItem> items;
  final Animation<double> progress;

  /// The More button's centre, in this widget's coordinates.
  final Offset anchor;
  final ValueChanged<int> onSelect;
  final VoidCallback onDismiss;

  /// Wheel radius, its centre's offset past the right edge, the selected
  /// row's height above [anchor], and the angle between rows.
  static const double radius = 520, overhang = 410, lift = 110, stepDeg = 6.5;

  /// Angles (deg) at which rows fade out, above and below the selected one.
  static const double reachUp = 26, reachDown = 8;

  @override
  State<PNArcMenu> createState() => _PNArcMenuState();
}

class _PNArcMenuState extends State<PNArcMenu> with SingleTickerProviderStateMixin {
  /// The wheel's position, in rows: the selected row is `offset.round()`.
  /// Starts on the last app, so the list fans upward from it.
  late final AnimationController _offset = AnimationController.unbounded(
    vsync: this,
    value: (widget.items.length - 1).toDouble(),
  )..addListener(_tick);

  int _lastRow = -1;
  bool _opening = false;

  int get _last => widget.items.length - 1;

  /// Points of drag per row (the arc length between two rows).
  double get _rowPx => PNArcMenu.radius * PNArcMenu.stepDeg * math.pi / 180;

  void _tick() {
    final row = _offset.value.round().clamp(0, _last);
    if (row != _lastRow) {
      if (_lastRow != -1) HapticFeedback.selectionClick();
      _lastRow = row;
    }
  }

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  Future<void> _snapTo(double row) => _offset.animateTo(
    row.roundToDouble().clamp(0, _last.toDouble()),
    duration: const Duration(milliseconds: 260),
    curve: Curves.easeOutCubic,
  );

  void _drag(DragUpdateDetails d) {
    // Rubber band past either end.
    final out = _offset.value < 0 || _offset.value > _last;
    _offset.value -= d.delta.dy / _rowPx / (out ? 3 : 1);
  }

  void _dragEnd(DragEndDetails d) => _snapTo(_offset.value - d.velocity.pixelsPerSecond.dy * .24 / _rowPx);

  Future<void> _tap(int i) async {
    if (_opening) return;
    _opening = true;
    await _snapTo(i.toDouble());
    if (mounted) widget.onSelect(i);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => AnimatedBuilder(
        animation: Listenable.merge([widget.progress, _offset]),
        builder: (context, _) => _wheel(box.biggest),
      ),
    );
  }

  Widget _wheel(Size size) {
    final p = widget.progress.value;
    final pe = p.clamp(0.0, 1.0);
    final open = Offset(size.width + PNArcMenu.overhang, widget.anchor.dy - PNArcMenu.lift);
    final centre = Offset.lerp(widget.anchor, open, pe)!;
    final r = PNArcMenu.radius * math.max(0, p);
    final selected = _offset.value.round();
    final n = widget.items.length;

    final rows = <Widget>[];
    for (var i = 0; i < n; i++) {
      final rel = (i - _offset.value) * PNArcMenu.stepDeg;
      final reach = rel > 0 ? PNArcMenu.reachDown : PNArcMenu.reachUp;
      final dist = rel.abs();
      final fade = dist < reach + 6 ? math.max(0.0, 1 - math.pow(dist / (reach + 5), 2)) : 0.0;
      final opacity = (fade * math.min(1.0, p * 1.5)).clamp(0.0, 1.0).toDouble();
      if (opacity <= .01) continue;
      // While opening, rows sweep up from the More button along the arc.
      final a = (rel + (1 - pe) * (40 + (n - i) * 2)) * math.pi / 180;
      final at = Offset(centre.dx - r * math.cos(a), centre.dy + r * math.sin(a));
      final scale = math.max(.6, 1 - dist / 75) * (.35 + .65 * pe);
      rows.add(
        Positioned(
          right: size.width - at.dx - PNArcRow.iconSize / 2,
          top: at.dy - PNArcRow.iconSize / 2,
          height: PNArcRow.iconSize,
          child: IgnorePointer(
            ignoring: opacity < .25,
            child: Opacity(
              opacity: opacity,
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.centerRight,
                child: PNArcRow(item: widget.items[i], selected: i == selected && p > .6, onTap: () => _tap(i)),
              ),
            ),
          ),
        ),
      );
    }

    final rimR = PNArcMenu.radius - 36;
    final rimOpacity = (p * 1.6 - .6).clamp(0.0, 1.0);
    // Drags anywhere (rows included) turn the wheel; taps go to the rows / scrim.
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: _drag,
      onVerticalDragEnd: _dragEnd,
      child: Stack(
        children: [
          // Scrim: dims and frosts Home, darkest behind the wheel.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onDismiss,
              child: ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 14 * pe, sigmaY: 14 * pe),
                  child: Opacity(
                    opacity: math.min(1.0, p * 1.4).clamp(0.0, 1.0),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerRight,
                          end: Alignment.centerLeft,
                          colors: [Color(0xD90A081E), Color(0x8C0A081E), Color(0x4D0A081E)],
                          stops: [0, .6, 1],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (rimOpacity > 0)
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _RimPainter(centre: open, radius: rimR, opacity: rimOpacity),
                ),
              ),
            ),
          ...rows,
        ],
      ),
    );
  }
}

/// One wheel row: the name (a white chip when selected), then the round icon.
/// Also the rows of the rail's slide-to-pick dial.
class PNArcRow extends StatelessWidget {
  const PNArcRow({super.key, required this.item, required this.selected, required this.onTap});

  static const double iconSize = 48;

  final PNArcItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const duration = Duration(milliseconds: 200);
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: duration,
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? const Color(0xF2FFFFFF) : const Color(0x00FFFFFF),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                item.label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 13,
                  height: 1,
                  fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
                  color: selected ? const Color(0xFF1D1550) : const Color(0xB8FFFFFF),
                ),
              ),
            ),
            const SizedBox(width: 10),
            AnimatedContainer(
              duration: duration,
              width: iconSize,
              height: iconSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? PNPalette.lilac.withValues(alpha: .3) : const Color(0x1AFFFFFF),
                border: Border.all(color: selected ? PNPalette.lilac.withValues(alpha: .9) : const Color(0x29FFFFFF)),
              ),
              child: HugeIcon(icon: item.icon, size: 24, color: selected ? PNPalette.white : const Color(0xE0FFFFFF)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The faint rim the rows ride on, and a small tick at the selected row.
class _RimPainter extends CustomPainter {
  const _RimPainter({required this.centre, required this.radius, required this.opacity});

  final Offset centre;
  final double radius;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(
      centre,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: .1 * opacity),
    );
    final tick = Offset(centre.dx - radius, centre.dy);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: tick, width: 3, height: 16), const Radius.circular(2)),
      Paint()..color = Colors.white.withValues(alpha: .35 * opacity),
    );
  }

  @override
  bool shouldRepaint(_RimPainter old) => old.centre != centre || old.radius != radius || old.opacity != opacity;
}
