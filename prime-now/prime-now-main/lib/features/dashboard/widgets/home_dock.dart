import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design_system/design_system.dart';
import '../dashboard_assets.dart';
import '../data/home_controller.dart';
import '../overlays/home_menu.dart' show GlassMenuRow, showAnchoredMenu;

/// The Dock: one Liquid Glass capsule with two fixed buttons, as released:
/// Bangla QR (opens the scanner) and NOW Buddy. It can't be edited and
/// nothing is added to it. Scrolling Home down shrinks the items and hides
/// the labels ([compact]); scrolling up restores them.
class HomeDock extends StatefulWidget {
  const HomeDock({
    super.key,
    required this.controller,
    required this.onOpen,
    required this.onAssistant,
    required this.onEdit,
    required this.toast,
    this.onPastChats,
    this.compact = false,
  });

  final HomeController controller;
  final void Function(PNApp app, [String? action]) onOpen;
  final VoidCallback onAssistant;

  /// NOW Buddy's menu: Past chats (the screen with that sheet up).
  final VoidCallback? onPastChats;

  /// "Edit Home Screen" from a Dock app's menu.
  final VoidCallback onEdit;
  final void Function(String) toast;

  /// Home is scrolled down: smaller items, no labels.
  final bool compact;

  static const double itemW = 70, itemH = 60, compactW = 52, compactH = 46, pad = 4, gap = 2;

  /// NOW Buddy's slot: wider than an app's so its two-word label has room.
  static const double buddyW = 80;

  /// The capsule's height (full size).
  static const double height = itemH + pad * 2;

  /// The capsule's width for [count] items (apps, empty slot and NOW Buddy).
  static double widthFor(int count, {bool compact = false}) =>
      pad * 2 + (count - 1) * (compact ? compactW : itemW) + (compact ? compactW : buddyW) + (count - 1) * gap;

  @override
  State<HomeDock> createState() => _HomeDockState();
}

class _HomeDockState extends State<HomeDock> {
  final _capsule = GlobalKey();

  HomeController get h => widget.controller;
  bool get _compact => widget.compact && !h.editing;
  double get _w => _compact ? HomeDock.compactW : HomeDock.itemW;
  double get _h => _compact ? HomeDock.compactH : HomeDock.itemH;

  /// The Dock launches; it isn't a tab bar, so nothing stays selected.
  void _open(PNApp app) => widget.onOpen(app);

