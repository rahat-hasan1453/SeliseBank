import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import '../data/home_controller.dart';
import '../widgets/edit_mode.dart';
import '../widgets/home_tiles.dart';
import 'home_menu.dart';

/// Opened folder: editable name above a glass grid of its apps (3 columns).
Future<void> showFolder(
  BuildContext context, {
  required HomeController controller,
  required String folderId,
  required OpenApp onOpen,
}) {
  return Navigator.of(context).push(
    HomeOverlayRoute(
      duration: PNMotion.slow,
      builder: (ctx) => _FolderPanel(controller: controller, folderId: folderId, onOpen: onOpen),
    ),
  );
}

class _FolderPanel extends StatefulWidget {
  const _FolderPanel({required this.controller, required this.folderId, required this.onOpen});

  final HomeController controller;
  final String folderId;
  final OpenApp onOpen;

  @override
  State<_FolderPanel> createState() => _FolderPanelState();
}

class _FolderPanelState extends State<_FolderPanel> {
  late final TextEditingController _name;

  FolderItem? get _folder {
    final f = widget.controller.find(widget.folderId);
    return f is FolderItem ? f : null;
  }

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: _folder?.name ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = ModalRoute.of(context)!.animation!;
    final curved = CurvedAnimation(parent: a, curve: PNMotion.sheet);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final f = _folder;
        if (f == null) return const SizedBox();
        final c = context.pn.colors;
        final editing = widget.controller.editing;
        return Center(
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween(begin: .6, end: 1.0).animate(curved),
              child: SizedBox(
                width: 318,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: _name,
                      maxLength: 40,
                      textAlign: TextAlign.center,
                      cursorColor: c.link,
                      style: PNTypography.greeting.copyWith(
                        fontSize: 24,
                        color: c.isDark ? Colors.white : PNPalette.ink,
                      ),
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        counterText: '',
                        isDense: true,
                        semanticCounterText: '',
                        hintText: 'Folder name',
                      ),
                      onChanged: (v) => widget.controller.renameFolder(f.id, v.trim().isEmpty ? 'Folder' : v.trim()),
                    ),
                    const SizedBox(height: 16),
                    PNGlass(
                      radius: BorderRadius.circular(PNRadius.card),
                      color: c.isDark ? null : Colors.white.withValues(alpha: .72),
                      padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 6),
                      child: Wrap(
                        runSpacing: 10,
                        children: [
                          for (var i = 0; i < f.apps.length; i++)
                            SizedBox(
                              width: 102,
                              height: 98,
                              child: Stack(
                                clipBehavior: Clip.none,
                                alignment: Alignment.topCenter,
                                children: [
                                  Jiggle(
                                    active: editing,
                                    phase: i,
                                    child: PNAppIcon(f.apps[i], onTap: editing ? null : () => widget.onOpen(f.apps[i])),
                                  ),
                                  if (editing)
                                    Positioned(
                                      left: 0,
                                      top: -12,
                                      child: MinusBadge(
                                        semanticLabel: 'Remove ${f.apps[i].label}',
                                        onTap: () {
                                          if (widget.controller.removeFromFolder(f.id, f.apps[i])) {
                                            Navigator.of(context).maybePop();
                                          }
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
