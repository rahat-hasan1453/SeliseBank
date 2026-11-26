import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import 'package:prime_now/features/transactions/transactions_sheet.dart';

/// A sheet that's asked to close always closes: never an empty scrim left
/// over Home with every later close ignored (business, 16 Nov 2026).
Future<void> _settle(WidgetTester t, [int n = 14]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

final _now = DateTime(2026, 11, 16, 12);

Future<BuildContext> _home(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  late BuildContext home;
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Builder(
        builder: (c) {
          home = c;
          return const Scaffold(body: Center(child: Text('Home')));
        },
      ),
    ),
  );
  return home;
}

Future<void> _openDetails(WidgetTester t) async {
  await t.tap(find.text('RAFIQ HASAN').first);
  await _settle(t, 6);
  expect(find.text('Transaction details'), findsOneWidget);
}

void main() {
  testWidgets('Transactions: a drag down from Details closes the sheet', (t) async {
    final home = await _home(t);
    showTransactionsSheet(home, now: _now);
    await _settle(t);
    await _openDetails(t);
    await t.timedDrag(find.byType(DraggableScrollableSheet), const Offset(0, 760), const Duration(milliseconds: 300));
    await _settle(t);
    expect(find.text('Home').hitTestable(), findsOneWidget);
    expect(find.byType(DraggableScrollableSheet), findsNothing);
  });

  testWidgets('Transactions: the scrim closes it from Details', (t) async {
    final home = await _home(t);
    showTransactionsSheet(home, now: _now);
    await _settle(t);
    await _openDetails(t);
    await t.tapAt(const Offset(195, 30));
    await _settle(t);
    expect(find.text('Home').hitTestable(), findsOneWidget);
  });

  testWidgets('Collections: Show QR closes the sheet, then the QR opens', (t) async {
    final home = await _home(t);
    showTransactionsSheet(
      home,
      now: _now,
      title: 'Collections today',
      only: (_) => false,
      onShowQr: () => showGlassSheet<void>(
        home,
        builder: (_) => const SizedBox(height: 200, child: Text('Merchant QR')),
      ),
    );
    await _settle(t);
    await t.tap(find.bySemanticsLabel('Show QR').first);
    await _settle(t);
    expect(find.text('Merchant QR'), findsOneWidget);
    expect(find.text('Collections today'), findsNothing);
    Navigator.of(home).pop();
    await _settle(t);
    expect(find.text('Home').hitTestable(), findsOneWidget);
  });
}
