import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/addmoney/add_money_data.dart';
import 'package:prime_now/features/addmoney/add_money_screen.dart';
import 'package:prime_now/features/contacts/benny_money.dart';
import 'package:prime_now/features/contacts/bennys_empty.dart';
import 'package:prime_now/features/contacts/contacts_data.dart';
import 'package:prime_now/features/contacts/contacts_screen.dart';
import 'package:prime_now/features/transfer/flow_ui.dart';
import 'package:prime_now/features/transfer/account_directory.dart';
import 'package:prime_now/brand/brand_config.dart';

final _now = DateTime(2026, 10, 14, 15);

Future<AddMoneyBook> _pump(WidgetTester t, {List<Contact>? contacts}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  final book = AddMoneyBook.sample(now: _now);
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: ContactsScreen(contacts: contacts, book: book, now: _now),
    ),
  );
  await _settle(t);
  return book;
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
Finder _anyStarts(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

Future<void> _type(WidgetTester t, String text) async {
  await t.showKeyboard(find.byType(TextField).last);
  t.testTextInput.updateEditingValue(TextEditingValue(text: text));
  await t.pump();
}

Future<void> _continue(WidgetTester t) async {
  await t.tap(find.widgetWithText(PNButton, 'Continue'));
  await _settle(t);
}

/// The pinned cards on screen, top to bottom, as "Label: value".
List<String> _pinned(WidgetTester t) {
  final cards = t.widgetList<PinnedCard>(find.byType(PinnedCard)).toList()
    ..sort((a, b) => t.getTopLeft(find.byWidget(a)).dy.compareTo(t.getTopLeft(find.byWidget(b)).dy));
  return [for (final c in cards) '${c.label}: ${c.value}'];
}

/// Long-press [account] on [who]'s page, then Edit account.
Future<void> _editAccount(WidgetTester t, String who, String account) async {
  await _tap(t, _startsWith(who));
  // The page builds rows as they scroll in.
  await t.scrollUntilVisible(_anyStarts(account), 120, scrollable: find.byType(Scrollable).first);
  await t.pump();
  final row = _anyStarts(account).first;
  await t.longPress(row);
  await _settle(t);
  await t.tap(find.text('Edit account'));
  await _settle(t);
  expect(find.text('Tap anything to change it'), findsOneWidget);
}

/// The edit page on its own, for [account] of [who]; what it saves lands in the list returned.
/// (A wallet or top-up sits in its number's row, whose hold menu moves or
/// removes the number rather than editing one of them.)
Future<List<ContactAccount?>> _editAlone(WidgetTester t, Contact who, ContactAccount account) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  final saved = <ContactAccount?>[];
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () async => saved.add(
              await Navigator.of(context).push<ContactAccount>(
                MaterialPageRoute(builder: (_) => EditAccountScreen(contact: who, account: account)),
              ),
            ),
            child: const Text('Edit'),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('Edit'));
  await _settle(t);
  expect(find.text('Tap anything to change it'), findsOneWidget);
  return saved;
}

bool _canSave(WidgetTester t) => t.widget<PNButton>(find.widgetWithText(PNButton, 'Save changes')).onPressed != null;

