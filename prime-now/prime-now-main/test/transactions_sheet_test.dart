import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/transactions/data/transactions.dart';
import 'package:prime_now/features/transactions/transactions_sheet.dart';

final _now = DateTime(2026, 10, 7, 17);
const _delay = Duration(milliseconds: 50);

Future<void> _open(WidgetTester t, {Future<List<Txn>> Function()? load}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showTransactionsSheet(context, now: _now, load: load, reloadDelay: _delay),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _control(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label).first;

void main() {
  group('data', () {
    final all = mockTransactions(_now);

    test('Transfer chip includes Add Money and Circle', () {
      final cats = all.where(TxnChip.transfer.matches).map((t) => t.category).toSet();
      expect(cats, {TxnCategory.transfer, TxnCategory.addMoney, TxnCategory.circle});
    });

    test('date range skips old history but keeps upcoming', () {
      final d30 = filterTransactions(all, now: _now, period: TxnPeriod.days30, chip: TxnChip.all);
      expect(d30.any((t) => t.name == 'SADIA RAHMAN'), isFalse); // 48 days ago
      expect(d30.where((t) => t.upcoming).length, 3);
      final allTime = filterTransactions(all, now: _now, period: TxnPeriod.all, chip: TxnChip.all);
      expect(allTime.any((t) => t.name == 'SADIA RAHMAN'), isTrue);
    });

    test('search matches name, channel, ids and ref', () {
      List<Txn> q(String s) => filterTransactions(all, now: _now, period: TxnPeriod.all, chip: TxnChip.all, query: s);
      expect({for (final t in q('desco')) t.name}, {'DESCO'}); // the demo pays DESCO more than once
      expect(q('8812').single.name, 'DESCO');
      expect(q('FT260199DTKX').single.name, 'MD. SHAFAYAT ISLAM');
      expect(q('nagad').single.name, 'TANVIR AHMED');
    });
  });

  testWidgets('list shows sections with net totals, then filters by chip', (t) async {
    await _open(t);
    expect(t.takeException(), isNull);
    expect(find.text('Transactions'), findsOneWidget);
    expect(find.text('Last 30 Days'), findsOneWidget);
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Earlier'), findsOneWidget);
    expect(find.text('−৳ 14,640'), findsOneWidget); // upcoming net
    expect(find.text('+৳ 1,22,800'), findsOneWidget); // today net
    expect(find.text('− ৳ 200.00'), findsWidgets);

    await t.tap(_control('In'));
    await _settle(t);
    expect(find.text('MD. SHAFAYAT ISLAM'), findsNothing);
    expect(find.text('From bKash'), findsOneWidget);
  });

  testWidgets('date menu switches the period', (t) async {
    await _open(t);
    await t.tap(_control('Date range, Last 30 Days'));
    await _settle(t);
    expect(find.text('All time'), findsOneWidget);
    await t.tap(_control('All time'));
    await _settle(t);
    expect(find.text('All time'), findsOneWidget); // now the chip label
    expect(find.text('Last 3 Months'), findsNothing); // menu closed
  });

  testWidgets('scheduled chip shows upcoming and past cards; delete asks first', (t) async {
    await _open(t);
    await t.scrollUntilVisible(
      _control('Scheduled'),
      120,
      scrollable: find.ancestor(
        of: find.text('All'),
        matching: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.right),
      ),
    );
    await _settle(t);
    await t.tap(_control('Scheduled'));
    await _settle(t);
    expect(find.text('3 scheduled'), findsOneWidget);
    expect(find.text('Past'), findsOneWidget);
    expect(find.text('Paid'), findsWidgets);

    await t.tap(_control('Delete schedule'));
    await _settle(t);
    expect(find.text('Delete this schedule?'), findsOneWidget);
    expect(find.text('৳ 3,000.00 to NUSRAT JAHAN on 10 Oct won’t be paid.'), findsOneWidget);
    await t.tap(find.text('Delete').last);
    await _settle(t);
    expect(find.text('2 scheduled'), findsOneWidget);
    expect(find.text('Schedule deleted'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('row opens details; copy ref; back returns', (t) async {
    await _open(t);
    await t.tap(find.text('MD. SHAFAYAT ISLAM'));
    await _settle(t);
    expect(find.text('Transaction details'), findsOneWidget);
    expect(find.text('AMOUNT'), findsOneWidget);
    expect(find.text('−200.00'), findsOneWidget);
    expect(find.text('Date of Transfer: 7 Oct, 16:10'), findsOneWidget);
    expect(find.text(meName), findsOneWidget);
    expect(find.text('FT260199DTKX'), findsOneWidget);
    expect(t.takeException(), isNull);

    await t.tap(_control('Copy reference'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Reference copied'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));

    await t.tap(_control('Back'));
    await _settle(t);
    expect(find.text('Transactions'), findsOneWidget);
  });

  testWidgets('upcoming details hide the ref and offer Delete and Edit', (t) async {
    await _open(t);
    await t.tap(find.text('NUSRAT JAHAN'));
    await _settle(t);
    expect(find.text('Scheduled for: 10 Oct, 10:00'), findsOneWidget);
    expect(find.text('Scheduled'), findsOneWidget);
    expect(find.text('Transaction Ref'), findsNothing);
    expect(find.text('Delete'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
  });

  testWidgets('statement: tiles, range line, custom fields, download toast', (t) async {
    await _open(t);
    await t.tap(_control('Account Statement'));
    await _settle(t);
    expect(find.text('Account Statement'), findsOneWidget);
    expect(find.text('8 Sep 2026 – 7 Oct 2026'), findsOneWidget);
    expect(t.takeException(), isNull);

    await t.tap(_control('Custom Range'));
    await _settle(t);
    expect(find.text('From'), findsOneWidget);
    expect(find.text('1 Sep 2026'), findsOneWidget);
    expect(find.text('7 Oct 2026'), findsOneWidget);

    await t.tap(_control('Download'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Statement downloaded · PDF'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('error state retries', (t) async {
    var calls = 0;
    await _open(
      t,
      load: () async {
        await Future<void>.delayed(_delay);
        if (calls++ == 0) throw Exception('offline');
        return mockTransactions(_now);
      },
    );
    expect(find.text('Couldn’t load transactions'), findsOneWidget);
    await t.tap(find.text('Try again'));
    await _settle(t);
    expect(find.text('Today'), findsOneWidget);
  });

  testWidgets('no matches shows Clear filters, which resets', (t) async {
    await _open(t);
    await t.enterText(find.byType(TextField), 'zzz');
    await _settle(t);
    expect(find.text('No transactions found'), findsOneWidget);
    await t.tap(find.text('Clear filters'));
    await _settle(t);
    expect(find.text('Today'), findsOneWidget);
  });
}
