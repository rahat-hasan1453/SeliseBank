import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/recent_recipients.dart';
import '../data/home_controller.dart';
import '../widgets/home_tiles.dart';

/// Shared blurred backdrop for Home overlays (menu, folder).
class HomeOverlayRoute<T> extends PageRouteBuilder<T> {
  HomeOverlayRoute({required WidgetBuilder builder, Duration? duration})
    : super(
        opaque: false,
        barrierDismissible: true,
        barrierLabel: 'Close',
        transitionDuration: duration ?? PNMotion.base,
        reverseTransitionDuration: PNMotion.base,
        pageBuilder: (context, a, _) {
          final c = context.pn.colors;
          return PNNativeGlassCover(
            child: Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    onTap: () => Navigator.of(context).maybePop(),
                    child: FadeTransition(
                      opacity: a,
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: PNBlur.scrim, sigmaY: PNBlur.scrim),
                        child: ColoredBox(color: c.scrim, child: const SizedBox.expand()),
                      ),
                    ),
                  ),
                ),
                Material(type: MaterialType.transparency, child: builder(context)),
              ],
            ),
          );
        },
      );
}

/// Handle to an open long-press menu.
class HomeMenuHandle {
  HomeMenuHandle._(this._key);
  final GlobalKey<_MenuLayerState> _key;
  bool _open = true;

  bool get isOpen => _open;

  /// Animates out and removes the menu.
  void close() => _key.currentState?.close();
}

/// Inserts a menu layer (blurred scrim + [builder]) into the root overlay.
///
/// An [OverlayEntry] rather than a route: pushing a route cancels the active
/// pointer, and the finger that opened the menu must keep counting towards
/// "hold to edit".
HomeMenuHandle _showLayer(
  BuildContext context,
  Widget Function(BuildContext context, VoidCallback close) builder, {
  VoidCallback? onClosed,
}) {
  final key = GlobalKey<_MenuLayerState>();
  final handle = HomeMenuHandle._(key);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _MenuLayer(
      key: key,
      onClosed: () {
        handle._open = false;
        entry.remove();
        onClosed?.call();
      },
      builder: builder,
    ),
  );
  Overlay.of(context, rootOverlay: true).insert(entry);
  return handle;
}

