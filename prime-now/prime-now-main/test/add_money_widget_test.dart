import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/addmoney/add_money_data.dart';
import 'package:prime_now/features/addmoney/add_money_screen.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/widgets/add_money_widget.dart';
import 'package:prime_now/features/dashboard/widgets/home_tiles.dart' show HomeGrid;
import 'package:prime_now/brand/brand_config.dart';

final _now = DateTime(2026, 10, 15, 10);

typedef _Call = ({MoneySource? from, int? amount, bool newSource});

AddRecord _rec(MoneySource s, int amount, int daysAgo) => AddRecord(
  outcome: AddOutcome.added,
  source: s,
  amount: amount,
  reference: 'AM$daysAgo',
  at: _now.subtract(Duration(days: daysAgo)),
);

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// The widget at [size] in a Home cell, recording what it asks Add Money to do.
Future<List<_Call>> _pump(WidgetTester t, TileSize size, AddMoneyBook book) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final calls = <_Call>[];
  const row = 366.0;
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: HomeGrid.width(size, row),
            height: HomeGrid.height(size, row),
            child: AddMoneyWidget(
              size: size,
              book: book,
              add: ({from, amount, newSource = false}) => calls.add((from: from, amount: amount, newSource: newSource)),
            ),
          ),
        ),
      ),
    ),
  );
  await _settle(t);
  return calls;
}

void main() {
  group('data', () {
    test('quick amounts: the three most frequent past amounts, ascending; a fallback until there are three', () {
      final book = AddMoneyBook.sample(now: _now);
      final a = book.saved.first;
      expect(quickAddAmounts([]), [1000, 5000, 10000]);
      expect(quickAddAmounts([_rec(a, 2000, 1), _rec(a, 2000, 2)]), [1000, 5000, 10000]);
      expect(
        quickAddAmounts([
          _rec(a, 2000, 1),
          _rec(a, 1980, 2), // rounds to 2,000
          _rec(a, 20000, 3),
          _rec(a, 20000, 4),
          _rec(a, 500, 5),
          _rec(a, 7000, 6),
          _rec(a, 7000, 7),
        ]),
        [2000, 7000, 20000],
      );
    });

    test('sources: most recently used first; picking one on the widget puts it first', () {
      final book = AddMoneyBook.sample(now: _now);
      final [account, visa, mastercard] = book.saved;
      expect(book.recentSources, [account, visa, mastercard]);
      expect(book.lastUsed, account);
      book.pick(visa);
      expect(book.lastUsed, visa);
      expect(book.recentSources.first, visa);
      expect(book.lastAddFrom(visa)?.amount, 5000);
      // Money added from another source makes that one the widget's source.
      book.record(_rec(mastercard, 3000, 0));
      expect(book.lastUsed, mastercard);
    });
  });

  testWidgets('Medium: "from" the last source; a quick amount opens the review, + the amount step', (t) async {
    final book = AddMoneyBook.sample(now: _now);
    final calls = await _pump(t, TileSize.m, book);
    expect(find.text('from Account ••5267'), findsOneWidget);
    // Learned from the sample's three past amounts.
    expect(quickAddAmounts(book.history), [2000, 5000, 15000]);
    for (final a in ['৳2,000', '৳5,000', '৳15,000']) {
      expect(find.text(a), findsOneWidget);
    }
    await t.tap(find.text('৳5,000'));
    expect(calls.single.from!.last4, '5267');
    expect(calls.single.amount, 5000);
    await t.tap(find.bySemanticsLabel(RegExp('Another amount')));
    expect(calls.last.amount, isNull);
    expect(calls.last.from!.last4, '5267');
  });

  testWidgets('Medium: the source line opens the picker; the choice sticks', (t) async {
    final book = AddMoneyBook.sample(now: _now);
    await _pump(t, TileSize.m, book);
    await t.tap(find.text('from Account ••5267'));
    await _settle(t);
    expect(find.text('Add money from'), findsOneWidget);
    await t.tap(find.text('Visa •• 4242'));
    await _settle(t);
    expect(find.text('from Visa ••4242'), findsOneWidget);
    expect(book.lastUsed!.last4, '4242');
  });

  testWidgets('Large: destination, three recent sources with their last add, quick amounts', (t) async {
    final book = AddMoneyBook.sample(now: _now);
    final calls = await _pump(t, TileSize.l, book);
    expect(find.text('To ${Brand.app} ••9621 · ৳ ••••'), findsOneWidget);
    expect(find.text('Your sources'), findsOneWidget);
    expect(find.text('Account ••5267'), findsOneWidget);
    expect(find.text('Last added ৳15,000 · 4 Oct'), findsOneWidget);
    expect(find.text('Visa ••4242'), findsOneWidget);
    expect(find.text('Mastercard ••3346'), findsOneWidget); // three at most: all of them
    expect(find.text('Quick amount · Account ••5267'), findsOneWidget);
    await t.tap(find.text('Visa ••4242'));
    expect(calls.single.from!.last4, '4242');
    expect(calls.single.amount, isNull);
  });

  testWidgets('nothing saved: Medium and Large offer to add a first source', (t) async {
    var calls = await _pump(t, TileSize.m, AddMoneyBook());
    expect(find.text('Add your first source'), findsOneWidget);
    expect(find.text('৳5,000'), findsNothing);
    await t.tap(find.text('Add a source'));
    expect(calls.single.newSource, isTrue);

    calls = await _pump(t, TileSize.l, AddMoneyBook());
    expect(find.text('Add your first source'), findsOneWidget);
    expect(find.text('৳5,000'), findsNothing);
    await t.tap(find.text('Add your first source'));
    expect(calls.single.newSource, isTrue);
  });

  testWidgets('Add Money opened with a source and amount lands on the review; the code still runs', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final book = AddMoneyBook.sample(now: _now);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: AddMoneyScreen(book: book, from: book.saved.first, amount: 5000),
      ),
    );
    await _settle(t);
    expect(find.text('Ready to add'), findsOneWidget);
    expect(find.text('৳5,000'), findsWidgets);
  });

  test('the Add Money widget comes in Small, Medium and Large', () {
    expect(widgetSizesFor(PNApp.addmoney), [TileSize.s, TileSize.m, TileSize.l]);
  });
}
