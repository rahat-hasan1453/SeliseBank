import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/addmoney/add_money_data.dart';
import 'package:prime_now/features/bills/bill_data.dart';
import 'package:prime_now/features/bills/bill_pay_screen.dart';
import 'package:prime_now/features/contacts/benny_book.dart';
import 'package:prime_now/features/contacts/benny_pickers.dart';
import 'package:prime_now/features/contacts/bennys_ui.dart' show StarMark;
import 'package:prime_now/features/contacts/contacts_data.dart';
import 'package:prime_now/features/contacts/contacts_screen.dart';
import 'package:prime_now/features/topup/topup_data.dart';
import 'package:prime_now/features/topup/topup_screen.dart';
import 'package:prime_now/features/transfer/bank_step.dart';
import 'package:prime_now/features/transfer/transfer_data.dart';
import 'package:prime_now/features/transfer/transfer_screen.dart';
import 'package:prime_now/features/transfer/who_step.dart' show FilledStar;
import 'package:prime_now/brand/brand_config.dart';

// ── Helpers ──

/// Bennys are app-wide: every test starts from the sample.
void resetBennys() {
  bennyBook.demo = BennysDemo.normal;
  bennyBook.contacts
    ..clear()
    ..addAll(devContacts());
  bennyBook.changed();
}

Future<void> host(WidgetTester t, Widget w) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(key: UniqueKey(), theme: PNTheme.dark(), home: w));
  await settle(t);
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder control(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label).last;
Finder startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label)).first;
Finder circle(String label) => find.byWidgetPredicate((w) => w is PNPrimaryCircle && w.label == label);

/// Types one character at a time, like the keyboard.
Future<void> type(WidgetTester t, String text, {bool clear = false, String? hint}) async {
  final field = hint == null
      ? find.byType(TextField).last
      : find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == hint);
  await t.showKeyboard(field);
  if (clear) t.testTextInput.updateEditingValue(TextEditingValue.empty);
  for (final ch in text.split('')) {
    final now = t.widget<TextField>(field).controller!.text;
    t.testTextInput.updateEditingValue(TextEditingValue(text: now + ch));
    await t.pump();
  }
  await settle(t);
}

Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.tap(f);
  await settle(t);
}

List<String> names(List<Contact> cs) => [for (final c in cs) c.firstName];

