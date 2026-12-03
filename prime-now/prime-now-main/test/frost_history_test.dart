import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/history/frost_history_data.dart';
import 'package:prime_now/features/history/frost_history_page.dart';

void main() {
  final now = DateTime(2026, 12, 4, 12);
  final all = demoHistory(now);

  test('filters by type, method, direction, period and search', () {
    List<FrostTxn> run(HFilter f) => applyFilter(all, f, accountNo: '4135', now: now);
    expect(run(const HFilter(period: HPeriod.all)).length, greaterThan(run(const HFilter(period: HPeriod.d30)).length));
    expect(run(const HFilter(type: HType.dps, period: HPeriod.all)).every((t) => t.type == HType.dps), isTrue);
    expect(run(const HFilter(method: HMethod.npsb, period: HPeriod.all)).every((t) => t.method == HMethod.npsb), isTrue);
    expect(run(const HFilter(direction: HDirection.incoming, period: HPeriod.all)).every((t) => t.incoming), isTrue);
    expect(run(const HFilter(query: 'desco', period: HPeriod.all)).single.title, contains('DESCO'));
    expect(run(const HFilter(period: HPeriod.thisMonth)).every((t) => t.date.month == 12), isTrue);
    final r = run(const HFilter(period: HPeriod.all));
    for (var i = 1; i < r.length; i++) {
      expect(r[i - 1].date.isAfter(r[i].date), isTrue); // newest first
    }
  });

  test('card spend belongs to a card, not an account', () {
    expect(all.where((t) => t.type == HType.card).every((t) => t.accountNo == '3456'), isTrue);
    expect(applyFilter(all, const HFilter(period: HPeriod.all), accountNo: '3456', now: now), isNotEmpty);
  });

  testWidgets('page: account, filters, search and empty state', (t) async {
    t.view.physicalSize = const Size(402, 874);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(skin: PNSkin.blue), home: FrostHistoryPage(history: all)));
    await t.pump(const Duration(milliseconds: 400));

    expect(find.text('Transaction history'), findsOneWidget);
    expect(find.textContaining('Smart Savers'), findsWidgets);
    expect(find.byType(TextField), findsOneWidget); // search sits in the page, beside Filter
    expect(find.text('Filter'), findsOneWidget);
    expect(find.text('DESCO electricity'), findsOneWidget);

    await t.tap(find.text('Filter'));
    await t.pumpAndSettle();
    for (final label in ['Type', 'Method', 'Money', 'Period']) {
      expect(find.text(label), findsOneWidget);
    }
    await t.tap(find.text('DPS'));
    await t.pumpAndSettle();
    await t.tap(find.text('Show results'));
    await t.pumpAndSettle();
    expect(find.text('DPS instalment'), findsWidgets);
    expect(find.text('DESCO electricity'), findsNothing);
    expect(find.text('DPS'), findsOneWidget); // the removable chip under the search row

    await t.enterText(find.byType(TextField), 'zzzz');
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('No transactions found'), findsOneWidget);
    await t.tap(find.text('Clear filters'));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('No transactions found'), findsNothing);
  });
}
