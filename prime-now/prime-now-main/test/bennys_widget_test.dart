import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/contacts/benny_book.dart';
import 'package:prime_now/features/contacts/bennys_widget.dart';
import 'package:prime_now/features/contacts/contacts_data.dart' show mockContacts;
import 'package:prime_now/features/contacts/contacts_screen.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/widgets/home_tiles.dart' show HomeGrid;
import 'package:prime_now/brand/brand_config.dart';

final _now = DateTime(2026, 10, 20, 10);
BennyBook _book() => BennyBook(contacts: mockContacts(), clock: () => _now);

Finder _pressable(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label)).first;

Future<List<String?>> _pump(WidgetTester t, TileSize size, BennyBook b) async {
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
            child: BennysWidget(size: size, book: b, open: ([a]) => opened.add(a)),
          ),
        ),
      ),
    ),
  );
  await t.pump();
  return opened;
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  group('book', () {
    test('order: pinned, most paid in 90 days, the rest, nothing saved last', () {
      final b = _book();
      expect(b.ordered.map((c) => c.firstName), ['Farhan', 'Sumaiya', 'Pritom', 'Imran']);
      b.togglePin(b.contacts.firstWhere((c) => c.firstName == 'Pritom'));
      expect(b.ordered.map((c) => c.firstName), ['Pritom', 'Farhan', 'Sumaiya', 'Imran']);
    });

    test('Pick how: the last used account first, then by section', () {
      final b = _book();
      final farhan = b.contacts.first;
      final ways = b.ways(farhan);
      expect(ways.first.title, 'bKash'); // this month's rent went by bKash
      expect(ways.length, 6);
      expect(b.thisMonth(farhan), (sent: 8000, received: 0));
    });

    test('My Bennys offers S, M and L', () {
      expect(widgetSizesFor(PNApp.contacts), [TileSize.s, TileSize.m, TileSize.l]);
    });
  });

  testWidgets('S: faces and ways; empty: Add your first Benny', (t) async {
    await _pump(t, TileSize.s, _book());
    expect(find.text('4 people · 9 ways to pay'), findsOneWidget);
    final empty = _book()..setDemo(BennysDemo.none);
    final opened = await _pump(t, TileSize.s, empty);
    expect(find.text('Add your first Benny'), findsOneWidget);
    await t.tap(find.text('Add your first Benny'));
    expect(opened.last, BennyAction.add);
  });

  testWidgets('M: a Benny opens Pick how; nothing saved opens their add step', (t) async {
    final opened = await _pump(t, TileSize.m, _book());
    await t.tap(_pressable('Imran'));
    expect(opened.last, BennyAction.page(3));
    await t.tap(_pressable('Farhan'));
    await _settle(t);
    expect(find.text('Pay Farhan'), findsOneWidget);
    expect(find.text('Pick how'), findsOneWidget);
    expect(find.text('Last used · ৳8,000'), findsOneWidget);
    expect(find.text('+2 more · Open Farhan’s page'), findsOneWidget);
    await t.tap(_pressable('bKash'));
    await _settle(t);
    expect(opened.last, BennyAction.pay(1, 2));
  });

  testWidgets('L: the top Benny masked until the eye; chips go straight to a flow', (t) async {
    final opened = await _pump(t, TileSize.l, _book());
    expect(find.text('Your most paid Benny'), findsOneWidget);
    expect(find.text('Sent ৳ •••• · Received ৳ ••••'), findsOneWidget);
    await t.tap(_pressable('Show amounts'));
    await t.pump();
    expect(find.text('Sent ৳8,000 · Received ৳0'), findsOneWidget);
    expect(find.text('${Brand.app}'), findsOneWidget);
    expect(find.text('+2'), findsOneWidget);
    await t.tap(_pressable('bKash'));
    expect(opened.last, BennyAction.pay(1, 2));
    expect(find.text('City Bank card ••1002'), findsOneWidget); // Pritom: never paid
    expect(find.text('No account saved yet'), findsOneWidget); // Imran
  });

  testWidgets('pinned: "Pinned" on the top card', (t) async {
    await _pump(t, TileSize.l, _book()..setDemo(BennysDemo.pinned));
    expect(find.text('Pinned'), findsOneWidget);
    expect(find.text('Sumaiya Rahman'), findsOneWidget);
  });

  testWidgets('My Bennys opened on Imran: "What do you want to add for Imran?"', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final b = _book();
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: ContactsScreen(bennys: b, open: b.contacts.firstWhere((c) => c.id == 3), now: _now),
      ),
    );
    await _settle(t);
    expect(find.text('What do you want to add for Imran?'), findsOneWidget);
  });
}
