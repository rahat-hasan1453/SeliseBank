import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design_system/design_system.dart';
import '../data/home_controller.dart';
import '../widgets/home_tiles.dart';
import 'home_menu.dart';
import '../../../brand/brand_config.dart';

/// App NOW: a folder-style glass panel over the dimmed Home with every app
/// that isn't on Home. A tap opens the app; a long press offers Add to Home
/// or Add Widget. It scales up like a folder; a tap outside or Back closes it.
Future<void> showAppNow(
  BuildContext context, {
  required HomeController controller,
  required OpenApp onOpen,
  required void Function(PNApp app) onAddWidget,
}) {
  return Navigator.of(context).push(
    HomeOverlayRoute(
      duration: PNMotion.slow,
      builder: (_) => AppNowPanel(controller: controller, onOpen: onOpen, onAddWidget: onAddWidget),
    ),
  );
}

class AppNowPanel extends StatelessWidget {
  const AppNowPanel({super.key, required this.controller, required this.onOpen, required this.onAddWidget});

  final HomeController controller;
  final OpenApp onOpen;
  final void Function(PNApp app) onAddWidget;

  /// Long press: Add to Home or Add Widget, under the app.
  void _menu(BuildContext context, BuildContext itemContext, PNApp app) {
    HapticFeedback.mediumImpact();
    final box = itemContext.findRenderObject()! as RenderBox;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    final nav = Navigator.of(context);
    showAnchoredMenu(
      context,
      anchor: anchor,
      rows: (close) => [
        GlassMenuRow(
          label: 'Add to Home',
          icon: PNGlyph.home,
          onTap: () {
            close();
            controller.addToHome(app);
            nav.maybePop();
          },
        ),
        GlassMenuRow(
          label: 'Add Widget',
          icon: PNGlyph.plus,
          onTap: () {
            close();
            nav.maybePop();
            onAddWidget(app);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final a = ModalRoute.of(context)!.animation!;
    final curved = CurvedAnimation(parent: a, curve: PNMotion.sheet);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = context.pn.colors;
        final apps = controller.offHome;
        final ink = c.isDark ? Colors.white : PNPalette.ink;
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
                    Text('All Apps', style: PNTypography.greeting.copyWith(fontSize: 24, color: ink)),
                    const SizedBox(height: 4),
                    Text(
                      'Every ${Brand.app} app in one place',
                      style: PNTypography.caption1.copyWith(color: ink.withValues(alpha: .8)),
                    ),
                    const SizedBox(height: 16),
                    if (apps.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(
                          'Every app is on your Home.',
                          style: PNTypography.body.copyWith(color: ink),
                        ),
                      )
                    else ...[
                      PNGlass(
                        radius: BorderRadius.circular(PNRadius.card),
                        color: c.isDark ? null : Colors.white.withValues(alpha: .72),
                        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 6),
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          runSpacing: 10,
                          children: [
                            for (final app in apps)
                              SizedBox(
                                width: 102,
                                height: 98,
                                child: Builder(
                                  builder: (itemContext) => PNAppIcon(
                                    app,
                                    onLongPress: () => _menu(context, itemContext, app),
                                    onTap: () {
                                      Navigator.of(context).maybePop();
                                      onOpen(app);
                                    },
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Long press an app to add it back to Home.',
                        style: PNTypography.caption1.copyWith(color: ink.withValues(alpha: .8)),
                      ),
                    ],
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
