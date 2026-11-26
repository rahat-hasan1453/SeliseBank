import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/transactions/data/money_flow.dart';
import 'package:prime_now/features/transactions/widgets/money_flow_widget.dart';

Future<void> _pump(WidgetTester t, Widget child, {ThemeData? theme}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: theme ?? PNTheme.dark(),
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(12), child: child),
      ),
    ),
  );
}

Finder _control(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label).first;

void main() {
  test('pnTakaShort uses k, L and Cr', () {
    expect(pnTakaShort(950), '৳950');
    expect(pnTakaShort(10690), '৳10.7k');
    expect(pnTakaShort(10000), '৳10k');
    expect(pnTakaShort(125000), '৳1.25L');
    expect(pnTakaShort(24000000), '৳2.4Cr');
    expect(pnTakaShort(-74330), '-৳74.3k');
  });

  test('totals, net and shared categories', () {
    expect(mockFlow3Months.totalIn, 106400);
    expect(mockFlow3Months.totalOut, 32070);
    expect(mockFlow3Months.net, 74330);
    expect(mockFlow3Months.rankedIn.first.category, FlowCategory.addMoney);
    expect(mockFlow3Months.rankedOut.first.category, FlowCategory.bills);
    expect(mockFlow3Months.categories, FlowCategory.values);
    expect(mockFlowEmpty.isEmpty, isTrue);
  });

  for (final theme in [PNTheme.dark(), PNTheme.light()]) {
    // Medium is 169 wide on a 375pt phone and 177 on a 390pt phone.
    testWidgets('medium and large fit (${theme.brightness.name})', (t) async {
      await _pump(
        t,
        Column(
          children: [
            MoneyFlowWidget(flow: mockFlow3Months, large: true),
            const SizedBox(height: 14),
            for (final w in [169.0, 177.0])
              SizedBox(
                width: w,
                child: MoneyFlowWidget(flow: mockFlow3Months),
              ),
          ],
        ),
        theme: theme,
      );
      expect(t.takeException(), isNull);
      expect(find.text('Last 3 months'), findsNWidgets(3));
      expect(find.text('In'), findsNWidgets(3));
      expect(find.text('৳1.06L'), findsNWidgets(3));
    });
  }

  testWidgets('large header actions fire', (t) async {
    final taps = <String>[];
    await _pump(
      t,
      MoneyFlowWidget(
        flow: mockFlow3Months,
        large: true,
        onSeeAll: () => taps.add('all'),
        onDownload: () => taps.add('download'),
      ),
    );
    await t.tap(_control('Download statement'));
    await t.tap(_control('See all transactions'));
    await t.pump(const Duration(milliseconds: 300));
    expect(taps, ['download', 'all']);
  });

  testWidgets('empty period offers Add Money', (t) async {
    var added = false;
    await _pump(t, MoneyFlowWidget(flow: mockFlowEmpty, large: true, onAddMoney: () => added = true));
    expect(find.text('Your money in and out will appear here.'), findsOneWidget);
    await t.tap(find.text('Add Money'));
    await t.pump(const Duration(milliseconds: 300));
    expect(added, isTrue);
  });

  testWidgets('small icon shows the net badge', (t) async {
    await _pump(t, const Center(child: MoneyFlowIcon(flow: mockFlow3Months)));
    expect(find.text('+৳74.3k'), findsOneWidget);
    expect(find.text('Transactions'), findsOneWidget);
  });
}
