import 'package:flutter/material.dart';

import '../theme/pn_theme.dart';
import '../tokens/pn_tokens.dart';
import 'pn_native_glass.dart';

/// Pushes an inset Liquid Glass sheet (Home's History, Pay Bill's All Billers).
/// [builder] gets the route's animation for [PNInsetSheet].
Future<T?> pushInsetSheet<T>(BuildContext context, Widget Function(Animation<double> animation) builder) =>
    Navigator.of(context).push<T>(
      PageRouteBuilder<T>(
        opaque: false,
        barrierDismissible: true,
        barrierLabel: 'Close',
        transitionDuration: PNMotion.sheetIn,
        reverseTransitionDuration: PNMotion.base,
        pageBuilder: (ctx, a, _) => builder(a),
      ),
    );

/// The inset sheet's shell: the 38% scrim, the sheet 8 pt in from the edges
/// (radius 34), dragged down below 0.2 to close, sliding in on [animation].
/// Dark mode lays a 25% black overlay on the glass; light mode tints it white.
/// [onClose] runs on a scrim tap or a drag down (it may run more than once:
/// guard the pop).
class PNInsetSheet extends StatelessWidget {
  const PNInsetSheet({
    super.key,
    required this.animation,
    required this.onClose,
    required this.builder,
    this.size = .92,
    this.stackKey,
    this.overlays = const [],
  });

  final Animation<double> animation;
  final VoidCallback onClose;

  /// The sheet's content on the sheet's own scroll controller.
  final Widget Function(BuildContext context, ScrollController scroll) builder;
  final double size;

  /// On the stack inside the glass (menus and toasts are placed against it).
  final Key? stackKey;

  /// Drawn over the content, inside the glass.
  final List<Widget> overlays;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final mq = MediaQuery.of(context);
    final curved = CurvedAnimation(parent: animation, curve: PNMotion.sheet, reverseCurve: Curves.easeIn);
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: onClose,
            child: FadeTransition(
              opacity: animation,
              child: ColoredBox(color: Colors.black.withValues(alpha: .38)),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(8, mq.padding.top + 8, 8, 8 + mq.padding.bottom),
          child: NotificationListener<DraggableScrollableNotification>(
            onNotification: (n) {
              if (n.extent < .2) onClose();
              return false;
            },
            child: DraggableScrollableSheet(
              initialChildSize: size,
              minChildSize: 0,
              maxChildSize: size,
              snap: true,
              builder: (context, scroll) => SlideTransition(
                position: Tween(begin: const Offset(0, 1.1), end: Offset.zero).animate(curved),
                child: PNNativeGlass(
                  radius: 34,
                  tint: c.isDark ? null : const Color(0x8CFFFFFF),
                  child: Stack(
                    key: stackKey,
                    children: [
                      if (c.isDark)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: .25),
                                borderRadius: BorderRadius.circular(34),
                              ),
                            ),
                          ),
                        ),
                      Positioned.fill(
                        child: Material(
                          type: MaterialType.transparency,
                          child: ScrollConfiguration(
                            behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                            child: ClipRRect(borderRadius: BorderRadius.circular(34), child: builder(context, scroll)),
                          ),
                        ),
                      ),
                      ...overlays,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The grabber at the top of a sheet.
class PNGrabber extends StatelessWidget {
  const PNGrabber({super.key});

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: PNSize.grabberW,
      height: PNSize.grabberH,
      margin: const EdgeInsets.only(bottom: PNSpace.x4),
      decoration: BoxDecoration(color: context.pn.colors.grabber, borderRadius: BorderRadius.circular(99)),
    ),
  );
}
