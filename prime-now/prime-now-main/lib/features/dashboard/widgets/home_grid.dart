import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design_system/design_system.dart';
import '../data/home_controller.dart';
import 'edit_mode.dart';
import 'home_tiles.dart';

/// Callbacks the grid needs from the screen.
class HomeGridActions {
  const HomeGridActions({
    required this.openApp,
    required this.openFolder,
    required this.showMenu,
    required this.holdToEdit,
    required this.toast,
    required this.remove,
    required this.hooksFor,
  });

  final OpenApp openApp;
  final void Function(String folderId) openFolder;

  /// Long-press menu for [id], opened on the item at [anchor] (global rect).
  final void Function(String id, Rect Function() anchor) showMenu;

  /// Long-press held past the menu → close the menu and start editing.
  final VoidCallback holdToEdit;
  final void Function(String message) toast;

  /// Minus badge: confirms, then removes.
  final void Function(String id) remove;

  /// Widget callbacks for the item [id] (Edit Widget, person menu).
  final WidgetHooks Function(String id) hooksFor;
}

/// The Home grid: equal cells, four to a row, with each tile (icon 1×1,
/// Small 2×2, Medium 4×2, Large 4×4) in the first free cells that fit. Tiles
/// glide to their new cells when the layout changes.
class HomeGridView extends StatelessWidget {
  const HomeGridView({super.key, required this.controller, required this.actions});