/// Long-press menu, iOS 26: the lifted item, then a Liquid Glass panel with
/// the size row, Edit Widget, Edit Home Screen and (set apart) Remove.
/// Changing the size resizes the lifted preview while the menu stays open.
HomeMenuHandle showHomeMenu(
  BuildContext context, {
  required HomeController controller,
  required String id,

  /// The pressed item's current global rect (it can change while the menu
  /// is open, when its size changes).
  required Rect Function() anchor,
  required VoidCallback onEdit,
  required void Function(String id) onEditWidget,
  required void Function(String folderId) onOpenFolder,
  required void Function(String id) onRemove,
  required void Function(String) toast,
  VoidCallback? onClosed,
}) {
  // The menu stays where it opened; the item copy follows the item.
  final anchor0 = anchor();
  final row = MediaQuery.sizeOf(context).width - PNSpace.gutter * 2;
  return _showLayer(context, onClosed: onClosed, (ctx, close) {
    return ListenableBuilder(
      listenable: controller,
      builder: (ctx, _) {
        final item = controller.find(id);
        if (item == null) return const SizedBox();
        void say(String m) {
          close();
          if (m.isNotEmpty) toast(m);
        }

        final docked = controller.isDocked(id);
        final app = item is AppItem ? item : null;
        final isAppNow = app?.app == PNApp.appnow;
        final size = docked ? TileSize.icon : item.size;
        final isWidget = item is! FolderItem && size.isWidget;
        // App icon first (the smallest), then the widget sizes the app has.
        // Quick actions has no app, so it has no icon size.
        final sizes = switch (item) {
          ShortcutsItem() => const [TileSize.s, TileSize.m, TileSize.l],
          AppItem(:final app) when !docked && !isAppNow => [TileSize.icon, ...widgetSizesFor(app)],
          _ => const <TileSize>[],
        };
        // iOS 26: the item stays where it is; the menu opens on top of it,
        // Remove first, the size row at the bottom. Changing the size
        // resizes the real item underneath.
        final start = anchor0;
        return Stack(
          children: [
            // The pressed item stays sharp and lifted, exactly where it is.
            _LiveItem(
              rect: anchor,
              // Laid out at the item's final size (like the grid cell) so a
              // resize never squeezes its content mid-animation.
              child: OverflowBox(
                alignment: Alignment.topLeft,
                minWidth: HomeGrid.width(size, row),
                maxWidth: HomeGrid.width(size, row),
                minHeight: HomeGrid.height(size, row),
                maxHeight: HomeGrid.height(size, row),
                child: HomeItemView(
                  item: item,
                  size: size,
                  settings: controller.settings,
                  hooks: WidgetHooks(open: (_, [_]) {}),
                  interactive: false,
                ),
              ),
            ),
            CustomSingleChildLayout(
              delegate: _AnchorLayout(anchor: start, padding: MediaQuery.paddingOf(ctx)),
              child: _Lift(
                alignment: Alignment.topLeft,
                child: GlassMenu(
                  sections: [
                    [
                      GlassMenuRow(
                        label: switch (item) {
                          FolderItem() => 'Remove Folder',
                          _ when isWidget => 'Remove Widget',
                          _ => 'Remove App',
                        },
                        icon: PNGlyph.minusCircle,
                        destructive: true,
                        onTap: isAppNow
                            ? null
                            : () {
                                close();
                                onRemove(id);
                              },
                      ),
                      if (item is FolderItem)
                        GlassMenuRow(
                          label: 'Rename Folder',
                          icon: PNGlyph.edit,
                          onTap: () {
                            close();
                            onOpenFolder(id);
                          },
                        ),
                      if (isWidget)
                        GlassMenuRow(
                          label: 'Edit Widget',
                          icon: PNGlyph.info,
                          onTap: () {
                            close();
                            onEditWidget(id);
                          },
                        ),
                      if (item is AppItem && controller.canDock(id))
                        GlassMenuRow(
                          label: docked ? 'Remove from Dock' : 'Add to Dock',
                          icon: PNGlyph.dockIn,
                          onTap: () => say(controller.toggleDock(id)),
                        ),
                      GlassMenuRow(
                        label: 'Edit Home Screen',
                        icon: PNGlyph.device,
                        onTap: () {
                          close();
                          onEdit();
                        },
                      ),
                    ],
                  ],
                  footer: isAppNow ? 'All Apps holds every app, so it always stays on Home.' : null,
                  bottom: sizes.isEmpty
                      ? null
                      : _SizeRow(sizes: sizes, value: size, onChanged: (s) => controller.setSize(id, s)),
                ),
              ),
            ),
          ],
        );
      },
    );
  });
}

