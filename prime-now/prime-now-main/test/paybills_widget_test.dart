import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/bills/bill_data.dart';
import 'package:prime_now/features/bills/bill_pay_screen.dart';
import 'package:prime_now/features/bills/paybills_status.dart';
import 'package:prime_now/features/bills/paybills_widget.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/widgets/home_tiles.dart' show HomeGrid;

final _now = DateTime(2026, 10, 20, 10);
PayBillsBook _book() => PayBillsBook(clock: () => _now);

Finder _pressable(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label)).first;

Future<List<String?>> _pump(WidgetTester t, TileSize size, PayBillsBook b) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  const row = 390.0 - 2 * PNSpace.edge;
  final opened = <String?>[];
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: HomeGrid.width(size, row),
            height: HomeGrid.height(size, row) - HomeGrid.labelHeight,
            child: PayBillsWidget(size: size, book: b, open: ([a]) => opened.add(a)),
          ),
        ),
      ),
    ),
  );
  await t.pump();
  return opened;
}

void main() {
  group('book', () {
    test('order: unpaid bills, cards, prepaid, paid; the month line', () {
      final b = _book();
      // Cards aren't saved bills (they're Bennys' and yours), so none here.
      expect(b.ordered.map((s) => s.saved.nickname), ['Home', 'Office meter', 'Mom’s DPDC', 'Ayaan’s school']);
      expect(b.paidTotal, 1870 + 680);
      expect(b.toGo, 1);
      expect((b.paidCount, b.billCount), (2, 3));
    });

    test('the widget’s directory agrees with it: Home’s bill is ৳2,410', () async {
      final b = _book();
      final home = b.saved.first;
      final latest = await PayBillsDirectory(
        b,
        inner: const MockBillDirectory(delay: Duration.zero),
      ).latestUnpaid(home.biller, home.values);
      expect(latest!.bill!.amount, 2410);
    });

    test('Pay Bills offers S, M and L', () {
      expect(widgetSizesFor(PNApp.pay), [TileSize.s, TileSize.m, TileSize.l]);
    });
  });

  testWidgets('S: Home due → Pay now opens that biller', (t) async {
    final opened = await _pump(t, TileSize.s, _book());
    expect(find.text('Due ৳2,410'), findsOneWidget);
    expect(find.text('DPDC · Oct bill'), findsOneWidget);
    await t.tap(_pressable('Pay now'));
    expect(opened.last, PayBillsAction.saved(0));
  });

  testWidgets('S all paid: the prepaid meter, Recharge', (t) async {
    final opened = await _pump(t, TileSize.s, _book()..setDemo(PayBillsDemo.allPaid));
    expect(find.text('Office meter'), findsOneWidget);
    expect(find.text('Last ৳1,000 · 18 days'), findsOneWidget);
    await t.tap(_pressable('Recharge'));
    expect(opened.last, PayBillsAction.saved(3));
  });

  testWidgets('M: four billers with status chips, + New', (t) async {
    final opened = await _pump(t, TileSize.m, _book());
    expect(find.text('Oct · 2 of 3 paid'), findsOneWidget);
    expect(find.text('৳2,410'), findsOneWidget);
    expect(find.text('Paid'), findsNWidgets(2));
    expect(find.text('Recharge'), findsOneWidget);
    await t.tap(_pressable('Mom’s DPDC'));
    expect(opened.last, PayBillsAction.saved(1));
    await t.tap(_pressable('New biller'));
    expect(opened.last, isNull);
  });

  testWidgets('L: every biller; the token copies in full, never shown in full', (t) async {
    final copied = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (c) async {
        if (c.method == 'Clipboard.setData') copied.add((c.arguments as Map)['text'] as String);
        return null;
      },
    );
    final opened = await _pump(t, TileSize.l, _book());
    expect(find.text('October · ৳2,550 paid · 1 to go'), findsOneWidget);
    expect(find.text('Account 1023 4471 · Oct bill'), findsOneWidget);
    expect(find.text('Credit card · you type the amount'), findsNothing); // no saved card
    expect(find.text('Last token 4521 •••• 9083'), findsOneWidget);
    expect(find.textContaining('45210395718260349083'), findsNothing);
    await t.tap(_pressable('Copy token'));
    await t.pump();
    expect(copied.single, '45210395718260349083');
    expect(find.text('Token copied'), findsOneWidget);
    await t.tap(_pressable('Water'));
    expect(opened.last, PayBillsAction.category(BillCategory.water));
    await t.pump(const Duration(seconds: 4));
  });

  testWidgets('no billers: save one once, pay it in two taps', (t) async {
    await _pump(t, TileSize.m, _book()..setDemo(PayBillsDemo.none));
    expect(find.text('Save a biller once, pay it in two taps'), findsOneWidget);
    expect(find.text('Electricity'), findsOneWidget);
  });

  testWidgets('Pay Bill opened on Home (from the widget) fetches the widget’s ৳2,410 bill', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final b = _book();
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: BillPayScreen(
          start: b.saved.first,
          today: _now,
          directory: PayBillsDirectory(b, inner: const MockBillDirectory(delay: Duration(milliseconds: 10))),
        ),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.textContaining('2,410'), findsWidgets);
  });
}
