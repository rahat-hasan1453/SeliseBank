import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../theme/pn_theme.dart';
import 'pn_arc_menu.dart' show PNArcItem;
import 'pn_glass.dart';
import 'pn_pressable.dart';

/// The More menu, grid version: the nav bar's tab capsule ([from]) grows
/// upward into a frosted panel of app tiles, four to a row. Closing folds it
/// back into the capsule. Tap a tile to open it; tap outside to close.
///
/// Fills its parent. [progress] runs 0 (closed: the capsule) → 1 (open: the
/// panel); it may overshoot 1 for a springy settle.
class PNGridMenu extends StatelessWidget {
  const PNGridMenu({
    super.key,
    required this.items,
    required this.progress,
    required this.from,
    required this.onSelect,
    required this.onDismiss,
  });

  final List<PNArcItem> items;
  final Animation<double> progress;

  /// The tab capsule's rect, in this widget's coordinates. The panel keeps
  /// its left, right and bottom edges and grows upward.
  final Rect from;
  final ValueChanged<int> onSelect;
  final VoidCallback onDismiss;

  static const int columns = 4;
  static const double pad = 14, rowGap = 10, tileSize = 56, labelGap = 6, labelHeight = 14;
  static const double _capsuleRadius = 41, _panelRadius = 30;

  static double get _rowHeight => tileSize + labelGap + labelHeight;

  /// The open panel's rect: as wide as the capsule, tall enough for every row
  /// (or the space above, minus [topGap], scrolling past that).
  static Rect panelRect(Rect from, int count, {double top = 0, double topGap = 24}) {
    final rows = (count / columns).ceil();
    final h = pad * 2 + rows * _rowHeight + (rows - 1) * rowGap;
    return Rect.fromLTRB(from.left, math.max(top + topGap, from.bottom - h), from.right, from.bottom);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: progress,
      builder: (context, _) {
        final p = progress.value;
        final pe = p.clamp(0.0, 1.0);
        final open = panelRect(from, items.length);
        // Height follows the spring (overshoot included); width stays put.
        final top = from.top + (open.top - from.top) * p;
        final rect = Rect.fromLTRB(from.left, math.min(top, from.top), from.right, from.bottom);
        final radius = lerpDouble(_capsuleRadius, _panelRadius, pe)!;
        final dark = context.pn.isDark;
        // Tiles come in after the panel has grown most of the way.
        final content = ((pe - .35) / .65).clamp(0.0, 1.0);

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onDismiss,
                child: ColoredBox(color: Colors.black.withValues(alpha: .35 * pe)),
              ),
            ),
            Positioned.fromRect(
              rect: rect,
              child: CustomPaint(
                foregroundPainter: PNRimPainter(
                  radius: BorderRadius.circular(radius),
                  strong: dark ? const Color(0x40FFFFFF) : const Color(0x66FFFFFF),
                  weak: dark ? const Color(0x14FFFFFF) : const Color(0x1F999999),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                    child: ColoredBox(
                      color: dark ? const Color(0x2EFFFFFF) : const Color(0xB3FFFFFF),
                      child: content == 0
                          ? const SizedBox.expand()
                          : Opacity(
                              opacity: content,
                              child: ImageFiltered(
                                // The tiles sharpen into place as the panel opens.
                                imageFilter: ImageFilter.blur(sigmaX: 8 * (1 - content), sigmaY: 8 * (1 - content)),
                                child: Transform.scale(
                                  scale: .9 + .1 * content,
                                  alignment: Alignment.bottomCenter,
                                  child: _grid(context, open, dark),
                                ),
                              ),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Laid out at the open panel's size and pinned to the bottom, so the tiles
  /// don't reflow while the panel grows.
  Widget _grid(BuildContext context, Rect open, bool dark) {
    return OverflowBox(
      alignment: Alignment.bottomCenter,
      minHeight: open.height,
      maxHeight: open.height,
      child: GridView.builder(
        padding: const EdgeInsets.all(pad),
        physics: const BouncingScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisSpacing: rowGap,
          mainAxisExtent: _rowHeight,
        ),
        itemCount: items.length,
        itemBuilder: (context, i) => _Tile(item: items[i], dark: dark, onTap: () => onSelect(i)),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.item, required this.dark, required this.onTap});

  final PNArcItem item;
  final bool dark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = dark ? const Color(0xF2FFFFFF) : const Color(0xFF141B34);
    return PNPressable(
      onTap: onTap,
      scale: .9,
      semanticLabel: item.label,
      child: Column(
        children: [
          Container(
            width: PNGridMenu.tileSize,
            height: PNGridMenu.tileSize,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: dark ? const Color(0x1AFFFFFF) : const Color(0x0F000000),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: dark ? const Color(0x1FFFFFFF) : const Color(0x0F000000)),
            ),
            child: HugeIcon(icon: item.icon, size: 24, color: fg),
          ),
          const SizedBox(height: PNGridMenu.labelGap),
          SizedBox(
            height: PNGridMenu.labelHeight,
            // Long names shrink to fit the column rather than cut off.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.label,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 10,
                  height: 1.4,
                  color: dark ? const Color(0xCCFFFFFF) : const Color(0xFF575757),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