/// Long-press on empty Home space: Add Widget · Customize · Edit Home Screen,
/// anchored near the finger.
HomeMenuHandle showHomeSpaceMenu(
  BuildContext context, {
  required Offset at,
  required VoidCallback onAddWidget,
  required VoidCallback onCustomize,
  required VoidCallback onEdit,
}) {
  final screen = MediaQuery.sizeOf(context);
  final pad = MediaQuery.paddingOf(context);
  const w = GlassMenu.width, h = 170.0;
  final left = (at.dx - w / 2).clamp(PNSpace.edge, screen.width - w - PNSpace.edge);
  final top = (at.dy - h - 12).clamp(pad.top + 8, screen.height - h - pad.bottom - 8);
  return _showLayer(context, (ctx, close) {
    void run(VoidCallback f) {
      close();
      f();
    }

    return Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          child: _Lift(
            child: GlassMenu(
              sections: [
                [
                  GlassMenuRow(label: 'Add Widget', icon: PNGlyph.widgetAdd, onTap: () => run(onAddWidget)),
                  GlassMenuRow(label: 'Customize', icon: PNGlyph.palette, onTap: () => run(onCustomize)),
                  GlassMenuRow(label: 'Edit Home Screen', icon: PNGlyph.device, onTap: () => run(onEdit)),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  });
}

/// Long-press on a recent person in the Transfer widget.
HomeMenuHandle showPersonMenu(BuildContext context, {required Recipient person, required OpenApp open}) {
  return _showLayer(context, (ctx, close) {
    void go(String action) {
      close();
      open(PNApp.transfer, '$action · ${person.firstName}');
    }

    final c = ctx.pn.colors;
    return Center(
      child: _Lift(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: person.color,
                border: Border.all(color: Colors.white.withValues(alpha: .6), width: 2),
              ),
              alignment: Alignment.center,
              child: Text(person.initials, style: PNTypography.titleL.copyWith(color: PNPalette.ink)),
            ),
            const SizedBox(height: 8),
            Text(person.name, style: PNTypography.bodySemi.copyWith(color: Colors.white)),
            Text(
              'Last sent ${pnTaka(person.lastAmount, decimals: false)}',
              style: PNTypography.caption1.copyWith(color: Colors.white.withValues(alpha: c.isDark ? .7 : .9)),
            ),
            const SizedBox(height: 14),
            GlassMenu(
              sections: [
                [
                  GlassMenuRow(label: 'Send', icon: PNGlyph.send, onTap: () => go('Send')),
                  GlassMenuRow(label: 'Request', icon: PNGlyph.request, onTap: () => go('Request')),
                  GlassMenuRow(label: 'History', icon: PNGlyph.history, onTap: () => go('History')),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  });
}

/// iOS 26 context menu panel on real Liquid Glass (r30), clear enough for the
/// colours behind it to show. No dividers: the row under the finger gets a
/// rounded highlight, and the finger can slide across rows before lifting.
/// [sections] are set apart by a wider gap (the destructive group).
class GlassMenu extends StatefulWidget {
  const GlassMenu({super.key, required this.sections, this.header, this.footer, this.bottom});

  static const double width = 258;

  final List<List<GlassMenuRow>> sections;
  final Widget? header;
  final String? footer;

  /// Pinned under the rows (the size row, as on iOS).
  final Widget? bottom;

  @override
  State<GlassMenu> createState() => _GlassMenuState();
}

class _GlassMenuState extends State<GlassMenu> {
  final _keys = <GlobalKey>[];
  int? _hot;

  List<GlassMenuRow> get _rows => [for (final s in widget.sections) ...s];

  int? _rowAt(Offset global) {
    for (var i = 0; i < _keys.length; i++) {
      final box = _keys[i].currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      if ((box.localToGlobal(Offset.zero) & box.size).contains(global)) {
        return _rows[i].onTap == null ? null : i;
      }
    }
    return null;
  }

  void _track(Offset global) {
    final i = _rowAt(global);
    if (i != _hot) setState(() => _hot = i);
  }

  void _release() {
    final i = _hot;
    setState(() => _hot = null);
    if (i != null) _rows[i].onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final rows = _rows;
    while (_keys.length < rows.length) {
      _keys.add(GlobalKey());
    }
    var k = 0;
    return SizedBox(
      width: GlassMenu.width,
      child: PNNativeGlass(
        radius: 30,
        overlay: true,
        // Clear glass: a faint white lift for text, never a dark fill.
        tint: Colors.white.withValues(alpha: c.isDark ? .06 : .3),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.header != null)
                Padding(padding: const EdgeInsets.fromLTRB(10, 4, 10, 6), child: widget.header),
              Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) => _track(e.position),
                onPointerMove: (e) => _track(e.position),
                onPointerUp: (_) => _release(),
                onPointerCancel: (_) => setState(() => _hot = null),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var s = 0; s < widget.sections.length; s++) ...[
                      if (s > 0) const SizedBox(height: 8),
                      for (final row in widget.sections[s])
                        () {
                          final i = k++;
                          return KeyedSubtree(
                            key: _keys[i],
                            child: row._build(context, highlighted: _hot == i),
                          );
                        }(),
                    ],
                  ],
                ),
              ),
              if (widget.footer != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
                  child: Text(widget.footer!, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                ),
              if (widget.bottom != null)
                Padding(padding: const EdgeInsets.fromLTRB(10, 6, 10, 2), child: widget.bottom),
            ],
          ),
        ),
      ),
    );
  }
}

/// Menu row (iOS 26): 52pt, glyph on the left, 17pt label. Destructive rows
/// are red. Taps are handled by [GlassMenu] so a finger can slide between rows.
class GlassMenuRow extends StatelessWidget {
  const GlassMenuRow({super.key, required this.label, this.icon, this.onTap, this.destructive = false});

