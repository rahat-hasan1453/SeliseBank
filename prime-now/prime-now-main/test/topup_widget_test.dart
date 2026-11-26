import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/widgets/home_tiles.dart' show HomeGrid;
import 'package:prime_now/features/topup/topup_data.dart';
import 'package:prime_now/features/topup/topup_history.dart';
import 'package:prime_now/features/topup/topup_screen.dart';
import 'package:prime_now/features/topup/topup_widget.dart';

final _now = DateTime(2026, 10, 20, 10);

TopUpHistory _history({bool demo = true, DateTime? at}) => TopUpHistory(clock: () => at ?? _now, demo: demo);

Finder _pressable(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label)).first;

Future<List<String?>> _pump(WidgetTester t, TileSize size, TopUpHistory h) async {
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
            child: TopUpWidget(size: size, history: h, open: ([a]) => opened.add(a)),
          ),
        ),
      ),
    ),
  );
  await t.pump();
  return opened;
}

void main() {
  group('history', () {
    test('My number’s 10 GB pack (28 days ago) ends in 2 days; a new pack renews it', () {
      final h = _history();
      final p = h.packEnding!;
      expect(p.number, myNumber.number);
      expect(p.pack!.title, '10 GB');
      expect(h.daysUntil(p.endsAt!), 2);
      expect(h.card, TopUpCard.packEnding);
      h.add(TopUpRecord(number: myNumber.number, price: 298, packId: 'gp-i30', at: _now));
      expect(h.packEnding, isNull);
    });

    test('rhythm: Ammu every ~14 days, due 2 days early, once per cycle', () {
      final h = _history();
      final r = h.rhythm!;
      expect(r.number, '01713556600');
      expect(r.gap, 14);
      expect(r.amount, 500);
      expect(r.daysAgo, 12);
      var at = _now.subtract(const Duration(days: 1));
      final early = TopUpHistory(clock: () => at, demo: false)
        ..records.addAll(mockTopUpHistory(_now)); // the same top-ups, a day earlier
      expect(early.rhythm, isNull); // 11 days: not yet
      at = _now;
      expect(early.rhythm?.number, '01713556600');
      h.snooze(r.number);
      expect(h.rhythm, isNull);
      h.add(TopUpRecord(number: '01713556600', price: 500, at: _now));
      expect(h.rhythm, isNull); // just topped up
    });

    test('Top Up offers S, M and L', () {
      expect(widgetSizesFor(PNApp.topup), [TileSize.s, TileSize.m, TileSize.l]);
    });
  });

  group('widget', () {
    testWidgets('S: pack ending → Renew ৳298 opens the review with the pack', (t) async {
      final opened = await _pump(t, TileSize.s, _history());
      expect(find.text('10 GB pack'), findsOneWidget);
      expect(find.text('2 days'), findsOneWidget);
      await t.tap(_pressable('Renew ৳298'));
      expect(opened.last, TopUpAction.pack(myNumber.number, 'gp-i30'));
    });

    testWidgets('S default: Again ৳200; never topped up: Top up ৳100', (t) async {
      final opened = await _pump(t, TileSize.s, _history()..force(TopUpCard.plain));
      expect(find.text('6d ago'), findsOneWidget);
      await t.tap(_pressable('Again ৳200'));
      expect(opened.last, TopUpAction.review(myNumber.number, 200));
      await _pump(t, TileSize.s, _history(demo: false));
      expect(_pressable('Top up ৳100'), findsOneWidget);
    });

    testWidgets('M default: Me and three people; tap = review, hold = amount; Any number', (t) async {
      final opened = await _pump(t, TileSize.m, _history()..force(TopUpCard.plain));
      expect(find.text('Me'), findsOneWidget);
      expect(find.text('Ammu'), findsOneWidget);
      expect(find.text('Rubel'), findsOneWidget);
      await t.tap(_pressable('Ammu'));
      expect(opened.last, TopUpAction.review('01713556600', 500));
      await t.longPress(_pressable('Rubel'));
      expect(opened.last, TopUpAction.amount('01819556677'));
      await t.tap(_pressable('Any number'));
      expect(opened.last, TopUpAction.search);
    });

    testWidgets('M rhythm: Ammu usually tops up now; Send ৳500; × snoozes', (t) async {
      final h = _history()..force(TopUpCard.rhythm);
      final opened = await _pump(t, TileSize.m, h);
      expect(find.text('Ammu usually tops up now'), findsOneWidget);
      expect(find.text('Every ~14 days · last ৳500, 12 days ago'), findsOneWidget);
      await t.tap(_pressable('Send ৳500'));
      expect(opened.last, TopUpAction.review('01713556600', 500));
      h.force(null);
      await t.tap(_pressable('Not now'));
      expect(h.rhythm, isNull);
    });

    testWidgets('M pack ending: Renew and Other pack', (t) async {
      final opened = await _pump(t, TileSize.m, _history());
      expect(find.text('ends in 2 days'), findsOneWidget);
      await t.tap(_pressable('Other pack'));
      expect(opened.last, TopUpAction.packs(myNumber.number));
    });

    testWidgets('L: selecting Rubel shows his amounts and Robi packs; no remaining data shown', (t) async {
      final opened = await _pump(t, TileSize.l, _history());
      expect(find.text('Amount for me'), findsOneWidget);
      expect(find.text('Packs for Grameenphone'), findsOneWidget);
      expect(find.textContaining('left'), findsNothing);
      await t.tap(_pressable('Rubel'));
      await t.pump();
      expect(opened, isEmpty); // selecting doesn't open the flow
      expect(find.text('Amount for Rubel'), findsOneWidget);
      expect(find.text('Packs for Robi'), findsOneWidget);
      await t.tap(_pressable('10 GB'));
      expect(opened.last, TopUpAction.pack('01819556677', 'robi-i30'));
    });
  });

  testWidgets('a prefilled person and amount open on the review', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: TopUpScreen(to: myNumber, amount: 200, memory: {}),
      ),
    );
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Ready to top up'), findsOneWidget);
    expect(find.text('Slide to top up'), findsOneWidget); // the PIN still follows the slide
  });

  testWidgets('a prefilled pack opens on the review too', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: TopUpScreen(to: myNumber, pack: mockPackById('gp-i30'), memory: {}),
      ),
    );
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Ready to top up'), findsOneWidget);
  });
}