void main() {
  group('the rules', () {
    test('matching is real: names by name, digits only against the number', () {
      final all = mockContacts();
      expect(matchContacts(all, 'farhan').map((c) => c.name), ['Farhan Kabir']);
      expect(matchContacts(all, '0171').map((c) => c.name), ['Farhan Kabir']);
      expect(matchContacts(all, '+880 1711-223344').map((c) => c.name), ['Farhan Kabir']);
      expect(matchContacts(all, '9999'), isEmpty); // nobody whose number lacks the digits
      expect(matchContacts(all, '4219'), isEmpty); // an account number isn't their mobile
      expect(isNumberQuery('01711 223344'), isTrue);
      expect(isNumberQuery('Farhan 2'), isFalse);
    });

    test('money with a Benny: totals are the sum of what’s listed, by period', () {
      final farhan = mockContacts().first;
      final history = bennyHistory(_now);
      final six = moneyWith(farhan, history, MoneyPeriod.six, _now);
      expect((six.sent, six.received), (48500, 21000));
      expect(six.sent, six.txns.where((x) => !x.received).fold(0, (s, x) => s + x.amount));
      expect(six.received, six.txns.where((x) => x.received).fold(0, (s, x) => s + x.amount));
      expect(six.balanceLine, 'You’ve sent ৳27,500 more than you received.');
      expect(six.months, hasLength(6));
      expect(six.months.fold(0, (s, m) => s + m.sent), six.sent);
      expect([for (final x in six.txns.take(2)) x.title], ['Sent to bKash', 'Received']);
      final all = moneyWith(farhan, history, MoneyPeriod.all, _now);
      expect(all.sent, 52500); // and one before
      final three = moneyWith(farhan, history, MoneyPeriod.three, _now);
      expect(three.months, hasLength(3));
      expect(three.txns.every((x) => !x.at.isBefore(DateTime(2026, 8))), isTrue);
      // Nobody else's money, and none with Pritom yet.
      final pritom = mockContacts().last;
      expect(moneyWith(pritom, history, MoneyPeriod.all, _now).isEmpty, isTrue);
      final even = BennyMoney([], from: _now, to: _now);
      expect(even.balanceLine, 'Even');
    });
  });

  testWidgets('the list: your own card first, then Bennys; typing finds or offers to add', (t) async {
    await _pump(t);
    expect(find.text('Mariah Khatun'), findsOneWidget);
    expect(find.text('YOU'), findsOneWidget);
    expect(find.text('${Brand.app} •• 9621 · 1 account, 2 cards'), findsOneWidget);
    expect(find.text('ALL BENNYS · 4'), findsOneWidget);
    expect(find.text('FAVOURITES'), findsNothing); // nobody starred
    expect(t.getTopLeft(find.text('Mariah Khatun')).dy, lessThan(t.getTopLeft(find.text('ALL BENNYS · 4')).dy));
    expect(find.textContaining('Add money'), findsNothing);
    expect(find.text('Search name or number'), findsOneWidget);

    // A name nobody has: only Add.
    await _type(t, 'Rafiq Uddin');
    expect(_startsWith('New Benny, Add “Rafiq Uddin”'), findsOneWidget);
    expect(find.text('ALREADY IN YOUR BENNYS'), findsNothing);
    expect(find.text('Mariah Khatun'), findsNothing);
    // A name someone has: Add first, then them.
    await _type(t, 'Farhan');
    expect(_startsWith('New Benny, Add “Farhan”'), findsOneWidget);
    expect(find.text('ALREADY IN YOUR BENNYS'), findsOneWidget);
    expect(t.getTopLeft(_startsWith('New Benny, Add')).dy, lessThan(t.getTopLeft(find.text('Farhan Kabir')).dy));
    // A full number that's saved: only them, and why there's no Add.
    await _type(t, '01711223344');
    expect(_anyStarts('New Benny, '), findsNothing);
    expect(find.text('Farhan Kabir'), findsOneWidget);
    expect(find.text('This number is already saved, so there’s nothing new to add.'), findsOneWidget);
    // A full number nobody has: only Add.
    await _type(t, '01712345678');
    expect(_startsWith('New Benny, Add 01712 345678'), findsOneWidget);
    expect(find.text('ALREADY IN YOUR BENNYS'), findsNothing);
    // Partial digits just filter by number.
    await _type(t, '0165');
    expect(_anyStarts('New Benny, '), findsNothing);
    expect(find.text('Imran Talukdar'), findsOneWidget);
    expect(find.text('Farhan Kabir'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('the + in the field adds with whatever was typed, and never asks for it again', (t) async {
    await _pump(t);
    final plus = _control('New Benny');
    // Nothing typed: the name first.
    await _tap(t, plus);
    expect(find.text('What’s their name?'), findsOneWidget);
    expect(find.text('As you know them.'), findsOneWidget);
    expect(find.byType(PinnedCard), findsNothing);
    await _type(t, 'Rafiq Uddin');
    await _continue(t);
    expect(find.text('What’s Rafiq’s mobile number?'), findsOneWidget);
    expect(_pinned(t), ['Name: Rafiq Uddin']);
    await _tap(t, _control('Close'));

    // A name: the same as the Add card.
    await _type(t, 'Rafiq Uddin');
    expect(_startsWith('New Benny, Add “Rafiq Uddin”'), findsOneWidget); // the shortcut stays
    await _tap(t, _control('New Benny'));
    expect(find.text('What’s Rafiq’s mobile number?'), findsOneWidget);
    expect(_pinned(t), ['Name: Rafiq Uddin']);
    await _tap(t, _control('Close'));

    // A complete new number: pinned, and the name asked.
    await _type(t, '01712345678');
    await _tap(t, _control('New Benny'));
    expect(find.text('What’s their name?'), findsOneWidget);
    expect(_pinned(t), ['Mobile number: 01712 345678']);
    await _tap(t, _control('Close'));

    // Digits short of a number: the number asked, with them in the field.
    await _type(t, '01712');
    await _tap(t, _control('New Benny'));
    expect(find.text('What’s their mobile number?'), findsOneWidget);
    expect(find.text('01712'), findsOneWidget);
    expect(find.byType(PinnedCard), findsNothing);
    await _type(t, '01712345678');
    await _continue(t);
    expect(find.text('What’s their name?'), findsOneWidget);
    expect(_pinned(t), ['Mobile number: 01712 345678']);
    await _type(t, 'Rafiq Uddin');
    await _continue(t);
    expect(find.text('What do you want to add for Rafiq?'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    await _tap(t, _control('Back'));

    // A number that's saved: nothing new to add, so + is off.
    await _type(t, '01711223344');
    expect(t.widget<PNPressable>(_control('New Benny')).onTap, isNull);
  });

  testWidgets('a new Benny from a number: the number pinned, their name asked, then their page', (t) async {
    await _pump(t);
    await _type(t, '01712345678');
    await _tap(t, _startsWith('New Benny, Add 01712 345678'));
    expect(find.text('What’s their name?'), findsOneWidget);
    expect(find.text('As you know them.'), findsOneWidget);
    expect(_pinned(t), ['Mobile number: 01712 345678']);
    await _type(t, 'Rafiq Uddin');
    await _continue(t);
    expect(find.text('Rafiq added to your Bennys'), findsOneWidget);
    expect(find.text('Rafiq Uddin'), findsOneWidget);
    expect(find.text('01712 345678'), findsOneWidget);
    // A new Benny lands on the first question of adding an account.
    expect(find.text('What do you want to add for Rafiq?'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('your own accounts: the page, an account’s details, Add money from it, removing it', (t) async {
    final book = await _pump(t);
    await _tap(t, _startsWith('Mariah Khatun, you'));
    expect(find.text('Your accounts and cards'), findsOneWidget);
    expect(find.text('YOUR ${Brand.bank.toUpperCase()} ACCOUNTS'), findsOneWidget);
    expect(find.text('YOUR ${Brand.bank.toUpperCase()} CARDS'), findsOneWidget);
    expect(find.text('Savings · Mariah Khatun'), findsNWidgets(2)); // this account, and the ${Brand.bank} one
    expect(find.text('Debit card · Mariah Khatun'), findsOneWidget);
    expect(find.text('Credit card · Mariah Khatun'), findsOneWidget);
    expect(find.textContaining('Add money'), findsNothing); // plain rows
    expect(_control('Add your account or card'), findsOneWidget);
    expect(_control('Back'), findsOneWidget);

    await _tap(t, _startsWith('Account •• 5267'));
    expect(find.text('Your ${Brand.bank} savings account'), findsOneWidget);
    for (final row in ['Account number', 'Name', 'Branch', 'Type']) {
      expect(find.text(row), findsOneWidget, reason: row);
    }
    expect(find.text('2118 2140 3526 7'), findsOneWidget);
    expect(find.text('Gulshan'), findsOneWidget);
    expect(_control('Copy account number 2118 2140 3526 7'), findsOneWidget);
    await _tap(t, _control('Add money from this account'));
    // Add Money, with this account as From.
    expect(find.byType(AddMoneyScreen), findsOneWidget);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('Into your ${Brand.app} account •• 9621.'), findsOneWidget);
    expect(_startsWith('From: ${Brand.bank} account'), findsOneWidget);
    await _tap(t, _control('Close'));
    expect(find.text('Your accounts and cards'), findsOneWidget);

    // A card's details.
    await _tap(t, _startsWith('Visa •• 4242'));
    expect(find.text('Your ${Brand.bank} Visa debit card'), findsOneWidget);
    expect(find.text('•••• •••• •••• 4242'), findsOneWidget);
    expect(find.text('Expires'), findsOneWidget);
    expect(find.text('08/29'), findsOneWidget);
    expect(_control('Add money from this card'), findsOneWidget);
    // Removing asks first, and shows in Add Money too (one list).
    await _tap(t, _control('Remove from my accounts'));
    expect(find.text('Remove Visa •• 4242?'), findsOneWidget);
    await t.tap(find.text('Remove'));
    await _settle(t);
    expect(find.text('Removed from your accounts'), findsOneWidget);
    expect(find.text('Visa •• 4242'), findsNothing);
    expect(book.cards.map((s) => s.last4), ['3346']);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('adding your own account reuses Add Money’s steps and saves to the one list', (t) async {
    final book = await _pump(t);
    await _tap(t, _startsWith('Mariah Khatun, you'));
    await _tap(t, _control('Add your account or card'));
    expect(find.text('Account or card?'), findsOneWidget);
    expect(_pinned(t), ['From: ${Brand.bank}']);
    await _tap(t, _startsWith('Account,'));
    await t.enterText(find.byKey(const ValueKey('source-number')), '2105318802764');
    await t.pump();
    await _tap(t, _control('Continue'));
    expect(find.text('Is this the right account?'), findsOneWidget);
    await _tap(t, _control('Yes, that’s mine'));
    // Saved, no money moved, back on your page.
    expect(find.byType(AddMoneyScreen), findsNothing);
    expect(find.text('Saved to your accounts'), findsOneWidget);
    expect(find.text('Account •• 2764'), findsOneWidget);
    expect(book.accounts.map((s) => s.last4), ['5267', '2764']);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('money with a Benny: the card on their page, then the whole page by period', (t) async {
    await _pump(t);
    await _tap(t, _startsWith('Farhan Kabir'));
    expect(find.text('You and Farhan · last 6 months'), findsOneWidget);
    expect(find.text('See all ›'), findsOneWidget);
    expect(find.text('৳48,500'), findsOneWidget);
    expect(find.text('৳21,000'), findsOneWidget);
    // Above the accounts.
    expect(
      t.getTopLeft(find.text('You and Farhan · last 6 months')).dy,
      lessThan(t.getTopLeft(find.text('PHONE NUMBERS')).dy),
    );
    await _tap(t, _startsWith('You and Farhan'));
    final title = find.byWidgetPredicate((w) => w is PNAccentTitle && w.first == 'Farhan' && w.accent == ' & you');
    expect(title, findsOneWidget);
    expect(_control('6 months, selected'), findsOneWidget);
    for (final p in ['3 months', 'This year', 'All']) {
      expect(_control(p), findsOneWidget, reason: p);
    }
    expect(find.text('You’ve sent ৳27,500 more than you received.'), findsOneWidget);
    expect(find.text('OCTOBER'), findsOneWidget);
    expect(find.text('Sent to bKash'), findsWidgets);
    expect(find.text('Received'), findsWidgets);
    expect(find.text('−৳8,000'), findsOneWidget);
    expect(find.text('+৳5,000'), findsWidgets);
    expect(find.text('2 Oct · Rent'), findsOneWidget);
    await _tap(t, _control('All'));
    expect(find.text('৳52,500'), findsOneWidget);
    expect(find.text('You’ve sent ৳31,500 more than you received.'), findsOneWidget);
    await _tap(t, _control('Back'));
    expect(find.text('You and Farhan · last 6 months'), findsOneWidget);

    // Nothing yet: the card stays, with no chart.
    await _tap(t, _control('Back'));
    await _tap(t, _startsWith('Pritom Saha'));
    expect(find.text('No money between you yet'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('edit a ${Brand.bank} account: a new number shows its name from the bank before Save', (t) async {
    await _pump(t);
    await _editAccount(t, 'Farhan Kabir', '${Brand.app}, 2901');
    expect(find.text('Editing Farhan’s account'), findsOneWidget);
    expect(_pinned(t), ['Bank: ${Brand.app}', 'Account number: 2901 2290 0421 9', 'Name: ✓ Verified · FARHAN KABIR']);
    expect(find.text('From ${Brand.bank}'), findsOneWidget);
    expect(_anyStarts('Name:'), findsNothing); // locked
    expect(_canSave(t), isFalse);
    await _tap(t, _startsWith('Account number:'));
    expect(find.text('What’s the account number?'), findsOneWidget);
    await _type(t, '2901229009999');
    await t.tap(find.widgetWithText(PNButton, 'Continue'));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Looking it up…'), findsOneWidget);
    expect(_canSave(t), isFalse);
    await _settle(t);
    expect(_pinned(t).last, 'Name: ✓ Verified · ${accountHolder('2901229009999', '${Brand.app}')}');
    expect(_canSave(t), isTrue);
    await t.tap(find.widgetWithText(PNButton, 'Save changes'));
    await _settle(t);
    expect(find.text('Saved'), findsOneWidget);
    expect(_anyStarts('${Brand.app}, 2901 2290 0999 9'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('edit another bank’s account: branch marked Current, a new bank needs its branch, no repeats', (t) async {
    await _pump(t);
    await _editAccount(t, 'Farhan Kabir', 'BRAC Bank, 1501');
    expect(_pinned(t), [
      'Bank: BRAC Bank',
      'Branch: Gulshan',
      'Account number: 1501 1037 3410 5001',
      'Name: FARHAN KABIR',
    ]);
    expect(_canSave(t), isFalse);
    // Nothing changed yet: no card edged green.
    final edged = find.byWidgetPredicate(
      (w) =>
          w is DecoratedBox &&
          w.position == DecorationPosition.foreground &&
          (w.decoration as BoxDecoration).border != null,
    );
    expect(edged, findsNothing);
    await _tap(t, _startsWith('Branch:'));
    expect(find.text('Which branch?'), findsOneWidget);
    expect(_control('Gulshan branch, current'), findsOneWidget);
    await _tap(t, _control('Banani branch'));
    expect(_pinned(t)[1], 'Branch: Banani');
    expect(_canSave(t), isTrue);
    expect(edged, findsOneWidget); // the branch, now changed
    // Another bank: the branch must be picked again; Save waits.
    await _tap(t, _startsWith('Bank: BRAC Bank'));
    await _tap(t, _all('City Bank').first);
    expect(_pinned(t).take(2).toList(), ['Bank: City Bank', 'Branch: Pick a branch']);
    expect(find.text('A new bank needs its branch too.'), findsOneWidget);
    expect(_canSave(t), isFalse);
    await _tap(t, _startsWith('Branch:'));
    await _tap(t, _control('Uttara branch'));
    expect(_canSave(t), isTrue);
    // An edit that makes it another of his accounts is refused.
    await _tap(t, _startsWith('Account number:'));
    await _type(t, '2901229004219'); // his ${Brand.app} account
    await _continue(t);
    expect(find.text('Farhan already has this account saved.'), findsOneWidget);
    expect(_canSave(t), isFalse);
    await _tap(t, _startsWith('Account number:'));
    await _type(t, '1501103734105001');
    await _continue(t);
    await t.tap(find.widgetWithText(PNButton, 'Save changes'));
    await _settle(t);
    expect(_anyStarts('City Bank, 1501 1037 3410 5001 · Uttara branch'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('edit a wallet, a top-up number and a credit card', (t) async {
    final farhan = mockContacts().first;
    var saved = await _editAlone(t, farhan, farhan.accounts[2]);
    expect(_pinned(t), ['Wallet: bKash', 'Mobile number: 01711 223344']);
    await _tap(t, _startsWith('Wallet:'));
    expect(find.text('Which wallet?'), findsOneWidget);
    // Nagad is saved for this number already.
    expect(t.widget<PNPressable>(_control('Nagad, added')).onTap, isNull);
    await _tap(t, _control('Rocket'));
    expect(_pinned(t).first, 'Wallet: Rocket');
    await t.tap(find.widgetWithText(PNButton, 'Save changes'));
    await _settle(t);
    expect([saved.single?.kind, saved.single?.title, saved.single?.number], [AccountKind.wallet, 'Rocket', '01711223344']);

    saved = await _editAlone(t, farhan, farhan.accounts[4]);
    expect(_pinned(t), ['Mobile number: 01711 223344', 'Prepaid or postpaid: Prepaid']);
    expect(find.text('Grameenphone · detected'), findsOneWidget);
    await _tap(t, _startsWith('Mobile number:'));
    await _type(t, '01912345678');
    await _continue(t);
    expect(find.text('Banglalink · detected'), findsOneWidget);
    await _tap(t, _startsWith('Prepaid or postpaid:'));
    await _tap(t, _control('Postpaid'));
    await t.tap(find.widgetWithText(PNButton, 'Save changes'));
    await _settle(t);
    expect(saved.single?.line, '01912 345678 · Postpaid');
    expect(saved.single?.title, 'Banglalink');

    // A card is still edited from its row on the Benny's page.
    await _pump(t);
    await _editAccount(t, 'Pritom Saha', 'City Bank credit card');
    expect(_pinned(t), ['Card number: 3764 0000 0000 1002', 'Bank: City Bank', 'Name on card: PRITOM SAHA']);
    await _tap(t, _startsWith('Name on card:'));
    await _type(t, 'P SAHA');
    await _continue(t);
    expect(_canSave(t), isTrue);
    await t.tap(find.widgetWithText(PNButton, 'Save changes'));
    await _settle(t);
    expect(_anyStarts('City Bank credit card, •••• 1002 · P SAHA'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('light theme and a narrow phone fit the new pages', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.light(),
        home: ContactsScreen(
          book: AddMoneyBook.sample(now: _now),
          now: _now,
        ),
      ),
    );
    await _settle(t);
    expect(t.takeException(), isNull);
    await _tap(t, _startsWith('Mariah Khatun, you'));
    expect(t.takeException(), isNull);
    await _tap(t, _control('Back'));
    await _tap(t, _startsWith('Farhan Kabir'));
    expect(t.takeException(), isNull);
    await _tap(t, _startsWith('You and Farhan'));
    expect(t.takeException(), isNull);
  });

  testWidgets('You page: this account first, above the ${Brand.bank} sections; it opens the account sheet', (t) async {
    await _pump(t);
    await _tap(t, _startsWith('Mariah Khatun, you'));
    expect(find.text('THIS ACCOUNT'), findsOneWidget);
    expect(find.text('${Brand.app} •• 9621'), findsOneWidget);
    final top = t.getTopLeft(find.text('${Brand.app} •• 9621')).dy;
    expect(top, lessThan(t.getTopLeft(find.text('YOUR ${Brand.bank.toUpperCase()} ACCOUNTS')).dy));
    expect(t.getTopLeft(find.text('THIS ACCOUNT')).dy, lessThan(top));
    // No menu on a hold: it can't be removed.
    expect(t.widget<PNPressable>(_startsWith('${Brand.app} •• 9621')).onLongPress, isNull);

    await _tap(t, _startsWith('${Brand.app} •• 9621'));
    expect(find.text('Available balance'), findsOneWidget); // the account sheet
    expect(find.textContaining('Remove'), findsNothing);
    // From My Bennys it has no Add money section (Home's still does).
    final sheet = find.byType(Scrollable).last;
    await t.scrollUntilVisible(find.text('Account limits'), 200, scrollable: sheet);
    await t.drag(sheet, const Offset(0, -2000));
    await _settle(t);
    expect(find.text('Account limits', skipOffstage: false), findsOneWidget);
    expect(find.text('Add money', skipOffstage: false), findsNothing);
    expect(find.text('From card', skipOffstage: false), findsNothing);
    expect(find.text('Salary into this account', skipOffstage: false), findsNothing);
  });

  testWidgets('You page: Upgrade on this account opens the upgrade, as from Home', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(t.view.reset);
    var upgrades = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: ContactsScreen(book: AddMoneyBook.sample(now: _now), now: _now, onUpgrade: () => upgrades++),
      ),
    );
    await _settle(t);
    await _tap(t, _startsWith('Mariah Khatun, you'));
    await _tap(t, _startsWith('${Brand.app} •• 9621'));
    await t.tap(find.textContaining('Upgrade', findRichText: true).first);
    await _settle(t);
    expect(upgrades, 1);
    expect(find.text('Available balance'), findsNothing); // the sheet closed first
  });

  testWidgets('no Bennys yet: the steps fit the phone; the field says how to add', (t) async {
    await _pump(t, contacts: []);
    expect(find.text('No Bennys yet'), findsOneWidget);
    expect(find.text('BENNYS'), findsNothing);
    expect(find.text('1  Add someone'), findsOneWidget);
    expect(find.text('3  Tap and send'), findsOneWidget);
    expect(find.text('Add a Benny: name or number'), findsOneWidget);
    // All of it above the docked field, without scrolling.
    final field = t.getTopLeft(find.byType(TextField)).dy;
    expect(t.getBottomLeft(find.textContaining('Tap any of their accounts')).dy, lessThan(field));
    final list = t.state<ScrollableState>(find.byType(Scrollable).first).position;
    expect(list.maxScrollExtent, 0);
    await t.pump(const Duration(seconds: 4)); // the pictures loop
  });

  testWidgets('Demo: holding My Bennys switches to No Bennys yet and back', (t) async {
    await _pump(t);
    expect(find.text('Farhan Kabir'), findsOneWidget);
    await t.longPress(find.byType(PNAccentTitle).first);
    await _settle(t);
    expect(find.text('Demo only'), findsOneWidget);
    expect(find.text('The empty state, before anyone is saved'), findsOneWidget);
    await t.tap(find.byType(CupertinoSwitch));
    await _settle(t);
    await t.tapAt(const Offset(195, 120)); // close the sheet
    await _settle(t);
    expect(find.text('Farhan Kabir'), findsNothing);
    expect(find.text('Add a Benny: name or number'), findsOneWidget);
    expect(find.byType(BennysCompact), findsOneWidget);

    await t.longPress(find.byType(PNAccentTitle).first);
    await _settle(t);
    await t.tap(find.byType(CupertinoSwitch));
    await _settle(t);
    await t.tapAt(const Offset(195, 120));
    await _settle(t);
    expect(find.text('Farhan Kabir'), findsOneWidget);
    expect(find.text('Search name or number'), findsOneWidget);
  });

  testWidgets('Demo: someone added before No Bennys yet stays on the list', (t) async {
    final contacts = mockContacts();
    await _pump(t, contacts: contacts);
    contacts.add(
      Contact(id: 99, name: 'Nadia Islam', phone: '01712000999', color: contactPastels.first, accounts: []),
    );
    await t.longPress(find.byType(PNAccentTitle).first);
    await _settle(t);
    await t.tap(find.byType(CupertinoSwitch));
    await _settle(t);
    await t.tapAt(const Offset(195, 120));
    await _settle(t);
    expect(find.text('Nadia Islam'), findsOneWidget);
    expect(find.text('Farhan Kabir'), findsNothing);
    expect(find.byType(BennysCompact), findsNothing);
  });
}
