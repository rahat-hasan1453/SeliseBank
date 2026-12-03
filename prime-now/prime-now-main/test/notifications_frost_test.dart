import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/home/home_frost.dart';
import 'package:prime_now/features/notifications/frost/frost_notice_data.dart';

final _store = FrostNoticeStore.instance;

Future<void> _openNotifications(WidgetTester t) async {
  t.view.physicalSize = const Size(402, 874) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  addTearDown(_store.reset);
  _store.reset();
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const HomeFrost()));
  await t.pump(const Duration(milliseconds: 100));
  await t.tap(find.bySemanticsLabel('Notifications'));
  await _wait(t);
}

/// Home's shader never stops, so step time instead of settling.
Future<void> _wait(WidgetTester t, [int ms = 700]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('the bell shows the unread count and opens Notifications in sections', (t) async {
    t.view.physicalSize = const Size(402, 874) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    _store.reset();
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const HomeFrost()));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('4'), findsOneWidget); // the badge on the bell
    await t.tap(find.bySemanticsLabel('Notifications'));
    await _wait(t);
    expect(find.text('NEEDS YOUR ACTION'), findsOneWidget);
    expect(find.text('Add a photo for your nominees'), findsOneWidget);
    expect(find.textContaining('৳ 8,400', findRichText: true), findsOneWidget); // the bill's amount, large
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('4 unread'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the Offers filter shows only offers; Mark all read clears the dots', (t) async {
    await _openNotifications(t);
    await t.tap(find.text('Offers'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Higher FD rates are here'), findsOneWidget);
    expect(find.text('Add a photo for your nominees'), findsNothing);
    await t.tap(find.text('Mark all read'));
    await t.pump(const Duration(milliseconds: 300));
    expect(_store.unread, 0);
    expect(find.text('All caught up'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('swiping a notification away removes it, and Undo brings it back', (t) async {
    await _openNotifications(t);
    final before = _store.notices.length;
    await t.drag(find.text('An agent has joined your chat'), const Offset(-500, 0));
    await _wait(t, 800);
    expect(_store.notices.length, before - 1);
    expect(find.text('An agent has joined your chat'), findsNothing);
    await t.tap(find.text('Undo'));
    await _wait(t, 300);
    expect(_store.notices.length, before);
    expect(find.text('An agent has joined your chat'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
