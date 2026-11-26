import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/transfer/bank_data.dart';
import 'package:prime_now/features/transfer/transfer_data.dart';
import 'package:prime_now/features/transfer/transfer_screen.dart';

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Types a number on Q1, sends to it and picks another bank: lands on "Which bank?".
Future<void> _toBankStep(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const TransferScreen()));
  await _settle(t);
  await _type(t, '1501009988223');
  await t.testTextInput.receiveAction(TextInputAction.search);
  await _settle(t);
  // "Where should it go?": another bank, then the list.
  const another = 'Another bank, Instant or next working day';
  await t.tap(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == another));
  await _settle(t);
  expect(find.text('Which bank?'), findsOneWidget);
}

Future<void> _type(WidgetTester t, String text) async {
  await t.showKeyboard(find.byType(TextField));
  for (final ch in text.split('')) {
    final now = t.widget<TextField>(find.byType(TextField)).controller!.text;
    t.testTextInput.updateEditingValue(TextEditingValue(text: now + ch));
    await t.pump();
  }
  await _settle(t);
}

Future<void> _search(WidgetTester t, String text) async {
  await t.showKeyboard(find.byType(TextField));
  t.testTextInput.updateEditingValue(TextEditingValue(text: text));
  await _settle(t);
}

void main() {
  group('bank search', () {
    test('aliases: dbbl is Dutch-Bangla Bank, shown as DBBL', () {
      final m = matchBanks('dbbl');
      expect(m.first.bank.name, 'Dutch-Bangla Bank');
      expect(m.first.alias, 'DBBL');
      expect(matchBanks('IBBL').first.bank.name, 'Islami Bank Bangladesh');
      expect(matchBanks('ucb').first.bank.name, 'United Commercial Bank');
    });

    test('a full-name match has no alias tag', () {
      final m = matchBanks('brac');
      expect(m.single.bank.name, 'BRAC Bank');
      expect(m.single.alias, isNull);
    });

    test('Prime Bank: prime and pbl find it; first in Popular', () {
      for (final q in ['prime', 'pbl', 'PRIME']) {
        expect(matchBanks(q).first.bank.name, 'Prime Bank', reason: q);
      }
      expect(matchBanks('pbl').first.alias, 'Prime Bank');
      expect(popularBanks.first, ownBank);
      expect(bankNamed(ownBank)!.letter, 'P');
    });

    test('Prime NOW is its own bank: prime now and pnow find it; second in Popular; in-house', () {
      for (final q in ['prime now', 'pnow', 'Prime NOW']) {
        expect(matchBanks(q).first.bank.name, primeNow, reason: q);
      }
      expect(popularBanks[1], primeNow);
      // A–Z: right after Prime Bank.
      final names = bankDirectory.map((b) => b.name).toList();
      expect(names.indexOf(primeNow), names.indexOf(ownBank) + 1);
      expect(isOwnBank(primeNow), isTrue);
      expect(isOwnBank('BRAC Bank'), isFalse);
    });

    test('legacy "Prime NOW" in QR or pasted details means Prime Bank', () {
      expect(parseQr('primenow://pay?ac=290122309621&name=T&bank=Prime%20NOW')!.bank, ownBank);
      expect(parseSharedDetails('Account number: 2901 2230 9621\nBank & branch: Prime NOW · Gulshan')!.bank, ownBank);
    });

    test('routing: only 9 digits look up; 000… is not found', () {
      const r = StubRoutingDirectory();
      expect(r.lookup('06026172'), isNull); // 8
      expect(r.lookup('060261724'), (routing: '060261724', bank: 'BRAC Bank', branch: 'Gulshan'));
      expect(r.lookup('0602617245'), isNull); // 10
      expect(r.lookup('000261724'), isNull);
      expect(r.lookup('170272689')!.bank, ownBank); // a Prime Bank branch
    });
  });

  testWidgets('idle after "Another bank": Recent, Popular and All banks leave out Prime Bank and Prime NOW',
      (t) async {
    await _toBankStep(t);
    expect(find.text('RECENT'), findsOneWidget);
    expect(find.text('POPULAR'), findsOneWidget);
    expect(find.text('DBBL'), findsWidgets);
    expect(find.text(ownBank), findsNothing);
    expect(find.text(primeNow), findsNothing);
  });

  testWidgets('"dbbl" finds Dutch-Bangla, tagged · DBBL, with a count', (t) async {
    await _toBankStep(t);
    await _search(t, 'dbbl');
    expect(find.text('Which bank?'), findsNothing); // the title collapses
    expect(find.text('1 BANK'), findsOneWidget);
    expect(find.text(' · DBBL'), findsOneWidget);
    await _search(t, 'zzz');
    expect(find.textContaining('No bank matches'), findsOneWidget);
  });

  testWidgets('routing: 8 digits hint, 9 a card, 10 hint, 000… not found', (t) async {
    await _toBankStep(t);
    await _search(t, '06026172');
    expect(find.text('Routing numbers are 9 digits (8/9)'), findsOneWidget);
    await _search(t, '060261724');
    expect(find.text('BRAC Bank · Gulshan branch'), findsOneWidget);
    await _search(t, '0602617245');
    expect(find.text('Routing numbers are 9 digits (10/9)'), findsOneWidget);
    await _search(t, '000261724');
    expect(find.textContaining('No branch found for routing 000261724'), findsOneWidget);
  });

  testWidgets('picking from a routing number pins the bank and branch, then asks the name', (t) async {
    await _toBankStep(t);
    await _search(t, '060261724');
    await t.tap(find.text('BRAC Bank · Gulshan branch'));
    await _settle(t);
    expect(find.text('What’s their name?'), findsOneWidget); // another bank: typed, not looked up
    expect(find.text('BRAC Bank · Gulshan branch'), findsOneWidget); // To card detail
  });

  testWidgets('a Prime Bank routing number goes on without a speed question', (t) async {
    await _toBankStep(t);
    await _search(t, '170272689');
    expect(find.text('Prime Bank · Gulshan branch'), findsOneWidget);
    await t.tap(find.text('Prime Bank · Gulshan branch'));
    await _settle(t);
    await t.tap(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Yes, that’s them').last);
    await _settle(t);
    expect(find.text('How much?'), findsOneWidget);
  });

  testWidgets('A–Z index jumps to the letter', (t) async {
    await _toBankStep(t);
    final sonali = find.text('Sonali Bank');
    expect(t.getRect(sonali).top, greaterThan(844)); // below the fold
    await t.tap(find.descendant(of: find.byKey(const ValueKey('bank-index')), matching: find.text('S')));
    await _settle(t);
    final top = t.getRect(sonali).top;
    expect(top, greaterThan(0));
    expect(top, lessThan(500));
  });
}
