import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/card/card_state.dart';
import 'package:prime_now/features/contacts/benny_book.dart';
import 'package:prime_now/features/contacts/benny_pickers.dart';
import 'package:prime_now/features/dashboard/data/home_data_state.dart';

/// Favorites with nothing to show (no You under a wallet filter, no starred
/// Bennys) leave no empty row, and a Day-1 preview outside Home never hides
/// the app's Bennys.
void main() {
  tearDown(() => bennyBook.demo = BennysDemo.normal);

  Future<Size> strip(WidgetTester t, BennyStrip s) async {
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: Scaffold(body: Column(children: [s])),
      ),
    );
    return t.getSize(find.byType(BennyStrip));
  }

  testWidgets('an empty strip takes no space; with You it keeps its row', (t) async {
    expect((await strip(t, BennyStrip(people: const [], onPick: (_) {}))).height, 0);
    final withYou = await strip(t, BennyStrip(you: () {}, people: const [], onPick: (_) {}));
    expect(withYou.height, greaterThan(60));
  });

  test('a Day-1 preview (the Getting Started widget outside Home) leaves Bennys as they are', () {
    bennyBook.demo = BennysDemo.normal;
    HomeDataState.day1(CardController(status: CardStatus.none));
    expect(bennyBook.demo, BennysDemo.normal);
    // Home's own data still switches them.
    HomeDataState(card: CardController(status: CardStatus.none)).apply(HomeStage.day1);
    expect(bennyBook.demo, BennysDemo.none);
  });
}