  Rect _rectOf(BuildContext itemContext) {
    final box = itemContext.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// NOW Buddy's menu: its shortcuts only (it can't be removed or edited).
  void _aiMenu(BuildContext itemContext) {
    HapticFeedback.mediumImpact();
    showAnchoredMenu(
      context,
      anchor: _rectOf(itemContext),
      rows: (close) => [
        GlassMenuRow(
          label: 'Ask NOW Buddy',
          icon: PNGlyph.sparkles,
          onTap: () {
            close();
            widget.onAssistant();
          },
        ),
        GlassMenuRow(
          label: 'Scan & pay',
          icon: PNGlyph.scan,
          onTap: () {
            close();
            _open(PNApp.scan);
          },
        ),
        GlassMenuRow(
          label: 'Past chats',
          icon: PNGlyph.history,
          onTap: () {
            close();
            widget.onPastChats?.call();
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // As released: two fixed buttons, Bangla QR (the scanner) and NOW
    // Buddy. Nothing is added or moved here, so it's no drop target.
    final width = HomeDock.widthFor(2, compact: _compact);
    final height = _h + HomeDock.pad * 2;

    final items = <Widget>[
      KeyedSubtree(key: const ValueKey('qr'), child: _banglaQr()),
      KeyedSubtree(key: const ValueKey('ai'), child: _ai()),
    ];

    // Real Liquid Glass on iOS (SwiftUI .glassEffect), in-house glass elsewhere.
    return AnimatedContainer(
      duration: PNMotion.base,
      curve: PNMotion.press,
      width: width,
      height: height,
      child: PNNativeGlass(
        radius: 99,
        variant: PNGlassVariant.clear,
        child: Padding(
          padding: const EdgeInsets.all(HomeDock.pad),
          child: OverflowBox(
            alignment: Alignment.centerLeft,
            minWidth: 0,
            maxWidth: double.infinity,
            minHeight: 0,
            maxHeight: double.infinity,
            child: Row(
              key: _capsule,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(width: HomeDock.gap), items[i]],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Bangla QR: the national QR mark in white (ink in Colorful); a tap opens
  /// the scanner, as Scan did.
  Widget _banglaQr() {
    final white = context.pn.isDark;
    return PNPressable(
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onOpen(PNApp.scan);
      },
      scale: PNMotion.iconPressScale,
      semanticLabel: 'Bangla QR',
      child: _DockItem(
        width: _w,
        height: _h,
        compact: _compact,
        selected: false,
        label: 'Bangla QR',
        glyph: SizedBox.square(
          dimension: 25,
          child: Image.asset(
            'assets/account/bangla_qr.png',
            color: white ? Colors.white : PNPalette.violet,
            colorBlendMode: BlendMode.srcIn,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }

  Widget _ai() {
    final item = _DockItem(
      width: _compact ? HomeDock.compactW : HomeDock.buddyW,
      height: _h,
      compact: _compact,
      selected: false,
      label: 'NOW Buddy',
      glyph: SizedBox(
        width: 36,
        height: 25,
        child: ShaderMask(
          blendMode: BlendMode.srcIn,
          // Neutral like the other Dock items: white in Transparent, the
          // action violet on Colorful's light glass.
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: context.pn.isDark
                ? const [Color(0xFFFFFFFF), Color(0xD9FFFFFF)]
                : const [PNPalette.violetSoft, PNPalette.violet],
          ).createShader(r),
          child: OverflowBox(maxWidth: 52, maxHeight: 39, child: Image.asset(DashAssets.aiLogo, width: 52, height: 39)),
        ),
      ),
    );
    if (h.editing) {
      // Pinned: no jiggle, no −, can't be dragged; a lock says so.
      return Semantics(
        label: 'NOW Buddy, pinned',
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            item,
            const Positioned(right: -4, top: -4, child: _LockBadge()),
          ],
        ),
      );
    }
    return Builder(
      builder: (itemContext) => PNPressable(
        onTap: widget.onAssistant,
        onLongPress: () => _aiMenu(itemContext),
        scale: PNMotion.iconPressScale,
        semanticLabel: 'NOW Buddy',
        child: item,
      ),
    );
  }
}

/// A Dock item: a 25pt glyph over an 11pt label (labels hide when [compact]).
/// [selected] (an app being dragged in edit mode) puts a glass pill behind it.
class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.width,
    required this.height,
    required this.compact,
    required this.selected,
    required this.label,
    required this.glyph,
  });

  final double width;
  final double height;
  final bool compact;
  final bool selected;
  final String label;
  final Widget glyph;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return AnimatedContainer(
      duration: PNMotion.base,
      curve: PNMotion.press,
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        color: c.isDark
            ? Colors.white.withValues(alpha: selected ? .2 : 0)
            : PNPalette.violet.withValues(alpha: selected ? .08 : 0),
        // Top highlight, like the glass pill.
        border: Border(
          top: BorderSide(color: Colors.white.withValues(alpha: selected ? .35 : 0)),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          glyph,
          if (!compact)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: PNTypography.caption3Semi.copyWith(
                  color: c.isDark ? Colors.white : c.textPrimary,
                  fontSize: 11,
                  height: 1.1,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// NOW Buddy is pinned: a small lock (17pt).
class _LockBadge extends StatelessWidget {
  const _LockBadge();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Pinned',
    child: Container(
      width: 17,
      height: 17,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF2A2140),
        border: Border.all(color: Colors.white.withValues(alpha: .5)),
      ),
      child: Center(child: PNIcon(PNGlyph.lock, size: 10, color: Colors.white)),
    ),
  );
}
