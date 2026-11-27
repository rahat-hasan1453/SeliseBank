import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:prime_now/brand/feature_flags.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/contacts/contacts_screen.dart';
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';

Future<void> _pumpHome(WidgetTester t, {ThemeData? theme}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: theme ?? PNTheme.dark(), home: const DashboardScreen()));
  await t.pump(const Duration(milliseconds: 100));
}

/// Lets route transitions, springs and toasts finish (the jiggle never settles).
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 30; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _inBar(Finder f) => find.descendant(of: find.byType(PNNavBar), matching: f);

Finder _item(String label) => _inBar(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    // The wheel tests below run the wheel; the grid group switches to the default.
    FeatureFlags.moreMenu = MoreMenuStyle.wheel;
  });
  tearDown(() => FeatureFlags.moreMenu = MoreMenuStyle.grid);

  group('HomeController Dock', () {
    test('the Dock is fixed: it holds no apps and nothing can be added', () {
      final h = HomeController();
      expect(h.dock, isEmpty);
      expect(h.canDock('statement'), isFalse);
      expect(h.canDock('transactions'), isFalse);
    });

    test('a saved Home that docked apps gets them on Home; Scan lives in the nav bar', () {
      final h = HomeController();
      final saved = jsonDecode(HomeController().toJson()) as Map<String, Object?>;
      final layout = (saved['layout'] as List).cast<Map<String, Object?>>();
      layout.removeWhere((m) => m['app'] == 'statement' || m['app'] == 'myQr');
      saved['dock'] = ['scan', 'myQr', 'statement'];
      h.restore(jsonEncode(saved));
      expect(h.dock, isEmpty);
      bool onHome(PNApp a) => h.layout.any((it) => it is AppItem && it.app == a);
      expect(onHome(PNApp.statement), isTrue);
      expect(onHome(PNApp.myQr), isTrue);
      expect(onHome(PNApp.scan), isFalse);
    });
  });

  testWidgets('the nav bar matches Figma: 4 tabs in a capsule, then More; 16pt insets, 56pt tall', (t) async {
    await _pumpHome(t);
    final labels = [
      for (final p in t.widgetList<PNPressable>(
        _inBar(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel != null)),
      ))
        p.semanticLabel,
    ];
    expect(labels, ['Home', 'Analytics', 'Beneficiary', 'QR Code', 'More']);
    final bar = t.getRect(find.byType(PNNavBar));
    expect(bar.height, PNNavBar.height);
    expect(bar.left, 16);
    expect(bar.width, 358);
    expect(t.getSize(_item('More')).width, 56);
    expect(t.getSize(_item('Home')).width, moreOrLessEquals(73.5, epsilon: .01));
    expect(t.takeException(), isNull);
  });

  testWidgets('light theme renders without overflow', (t) async {
    await _pumpHome(t, theme: PNTheme.colorful());
    expect(find.byType(PNNavBar), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('QR Code opens the scanner', (t) async {
    await _pumpHome(t);
    await t.tap(_item('QR Code'));
    await _settle(t);
    expect(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_Scanner'), findsOneWidget);
  });

  testWidgets('Beneficiary opens My Bennys', (t) async {
    await _pumpHome(t);
    await t.tap(_item('Beneficiary'));
    await _settle(t);
    expect(find.byType(ContactsScreen), findsOneWidget);
  });

  testWidgets('More opens the app wheel; More (now close) and back shut it', (t) async {
    await _pumpHome(t);
    await t.tap(_item('More'));
    await _settle(t);
    expect(find.byType(PNArcMenu), findsOneWidget);
    // The wheel starts on the last app, fanned upward; the far end is hidden.
    expect(find.bySemanticsLabel('Settings'), findsOneWidget);
    expect(_item('Close menu'), findsOneWidget);
    await t.tap(_item('Close menu'));
    await _settle(t);
    expect(find.byType(PNArcMenu), findsNothing);
    expect(_item('More'), findsOneWidget);

    await t.tap(_item('More'));
    await _settle(t);
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(find.byType(PNArcMenu), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('dragging turns the wheel; tapping an app opens it and closes the wheel', (t) async {
    await _pumpHome(t);
    await t.tap(_item('More'));
    await _settle(t);
    final menu = find.byType(PNArcMenu);
    // Drag down by about two rows: two apps above Settings move into the slot.
    await t.dragFrom(t.getCenter(menu), const Offset(0, 120));
    await _settle(t);
    final sel = t.widget<Semantics>(
      find.descendant(
        of: menu,
        matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.selected == true),
      ),
    );
    expect(sel.properties.label, isNot('Settings'));
    await t.tap(find.descendant(of: menu, matching: find.text('Support')));
    await _settle(t);
    expect(find.byType(PNArcMenu), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('while More is open the four tabs fold away; only More (close) stays', (t) async {
    await _pumpHome(t);
    await t.tap(_item('More'));
    await _settle(t);
    for (final tab in ['Home', 'Analytics', 'Beneficiary', 'QR Code']) {
      expect(_item(tab).hitTestable(), findsNothing, reason: tab);
    }
    final pill = find.descendant(of: find.byType(PNNavBar), matching: find.byType(AnimatedOpacity)).first;
    expect(t.widget<AnimatedOpacity>(pill).opacity, 0);
    await t.tap(_item('Close menu'));
    await _settle(t);
    expect(t.widget<AnimatedOpacity>(pill).opacity, 1);
    expect(_item('Home').hitTestable(), findsOneWidget);
  });

  group('grid More menu', () {
    setUp(() => FeatureFlags.moreMenu = MoreMenuStyle.grid);

    testWidgets('the capsule grows into a 4-column panel over the tabs; a tile opens its app', (t) async {
      await _pumpHome(t);
      final capsule = t.getRect(_item('Home')).left;
      await t.tap(_item('More'));
      await _settle(t);
      final menu = find.byType(PNGridMenu);
      expect(menu, findsOneWidget);
      Rect tile(String label) => t.getRect(
        find.descendant(
          of: menu,
          matching: find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label),
        ),
      );
      // Four to a row, rows aligned, starting at the capsule's left edge.
      expect(tile('Transfer').top, tile('Add Money').top);
      expect(tile('Statement').top, greaterThan(tile('Transfer').bottom));
      expect(tile('Statement').left, tile('Transfer').left);
      expect(tile('Transfer').left, greaterThan(capsule));
      await t.tap(find.descendant(of: menu, matching: find.text('Support')));
      await _settle(t);
      expect(menu, findsNothing);
      expect(t.takeException(), isNull);
    });

    testWidgets('tapping outside folds the panel back', (t) async {
      await _pumpHome(t);
      await t.tap(_item('More'));
      await _settle(t);
      await t.tapAt(const Offset(40, 120));
      await _settle(t);
      expect(find.byType(PNGridMenu), findsNothing);
      expect(_item('More'), findsOneWidget);
    });
  });

  group('rail navigation', () {
    setUp(() => FeatureFlags.homeNav = HomeNavStyle.rail);
    tearDown(() => FeatureFlags.homeNav = HomeNavStyle.tabBar);

    Finder railIcon(String label) => find.descendant(
      of: find.byType(PNRailNav),
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == label && w.properties.button == true,
      ),
    );

    testWidgets('no tab bar: a slim rail on the right edge, flush with it, Analytics and QR pinned below', (t) async {
      await _pumpHome(t);
      expect(find.byType(PNNavBar), findsNothing);
      expect(find.byType(PNRailNav), findsOneWidget);
      expect(railIcon('Transfer'), findsOneWidget);
      expect(railIcon('Analytics'), findsOneWidget);
      expect(railIcon('QR Code'), findsOneWidget);
      // The rail is 36pt wide and sits against the right edge.
      final rail = t.getRect(find.descendant(of: find.byType(PNRailNav), matching: find.byType(ClipRRect)).first);
      expect(rail.right, 390);
      expect(rail.width, PNRailNav.width);
      // Pinned icons sit below the app icons.
      expect(t.getCenter(railIcon('QR Code')).dy, greaterThan(t.getCenter(railIcon('Transfer')).dy));
      expect(t.takeException(), isNull);
    });

    testWidgets('tapping an app icon opens it', (t) async {
      await _pumpHome(t);
      await t.tap(railIcon('QR Code'));
      await _settle(t);
      expect(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_Scanner'), findsOneWidget);
    });

    testWidgets('scrolling Home raises the rail, so it grows and shows more apps', (t) async {
      await _pumpHome(t);
      final before = t.getRect(find.descendant(of: find.byType(PNRailNav), matching: find.byType(ClipRRect)).first);
      await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -400));
      await _settle(t);
      final after = t.getRect(find.descendant(of: find.byType(PNRailNav), matching: find.byType(ClipRRect)).first);
      expect(after.top, lessThan(before.top));
      expect(after.bottom, before.bottom);
    });

    testWidgets('hold and slide: every app fans out, release opens the one under the finger', (t) async {
      await _pumpHome(t);
      final from = t.getCenter(railIcon('Transfer'));
      final g = await t.startGesture(from);
      await t.pump(const Duration(milliseconds: 400));
      // The dial is up: rows beside the rail, the first one chosen.
      expect(find.byType(PNArcRow), findsWidgets);
      await g.moveBy(const Offset(-4, 150));
      await t.pump(const Duration(milliseconds: 100));
      final chosen = t.widget<PNArcRow>(find.byWidgetPredicate((w) => w is PNArcRow && w.selected));
      expect(chosen.item.label, isNot('Transfer'));
      await g.up();
      await _settle(t);
      expect(find.byType(PNArcRow), findsNothing);
      expect(t.takeException(), isNull);
    });
  });
}
