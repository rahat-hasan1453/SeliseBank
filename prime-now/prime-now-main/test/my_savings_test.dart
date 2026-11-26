import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/transfer/flow_ui.dart' show FlowPanel;
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/widgets/home_widgets.dart';
import 'package:prime_now/features/savings/my_savings_screen.dart';
import 'package:prime_now/features/savings/savings_close_screen.dart';
import 'package:prime_now/features/savings/savings_data.dart';
import 'package:prime_now/features/savings/savings_detail_screen.dart';
import 'package:prime_now/features/savings/savings_products.dart';
import 'package:prime_now/features/transfer/transfer_keypad.dart';

final _today = DateTime(2026, 10, 15);

// The mock holdings' scheme numbers.
const _dps = '2105503317846';
const _fd = '2104410584302';
const _flexi = '2106607712059';
const _fdMatured = '2104414106733';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pump(WidgetTester t, Widget child) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: child));
  await _settle(t);
}

Finder _byLabel(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);

Finder _pressable(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label).last;

Future<void> _tapText(WidgetTester t, String text) async {
  await t.scrollUntilVisible(find.text(text), 200, scrollable: find.byType(Scrollable).first);
  final f = find.text(text).last;
  await t.ensureVisible(f);
  await t.tap(f);
  await _settle(t);
}

