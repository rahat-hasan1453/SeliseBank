import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/addmoney/add_money_data.dart' show AddMoneyBook;
import 'package:prime_now/features/circle/circle_sheets.dart' show TickBox;
import 'package:prime_now/features/contacts/benny_book.dart';
import 'package:prime_now/features/contacts/bennys_merge.dart';
import 'package:prime_now/features/contacts/bennys_save.dart';
import 'package:prime_now/features/contacts/contacts_data.dart';
import 'package:prime_now/features/contacts/contacts_screen.dart';
import 'package:prime_now/features/transfer/done_step.dart';
import 'package:prime_now/features/transfer/flow_ui.dart' show FlowChip;
import 'package:prime_now/features/transfer/transfer_data.dart' show ToSource, bkash;
import 'package:prime_now/features/transfer/transfer_flow.dart';

Future<void> _size(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
}

Future<void> _pump(WidgetTester t, List<Contact> contacts) async {
  await _size(t);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: ContactsScreen(contacts: contacts, book: AddMoneyBook.sample()),
    ),
  );
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _all(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _control(String label) => _all(label).last;
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label)).last;

/// Rows below the fold are built once scrolled to.
Future<void> _reveal(WidgetTester t, Finder f) async {
  bool missing() {
    try {
      return f.evaluate().isEmpty;
    } on StateError {
      return true; // a .last finder with nothing to pick
    }
  }

  for (var i = 0; i < 20 && missing(); i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, -300), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await _reveal(t, f);
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

bool _ticked(WidgetTester t, String row) =>
    t.widget<TickBox>(find.descendant(of: _startsWith(row), matching: find.byType(TickBox))).on;

Contact _named(List<Contact> all, String name) => all.singleWhere((c) => c.name == name);

void main() {
  group('the rules', () {
    test('phone numbers: one line each, wallets then top-up', () {
      final deepto = _named(devContacts(), 'Deepto');
      final phones = deepto.phones;
      expect(phones.map((p) => p.number), ['01718090090', '01689450500']);
      expect(phones.first.ways.map((a) => a.title), [bkash, 'Nagad', 'Grameenphone']);
      expect(phones.last.ways.map((a) => a.title), ['Airtel']);
      expect(deepto.banks, hasLength(2));
      expect(deepto.cards, hasLength(2));
      expect(deepto.ways, hasLength(8));
    });

    test('devContacts: the sample Bennys, Deepto twice, then the people the flows pay', () {
      expect(devContacts().map((c) => c.name), [
        ...mockContacts().map((c) => c.name),
        'Deepto',
        'Deepto Office',
        'Rafi Hasan',
        'Mitu Akter',
        'Ammu',
        'Abbu',
        'Nabila Islam',
        'Arif Khan',
        'Rubel Mia',
        'Tania Sultana',
      ]);
      final groups = byFavourite(devContacts());
      expect(groups.favourites.map((c) => c.name), [
        'Farhan Kabir',
        'Pritom Saha',
        'Deepto',
        'Rafi Hasan',
        'Mitu Akter',
        'Ammu',
        'Abbu',
      ]);
      expect(nextContactId(devContacts()), 15);
    });

    test('twinOf: the later of two sharing a number, not the first', () {
      final all = devContacts();
      expect(twinOf(_named(all, 'Deepto Office'), all)?.name, 'Deepto');
      expect(twinOf(_named(all, 'Deepto'), all), isNull);
      expect(all.where((c) => twinOf(c, all) != null).map((c) => c.name), ['Deepto Office']);
    });

    test('mergePreview: numbers and accounts once each', () {
      final all = devContacts();
      final after = mergePreview([_named(all, 'Deepto'), _named(all, 'Deepto Office')]);
      expect(after.phones, 2);
      expect(after.shared, 1);
      expect(after.banks, hasLength(2));
      expect(after.cards, hasLength(2));
    });

    test('mergeInto: the chosen name stays, the other becomes an alias and leaves the list', () {
      final all = devContacts();
      final deepto = _named(all, 'Deepto');
      final office = _named(all, 'Deepto Office');
      mergeInto(all, office, [deepto, office]);
      expect(office.name, 'Deepto Office');
      expect(office.aliases, {'Deepto'});
      expect(office.isCalled('DEEPTO'), isTrue);
      expect(office.favourite, isTrue); // Deepto's star comes along
      expect(office.ways, hasLength(8)); // the shared Eastern Bank account once
      expect(all.map((c) => c.name), isNot(contains('Deepto')));
      expect(all, hasLength(13));
    });
  });

  testWidgets('the list: Favourites first; no Merge chip, the shared number is mentioned on the page', (t) async {
    await _pump(t, devContacts());
    expect(find.text('FAVOURITES'), findsOneWidget);
    expect(find.text('ALL BENNYS · 14'), findsOneWidget);
    expect(
      t.getTopLeft(_startsWith('Deepto, ')).dy,
      lessThan(t.getTopLeft(find.text('ALL BENNYS · 14')).dy),
    );
    await _reveal(t, _startsWith('Deepto Office'));
    await t.ensureVisible(_startsWith('Deepto Office'));
    await t.pump();
    expect(find.widgetWithText(FlowChip, 'Merge'), findsNothing);
    expect(find.textContaining('merge?'), findsNothing);
    await _tap(t, _startsWith('Deepto Office'));
    expect(
      find.text('Deepto has the same number. If it’s the same person, combine them with Merge Bennys in ⋯.'),
      findsOneWidget,
    );
  });

  testWidgets('Merge from a page: tick the twin, Keep which name?, then the merged Benny’s page', (t) async {
    final all = devContacts();
    await _pump(t, all);
    // From Deepto Office's page: ⋯ › Merge with…
    await _tap(t, _startsWith('Deepto Office'));
    await _tap(t, _control('More'));
    await t.tap(find.text('Merge with…'));
    await _settle(t);
    expect(find.byType(MergeBennysScreen), findsOneWidget);
    expect(find.text('Who’s the same person?'), findsOneWidget);
    expect(find.text('LOOKS LIKE THE SAME PERSON'), findsOneWidget);
    // Opened from Deepto Office: they're ticked; Deepto is suggested above.
    expect(_ticked(t, 'Deepto Office, '), isTrue);
    expect(_ticked(t, 'Deepto, '), isFalse);
    await _tap(t, _startsWith('Deepto, '));
    expect(_ticked(t, 'Deepto, '), isTrue);
    expect(_ticked(t, 'Farhan Kabir, '), isFalse);
    await _tap(t, find.widgetWithText(PNButton, 'Merge 2 Bennys'));
    expect(find.text('Keep which name?'), findsOneWidget);
    expect(_all('Deepto, selected'), findsOneWidget);
    expect(_all('Deepto Office'), findsOneWidget);
    expect(find.text('2 phone numbers'), findsOneWidget);
    expect(find.text('1 shared, kept once'), findsOneWidget);
    expect(find.text('2 bank accounts'), findsOneWidget);
    expect(find.text('2 credit cards'), findsOneWidget);
    await _tap(t, find.widgetWithText(PNButton, 'Merge into Deepto'));
    expect(find.byType(MergeBennysScreen), findsNothing);
    expect(find.text('Merged'), findsOneWidget);
    expect(find.text('Deepto'), findsOneWidget); // his page
    expect(find.text('8 ways to pay'), findsOneWidget);
    expect(_all('Remove from favourites'), findsOneWidget);
    expect(all.map((c) => c.name), isNot(contains('Deepto Office')));
    expect(_named(all, 'Deepto').aliases, {'Deepto Office'});
    await t.pump(const Duration(seconds: 3));
    await _tap(t, _control('Back'));
    expect(find.text('ALL BENNYS · 13'), findsOneWidget);
  });

  testWidgets('the list menu has New Benny and Merge Bennys only', (t) async {
    await _pump(t, devContacts());
    await _tap(t, _control('More'));
    for (final row in ['New Benny', 'Merge Bennys']) {
      expect(find.text(row), findsOneWidget, reason: row);
    }
    expect(find.text('Import from contacts'), findsNothing);
    await t.pump(const Duration(seconds: 3));
  });

  group('Save to My Bennys', () {
    const item = (account: ContactAccount(kind: AccountKind.wallet, title: bkash, number: '01718090090'), name: null);

    Future<List<Contact?>> open(WidgetTester t, List<Contact> all) async {
      await _size(t);
      final saved = <Contact?>[];
      await t.pumpWidget(
        MaterialApp(
          theme: PNTheme.dark(),
          home: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () async => saved.add(
                  await Navigator.of(context).push<Contact>(
                    MaterialPageRoute(builder: (_) => SaveToBennysScreen(item: item, all: all)),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('Open'));
      await _settle(t);
      return saved;
    }

    testWidgets('someone with the number comes first: Has this number · add bKash', (t) async {
      final all = devContacts();
      await open(t, all);
      expect(find.text('Who does it belong to?'), findsOneWidget);
      expect(find.text('01718 090090 · bKash'), findsOneWidget); // the item, pinned
      expect(find.text('FAVOURITES'), findsOneWidget);
      // Deepto has bKash on it already; Deepto Office has the number only.
      await _reveal(t, find.text('Has this number · add bKash'));
      expect(find.text('Has this number · add bKash'), findsOneWidget);
    });

    testWidgets('Someone new: a name, then a new Benny with the account', (t) async {
      final all = devContacts();
      final saved = await open(t, all);
      await _tap(t, _control('Someone new, create a Benny'));
      expect(find.text('What’s their name?'), findsOneWidget);
      expect(_all('Create Benny'), findsNothing); // the name first, then the number
      expect(t.widget<PNPressable>(_control('Next')).onTap, isNull);
      await t.enterText(find.byType(TextField).last, 'Rafiq Uddin');
      await t.pump();
      await _tap(t, _control('Next'));
      // A Benny always has a mobile number: a wallet's is filled in.
      expect(find.text('What’s Rafiq’s mobile number?'), findsOneWidget);
      expect(find.text('We filled in their bKash number. Change it if it isn’t their own.'), findsOneWidget);
      await _tap(t, _control('Create Benny'));
      // Picking is the confirmation: the screen shows what was saved, nothing more to answer.
      expect(find.text('Saved to Rafiq Uddin'), findsOneWidget);
      expect(find.text('Now in your Favorites'), findsOneWidget);
      expect(find.text('New Benny'), findsOneWidget);
      expect(find.text('Added'), findsOneWidget);
      expect(find.text('Closes by itself in 3 s'), findsOneWidget);
      await _tap(t, find.widgetWithText(PNButton, 'OK'));
      expect(find.byType(SaveToBennysScreen), findsNothing);
      expect(find.text('View Benny'), findsNothing); // OK only
      final rafiq = saved.single!;
      expect(rafiq.favourite, isTrue);
      expect(rafiq.name, 'Rafiq Uddin');
      expect(rafiq.phone, '01718090090');
      expect(rafiq.accounts.single.sameAs(item.account), isTrue);
      expect(all.last, same(rafiq));
      expect(rafiq.id, 15);
    });

    testWidgets('Add to favorites after a transfer: a new number asks whose it is; a saved one just stars', (t) async {
      await _size(t);
      Future<void> sent(String number) async {
        final f = TransferFlow()
          ..enterAccount(number, source: ToSource.typed, bank: bkash, wallet: true)
          ..setAmount(2000)
          ..setNote('')
          ..markSent(now: DateTime(2026, 10, 30, 11, 20), random: Random(1));
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(
          MaterialApp(
            theme: PNTheme.dark(),
            home: Scaffold(body: DoneStep(flow: f, canSave: true, onSave: (_) {}, onDone: () {})),
          ),
        );
        await t.pump(const Duration(milliseconds: 1200));
      }

      // Nobody has bKash on 01689 450500 (Deepto has it for top-up): whose is it?
      await sent('01689450500');
      await _tap(t, find.text('Add to\nfavorites'));
      await _settle(t);
      expect(find.byType(SaveToBennysScreen), findsOneWidget);
      expect(find.text('Has this number · add bKash'), findsOneWidget);
      await _tap(t, _startsWith('Deepto, Has this number'));
      expect(find.text('Saved to Deepto'), findsOneWidget); // the result, in the same screen
      expect(find.text('9 ways to pay'), findsOneWidget);
      final deepto = bennyBook.contacts.firstWhere((c) => c.name == 'Deepto');
      expect(deepto.walletsFor('01689450500'), [bkash]);
      // Untouched, it closes by itself after 3 s; the heart is filled.
      for (var i = 0; i < 3; i++) {
        await _settle(t);
      }
      expect(find.byType(SaveToBennysScreen), findsNothing);
      expect(find.text('In favorites'), findsOneWidget);

      // Someone new: OK (the only button) goes back to the receipt.
      await sent('01689450511');
      await _tap(t, find.text('Add to\nfavorites'));
      await _tap(t, _control('Someone new, create a Benny'));
      await t.enterText(find.byType(TextField).last, 'Kamrul Hassan');
      await t.pump();
      await _tap(t, _control('Next'));
      await _tap(t, _control('Create Benny'));
      expect(find.text('View Benny'), findsNothing);
      await _tap(t, find.widgetWithText(PNButton, 'OK'));
      expect(find.text('Transfer successful'), findsOneWidget);
      expect(find.text('In favorites'), findsOneWidget);

      // Opened from My Bennys soon after: the new bKash just added, with what was paid.
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        MaterialApp(
          theme: PNTheme.dark(),
          home: ContactsScreen(bennys: bennyBook, book: AddMoneyBook.sample()),
        ),
      );
      await _settle(t);
      await _tap(t, _startsWith('Kamrul Hassan'));
      expect(find.text('Just added'), findsOneWidget);
      expect(find.text('Last paid ৳2,000 · just now'), findsOneWidget);
      expect(find.text('ADD MORE FOR KAMRUL'), findsOneWidget);
      expect(_all('Pay Kamrul'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await _settle(t);
      }

      // Saved to a Benny already: no question, a toast with Undo.
      await sent('01718090090');
      await _tap(t, find.text('Add to\nfavorites'));
      expect(find.byType(SaveToBennysScreen), findsNothing);
      expect(find.text('Saved to Deepto'), findsOneWidget);
      expect(find.text('In favorites'), findsOneWidget);
      await t.tap(find.text('Undo'));
      await t.pump();
      expect(find.text('Add to\nfavorites'), findsOneWidget);
      await _settle(t);
    });
  });
}