  final String label;
  final PNGlyph? icon;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) => _build(context, highlighted: false);

  Widget _build(BuildContext context, {required bool highlighted}) {
    final c = context.pn.colors;
    final fg = (destructive ? c.danger : c.textPrimary).withValues(alpha: onTap == null ? .4 : 1);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        height: 52,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: highlighted ? Colors.white.withValues(alpha: c.isDark ? .18 : .5) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            if (icon != null) ...[PNIcon(icon!, size: 20, color: fg), const SizedBox(width: 14)],
            Expanded(
              child: Text(label, style: PNTypography.bodyMedium.copyWith(color: fg, fontSize: 17)),
            ),
          ],
        ),
      ),
    );
  }
}

/// iOS widget size row: a button per size, drawn as the widget's shape with
/// faint inner lines; the selected one sits on a glass pill.
class _SizeRow extends StatelessWidget {
  const _SizeRow({required this.sizes, required this.value, required this.onChanged});

  final List<TileSize> sizes;
  final TileSize value;
  final ValueChanged<TileSize> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final s in sizes)
          PNPressable(
            onTap: () => onChanged(s),
            scale: .9,
            semanticLabel: '${s.label} size',
            child: SizedBox(
              width: 56,
              height: 42,
              child: () {
                final mark = Center(
                  child: CustomPaint(
                    size: const Size(28, 24),
                    painter: _SizeShape(s, s == value ? c.textPrimary : c.textSecondary),
                  ),
                );
                return s == value
                    ? PNNativeGlass(
                        radius: 21,
                        overlay: true,
                        tint: Colors.white.withValues(alpha: c.isDark ? .2 : .6),
                        child: mark,
                      )
                    : mark;
              }(),
            ),
          ),
      ],
    );
  }
}

/// Size glyph in Apple's style: a rounded outline of the size's shape with a
/// filled dot at the top left; the bigger sizes add faint content lines.
/// App icon = small square, Small = square, Medium = wide rectangle,
/// Large = large rectangle.
class _SizeShape extends CustomPainter {
  _SizeShape(this.size, this.color);
  final TileSize size;
  final Color color;

  @override
  void paint(Canvas canvas, Size box) {
    final (w, h, lines) = switch (size) {
      TileSize.icon => (13.0, 13.0, 0),
      TileSize.s => (18.0, 18.0, 0),
      TileSize.m => (26.0, 15.0, 0),
      TileSize.l => (22.0, 24.0, 3),
    };
    final rect = Rect.fromCenter(center: box.center(Offset.zero), width: w, height: h);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(w < 15 ? 3.5 : 4.5)),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    final dot = w < 15 ? 2.2 : 2.6;
    canvas.drawCircle(rect.topLeft + Offset(3.6 + dot / 2, 3.6 + dot / 2), dot, Paint()..color = color);
    final line = Paint()
      ..color = color.withValues(alpha: .5)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < lines; i++) {
      final y = rect.top + 11 + i * 4;
      canvas.drawLine(Offset(rect.left + 4, y), Offset(rect.right - (i == lines - 1 ? 9 : 4), y), line);
    }
  }

  @override
  bool shouldRepaint(_SizeShape old) => old.size != size || old.color != color;
}

class _MenuLayer extends StatefulWidget {
  const _MenuLayer({super.key, required this.builder, required this.onClosed});

  final Widget Function(BuildContext context, VoidCallback close) builder;
  final VoidCallback onClosed;

  @override
  State<_MenuLayer> createState() => _MenuLayerState();
}

class _MenuLayerState extends State<_MenuLayer> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: PNMotion.base)..forward();
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    PNNativeGlass.cover();
  }

  Future<void> close() async {
    if (_closing) return;
    _closing = true;
    await _a.reverse();
    widget.onClosed();
  }

  @override
  void dispose() {
    PNNativeGlass.uncover();
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return _LiftScope(
      animation: _a,
      child: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              label: 'Close menu',
              button: true,
              child: GestureDetector(
                onTap: close,
                child: FadeTransition(
                  opacity: _a,
                  // Like iOS: no blur, just a low-opacity black overlay; the
                  // pressed item and the menu sit on top of it.
                  child: ColoredBox(
                    color: Colors.black.withValues(alpha: c.isDark ? .35 : .22),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
          Material(type: MaterialType.transparency, child: widget.builder(context, close)),
        ],
      ),
    );
  }
}

