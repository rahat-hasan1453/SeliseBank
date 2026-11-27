import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/card/card_state.dart';
import 'package:prime_now/features/dashboard/data/home_data_state.dart';
import 'package:prime_now/brand/brand_config.dart';

class _MemoryStore implements HomeStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String json) async {}
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pump(WidgetTester t, OnboardingStage stage) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: DashboardScreen(onboarding: stage, homeStore: _MemoryStore()),
    ),
  );
  await _settle(t);
}

Finder _locks() => find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Locked');

void main() {
  testWidgets('Open an account: the header, no card, no checklist', (t) async {
    await _pump(t, OnboardingStage.openAccount);
    expect(find.textContaining('Banking that moves', findRichText: true), findsOneWidget);
    expect(find.text('Open an account in about 5 minutes'), findsOneWidget);
    expect(find.text('Open an account'), findsOneWidget);
    expect(find.text('NID'), findsOneWidget);
    expect(find.text('Get your free debit card'), findsNothing);
    expect(find.textContaining('Get started ·'), findsNothing);
    expect(find.textContaining('Welcome,'), findsNothing);
  });

  testWidgets('Open an account: account widgets locked; loans and bills say when they start', (t) async {
    await _pump(t, OnboardingStage.openAccount);
    expect(_locks(), findsWidgets);
    expect(find.text('Opens with your account'), findsOneWidget);
    await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -420));
    await _settle(t);
    expect(find.text('Loan'), findsOneWidget); // an icon, locked until the account opens
    expect(find.text('See how'), findsNothing);
    expect(find.text('Transfers and bills, once you’re set up'), findsOneWidget);
    expect(find.text('Schedule'), findsNothing);
    expect(find.text('Schedule a payment'), findsNothing);
    expect(find.text('Add money'), findsNothing); // Transactions: no button
  });

  testWidgets('a locked widget opens a sheet with the same Open an account', (t) async {
    await _pump(t, OnboardingStage.openAccount);
    await t.tap(find.text('Opens with your account'));
    await _settle(t);
    expect(find.text('Open an account to use Transfer Money'), findsOneWidget);
    await t.tap(find.text('Open an account').last);
    await _settle(t);
    expect(find.text('Open an account to use Transfer Money'), findsNothing);
    expect(find.text('Opening an account…'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
  });

  test('setOnboarding starts from a brand-new customer’s data', () {
    final d = HomeDataState.day1(CardController())..apply(HomeStage.returning);
    d.setOnboarding(OnboardingStage.openAccount);
    expect(d.onboarding.locked, isTrue);
    expect(d.hasCard, isFalse);
    expect(d.wantsChecklist, isFalse);
    d.apply(HomeStage.day1);
    expect(d.onboarding, OnboardingStage.none);
  });

  testWidgets('Resume: progress, the next step, Resume, and Start over asks first', (t) async {
    await _pump(t, OnboardingStage.resume);
    expect(find.textContaining('Finish opening', findRichText: true), findsOneWidget);
    expect(find.bySemanticsLabel('Step 4 of 6'), findsOneWidget);
    expect(find.text('Next: Your ${Brand.bank} account · ~3 min left'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);
    expect(find.text('3 steps away'), findsOneWidget);

    await t.tap(find.text('Start over'));
    await _settle(t);
    expect(find.text('Your progress so far will be cleared.'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await _settle(t);
    expect(find.text('Resume'), findsOneWidget);

    await t.tap(find.text('Start over'));
    await _settle(t);
    await t.tap(find.text('Start over').last);
    await _settle(t);
    expect(find.text('Open an account'), findsOneWidget); // back to the start
    await t.pump(const Duration(seconds: 4));
  });

  testWidgets('Resume: a locked widget says to finish, and its button resumes', (t) async {
    await _pump(t, OnboardingStage.resume);
    await t.tap(find.text('3 steps away'));
    await _settle(t);
    expect(find.text('Finish opening your account to use Transfer Money'), findsOneWidget);
    await t.tap(find.text('Resume').last);
    await _settle(t);
    expect(find.text('Resuming at Your ${Brand.bank} account…'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
  });

  testWidgets('Stage 1 (account open): the normal Home, the dashed card slot, Get started, no balance', (t) async {
    await _pump(t, OnboardingStage.orderCard);
    expect(find.text('Balance'), findsNothing);
    expect(find.text('৳0.00'), findsNothing);
    expect(find.textContaining('Welcome'), findsNothing);
    expect(find.text('Order your card'), findsNothing);
    expect(_locks(), findsNothing);
    expect(find.text('Get your free debit card'), findsOneWidget);
    expect(find.text('Get started · 0 of 3'), findsOneWidget);
    expect(find.text('People you send money to will show up here.'), findsOneWidget);

    await t.tap(find.text('Get your free debit card'));
    await _settle(t);
    await t.tap(find.text('Order card'));
    await _settle(t);
    expect(find.text('Inactive'), findsWidgets);
    await t.pump(const Duration(seconds: 4));
  });
}
