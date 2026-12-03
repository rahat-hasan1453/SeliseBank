import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/card/frost/frost_card_insights_sheet.dart';
import 'package:prime_now/features/home/frost_sections.dart';
import 'package:prime_now/features/home/home_frost.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(402, 874) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

/// Home's shader never stops, so step time instead of settling.
Future<void> _wait(WidgetTester t, [int ms = 1000]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// A page with one button that opens the sheet on [card].
Future<void> _sheet(WidgetTester t, int card) async {
  _phone(t);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => FrostCardInsightsSheet.open(context, card: card),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await _wait(t);
}

String _tk(double v) => pnTaka(v, decimals: false);

void main() {
  testWidgets('the graph button under the Debit card opens its insights', (t) async {
    SharedPreferences.setMockInitialValues({'home.cardStyle': 'tilted'});
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    _phone(t);
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const HomeFrost(version: FrostHomeVersion.v1)));
    await t.pump(const Duration(milliseconds: 100));
    await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -250));
    await _wait(t, 500);
    await t.tap(find.bySemanticsLabel('Card insights'));
    await _wait(t);
    expect(find.text('Card insights'), findsOneWidget);
    expect(find.text('Debit card · VISA •• 0989'), findsOneWidget);
    expect(find.text('Spent this month'), findsOneWidget);
    expect(find.text('Pending · 2'), findsOneWidget);
    expect(find.text('Available balance'), findsOneWidget);
    expect(find.text('Expenses'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the Credit card: outstanding, pending list, available credit and the minimum due', (t) async {
    await _sheet(t, 1);
    expect(find.text('Credit card · VISA •• 5678'), findsOneWidget);
    expect(find.text('Blocked'), findsOneWidget);
    expect(find.text('of ${_tk(200000)} limit'), findsOneWidget);
    expect(find.text('Total outstanding'), findsOneWidget);
    expect(find.text(_tk(42350)), findsOneWidget);
    expect(find.text(_tk(7650)), findsOneWidget);
    expect(find.text(_tk(150000)), findsNWidgets(2)); // the ring and the row
    expect(find.text('Daraz'), findsNothing);
    await t.tap(find.text('Pending · 3'));
    await _wait(t, 400);
    expect(find.text('Daraz'), findsOneWidget);
    expect(find.text('Foodpanda'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Pay bill'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('Minimum due · 18 Dec'), findsOneWidget);
    expect(find.text(_tk(2118)), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the expense line switches between six months and this cycle', (t) async {
    await _sheet(t, 1);
    await t.scrollUntilVisible(find.text('Expenses'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text('December so far'), findsOneWidget);
    expect(find.text(_tk(14250)), findsOneWidget);
    await t.tap(find.text('This cycle'));
    await _wait(t);
    expect(find.text('Spent this cycle so far'), findsOneWidget);
    expect(find.text(_tk(42350)), findsNWidgets(2)); // the outstanding row and the line's total
    await t.tap(find.text('6 months'));
    await _wait(t);
    expect(find.text('December so far'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the eye keeps the available amount hidden; spending still shows', (t) async {
    _phone(t);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => FrostCardInsightsSheet.open(context, card: 0, hidden: true),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await _wait(t);
    expect(find.text(_tk(970800)), findsNothing);
    expect(find.text('৳ ••••••'), findsNWidgets(2));
    expect(find.text(_tk(9860)), findsWidgets);
    expect(t.takeException(), isNull);
  });

  testWidgets('dragging the sheet down closes it', (t) async {
    await _sheet(t, 0);
    expect(find.text('Card insights'), findsOneWidget);
    await t.drag(find.text('Card insights'), const Offset(0, 600));
    await _wait(t);
    expect(find.text('Card insights'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