  final HomeController controller;
  final HomeGridActions actions;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final row = box.maxWidth;
        final items = controller.layout;
        final sizes = [for (final it in items) it.size];
        final cells = HomeGrid.pack(sizes);
        final rows = HomeGrid.rows(sizes);
        return SizedBox(
          width: row,
          height: rows == 0 ? 0 : rows * HomeGrid.iconHeight + (rows - 1) * HomeGrid.rowGap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < items.length; i++)
                AnimatedPositioned(
                  key: ValueKey(items[i].id),
                  duration: PNMotion.base,
                  curve: PNMotion.press,
                  left: HomeGrid.origin(cells[i].$1, cells[i].$2, row).dx,
                  top: HomeGrid.origin(cells[i].$1, cells[i].$2, row).dy,
                  width: HomeGrid.width(sizes[i], row),
                  height: HomeGrid.height(sizes[i], row),
                  child: HomeCell(
                    item: items[i],
                    index: i,
                    width: HomeGrid.width(sizes[i], row),
                    height: HomeGrid.height(sizes[i], row),
                    controller: controller,
                    actions: actions,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class HomeCell extends StatefulWidget {
  const HomeCell({
    super.key,
    required this.item,
    required this.index,
    required this.width,
    required this.height,
    required this.controller,
    required this.actions,
  });

  final HomeItem item;
  final int index;
  final double width;
  final double height;
  final HomeController controller;
  final HomeGridActions actions;

  @override
  State<HomeCell> createState() => _HomeCellState();
}

enum _Hover { none, before, after, merge }

class _HomeCellState extends State<HomeCell> {
  static const _holdToEdit = Duration(milliseconds: 820); // 1300ms total, like iOS
  Timer? _hold;
  bool _pressing = false;
  _Hover _hover = _Hover.none;

  HomeItem get item => widget.item;
  bool get _small => item is AppItem && (item as AppItem).size == TileSize.icon;
  bool get _mergeable => _small || item is FolderItem;

  @override
  void dispose() {
    _hold?.cancel();
    super.dispose();
  }

  Rect? _last;

  /// This cell's global rect (the last known one once it's gone).
  Rect _rect() {
    final box = mounted ? context.findRenderObject() as RenderBox? : null;
    if (box != null && box.attached && box.hasSize) _last = box.localToGlobal(Offset.zero) & box.size;
    return _last ?? Rect.zero;
  }

  void _onLongPressStart(LongPressStartDetails _) {
    setState(() => _pressing = false);
    HapticFeedback.mediumImpact();
    widget.actions.showMenu(item.id, _rect);
    _hold = Timer(_holdToEdit, () {
      HapticFeedback.heavyImpact();
      widget.actions.holdToEdit();
    });
  }

  void _endHold() {
    _hold?.cancel();
    if (_pressing) setState(() => _pressing = false);
  }

  _Hover _zone(String srcId, Offset global) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return _Hover.none;
    final p = box.globalToLocal(global);
    final fx = p.dx / box.size.width, fy = p.dy / box.size.height;
    final src = widget.controller.find(srcId);
    final srcSmall = src is AppItem && src.size == TileSize.icon && !widget.controller.isDocked(src.id);
    if (srcSmall && _mergeable && fx > .2 && fx < .8 && fy > .1 && fy < .75) return _Hover.merge;
    return fx >= .5 ? _Hover.after : _Hover.before;
  }

  void _accept(String id, Offset global) {
    final zone = _zone(id, global);
    setState(() => _hover = _Hover.none);
    final c = widget.controller;
    if (zone == _Hover.merge) {
      final r = c.merge(id, item.id);
      if (r.toast != null) widget.actions.toast(r.toast!);
      if (r.openFolder != null) widget.actions.openFolder(r.openFolder!);
      if (r.toast != null || r.openFolder != null) return;
    }
    c.move(id, item.id, after: zone == _Hover.after);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.controller.editing;
    final height = widget.height;
    final hooks = widget.actions.hooksFor(item.id);

    Widget tile = HomeItemView(
      item: item,
      settings: widget.controller.settings,
      hooks: WidgetHooks(
        open: (app, [action]) {
          if (!editing) widget.actions.openApp(app, action);
        },
        editSettings: hooks.editSettings,
        personMenu: hooks.personMenu,
        addMoney: editing ? null : hooks.addMoney,
        checklistTask: editing ? null : hooks.checklistTask,
        hideChecklist: editing ? null : hooks.hideChecklist,
        locked: editing ? null : hooks.locked,
      ),
      onOpenFolder: () => widget.actions.openFolder(item.id),
    );
    // Size changes snap to the new cell and the grid reflows around it.
    tile = AnimatedTile(width: widget.width, height: height, child: tile);

    if (editing) {
      // In edit mode only folders stay tappable (to manage their apps). AbsorbPointer
      // (not IgnorePointer) so the Draggable above still receives the drag.
      tile = AbsorbPointer(absorbing: item is! FolderItem, child: tile);
      tile = Jiggle(active: true, widget: !_small, phase: widget.index, child: tile);
      final removable = !(item is AppItem && (item as AppItem).app == PNApp.appnow);
      tile = Stack(
        clipBehavior: Clip.none,
        children: [
          tile,
          if (removable)
            Positioned(
              left: _small ? -4 : -14,
              top: _small ? -12 : -16,
              child: MinusBadge(semanticLabel: 'Remove ${item.title}', onTap: () => widget.actions.remove(item.id)),
            ),
        ],
      );
      // A short hold picks the tile up, so a plain swipe still scrolls Home.
      tile = LongPressDraggable<String>(
        data: item.id,
        delay: const Duration(milliseconds: 180),
        hapticFeedbackOnStart: false,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        onDragStarted: HapticFeedback.selectionClick,
        feedback: _DragGhost(
          width: widget.width,
          height: height,
          child: HomeItemView(item: item, settings: widget.controller.settings, hooks: hooks, interactive: false),
        ),
        childWhenDragging: Opacity(opacity: .25, child: tile),
        child: tile,
      );
    } else {
      tile = GestureDetector(
        onLongPressDown: (_) => setState(() => _pressing = true),
        onLongPressCancel: _endHold,
        onLongPressStart: _onLongPressStart,
        onLongPressEnd: (_) => _endHold(),
        // Desktop / web parity with the prototype's contextmenu handler.
        onSecondaryTap: () => widget.actions.showMenu(item.id, _rect),
        child: AnimatedScale(
          scale: _pressing ? 1.03 : 1,
          duration: const Duration(milliseconds: 480),
          curve: Curves.easeOut,
          child: tile,
        ),
      );
    }

    return DragTarget<String>(
      onWillAcceptWithDetails: (d) => editing && d.data != item.id,
      onMove: (d) {
        final z = _zone(d.data, d.offset);
        if (z != _hover) setState(() => _hover = z);
      },
      onLeave: (_) => setState(() => _hover = _Hover.none),
      onAcceptWithDetails: (d) => _accept(d.data, d.offset),
      builder: (context, _, _) => AnimatedScale(
        scale: _hover == _Hover.merge ? 1.08 : 1,
        duration: PNMotion.fast,
        curve: PNMotion.press,
        child: AnimatedSlide(
          offset: switch (_hover) {
            _Hover.before => const Offset(.04, 0),
            _Hover.after => const Offset(-.04, 0),
            _ => Offset.zero,
          },
          duration: PNMotion.fast,
          curve: PNMotion.press,
          child: tile,
        ),
      ),
    );
  }
}

class _DragGhost extends StatelessWidget {
  const _DragGhost({required this.width, required this.height, required this.child});

  final double width;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => FractionalTranslation(
    translation: const Offset(-.5, -.5),
    child: Transform.scale(
      scale: 1.1,
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(width: width, height: height, child: child),
      ),
    ),
  );
}
