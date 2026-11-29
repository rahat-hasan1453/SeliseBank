import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/app.dart';
import 'package:prime_now/brand/feature_flags.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester t, HomeBackground bg) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = const Size(402, 874);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 62, bottom: 34);
  addTearDown(t.view.reset);
  FeatureFlags.layout = AppLayout.hybrid;
  FeatureFlags.homeBackground = bg;
  await t.pumpWidget(const PrimeNowApp(onboarding: false));
  await t.pump(const Duration(milliseconds: 600));
}

void main() {
  tearDown(() {
    FeatureFlags.layout = AppLayout.legacy;
    FeatureFlags.homeBackground = HomeBackground.off;
  });

  for (final bg in HomeBackground.values) {
    testWidgets('Hybrid Home shows the masked account and its balance (${bg.name})', (t) async {
      await _pump(t, bg);
      expect(find.text('1254 •••••• 435'), findsOneWidget);
      expect(find.text('9,70,800.00'), findsOneWidget);
      expect(find.text('Expense ratio'), findsWidgets); // the next card peeks in
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('Loan and Deposit switch the cards', (t) async {
    await _pump(t, HomeBackground.liquid);
    await t.tap(find.text('Loan'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Home Loan'), findsOneWidget);
    await t.tap(find.text('Deposit'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('FDR · 1 year'), findsOneWidget);
  });

  testWidgets('The number opens the account list', (t) async {
    await _pump(t, HomeBackground.liquid);
    await t.tap(find.text('1254 •••••• 435'));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Switch account'), findsOneWidget);
    expect(find.text('Salary'), findsWidgets);
  });

  testWidgets('Hide masks the balance', (t) async {
    await _pump(t, HomeBackground.liquid);
    await t.tap(find.bySemanticsLabel('Hide balance').first);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('9,70,800.00'), findsNothing);
  });

  testWidgets('Every section is there when scrolled', (t) async {
    await _pump(t, HomeBackground.mesh);
    for (final s in ['Quick actions', 'This month · all accounts', 'My cards', 'Recent transactions']) {
      await t.scrollUntilVisible(find.text(s), 200, scrollable: find.byType(Scrollable).last);
      expect(find.text(s), findsOneWidget);
    }
  });
}
