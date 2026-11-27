import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/circle/circle_data.dart';
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/data/home_data_state.dart';
import 'package:prime_now/features/dashboard/data/latest_release.dart';
import 'package:prime_now/features/dashboard/overlays/expenditure_sheet.dart';
import 'package:prime_now/features/bills/paybills_status.dart';
import 'package:prime_now/features/feedback/feedback_data.dart';
import 'package:prime_now/features/nominees/nominee_data.dart';
import 'package:prime_now/features/savings/savings_data.dart';
import 'package:prime_now/features/transactions/data/transactions.dart';
import 'package:prime_now/features/transfer/transfer_keypad.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester t, [int n = 14]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _home(WidgetTester t, HomeStage stage) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: DashboardScreen(stage: stage)));
  await _settle(t);
}

Finder _icon(PNApp a) => find.byWidgetPredicate((w) => w is PNAppIcon && w.app == a);

Future<void> _reveal(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
  await t.pump(const Duration(milliseconds: 300));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => setLatestRelease(false));

  test('the transactions add up to the release, period by period', () {
    final now = DateTime(2026, 11, 26);
    String r(double v) => v.toStringAsFixed(2);
    final month = latestTotals(now, 1), three = latestTotals(now, 3), year = latestTotals(now, 12);
    expect((r(month.inflow), r(month.outflow)), ('633835.52', '1277301.95'));
    expect((r(three.inflow), r(three.outflow)), ('101534049.41', '2214551.48'));
    expect((r(year.inflow), r(year.outflow)), ('101902339.06', '2219062.43'));
  });

  test('the Home layout is the release’s; All Apps holds only release apps', () {
    final h = HomeController(latest: true);
    expect(h.layout.map((i) => (i.id, i.size)), [
      ('transfer', TileSize.m),
      ('pay', TileSize.s),
      ('topup', TileSize.s),
      ('circle', TileSize.s),
      ('addmoney', TileSize.icon),
      ('contacts', TileSize.icon),
      ('expenditure', TileSize.icon),
      ('loan', TileSize.icon),
      ('transactions', TileSize.s),
      ('savings', TileSize.s),
      ('appnow', TileSize.icon),
      ('myQr', TileSize.icon),
      ('statement', TileSize.icon),
      ('settings', TileSize.icon),
      ('support', TileSize.m),
    ]);
    expect(h.offHome, [PNApp.upcoming]); // as in the release's All Apps
  });

  test('the modules read the release data while it shows, and theirs again after', () {
    setLatestRelease(true);
    expect(sumOf(circleBook.comingIn), closeTo(636.66, .001));
    expect(sumOf(circleBook.goingOut), closeTo(1743.75, .001));
    expect(feedbackBook.ordered.first.id, 'FB220223738480');
    expect(savingsBook.interestSoFar, 2);
    expect(mockTransactions(DateTime(2026, 11, 26)).first.at.month, 11);
    setLatestRelease(false);
    expect(feedbackBook.ordered.first.id, isNot('FB220223738480'));
    expect(sumOf(circleBook.comingIn), isNot(closeTo(636.66, .001)));
  });

  testWidgets('Home shows the release figures, Expenditure and no Business or Wealth', (t) async {
    await _home(t, HomeStage.latest);
    expect(find.text('Summerfield School'), findsOneWidget);
    expect(find.text('Tiny Tots & Summerfield International'), findsOneWidget);
    expect(find.text('Top up ৳100'), findsOneWidget);
    await _reveal(t, find.text('৳1,743.75'));
    expect(find.text('৳636.66'), findsOneWidget);
    await _reveal(t, find.text('Net · This month'));
    expect(find.textContaining('৳6.43L'), findsOneWidget);
    expect(find.text('+৳2 interest'), findsOneWidget);
    await _reveal(t, find.text('FB220223738480 · Feedback · 14 Jul'));
    expect(find.text('FD or DPS'), findsOneWidget);
    expect(_icon(PNApp.business), findsNothing);
    expect(find.text('Wealth'), findsNothing);
    expect(find.text('Expenditure'), findsOneWidget);
    await t.ensureVisible(_icon(PNApp.expenditure));
    await t.drag(find.byType(Scrollable).first, const Offset(0, 200));
    await _settle(t, 4);
    await t.tap(_icon(PNApp.expenditure));
    await _settle(t);
    expect(find.byType(MyExpenditure), findsOneWidget);
    expect(find.text('৳12,77,301.95'), findsOneWidget);
    await t.tap(find.text('Last 3 months'));
    await _settle(t, 4);
    expect(find.text('৳22,14,551.48'), findsOneWidget);
    expect(find.text('৳10,15,34,049.41'), findsOneWidget);
  });

  testWidgets('Returning still has Wealth and Business', (t) async {
    await _home(t, HomeStage.returning);
    expect(latestRelease.value, isFalse);
    await _reveal(t, _icon(PNApp.business));
    expect(_icon(PNApp.business), findsOneWidget);
    expect(find.text('Wealth'), findsOneWidget);
  });

  testWidgets('Pay on Summerfield School runs the real Pay Bill, and everything updates after', (t) async {
    await _home(t, HomeStage.latest);
    final balance = latestAccount.balance;
    final before = latestTotals(DateTime.now(), 1).outflow;
    await t.tap(find.widgetWithText(PNPressable, 'Pay').first);
    await _settle(t);
    expect(find.textContaining('Tiny Tots & Summerfield International'), findsWidgets);
    // Walk the flow as a customer would: confirm, skip extras, slide, PIN.
    for (var i = 0; i < 8 && find.byType(SlideToSend).evaluate().isEmpty; i++) {
      final step = [
        find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith('Yes, pay')),
        find.widgetWithText(PNButton, 'Continue'),
        find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Skip'),
      ].where((f) => f.evaluate().isNotEmpty).firstOrNull;
      if (step == null) break;
      await t.tap(step.last);
      await _settle(t);
    }
    final knob = find.descendant(of: find.byType(SlideToSend), matching: find.byType(GestureDetector)).first;
    await t.drag(knob, const Offset(400, 0));
    await _settle(t);
    expect(find.text('Enter your PIN'), findsOneWidget);
    for (final d in '1234'.split('')) {
      await t.tap(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == d).last);
      await t.pump();
    }
    await _settle(t, 30);
    expect(find.text('Payment successful'), findsOneWidget);
    // On her ledger and off her balance; Statement, Transactions and
    // Expenditure all read it.
    expect(latestPaid.value, hasLength(1));
    final paid = latestPaid.value.single.amount;
    expect(latestAccount.balance, closeTo(balance - paid, .001));
    expect(latestTotals(DateTime.now(), 1).outflow, closeTo(before + paid, .001));
    expect(mockTransactions().any((x) => identical(x, latestPaid.value.single)), isTrue);
    // And the Pay widget shows it paid.
    expect(latestPayBillsBook.status(latestPayBillsBook.saved.single).state, BillerState.paid);
  });

  test('Latest release shows only happy cases: every nominee has a photo', () {
    setLatestRelease(true);
    expect(nomineeBook.kase, NomineeCase.photosAdded);
    expect(nomineeBook.people.values.every((p) => p.photo), isTrue);
    setLatestRelease(false);
    expect(nomineeBook.kase, NomineeCase.oldApp); // Returning keeps it
  });
}