void main() {
  setUp(() {
    resetBennys();
    transferHistoryDemo = null;
    transferSessionPaid.clear();
  });

  // ── 1. One set of data ──
  group('data', () {
    test('favourites per flow are starred Bennys that flow can pay', () {
      expect(names(favouritesFor(BennyUse.transfer)), ['Farhan', 'Deepto', 'Rafi', 'Mitu', 'Ammu']);
      expect(names(favouritesFor(BennyUse.topup)), ['Farhan', 'Deepto', 'Ammu', 'Abbu']);
      expect(names(favouritesFor(BennyUse.card)), ['Farhan', 'Pritom', 'Deepto']);
    });

    test('a filter narrows favourites and All Bennys', () {
      bool bk(ContactAccount a) => a.kind == AccountKind.wallet && a.title == bkash;
      expect(names(favouritesFor(BennyUse.transfer, only: bk)), ['Farhan', 'Deepto', 'Ammu']);
      expect(allFor(BennyUse.transfer, only: bk).length, 5);
      expect(allFor(BennyUse.transfer).length, 11);
    });

    test('nobody without an account appears in any flow', () {
      for (final u in BennyUse.values) {
        expect(allFor(u).any((c) => c.name == 'Imran Talukdar'), isFalse, reason: u.name);
      }
    });

    test('starring or unstarring in My Bennys changes every flow', () {
      final mitu = bennyBook.contacts.firstWhere((c) => c.name == 'Mitu Akter');
      mitu.favourite = false;
      expect(names(favouritesFor(BennyUse.transfer)).contains('Mitu'), isFalse);
      final sumaiya = bennyBook.contacts.firstWhere((c) => c.name == 'Sumaiya Rahman');
      sumaiya.favourite = true;
      expect(names(favouritesFor(BennyUse.transfer)).contains('Sumaiya'), isTrue); // bKash
      expect(names(favouritesFor(BennyUse.topup)).contains('Sumaiya'), isTrue); // Robi
      expect(names(favouritesFor(BennyUse.card)).contains('Sumaiya'), isFalse); // no card
    });

    test('a number belongs to one person (the Deepto pair is the merge hint)', () {
      final owners = <String, Set<String>>{};
      for (final c in bennyBook.contacts) {
        for (final n in c.numbers) {
          (owners[n] ??= {}).add(c.name);
        }
      }
      final shared = {for (final e in owners.entries) if (e.value.length > 1) e.key: e.value};
      expect(shared.values.every((v) => v.containsAll({'Deepto', 'Deepto Office'}) && v.length == 2), isTrue,
          reason: '$shared');
      expect(shared.isNotEmpty, isTrue);
    });

    test('recents that are Bennys use the Benny’s own name and account', () {
      for (final r in mockRecent) {
        final owner = bennyBook.contacts.where((c) => c.accounts.any((a) => a.number == r.account));
        if (owner.isEmpty) continue;
        expect(owner.single.name, r.name, reason: r.account);
      }
      final sumaiya = mockTopUpRecent.firstWhere((p) => p.name == 'Sumaiya Rahman');
      expect(bennyBook.contacts.firstWhere((c) => c.name == 'Sumaiya Rahman').has(sumaiya.number, {AccountKind.topup}),
          isTrue);
    });

    test('your own card in Pay Bill is the You page’s credit card', () {
      final mine = AddMoneyBook.sample().cards.where((c) => c.type == 'Credit card').map((c) => c.number);
      expect(savedCards.map((c) => c.last4), [for (final n in mine) n.substring(n.length - 4)]);
      expect(mockSavedBillers.any((s) => s.billerId == 'card'), isFalse, reason: 'cards are not saved bills');
    });

    test('Pick how puts the last used account first', () {
      final farhan = bennyBook.contacts.firstWhere((c) => c.name == 'Farhan Kabir');
      final ways = usableWays(farhan, BennyUse.transfer);
      expect(ways.length, 4);
      final last = bennyBook.lastUsed(farhan);
      if (last != null) expect(identical(ways.first, last), isTrue);
    });
  });

  // ── 2. Transfer ──
  group('Transfer', () {
    testWidgets('first screen: Favorites with You, the relevant All Bennys row, recents without stars', (t) async {
      await host(t, const TransferScreen());
      expect(find.text('FAVORITES'), findsOneWidget);
      expect(find.text('YOU'), findsOneWidget);
      for (final n in ['Farhan', 'Deepto', 'Rafi', 'Mitu']) {
        expect(find.text(n), findsOneWidget, reason: n);
      }
      expect(find.text('All Bennys with a bank or wallet'), findsOneWidget);
      expect(find.text('11'), findsOneWidget);
      expect(find.byType(FilledStar), findsNothing);
      expect(find.text('Name, account or wallet number'), findsOneWidget);
      expect(circle('New transfer'), findsOneWidget);
    });

    testWidgets('few digits say they match the last 4; no match says so', (t) async {
      await host(t, const TransferScreen());
      await type(t, '45');
      expect(find.text('LAST 4 DIGITS MATCH'), findsOneWidget);
      expect(find.text('Shuvo Ahmed'), findsOneWidget);
      await type(t, '64');
      expect(find.textContaining('No saved account has 4564 in its last 4 digits'), findsOneWidget);
    });

    testWidgets('last-4 rows read like recents: "Bank •• 4455", the digits highlighted', (t) async {
      await host(t, const TransferScreen());
      await type(t, '44');
      expect(find.text('Dutch-Bangla Bank •• 4455', findRichText: true), findsOneWidget); // Arif, a Benny
      expect(find.textContaining('2050 1020 3344 55'), findsNothing); // never the full number here
    });

    testWidgets('a Benny’s last 4 digits find that account and go straight to it', (t) async {
      await host(t, const TransferScreen());
      await type(t, '4410'); // Rafi's ${Brand.bank}, a favourite but not a recent
      expect(find.text('LAST 4 DIGITS MATCH'), findsOneWidget);
      expect(find.text('Rafi Hasan'), findsOneWidget);
      await tap(t, startsWith('Rafi Hasan'));
      expect(find.text('How much?'), findsOneWidget);
    });

    testWidgets('Day 1: no Bennys, no recents: the first-time lines, no All Bennys row', (t) async {
      bennyBook.demo = BennysDemo.none;
      await host(t, const TransferScreen(favorites: [], recent: []));
      expect(find.text('Star Bennys you pay often to keep them here.'), findsOneWidget);
      expect(find.text('People you pay will show up here.'), findsOneWidget);
      expect(find.textContaining('All Bennys with'), findsNothing);
      bennyBook.demo = BennysDemo.normal;
    });

    testWidgets('a name finds Bennys (with their ways) and recents', (t) async {
      await host(t, const TransferScreen());
      await type(t, 'Far');
      expect(find.text('BENNYS'), findsOneWidget);
      expect(find.text('Farhan Kabir'), findsOneWidget);
    });

    testWidgets('a favourite with several accounts asks Pick how; one account goes straight on', (t) async {
      await host(t, const TransferScreen());
      await tap(t, control('Farhan'));
      expect(find.text('Send to Farhan'), findsOneWidget);
      expect(find.text('Pick how'), findsOneWidget);
      await tap(t, startsWith('${Brand.app},'));
      expect(find.text('How much?'), findsOneWidget);

      await host(t, const TransferScreen());
      await tap(t, control('Rafi'));
      expect(find.text('Send to Rafi'), findsNothing);
      expect(find.text('How much?'), findsOneWidget);
    });

    testWidgets('All Bennys sheet: relevant people, its own search, then Pick how', (t) async {
      await host(t, const TransferScreen());
      await tap(t, startsWith('All Bennys with a bank or wallet'));
      expect(find.text('Everyone with a bank account or wallet'), findsOneWidget);
      expect(find.text('Imran Talukdar'), findsNothing); // nothing saved
      expect(find.text('Pritom Saha'), findsNothing); // a card only
      await type(t, 'nab', hint: 'Search Bennys');
      expect(find.text('Farhan Kabir'), findsNothing); // the sheet's own search
      await tap(t, startsWith('Nabila Islam, City')); // the sheet's row, not Recent behind it
      expect(find.text('Send to Nabila'), findsOneWidget);
    });

    testWidgets('+ opens New transfer: ‹, its own options, Continue only for a complete number', (t) async {
      await host(t, const TransferScreen());
      await tap(t, circle('New transfer'));
      expect(find.text('New transfer'), findsOneWidget);
      expect(find.text('Scan their QR'), findsOneWidget);
      expect(find.text('Pick from your Bennys'), findsOneWidget);
      expect(control('Back'), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Close'), findsNothing);
      expect(circle('New transfer'), findsNothing);
      expect(t.widget<PNPrimaryCircle>(circle('Continue')).onTap, isNull);
      await type(t, '1234567890123');
      expect(t.widget<PNPrimaryCircle>(circle('Continue')).onTap, isNotNull);
      await tap(t, circle('Continue'));
      expect(find.text('Where should it go?'), findsOneWidget);
    });

    testWidgets('‹ on New transfer returns to the people', (t) async {
      await host(t, const TransferScreen());
      await tap(t, circle('New transfer'));
      await tap(t, control('Back'));
      expect(find.text('Whom are you sending to?'), findsOneWidget);
    });

    testWidgets('Another bank stays pinned; Which bank? leaves out ${Brand.bank} and ${Brand.app}', (t) async {
      await host(t, const TransferScreen());
      await tap(t, circle('New transfer'));
      await type(t, '1234567890123');
      await tap(t, circle('Continue'));
      await tap(t, startsWith('Another bank,'));
      expect(find.text('Where'), findsOneWidget);
      expect(find.text('Which bank?'), findsOneWidget);
      final step = t.widget<BankStep>(find.byType(BankStep));
      expect(step.banks.any((b) => b.name == ownBank || b.name == primeNow), isFalse);
      expect(step.popular.any((b) => b == ownBank || b == primeNow), isFalse);
      expect(step.recent.any((b) => b == ownBank || b == primeNow), isFalse);
      // Tapping the pinned card asks "Where should it go?" again.
      await tap(t, startsWith('Where'));
      expect(find.text('Where should it go?'), findsOneWidget);
    });

    testWidgets('a bKash filter narrows Favorites and All Bennys; You is hidden', (t) async {
      await host(t, const TransferScreen(filter: ContactFilter.bkash));
      expect(find.text('All Bennys with bKash'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.text('YOU'), findsNothing);
      expect(find.text('Rafi'), findsNothing);
      expect(find.text('Name or bKash number'), findsOneWidget);
    });

    testWidgets('New transfer is never narrowed: a mobile number under bKash still asks where', (t) async {
      await host(t, const TransferScreen(filter: ContactFilter.bkash));
      await tap(t, circle('New transfer'));
      expect(find.text('bKash contacts'), findsNothing); // the filter bar steps aside
      await type(t, '01712345678');
      await tap(t, circle('Continue'));
      expect(find.text('Where should it go?'), findsOneWidget);
    });

    testWidgets('unstarring a Benny removes them from the strip at once', (t) async {
      bennyBook.contacts.firstWhere((c) => c.name == 'Mitu Akter').favourite = false;
      await host(t, const TransferScreen());
      expect(find.text('Mitu'), findsNothing);
      expect(find.text('11'), findsOneWidget); // still among All Bennys
    });
  });

  // ── 3. Top Up ──
  group('Top Up', () {
    testWidgets('Favorites, the relevant row, no Allow contacts', (t) async {
      await host(t, const TopUpScreen());
      expect(find.text('FAVORITES'), findsOneWidget);
      expect(find.text('YOU'), findsOneWidget);
      for (final n in ['Farhan', 'Deepto', 'Ammu', 'Abbu']) {
        expect(find.text(n), findsOneWidget, reason: n);
      }
      expect(find.text('All Bennys with a top-up number'), findsOneWidget);
      expect(find.text('${allFor(BennyUse.topup).length}'), findsOneWidget);
      expect(find.text('Allow contacts'), findsNothing);
      expect(find.byType(FilledStar), findsNothing);
    });

    testWidgets('Day 1: no Bennys, nobody topped up: the first-time lines', (t) async {
      bennyBook.demo = BennysDemo.none;
      await host(t, const TopUpScreen(recent: []));
      expect(find.text('Star Bennys you top up often to keep them here.'), findsOneWidget);
      expect(find.text('RECENT'), findsOneWidget);
      expect(find.text('Numbers you top up will show up here.'), findsOneWidget);
    });

    testWidgets('Deepto has two numbers: Top up Deepto · Pick a number', (t) async {
      await host(t, const TopUpScreen());
      await tap(t, control('Deepto'));
      expect(find.text('Top up Deepto'), findsOneWidget);
      expect(find.text('Pick a number'), findsOneWidget);
      expect(find.text('Grameenphone'), findsOneWidget);
      expect(find.text('Airtel'), findsOneWidget);
    });

    testWidgets('+ opens New number with its own options; Continue for a real number', (t) async {
      await host(t, const TopUpScreen());
      await tap(t, circle('New number'));
      expect(find.text('New number'), findsOneWidget);
      expect(find.text('Pick from phone contacts'), findsOneWidget);
      expect(find.text('Pick from your Bennys'), findsOneWidget);
      expect(t.widget<PNPrimaryCircle>(circle('Continue')).onTap, isNull);
      await type(t, '01712345678');
      expect(t.widget<PNPrimaryCircle>(circle('Continue')).onTap, isNotNull);
    });
  });

  // ── 4. Pay Bill ──
  group('Pay Bill', () {
    testWidgets('Favorites (with card pills), Saved bills, the relevant row, recents without stars', (t) async {
      await host(t, const BillPayScreen());
      expect(find.text('FAVORITES'), findsOneWidget);
      expect(find.text('SAVED BILLS'), findsOneWidget);
      expect(find.text('All Bennys with a credit card'), findsOneWidget);
      expect(find.text('3'), findsWidgets);
      for (final n in ['Farhan', 'Pritom', 'Deepto']) {
        expect(find.text(n), findsOneWidget, reason: n);
        expect(cardBadge(bennyBook.contacts.firstWhere((c) => c.firstName == n)), isNotNull);
      }
      expect(find.byType(FilledStar), findsNothing);
      expect(find.byType(StarMark), findsNothing);
    });

    testWidgets('You pays your own card (•• 3346); Pritom’s single card goes straight on', (t) async {
      await host(t, const BillPayScreen());
      await tap(t, control('You, your own'));
      expect(find.textContaining('3346'), findsWidgets);

      await host(t, const BillPayScreen());
      await tap(t, control('Pritom'));
      expect(find.text('Pay Pritom’s card'), findsNothing);
      expect(find.textContaining('1002'), findsWidgets);
    });

    testWidgets('Deepto has two cards: Pay Deepto’s card · Pick a card', (t) async {
      await host(t, const BillPayScreen());
      await tap(t, control('Deepto'));
      expect(find.text('Pay Deepto’s card'), findsOneWidget);
      expect(find.text('Pick a card'), findsOneWidget);
    });
  });

  // ── 5. My Bennys ──
  group('My Bennys', () {
    testWidgets('no Merge button; the twin’s page carries the hint', (t) async {
      await host(t, ContactsScreen(bennys: bennyBook, book: AddMoneyBook.sample()));
      expect(find.text('Merge'), findsNothing);
      await type(t, 'Deepto');
      await tap(t, startsWith('Deepto Office'));
      expect(find.textContaining('Deepto has the same number'), findsOneWidget);
      expect(find.textContaining('Merge Bennys in ⋯'), findsOneWidget);
    });

    testWidgets('Add more: four rows; Wallet goes straight into its steps', (t) async {
      await host(t, ContactsScreen(bennys: bennyBook, book: AddMoneyBook.sample()));
      await type(t, 'Sumaiya');
      await tap(t, startsWith('Sumaiya Rahman'));
      for (final l in ['Wallet', 'Top-up number', 'Bank account', 'Credit card']) {
        expect(find.text(l), findsOneWidget, reason: l);
      }
      expect(find.textContaining('Nagad or top up'), findsNothing);
      expect(find.textContaining('Wallet or top-up'), findsNothing);
      await tap(t, find.text('Wallet'));
      expect(find.text('Which number?'), findsOneWidget);
    });
  });
}