void main() {
  group('SavingsBook', () {
    test('mock: statuses, order and totals', () {
      final b = SavingsBook(fixedToday: _today);
      expect(b.ordered.map((h) => b.status(h)).toList(), [
        HoldingStatus.due, // Fixed DPS, 2 days
        HoldingStatus.matured, // FD 12 Oct
        HoldingStatus.running, // Flexi, 10 Mar 2027
        HoldingStatus.running, // FD, 15 Mar 2027
        HoldingStatus.closed,
      ]);
      expect(b.running.length, 3);
      expect(b.matured.length, 2); // matured and closed: both paid out already
      expect(b.totalSaved, 40000 + 150000 + 18500); // running only
      expect(b.interestSoFar, 1180 + 15400 + 160);
      expect(b.dueCount, 1);
      expect(b.hasActive, isTrue);
      b.hasDemo = false;
      expect(b.hasActive, isFalse);
    });

    test('a DPS goes overdue after its date; paying moves it on', () {
      final b = SavingsBook(fixedToday: _today);
      final dps = b.byId(_dps)!;
      expect(dps.statusOn(DateTime(2026, 10, 18)), HoldingStatus.overdue);
      b.pay(dps, 5000);
      expect(dps.paid, 9);
      expect(dps.saved, 45000);
      expect(dps.nextDue, DateTime(2026, 11, 17));
      expect(b.status(dps), HoldingStatus.running);
      expect(dps.statusOn(DateTime(2026, 11, 15)), HoldingStatus.due);
    });

  });

  testWidgets('My Savings: total hidden, tabs with counts, rows and their status lines', (t) async {
    final b = SavingsBook(fixedToday: _today);
    await _pump(t, MySavingsScreen(book: b));
    expect(find.text('৳ ••••'), findsOneWidget);
    expect(find.text('+৳16,740 interest so far'), findsOneWidget);
    await t.tap(_pressable('Show balance'));
    await _settle(t);
    expect(find.text('৳2,08,500'), findsOneWidget);

    // The page's tab track: the count after each name.
    expect(find.byWidgetPredicate((w) => w is PNTabTrack), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is PNSegmented), findsNothing);
    // The lone Open new savings is docked bare: no glass panel around it.
    expect(find.byType(FlowPanel), findsNothing);
    expect(find.widgetWithText(PNButton, 'Open new savings'), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Running, 3, selected'),
      findsOneWidget,
    );
    expect(find.text('8 of 36 paid'), findsOneWidget);
    expect(find.text('৳5,000 due in 2 days'), findsOneWidget);
    expect(find.text('Matures 15 Mar 2027'), findsOneWidget);
    expect(find.text('Cumulative'), findsOneWidget);
    expect(find.text('Flexi DPS · $_flexi'), findsOneWidget);
    expect(find.text('62% of ৳30,000'), findsOneWidget);
    expect(find.text('Next ৳3,000 · 10 Nov'), findsOneWidget);

    // Two tabs only: Running and Matured (closed ones are there too).
    expect(
      find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith('Closed')),
      findsNothing,
    );
    await t.tap(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Matured, 2'));
    await _settle(t);
    expect(find.text('Matured 12 Oct'), findsOneWidget);
    expect(find.text('Credited to ••9621'), findsNWidgets(2));
    expect(find.textContaining('Renew'), findsNothing);
    expect(find.textContaining('Withdraw'), findsNothing);
    expect(find.text('৳24,000'), findsOneWidget);
  });

  testWidgets('My Savings with nothing running: No running savings + Open new savings', (t) async {
    final b = SavingsBook(fixedToday: _today);
    b.holdings.removeWhere((h) => b.status(h).isRunning);
    await _pump(t, MySavingsScreen(book: b));
    expect(find.text('No running savings'), findsOneWidget);
    expect(find.text('Open new savings'), findsOneWidget);
  });

  testWidgets('Fixed DPS detail: close today vs maturity, days left, next payment, no Pay now', (t) async {
    final b = SavingsBook(fixedToday: _today);
    await _pump(t, SavingsDetailScreen(holding: b.byId(_dps)!, book: b, from: defaultSavingsFrom));
    expect(find.text('৳40,000'), findsOneWidget);
    expect(find.text('saved · 6.50% a year'), findsOneWidget);
    expect(find.text('8 of 36 paid'), findsOneWidget);
    expect(find.textContaining('at end'), findsOneWidget);
    expect(find.text('Next payment'), findsOneWidget);
    expect(find.text('Due in 2 days'), findsOneWidget);
    expect(find.text('Auto-debit from ••9621'), findsOneWidget);
    expect(find.text('Pay now'), findsNothing);
    expect(find.text('Close today vs maturity'), findsOneWidget);
    expect(find.text('If you close today'), findsOneWidget);
    expect(find.textContaining('days left'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Payments'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Payments'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Edit nominee'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Close early'), findsOneWidget);
    expect(find.text('Certificate'), findsNothing);
  });

  testWidgets('Flexi Pay now: any amount (chips or Other)', (t) async {
    final b = SavingsBook(fixedToday: _today);
    await _pump(t, SavingsDetailScreen(holding: b.byId(_flexi)!, book: b, from: defaultSavingsFrom, startPay: true));
    expect(find.text('Add to Flexi DPS · $_flexi'), findsOneWidget);
    await _tapText(t, 'Other');
    expect(find.byType(TransferKeypad), findsOneWidget);
  });

  testWidgets('FD detail: how the interest works, no instalments', (t) async {
    final b = SavingsBook(fixedToday: _today);
    await _pump(t, SavingsDetailScreen(holding: b.byId(_fd)!, book: b, from: defaultSavingsFrom));
    expect(find.text('Close today vs maturity'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Tax on interest'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('With a tax return'), findsOneWidget);
    expect(find.text('Without one'), findsOneWidget);
    expect(find.text('Upload tax return'), findsOneWidget);
    expect(find.text('Fixed Deposit', findRichText: true), findsWidgets);
    expect(find.text('Scheme $_fd'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Scheme number'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Interest'), findsWidgets);
    expect(find.text('Payouts'), findsNothing);
    expect(find.text('Next payment'), findsNothing);
    expect(find.text('Cumulative'), findsWidgets);
    await t.scrollUntilVisible(find.text('Auto-renew'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Renew principal only'), findsOneWidget);
  });

  testWidgets('FD detail: interest and auto-renew can be changed while it runs', (t) async {
    final b = SavingsBook(fixedToday: _today);
    final fd = b.byId(_fd)!;
    await _pump(t, SavingsDetailScreen(holding: fd, book: b, from: defaultSavingsFrom));
    await t.scrollUntilVisible(find.text('Edit nominee'), 200, scrollable: find.byType(Scrollable).first);
    await t.ensureVisible(_pressable('Interest: ${fd.payout.label}'));
    await t.tap(_pressable('Interest: ${fd.payout.label}'));
    await _settle(t);
    expect(find.text('How do you want your interest?'), findsOneWidget);
    await t.tap(find.text(Payout.nonCumulative.label).last);
    await _settle(t);
    expect(fd.payout, Payout.nonCumulative);
    await t.ensureVisible(_pressable('Auto-renew: ${Renewal.principal.label}'));
    await t.tap(_pressable('Auto-renew: ${Renewal.principal.label}'));
    await _settle(t);
    await t.tap(find.text(Renewal.none.label).last);
    await _settle(t);
    expect(fd.renewal, Renewal.none);
  });

  testWidgets('matured FD: interest and auto-renew are view only', (t) async {
    final b = SavingsBook(fixedToday: _today);
    final fd = b.byId(_fdMatured)!;
    await _pump(t, SavingsDetailScreen(holding: fd, book: b, from: defaultSavingsFrom));
    expect(_byLabel('Interest: ${fd.payout.label}'), findsNothing);
    expect(_byLabel('Auto-renew: ${fd.renewal.label}'), findsNothing);
  });

  testWidgets('Flexi detail with auto debit: next debit, Pay now; without: deposit any time', (t) async {
    final b = SavingsBook(fixedToday: _today);
    await _pump(t, SavingsDetailScreen(holding: b.byId(_flexi)!, book: b, from: defaultSavingsFrom));
    expect(find.text('Close today vs maturity'), findsOneWidget);
    expect(find.text('Next payment'), findsOneWidget);
    expect(find.text('Pay now'), findsOneWidget);
    expect(find.text('Auto debit is off'), findsNothing);

    final off = SavingsHolding(
      id: '2106600000001',
      product: SavingsProduct.flexi,
      rate: 4,
      saved: 5000,
      opened: _today,
      maturity: addMonths(_today, 6),
      monthly: 5000,
      paid: 1,
      total: 6,
      target: 30000,
      autoDebit: false,
    );
    b.add(off);
    await _pump(t, SavingsDetailScreen(key: const ValueKey('off'), holding: off, book: b, from: defaultSavingsFrom));
    expect(find.text('Next payment'), findsNothing);
    expect(find.text('Auto debit is off'), findsOneWidget);
    expect(find.text('Pay now'), findsOneWidget);
    await _tapText(t, 'Pay now');
    expect(find.byType(SlideToSend), findsOneWidget);
  });

  testWidgets('matured FD: credited automatically, no Renew or Withdraw', (t) async {
    final b = SavingsBook(fixedToday: _today);
    await _pump(t, SavingsDetailScreen(holding: b.byId(_fdMatured)!, book: b, from: defaultSavingsFrom));
    expect(find.textContaining('credited to ••9621'), findsOneWidget);
    expect(find.text('Renew'), findsNothing);
    expect(find.text('Withdraw to account'), findsNothing);
    expect(find.text('Close today vs maturity'), findsNothing);
  });

  testWidgets('Close early: a full page; a DPS closes in full, after the terms tick and PIN', (t) async {
    final b = SavingsBook(fixedToday: _today);
    await _pump(t, SavingsDetailScreen(holding: b.byId(_dps)!, book: b, from: defaultSavingsFrom));
    await t.scrollUntilVisible(find.text('Close early'), 200, scrollable: find.byType(Scrollable).first);
    await _tapText(t, 'Close early');
    expect(find.text('Withdrawal summary'), findsOneWidget);
    expect(find.text('Receivable amount'), findsOneWidget);
    expect(find.text('Credit account'), findsOneWidget);
    expect(find.text('Other'), findsNothing); // only an FD can take out part
    expect(find.textContaining('closes today'), findsOneWidget);
    final q = b.byId(_dps)!.closeQuote(_today);
    expect(q.withdraw, 40000);
    expect(q.remaining, 0);
    expect(q.receive, closeTo(40000 + q.interest - q.interest * .15, .01));
    final confirm = find.widgetWithText(PNButton, 'Confirm & Close Saving');
    expect(t.widget<PNButton>(confirm).onPressed, isNull); // the terms tick first
    // One bare button: no Cancel, no glass frame, the tick in the page.
    expect(find.text('Cancel'), findsNothing);
    expect(find.ancestor(of: confirm, matching: find.byType(FlowPanel)), findsNothing);
    const terms = 'I confirm that I have reviewed the terms and conditions.';
    expect(find.ancestor(of: find.text(terms), matching: find.byType(Scrollable)), findsWidgets);
    await _tapText(t, terms);
    expect(t.widget<PNButton>(confirm).onPressed, isNotNull);
    await t.tap(confirm);
    await _settle(t);
    expect(find.textContaining('PIN'), findsWidgets);
  });

  test('Close early: the shown lines add up to the receivable', () {
    final b = SavingsBook(fixedToday: _today);
    final fd = b.byId(_fd)!;
    final q = fd.closeQuote(_today);
    expect(q.withdraw.round() + q.interest.round() - shownTax(q), q.receive.round());
  });

  test('instalments after the first are taken on the debit day', () {
    final h = SavingsHolding(
      id: 'x',
      product: SavingsProduct.dps,
      rate: .055,
      saved: 2000,
      opened: DateTime(2026, 11, 25),
      maturity: DateTime(2027, 11, 25),
      monthly: 1000,
      paid: 2,
      total: 12,
      debitDay: 5,
    );
    expect(h.historyOn(DateTime(2026, 12, 6)).map((p) => p.date).toList(), [
      DateTime(2026, 12, 5),
      DateTime(2026, 11, 25),
    ]);
    // Without a debit day (the demo holdings) a month after the opening.
    final demo = SavingsBook(fixedToday: _today).byId(_dps)!;
    expect(demo.instalmentOn(1), addMonths(demo.opened, 1));
  });

  testWidgets('Close early, FD: take out part of it and the rest keeps saving', (t) async {
    final b = SavingsBook(fixedToday: _today);
    final fd = b.byId(_fd)!;
    await _pump(t, SavingsCloseScreen(holding: fd, book: b, from: defaultSavingsFrom));
    expect(find.text('All ৳1,50,000'), findsOneWidget);
    await _tapText(t, 'Other');
    await t.enterText(find.byType(TextField), '50000');
    await _settle(t);
    expect(find.text('৳1,00,000'), findsOneWidget); // savings remaining
    expect(find.text('Maturity date'), findsOneWidget);
    b.closeEarly(fd, 50000);
    expect(fd.saved, 100000);
    expect(fd.closed, isFalse);
    b.closeEarly(fd, fd.saved);
    expect(fd.closed, isTrue);
    expect(fd.closedOn, _today);
  });

  group('Savings widget', () {
    Future<List<(PNApp, String?)>> pumpWidget(WidgetTester t, TileSize size, SavingsBook b) async {
      final opened = <(PNApp, String?)>[];
      final h = size == TileSize.l ? 358.0 : (size == TileSize.m ? 170.0 : 170.0);
      final w = size == TileSize.s ? 170.0 : 358.0;
      await _pump(
        t,
        Scaffold(
          body: Center(
            child: SizedBox(
              width: w,
              height: h,
              child: SavingsWidget(
                size: size,
                book: b,
                hooks: WidgetHooks(open: (app, [a]) => opened.add((app, a))),
              ),
            ),
          ),
        ),
      );
      return opened;
    }

    testWidgets('S: hidden total, interest, payment due', (t) async {
      await pumpWidget(t, TileSize.s, SavingsBook(fixedToday: _today));
      expect(find.text('৳ ••••'), findsOneWidget);
      expect(find.text('+৳16,740 interest'), findsOneWidget);
      expect(find.text('1 payment due'), findsOneWidget);
    });

    testWidgets('M: the most urgent savings; View, never Pay now', (t) async {
      final b = SavingsBook(fixedToday: _today);
      var opened = await pumpWidget(t, TileSize.m, b);
      expect(find.text('3 running'), findsOneWidget);
      expect(find.text('৳5,000 due in 2 days'), findsOneWidget);
      expect(find.text('Pay now'), findsNothing);
      await t.tap(find.text('View'));
      expect(opened.last, (PNApp.savings, 'Savings:$_dps'));
      // A Flexi is never due (its own deposits are any time), so it leads
      // with View too.
      final b2 = SavingsBook(fixedToday: _today);
      b2.byId(_dps)!.closed = true;
      b2.byId(_fdMatured)!.closed = true;
      b2.byId(_flexi)!.nextDue = _today.add(const Duration(days: 2));
      expect(b2.active.first.id, _flexi);
      expect(b2.status(b2.active.first), HoldingStatus.running);
      opened = await pumpWidget(t, TileSize.m, b2);
      await t.tap(find.text('View'));
      expect(opened.last, (PNApp.savings, 'Savings:$_flexi'));
    });

    testWidgets('L: top three, See all, Start a Deposit', (t) async {
      final opened = await pumpWidget(t, TileSize.l, SavingsBook(fixedToday: _today));
      expect(find.text('Flexi DPS · $_flexi'), findsOneWidget);
      await t.tap(find.text('Start a Deposit'));
      expect(opened.last, (PNApp.savings, 'Start a Deposit'));
      await t.tap(find.text('Fixed DPS · $_dps'));
      expect(opened.last, (PNApp.savings, 'Savings:$_dps'));
    });

    testWidgets('empty: Start saving', (t) async {
      final opened = await pumpWidget(t, TileSize.m, SavingsBook(fixedToday: _today, demo: false));
      expect(find.text('Start saving'), findsWidgets);
      await t.tap(find.text('Start saving').first);
      expect(opened.last, (PNApp.savings, 'Start saving'));
    });
  });
}