class _LiftScope extends InheritedWidget {
  const _LiftScope({required this.animation, required super.child});
  final Animation<double> animation;

  @override
  bool updateShouldNotify(_LiftScope old) => old.animation != animation;
}

class _Lift extends StatelessWidget {
  const _Lift({required this.child, this.alignment = Alignment.center});
  final Widget child;

  /// Where it grows from (the item's corner for the anchored menu).
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final a = context.dependOnInheritedWidgetOfExactType<_LiftScope>()!.animation;
    final curved = CurvedAnimation(parent: a, curve: PNMotion.press);
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(alignment: alignment, scale: Tween(begin: .9, end: 1.0).animate(curved), child: child),
    );
  }
}

/// Places the menu against the long-pressed item, like iOS: just below it
/// when there's room, otherwise just above, otherwise beside it (right, then
/// left); only if none fit does it overlap, kept on screen.
class _AnchorLayout extends SingleChildLayoutDelegate {
  _AnchorLayout({required this.anchor, required this.padding});
  final Rect anchor;
  final EdgeInsets padding;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) =>
      BoxConstraints.loose(Size(c.maxWidth, c.maxHeight - padding.vertical - 16));

  @override
  Offset getPositionForChild(Size size, Size child) {
    const m = PNSpace.edge, gap = 10.0;
    final top = padding.top + 8, bottom = size.height - padding.bottom - 8;
    final xAligned = anchor.left.clamp(m, size.width - child.width - m);
    double yClamp(double y) => y.clamp(top, bottom - child.height);
    // Below.
    if (anchor.bottom + gap + child.height <= bottom) return Offset(xAligned, anchor.bottom + gap);
    // Above.
    if (anchor.top - gap - child.height >= top) return Offset(xAligned, anchor.top - gap - child.height);
    // Right, then left.
    if (anchor.right + gap + child.width <= size.width - m) {
      return Offset(anchor.right + gap, yClamp(anchor.top));
    }
    if (anchor.left - gap - child.width >= m) {
      return Offset(anchor.left - gap - child.width, yClamp(anchor.top));
    }
    // Nothing fits beside it: overlap, on screen.
    return Offset(xAligned, yClamp(anchor.top));
  }

  @override
  bool shouldRelayout(_AnchorLayout old) => old.anchor != anchor || old.padding != padding;
}

/// The long-pressed item drawn sharp above the diffused Home Screen, lifted a
/// little, tracking the real item's rect every frame (it moves and resizes
/// when the size changes from the menu).
class _LiveItem extends StatefulWidget {
  const _LiveItem({required this.rect, required this.child});
  final Rect Function() rect;
  final Widget child;

  @override
  State<_LiveItem> createState() => _LiveItemState();
}

class _LiveItemState extends State<_LiveItem> with SingleTickerProviderStateMixin {
  late Rect _rect = widget.rect();
  late final Ticker _ticker = createTicker((_) {
    final r = widget.rect();
    if (r != _rect) setState(() => _rect = r);
  })..start();

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = context.dependOnInheritedWidgetOfExactType<_LiftScope>()!.animation;
    final t = CurvedAnimation(parent: a, curve: PNMotion.press);
    return Positioned.fromRect(
      rect: _rect,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: t,
          builder: (context, child) => Transform.scale(
            scale: 1 + .03 * t.value,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(PNRadius.card),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .28 * t.value),
                    blurRadius: 30,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: child,
            ),
          ),
          child: Material(type: MaterialType.transparency, child: widget.child),
        ),
      ),
    );
  }
}

/// A glass context menu opened on [anchor] (a global rect) over the dimmed
/// screen, like the Home long-press menu. [rows] gets `close` to dismiss;
/// [apart] is a second group set off from the first (a destructive row).
HomeMenuHandle showAnchoredMenu(
  BuildContext context, {
  required Rect anchor,
  required List<GlassMenuRow> Function(VoidCallback close) rows,
  List<GlassMenuRow> Function(VoidCallback close)? apart,
}) => _showLayer(
  context,
  (ctx, close) => CustomSingleChildLayout(
    delegate: _AnchorLayout(anchor: anchor, padding: MediaQuery.paddingOf(ctx)),
    child: _Lift(
      alignment: Alignment.topLeft,
      child: GlassMenu(sections: [rows(close), if (apart != null) apart(close)]),
    ),
  ),
);
