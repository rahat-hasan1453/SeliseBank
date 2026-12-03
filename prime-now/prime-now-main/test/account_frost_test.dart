import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/account/frost/frost_account_data.dart';
import 'package:prime_now/features/account/frost/frost_account_details_page.dart';
import 'package:prime_now/features/home/home_frost.dart';

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(402, 874) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

/// Home's shader never stops, so step time instead of settling.
Future<void> _wait(WidgetTester t, [int ms = 700]) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('the account chip on Home opens Account details for Smart Savers', (t) async {
    _phone(t);
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const HomeFrost()));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.text('••••••• 4135')); // the account chip
    await _wait(t);
    expect(find.text('Account details'), findsOneWidget);
    expect(find.text('131 102 354 4135'), findsOneWidget);
    expect(find.text('Primary'), findsOneWidget);
    expect(find.text(pnTaka(970800)), findsOneWidget);
    expect(find.text('ACCOUNT INFO'), findsOneWidget);
    expect(find.text('Single'), findsOneWidget);
    expect(find.text('CARD ON THIS ACCOUNT'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the label and the amount open Account details too; the eye only hides', (t) async {
    _phone(t);
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const HomeFrost()));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.bySemanticsLabel('Hide balance').first);
    await _wait(t);
    expect(find.text('Account details'), findsNothing); // the eye keeps its own tap
    expect(find.text('৳ ••••••'), findsWidgets);
    await t.tap(find.text('Available Balance').first);
    await _wait(t);
    expect(find.text('Account details'), findsOneWidget);
    Navigator.of(t.element(find.text('Account details'))).pop();
    await _wait(t);
    await t.tap(find.text('৳ ••••••').first); // the amount
    await _wait(t);
    expect(find.text('Account details'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the eye hides the balance but not the spending amounts; Yearly changes the ring', (t) async {
    _phone(t);
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: FrostAccountDetailsPage(account: frostAccounts[0])));
    await t.pump();
    await t.scrollUntilVisible(find.text('40%'), 200);
    expect(find.text(pnTaka(125000, decimals: false)), findsOneWidget); // November's deposits
    await t.tap(find.text('Yearly'));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('41%'), findsOneWidget); // 6,12,000 of 14,80,000
    await t.scrollUntilVisible(find.bySemanticsLabel('Hide balance'), -200);
    await t.tap(find.bySemanticsLabel('Hide balance'));
    await t.pump();
    expect(find.text(pnTaka(970800)), findsNothing);
    expect(find.text('৳ ••••••'), findsWidgets);
    expect(find.text(pnTaka(1480000, decimals: false)), findsOneWidget); // the spending amounts still show
    expect(t.takeException(), isNull);
  });

  testWidgets('a joint account with no card shows both names and no card section', (t) async {
    _phone(t);
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: FrostAccountDetailsPage(account: frostAccounts[1])));
    await t.pump();
    expect(find.text('Mariah Khatun & Rahim Rahman'), findsOneWidget);
    expect(find.text('Joint'), findsOneWidget);
    expect(find.text('Primary'), findsNothing);
    expect(find.text('CARD ON THIS ACCOUNT'), findsNothing);
    expect(t.takeException(), isNull);
  });
}
