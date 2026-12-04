import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/savings/frost/savings_calc.dart';
import 'package:prime_now/features/savings/frost/savings_home.dart';
import 'package:prime_now/features/savings/frost/savings_open.dart';
import 'package:prime_now/features/savings/frost/savings_detail.dart';
import 'package:prime_now/features/savings/savings_data.dart';
import 'package:prime_now/features/savings/savings_products.dart';
import 'package:prime_now/features/history/frost_history_data.dart';
import 'package:prime_now/features/history/frost_ledger.dart';

Future<void> _wait(WidgetTester t, [int ms = 500]) async {
  await t.pump();
  await t.pump(Duration(milliseconds: ms));
}

Future<void> _tap(WidgetTester t, String label) async {
  final f = find.bySemanticsLabel(RegExp('^${RegExp.escape(label)}'));
  await t.tap(f.evaluate().isNotEmpty ? f.last : find.text(label).last, warnIfMissed: false);
  await _wait(t);
}

Future<void> _app(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(402, 874);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: home));
  await _wait(t);
}

final _day = DateTime(2026, 12, 4);

void main() {
  setUp(FrostLedger.instance.reset);

  group('calc', () {
    test('FD interest: paid each quarter is simple, at the end compounds', () {
      expect(SvCalc.fdInterest(200000, 36, atEnd: false), closeTo(45000, .01));
      expect(SvCalc.fdMaturity(200000, 36, atEnd: false), 200000);
      expect(SvCalc.fdMaturity(200000, 36, atEnd: true), greaterThan(245000));
      expect(SvCalc.fdQuarterly(200000), closeTo(3750, .01));
    });

    test('DPS instalment reaches the goal', () {
      final each = SvCalc.dpsInstalment(100000, 39);
      expect(SvCalc.dpsMaturity(each, 39), greaterThanOrEqualTo(100000));
      expect(SvCalc.dpsMaturity(each - 1, 39), lessThan(100000));
    });

    test('formats', () {
      expect(tk(250000), '৳2,50,000');
      expect(pct(7.5), '7.5%');
      expect(monthsLabel(39), '3 years 3 months');
      expect(monthsLabel(12), '1 year');
    });
  });

  group('home', () {
    testWidgets('no FDs: intro and an open button', (t) async {
      final book = SavingsBook(fixedToday: _day, demo: false);
      await _app(t, FrostSavingsHome(product: SavingsProduct.fd, book: book));
      expect(find.text('Put your money to work'), findsOneWidget);
      expect(find.text('Open a Fixed Deposit'), findsOneWidget);
    });

    testWidgets('no DPS: intro and a start button', (t) async {
      final book = SavingsBook(fixedToday: _day, demo: false);
      await _app(t, FrostSavingsHome(product: SavingsProduct.dps, book: book));
      expect(find.text('Save a little every month'), findsOneWidget);
      expect(find.text('Start a DPS'), findsOneWidget);
    });

    testWidgets('with FDs: a list, no Flexi, and another-FD button', (t) async {
      final book = SavingsBook(fixedToday: _day);
      await _app(t, FrostSavingsHome(product: SavingsProduct.fd, book: book));
      expect(find.text('Total deposited'), findsOneWidget);
      expect(find.textContaining('Running · 1'), findsOneWidget);
      expect(find.text('Open another FD'), findsOneWidget);
      expect(find.textContaining('Flexi'), findsNothing);
      await _tap(t, 'Matured & closed · 1');
      expect(find.textContaining('Matured'), findsWidgets);
    });

    testWidgets('DPS due soon shows a pay prompt that pays the instalment', (t) async {
      final book = SavingsBook(fixedToday: _day);
      final h = book.holdings.firstWhere((x) => x.product == SavingsProduct.dps && !x.closed);
      final paid = h.paid;
      await _app(t, FrostSavingsHome(product: SavingsProduct.dps, book: book));
      expect(find.text('Pay now'), findsOneWidget);
      await _tap(t, 'Pay now');
      expect(find.text('Pay your instalment'), findsOneWidget);
      expect(h.paid, paid);
    });
  });

  group('open', () {
    testWidgets('FD: amount, choices, nominees, review, verify, done', (t) async {
      final book = SavingsBook(fixedToday: _day, demo: false);
      await _app(t, FrostSavingsOpenPage(product: SavingsProduct.fd, book: book));
      expect(find.text('How much do you want to deposit?'), findsOneWidget);
      // Below the minimum: an error and a disabled button.
      await t.enterText(find.byType(TextField), '1000');
      await _wait(t);
      expect(find.textContaining('minimum is'), findsOneWidget);
      await t.enterText(find.byType(TextField), '200000');
      await _wait(t);
      expect(find.textContaining('minimum is'), findsNothing);
      await _tap(t, 'Continue');
      expect(find.text('A few choices'), findsOneWidget);
      await _tap(t, 'Every quarter');
      await _tap(t, 'Continue');
      expect(find.textContaining('Give out the remaining'), findsNothing);
      expect(find.text('Choose at least one nominee to go on.'), findsOneWidget);
      await _tap(t, 'Rahima Begum, Mother');
      await _tap(t, 'Abdul Karim, Father');
      expect(find.text('100% shared'), findsOneWidget);
      await _tap(t, 'Review');
      expect(find.text('Check your deposit'), findsOneWidget);
      await _tap(t, SvCopyTerms);
      await _tap(t, 'Confirm');
      for (var i = 0; i < 50; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await _hold(t, 'Hold to confirm');
      await _wait(t, 800);
      expect(find.text('Your Fixed Deposit is open'), findsOneWidget);
      expect(book.holdings, hasLength(1));
      expect(book.holdings.single.payout, Payout.nonCumulative);
      expect(book.holdings.single.saved, 200000);
      // The deposit left the account and shows in History.
      final t0 = FrostLedger.instance.txns.last;
      expect((t0.type, t0.amount, t0.title), (HType.fdr, -200000, 'FDR opened'));
    });

    testWidgets('DPS: goal, pay date, nominees, pay later keeps nothing paid', (t) async {
      final book = SavingsBook(fixedToday: _day, demo: false);
      await _app(t, FrostSavingsOpenPage(product: SavingsProduct.dps, book: book));
      await t.enterText(find.byType(TextField), '100000');
      await _wait(t);
      expect(find.textContaining('/ month'), findsOneWidget);
      await _tap(t, 'Continue');
      expect(find.text('When should we take it?'), findsOneWidget);
      await _tap(t, 'Day 12');
      await _tap(t, 'Continue');
      await _tap(t, 'Rahima Begum, Mother');
      await _tap(t, 'Review');
      await _tap(t, SvCopyTerms);
      await _tap(t, 'Save now, pay later');
      for (var i = 0; i < 50; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await _hold(t, 'Hold to confirm');
      await _wait(t, 800);
      expect(find.text('Your DPS is open'), findsOneWidget);
      final h = book.holdings.single;
      expect(h.paid, 0);
      expect(h.saved, 0);
      expect(h.debitDay, 12);
      expect(h.nextDue, DateTime(2026, 12, 12));
    });
  });

  group('detail and close', () {
    testWidgets('FD detail: today vs maturity, change interest', (t) async {
      final book = SavingsBook(fixedToday: _day);
      final fd = book.holdings.firstWhere((x) => x.isFd && !x.closed && book.status(x).isRunning);
      await _app(t, FrostSavingsDetailPage(id: fd.id, book: book));
      expect(find.text('If you close today'), findsOneWidget);
      expect(find.text('At maturity'), findsOneWidget);
      await _tap(t, 'Change');
      expect(find.text('Change how interest is paid'), findsOneWidget);
      await _tap(t, 'Every quarter');
      await _tap(t, 'Save change');
      await t.pump(const Duration(seconds: 3));
      expect(fd.payout, Payout.nonCumulative);
    });

    testWidgets('Close an FD early: summary, agree, verify, closed', (t) async {
      final book = SavingsBook(fixedToday: _day);
      final fd = book.holdings.firstWhere((x) => x.isFd && !x.closed && book.status(x).isRunning);
      await _app(t, FrostSavingsClosePage(id: fd.id, book: book));
      expect(find.text('Close Fixed Deposit'), findsOneWidget);
      await _tap(t, 'Close plan');
      expect(fd.closed, false); // not until they agree
      await _tap(t, 'I understand and want to close this plan');
      await _tap(t, 'Close plan');
      for (var i = 0; i < 50; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      await _hold(t, 'Hold to close');
      await _wait(t, 800);
      expect(find.text('Your plan is closed'), findsOneWidget);
      expect(fd.closed, true);
      final t1 = FrostLedger.instance.txns.last;
      expect((t1.type, t1.title, t1.amount > 0), (HType.fdr, 'FDR closed', true));
    });
  });
}

/// The Confirm-it's-you sheet: press and hold the ring until it fills.
Future<void> _hold(WidgetTester t, String label) async {
  final g = await t.startGesture(t.getCenter(find.bySemanticsLabel(label).first));
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  await g.up();
}

const SvCopyTerms = 'I agree to the terms and conditions';
