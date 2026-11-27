import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../theme/pn_theme.dart';
import '../tokens/pn_tokens.dart';
import 'pn_glass.dart';
import 'pn_pressable.dart';

/// One tab in [PNNavBar]: a Huge Icons stroke-rounded glyph and its label.
@immutable
class PNNavItem {
  const PNNavItem({required this.icon, required this.label});

  /// A `HugeIcons.strokeRounded…` constant.
  final List<List<dynamic>> icon;
  final String label;
}

/// Floating frosted-glass navigation bar (Figma "Selise Bank" › Frame 10):
/// a capsule of equal-width tabs, then a separate round More button.
/// The selected tab sits on a lighter capsule that slides between tabs.
class PNNavBar extends StatelessWidget {
  const PNNavBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
    required this.onMore,
    this.moreOpen = false,
  });

  final List<PNNavItem> items;
  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onMore;

  /// The More menu is open: the button shows a close glyph.
  final bool moreOpen;

  static const double height = 56;
  static const double gap = 8;
  static const double _radius = 41;
  static const double _iconSize = 24;

  @override
  Widget build(BuildContext context) {
    final s = _NavStyle.of(context);
    return SizedBox(
      height: height,
      child: Row(
        children: [
          Expanded(
            // While the More menu is open only More stays: the tabs fold away.
            child: IgnorePointer(
              ignoring: moreOpen,
              child: ExcludeSemantics(
                excluding: moreOpen,
                child: AnimatedOpacity(
                  duration: PNMotion.base,
                  curve: PNMotion.press,
                  opacity: moreOpen ? 0 : 1,
                  child: AnimatedScale(
                    duration: PNMotion.base,
                    curve: PNMotion.press,
                    scale: moreOpen ? .92 : 1,
                    alignment: Alignment.centerRight,
                    child: _pill(s),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: gap),
          PNPressable(
            onTap: onMore,
            scale: .9,
            semanticLabel: moreOpen ? 'Close menu' : 'More',
            child: _Glass(
              style: s,
              child: SizedBox.square(
                dimension: height,
                child: Center(
                  child: AnimatedSwitcher(
                    duration: PNMotion.base,
                    transitionBuilder: (child, a) => RotationTransition(
                      turns: Tween(begin: -.25, end: 0.0).animate(a),
                      child: FadeTransition(opacity: a, child: child),
                    ),
                    child: HugeIcon(
                      key: ValueKey(moreOpen),
                      icon: moreOpen ? HugeIcons.strokeRoundedCancel01 : HugeIcons.strokeRoundedMore01,
                      size: _iconSize,
                      color: s.moreIcon,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The capsule of tabs, with the selected tab's sliding highlight.
  Widget _pill(_NavStyle s) => _Glass(
    style: s,
    child: LayoutBuilder(
      builder: (context, box) {
        final tabW = box.maxWidth / items.length;
        return Stack(
          children: [
            AnimatedPositioned(
              duration: PNMotion.base,
              curve: PNMotion.press,
              left: tabW * selected,
              top: 0,
              bottom: 0,
              width: tabW,
              child: DecoratedBox(
                decoration: BoxDecoration(color: s.selectedFill, borderRadius: BorderRadius.circular(_radius)),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  SizedBox(
                    width: tabW,
                    child: _Tab(item: items[i], on: i == selected, style: s, onTap: () => onSelect(i)),
                  ),
              ],
            ),
          ],
        );
      },
    ),
  );
}

class _Tab extends StatelessWidget {
  const _Tab({required this.item, required this.on, required this.style, required this.onTap});

  final PNNavItem item;
  final bool on;
  final _NavStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = on ? style.activeFg : style.inactiveFg;
    return PNPressable(
      onTap: onTap,
      scale: .92,
      semanticLabel: item.label,
      child: SizedBox(
        height: PNNavBar.height,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            HugeIcon(icon: item.icon, size: PNNavBar._iconSize, color: color),
            const SizedBox(height: 1),
            AnimatedDefaultTextStyle(
              duration: PNMotion.base,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 9,
                height: 12 / 9,
                fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                color: color,
              ),
              child: Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
            ),
          ],
        ),
      ),
    );
  }
}

/// The frosted capsule behind both groups.
class _Glass extends StatelessWidget {
  const _Glass({required this.style, required this.child});

  final _NavStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(PNNavBar._radius);
    final glass = ClipRRect(
      borderRadius: r,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: PNBlur.dock, sigmaY: PNBlur.dock),
        child: ColoredBox(color: style.fill, child: child),
      ),
    );
    if (style.rim == null) return glass;
    return CustomPaint(
      foregroundPainter: PNRimPainter(radius: r, strong: style.rim!, weak: style.rim!.withValues(alpha: .08)),
      child: glass,
    );
  }
}

/// Figma values for the light theme; the dark theme keeps the same layout
/// with a dark-glass fill and light glyphs.
class _NavStyle {
  const _NavStyle({
    required this.fill,
    required this.selectedFill,
    required this.activeFg,
    required this.inactiveFg,
    required this.moreIcon,
    this.rim,
  });

  final Color fill;
  final Color selectedFill;
  final Color activeFg;
  final Color inactiveFg;
  final Color moreIcon;
  final Color? rim;

  static const _light = _NavStyle(
    fill: Color(0x99FFFFFF), // rgba(255,255,255,.6)
    selectedFill: Color(0xCCDCDCDC), // rgba(220,220,220,.8)
    activeFg: Color(0xFF000000),
    inactiveFg: Color(0xFF575757),
    moreIcon: Color(0xFF141B34),
  );

  static const _dark = _NavStyle(
    fill: Color(0x1FFFFFFF),
    selectedFill: Color(0x2EFFFFFF),
    activeFg: Color(0xFFFFFFFF),
    inactiveFg: Color(0xB3FFFFFF),
    moreIcon: Color(0xFFFFFFFF),
    rim: Color(0x40FFFFFF),
  );

  static _NavStyle of(BuildContext context) => context.pn.isDark ? _dark : _light;
}
