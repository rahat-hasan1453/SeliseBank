import 'package:flutter/material.dart';

import '../../app.dart' show RootRoute;
import '../../design_system/design_system.dart';
import 'business_mode.dart';

/// Business mode on screen: the business look and the business's own
/// screens, over the personal Home. While it's up, [appMode] is business, so
/// every module opened inside it works on the business account. Leaving
/// (⇄ Personal, or logging out) puts the app back in personal mode.
class BusinessShell extends StatefulWidget {
  const BusinessShell({super.key, required this.home});

  /// The business Home; [onPersonal] goes back to the personal Home.
  final Widget Function(VoidCallback onPersonal) home;

  /// Enters business mode from [context] (the SME mPIN screen on top of the
  /// personal Home): the business Home slides in from the right, in place of
  /// the mPIN screen, and slides back to reveal the personal Home.
  static void enter(BuildContext context, {required Widget Function(VoidCallback onPersonal) home}) {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: PNMotion.sheetIn,
        reverseTransitionDuration: PNMotion.sheetIn,
        pageBuilder: (_, _, _) => BusinessShell(home: home),
        transitionsBuilder: (_, a, _, child) => SlideTransition(
          position: Tween(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet, reverseCurve: PNMotion.sheet.flipped)),
          child: child,
        ),
      ),
    );
  }

  @override
  State<BusinessShell> createState() => _BusinessShellState();
}

class _BusinessShellState extends State<BusinessShell> {
  @override
  void initState() {
    super.initState();
    appMode.value = AppMode.business;
  }

  @override
  void dispose() {
    appMode.value = AppMode.personal;
    super.dispose();
  }

  /// Personal again as the business Home starts to leave, so the personal
  /// Home it reveals is already itself (it redraws on the switch).
  void _personal() {
    appMode.value = AppMode.personal;
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    // Transparent or Colorful is the person's (shared); the colours are
    // business's own, whatever the personal skin.
    final colorful = context.pn.colors.liquidIcons;
    return Theme(
      data: businessTheme(colorful: colorful),
      child: HeroControllerScope.none(
        child: Navigator(
          onGenerateRoute: (s) => RootRoute<void>(
            settings: s,
            // A demo switch (just opened, with activity) builds a fresh Home.
            builder: (_) => ListenableBuilder(
              listenable: Listenable.merge([businessData, smeBook]),
              builder: (_, _) => widget.home(_personal),
            ),
          ),
        ),
      ),
    );
  }
}
