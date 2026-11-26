import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/widgets/home_dock.dart';

Future<void> _pumpHome(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const DashboardScreen()));
  await t.pump(const Duration(milliseconds: 100));
}

/// Lets route transitions, springs and toasts finish (the jiggle never settles).
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 30; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _app(String label) => find.widgetWithText(PNAppIcon, label);

Finder _inDock(Finder f) => find.descendant(of: find.byType(HomeDock), matching: f);

Finder _dockItem(String label) => _inDock(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label));

double _dockWidth(WidgetTester t) => t.getSize(find.byType(HomeDock)).width;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('HomeController Dock', () {
    test('the Dock is fixed: it holds no apps and nothing can be added', () {
      final h = HomeController();
      expect(h.dock, isEmpty);
      expect(h.canDock('statement'), isFalse);
      expect(h.canDock('transactions'), isFalse);
    });

    test('a saved Home that docked apps gets them on Home; Scan is the Bangla QR button now', () {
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
      expect(h.offHome, isNot(contains(PNApp.scan)));
    });
  });

  testWidgets('the Dock is Bangla QR and NOW Buddy; My QR is a Home app', (t) async {
    await _pumpHome(t);
    final items = t.widgetList<PNPressable>(
      _inDock(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel != null)),
    );
    expect([for (final i in items) i.semanticLabel], ['Bangla QR', 'NOW Buddy']);
    expect(_inDock(find.text('Scan')), findsNothing);
    expect(_inDock(find.text('My QR')), findsNothing);
    expect(_dockWidth(t), moreOrLessEquals(HomeDock.widthFor(2), epsilon: .5));
    expect(_app('My QR'), findsOneWidget);
  });

  testWidgets('Bangla QR opens the scanner', (t) async {
    await _pumpHome(t);
    await t.tap(_dockItem('Bangla QR'));
    await _settle(t);
    expect(find.byWidgetPredicate((w) => w.runtimeType.toString() == '_Scanner'), findsOneWidget);
  });

  testWidgets('NOW Buddy long-press offers its shortcuts only; Past chats opens the sheet', (t) async {
    await _pumpHome(t);
    await t.longPress(_dockItem('NOW Buddy'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Ask NOW Buddy'), findsOneWidget);
    expect(find.text('Scan & pay'), findsOneWidget);
    expect(find.text('Past chats'), findsOneWidget);
    expect(find.text('Remove from Dock'), findsNothing);
    expect(find.text('Edit Home Screen'), findsNothing);
    await t.tap(find.text('Past chats'));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Finished chats, kept for 90 days. Only you can see them.'), findsOneWidget);
  });

  testWidgets('a tap on NOW Buddy opens it (no toast)', (t) async {
    await _pumpHome(t);
    await t.tap(_dockItem('NOW Buddy'));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('how can I help?', findRichText: true), findsOneWidget);
  });

  testWidgets('scrolling down hides the labels; scrolling up brings them back', (t) async {
    await _pumpHome(t);
    expect(_inDock(find.text('NOW Buddy')), findsOneWidget);
    final full = t.getSize(find.byType(HomeDock)).height;
    await t.drag(find.byType(SingleChildScrollView), const Offset(0, -300));
    await _settle(t);
    expect(_inDock(find.text('NOW Buddy')), findsNothing);
    expect(t.getSize(find.byType(HomeDock)).height, lessThan(full));
    expect(_dockWidth(t), moreOrLessEquals(HomeDock.widthFor(2, compact: true), epsilon: .5));
    await t.drag(find.byType(SingleChildScrollView), const Offset(0, 120));
    await _settle(t);
    expect(_inDock(find.text('NOW Buddy')), findsOneWidget);
    expect(t.getSize(find.byType(HomeDock)).height, full);
  });
}
