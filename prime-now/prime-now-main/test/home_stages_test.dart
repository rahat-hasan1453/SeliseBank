import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/upcoming/upcoming_data.dart';
import 'package:prime_now/features/card/card_state.dart';
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/dashboard/data/home_data_state.dart' as dash;
import 'package:prime_now/features/dashboard/widgets/dashboard_top.dart';
import 'package:prime_now/features/onboarding/onboarding_data.dart';
import 'package:prime_now/features/onboarding/onboarding_flow.dart';

/// The demo sheet's moments, from sign-up to a settled Home.
Future<dash.HomeDataState> _show(WidgetTester t, DemoHome h) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  final f = Onboarding(clock: () => DateTime(2026, 10, 15))..showHome(h);
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: OnboardingFlow(flow: f)));
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  return dash.HomeDataScope.maybeOf(t.element(find.byType(DashboardTopBar)))!;
}

void main() {
  tearDown(() => upcomingBook = UpcomingBook());

  testWidgets('no welcome title at any stage', (t) async {
    for (final h in DemoHome.values) {
      await _show(t, h);
      expect(find.textContaining('Welcome'), findsNothing, reason: '$h');
      expect(find.textContaining('👋'), findsNothing, reason: '$h');
    }
  });

  testWidgets('stage 0 and 0.x keep their headers; no Get started', (t) async {
    await _show(t, DemoHome.stage0);
    expect(find.text('Open an account'), findsOneWidget);
    expect(find.textContaining('Get started ·'), findsNothing);
    await _show(t, DemoHome.stage0x);
    expect(find.text('Resume'), findsOneWidget);
    expect(find.textContaining('Get started ·'), findsNothing);
  });

  testWidgets('account just opened: dashed card slot, Get started 0 of 3, no balance', (t) async {
    final d = await _show(t, DemoHome.stage1);
    expect(find.text('Get your free debit card'), findsOneWidget);
    expect(find.text('Get started · 0 of 3'), findsOneWidget);
    expect(find.text('Turn on Face ID'), findsOneWidget);
    expect(find.text('Balance'), findsNothing);
    expect(d.faceIdOn, isFalse);
  });

  testWidgets('card on the way: the card peeks with its chip; Get started still 0 of 3', (t) async {
    final d = await _show(t, DemoHome.cardOrdered);
    expect(d.card.status, CardStatus.inactive);
    expect(find.text('Inactive'), findsWidgets);
    expect(find.text('Get started · 0 of 3'), findsOneWidget);
  });

  testWidgets('after the first Add Money: card on the way, Get started 1 of 3', (t) async {
    final d = await _show(t, DemoHome.funded);
    expect(d.card.status, CardStatus.inactive);
    expect(find.text('Get started · 1 of 3'), findsOneWidget);
    expect(find.text('1 done'), findsOneWidget);
  });

  testWidgets('every task done: "You’re all set" stays for the rest of the visit', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(t.view.reset);
    late dash.HomeDataState d;
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: DashboardScreen(
          stage: dash.HomeStage.day1,
          configure: (data) => d = data
            ..markFunded(5000)
            ..turnOnFaceId()
            ..hasBills = true,
        ),
      ),
    );
    // Long enough for Home's saved layout to load.
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('You’re all set'), findsOneWidget);
    expect(d.celebrated, isTrue);
  });

  testWidgets('returning: the normal Home, no Get started, Face ID on', (t) async {
    final d = await _show(t, DemoHome.returning);
    expect(find.textContaining('Get started ·'), findsNothing);
    expect(d.faceIdOn, isTrue);
  });
}
