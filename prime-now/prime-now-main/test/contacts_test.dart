import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/addmoney/add_money_data.dart' show AddMoneyBook;
import 'package:prime_now/features/contacts/bennys_ui.dart' show WayIcons;
import 'package:prime_now/features/contacts/contacts_data.dart';
import 'package:prime_now/features/contacts/contacts_screen.dart';
import 'package:prime_now/features/transfer/flow_ui.dart';
import 'package:prime_now/features/transfer/transfer_data.dart' show wallets;
import 'package:prime_now/features/transfer/account_directory.dart';
import 'package:prime_now/brand/brand_config.dart';

Future<void> _pump(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: ContactsScreen(book: AddMoneyBook.sample())));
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

Finder _anyStarts(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));

/// A pinned card that can't be changed: the same card at full strength (not
/// the faded look of a disabled control), without a pencil, and not a button.
void _expectLocked(WidgetTester t, String label) {
  final card = find.byWidgetPredicate((w) => w is PinnedCard && w.label == label);
  expect(card, findsOneWidget, reason: label);
  expect(t.widget<PinnedCard>(card).onEdit, isNull, reason: label);
  final faded = find.descendant(
    of: card,
    matching: find.byWidgetPredicate((w) => w is Opacity && w.opacity < 1),
  );
  expect(faded, findsNothing, reason: '$label is faded');
  expect(find.descendant(of: card, matching: find.byType(PNPressable)), findsNothing, reason: label);
  final pencil = find.descendant(
    of: card,
    matching: find.byWidgetPredicate((w) => w is PNIcon && w.glyph == PNGlyph.edit),
  );
  expect(pencil, findsNothing, reason: label);
  // Still read out, as its label and value, with nothing to "Change".
  final spoken = t.widget<Semantics>(find.descendant(of: card, matching: find.byType(Semantics)).first).properties.label!;
  expect(spoken, startsWith('$label: '), reason: label);
  expect(spoken, isNot(contains('Change')), reason: label);
}

/// Scrolls [f] into view (accounts sit under the money card), then taps it.
Future<void> _reachTap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
}

Future<void> _open(WidgetTester t, String name) async {
  await t.tap(_startsWith(name));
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

void main() {
  test('a contact: first name, initials, one tag per kind held', () {
    final c = mockContacts().first;
    expect(c.firstName, 'Farhan');
    expect(c.initials, 'FK');
    final titled = Contact(id: 9, name: 'MD. FARHAN KABIR', phone: '01711223344', color: contactPastels[0]);
    expect(titled.firstName, 'Farhan'); // not "MD."
    expect(titled.initials, 'FK');
    // The sample people, and none of the earlier names.
    expect(mockContacts().map((x) => x.name), ['Farhan Kabir', 'Sumaiya Rahman', 'Imran Talukdar', 'Pritom Saha']);
    expect(c.tags, ['${Brand.bank}', 'Other bank', 'Wallet', 'Top up', 'Credit card']);
    // Nothing of Add Money lives in My Contacts.
    expect(AccountKind.values.map((k) => k.group), ['${Brand.bank}', 'Other bank', 'Wallet', 'Top up', 'Credit card']);
    expect(contactMobile('+880 1711-223344'), '01711223344');
    expect(contactMobile('0171122334'), isNull);
    expect(matchContacts(mockContacts(), '0165').single.name, 'Imran Talukdar');
  });

  testWidgets('the list: people with their ways as logos, +N for the rest; search by name or number', (t) async {
    await _pump(t);
    expect(find.text('Farhan Kabir'), findsOneWidget);
    expect(find.text('01711 223344'), findsNothing); // no phone line, only read out
    expect(_all('Farhan Kabir, 01711 223344'), findsOneWidget);
    // Six ways to pay: four logos and "+2"; no text tags.
    expect(find.descendant(of: _startsWith('Farhan Kabir'), matching: find.byType(WayIcons)), findsOneWidget);
    expect(find.text('+2'), findsOneWidget);
    expect(find.text('Other bank'), findsNothing);
    expect(find.textContaining('Add money'), findsNothing);
    expect(find.text('No accounts yet'), findsOneWidget); // Imran
    expect(find.text('Search name or number'), findsOneWidget);

    await _type(t, 'sum');
    expect(find.text('Sumaiya Rahman'), findsOneWidget);
    expect(find.text('Imran Talukdar'), findsNothing);
    await _type(t, '0170');
    expect(find.text('Pritom Saha'), findsOneWidget);
    expect(find.text('Sumaiya Rahman'), findsNothing);
    await _type(t, 'zzz');
    expect(_startsWith('New Benny, Add “zzz”'), findsOneWidget); // a name nobody has: only Add
  });

  testWidgets('a contact’s page: phone numbers, bank accounts, credit cards; numbers as each shows them', (t) async {
    await _pump(t);
    await _open(t, 'Farhan Kabir');
    expect(_all('Back'), findsOneWidget);
    expect(_all('More'), findsOneWidget);
    expect(_all('Add to favourites'), findsOneWidget);
    expect(find.text('6 ways to pay'), findsOneWidget);
    final labels = ['PHONE NUMBERS', 'BANK ACCOUNTS', 'CREDIT CARDS'];
    for (final l in labels) {
      await t.scrollUntilVisible(find.text(l), 120, scrollable: find.byType(Scrollable).first);
      expect(find.text(l), findsOneWidget, reason: l);
    }
    expect(find.text('1501 1037 3410 5001 · Gulshan branch', skipOffstage: false), findsOneWidget); // in full
    // One row for the number; its wallets and top-up as badges.
    expect(find.text('01711 223344', skipOffstage: false), findsOneWidget);
    for (final b in ['bKash', 'Nagad', 'GP top up']) {
      expect(find.text(b, skipOffstage: false), findsOneWidget, reason: b);
    }
    expect(find.text('Meghna Bank', skipOffstage: false), findsOneWidget); // a card: its bank
    expect(find.text('•••• 3783', skipOffstage: false), findsOneWidget); // and last four
    // Nothing of Add Money on a contact.
    expect(find.text('ADD MONEY FROM', skipOffstage: false), findsNothing);
    expect(find.text('Visa card', skipOffstage: false), findsNothing);
    // "Add an account" is docked under the accounts, not a slot at their end.
    expect(_all('Add an account'), findsOneWidget);
    expect(find.text('Bank, wallet, top-up, card', skipOffstage: false), findsNothing);
    final bar = t.getRect(_all('Add an account'));
    await t.drag(find.byType(Scrollable).first, const Offset(0, 300));
    await t.pump();
    expect(t.getRect(_all('Add an account')), bar); // it doesn't scroll

    await t.tap(_control('Back'));
    await _settle(t);
    await _open(t, 'Imran Talukdar');
    // Nothing yet: the first question of adding one is the page, and there's no docked bar.
    expect(find.text('What do you want to add for Imran?'), findsOneWidget);
    for (final k in ['Bank account', 'Wallet', 'Top-up number', 'Credit card']) {
      expect(_all(k), findsOneWidget, reason: k);
    }
    expect(_all('Add an account'), findsNothing);
    expect(find.text('No accounts yet'), findsNothing);
  });

  testWidgets('a bank account opens Transfer at How much?, the person pinned', (t) async {
    await _pump(t);
    await _open(t, 'Farhan Kabir');
    await t.tap(_startsWith('BRAC Bank, 1501'));
    await _settle(t);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('Farhan Kabir'), findsOneWidget);
    expect(find.text('BRAC Bank •• 5001'), findsOneWidget);
    expect(find.textContaining('Last ৳'), findsNothing); // nothing sent before
    expect(find.text('Whom are you sending to?'), findsNothing);
  });

  testWidgets('a ${Brand.bank} account opens Transfer at How much?', (t) async {
    await _pump(t);
    await _open(t, 'Farhan Kabir');
    await t.tap(_startsWith('${Brand.app}, 2901'));
    await _settle(t);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('${Brand.app} •• 4219'), findsOneWidget);
  });

  testWidgets('a wallet opens Transfer with the To card and the Wallet transfer card', (t) async {
    await _pump(t);
    await _open(t, 'Sumaiya Rahman');
    await t.tap(_startsWith('01899 887766, bKash'));
    await _settle(t);
    expect(find.text('Pick how'), findsOneWidget);
    expect(_all('Top up'), findsOneWidget);
    await t.tap(_control('Send to bKash'));
    await _settle(t);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('Sumaiya Rahman'), findsOneWidget);
    expect(find.text('bKash · 01899 887766'), findsOneWidget);
    expect(find.text('Wallet transfer'), findsOneWidget);
    expect(find.text('Which wallet?'), findsNothing);
  });

  testWidgets('a top-up number opens Top Up with the number, operator and type known', (t) async {
    await _pump(t);
    await _open(t, 'Sumaiya Rahman');
    await t.tap(_startsWith('01899 887766'));
    await _settle(t);
    expect(find.text('Robi · Prepaid'), findsOneWidget); // the pill says which
    await t.tap(_control('Top up'));
    await _settle(t);
    expect(find.text('What do you want to add?'), findsOneWidget);
    expect(find.text('Sumaiya Rahman'), findsOneWidget);
    expect(find.text('Robi · Prepaid'), findsOneWidget);
    expect(find.text('Prepaid or postpaid?'), findsNothing);
  });

  testWidgets('a credit card opens Pay Bill at How much? for that card', (t) async {
    await _pump(t);
    await _open(t, 'Pritom Saha');
    await t.tap(_startsWith('City Bank credit card'));
    await _settle(t);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.textContaining('Credit Card Bill Payment', findRichText: true), findsOneWidget);
    expect(find.text('City Bank · Motijheel'), findsOneWidget);
    expect(find.textContaining('1002'), findsWidgets);
    expect(find.textContaining('PRITOM SAHA'), findsWidgets);
    expect(find.text('Which bill are you paying?'), findsNothing);
    expect(find.text('Which branch?'), findsNothing);
  });

  testWidgets('add a wallet: their own number as a pill, then one of nine wallets', (t) async {
    await _pump(t);
    await _open(t, 'Imran Talukdar');
    await t.tap(_control('Wallet'));
    await _settle(t);
    expect(find.text('Which number?'), findsOneWidget);
    // Every answer its own card: "Adding to" never changes; "Adding" says what.
    expect(_startsWith('Adding to: Imran Talukdar, 01655 667788'), findsOneWidget);
    expect(_startsWith('Adding: Wallet'), findsOneWidget);
    expect(find.text('Imran’s mobile number'), findsOneWidget);
    await t.tap(_control('01655 667788'));
    await _settle(t);
    expect(find.text('Which wallet?'), findsOneWidget);
    expect(find.text('Mobile number'), findsOneWidget); // pinned
    await t.tap(_control('Rocket'));
    await _settle(t);
    // Back on the contact, the new row in its section.
    expect(find.text('Saved to Imran'), findsOneWidget);
    expect(find.text('PHONE NUMBERS'), findsOneWidget);
    expect(_all('01655 667788, Rocket'), findsOneWidget);
    expect(find.text('What do you want to add for Imran?'), findsNothing);
    expect(_all('Add an account'), findsOneWidget); // the docked bar, now there's one
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('add a top-up number: another number typed, operator detected, prepaid or postpaid', (t) async {
    await _pump(t);
    await _open(t, 'Imran Talukdar');
    await t.tap(_control('Top-up number'));
    await _settle(t);
    final go = find.widgetWithText(PNButton, 'Continue');
    await _type(t, '0191234');
    expect(find.text('Mobile numbers are 11 digits (7/11)'), findsOneWidget);
    expect(t.widget<PNButton>(go).onPressed, isNull);
    await _type(t, '+880 1912-345678');
    await _continue(t);
    expect(find.text('Prepaid or postpaid?'), findsOneWidget);
    expect(find.text('Banglalink · detected'), findsOneWidget);
    await t.tap(_control('Postpaid'));
    await _settle(t);
    expect(find.text('PHONE NUMBERS'), findsOneWidget);
    expect(_all('01912 345678, Banglalink top up'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    await t.tap(_control('01912 345678, Banglalink top up'));
    await _settle(t);
    expect(find.text('Banglalink · Postpaid'), findsOneWidget); // its type, in Pick how
  });

  testWidgets('add a ${Brand.bank} account: the name is looked up; Yes saves it, No edits the number', (t) async {
    await _pump(t);
    await _open(t, 'Imran Talukdar');
    await t.tap(_control('Bank account'));
    await _settle(t);
    expect(find.text('What’s the account number?'), findsOneWidget);
    await _type(t, '21034417');
    expect(find.text('Account numbers are 10–16 digits'), findsOneWidget);
    await _type(t, '2103441796214455');
    await _continue(t);
    expect(find.text('Which bank?'), findsOneWidget);
    await t.tap(_all('${Brand.bank}').first);
    await _settle(t);
    expect(find.text('Is this the right person?'), findsOneWidget);
    expect(find.text(accountHolder('2103441796214455', '${Brand.bank}')!), findsOneWidget);
    expect(find.text('${Brand.bank} •• 4455'), findsOneWidget);
    expect(_startsWith('Account number: 2103 4417 9621 4455'), findsOneWidget);
    expect(_startsWith('Bank: ${Brand.bank}'), findsOneWidget);
    // No: back to the number, still in the field; the bank stays answered.
    await t.tap(_control('No, edit number'));
    await _settle(t);
    expect(find.text('What’s the account number?'), findsOneWidget);
    expect(find.text('2103 4417 9621 4455'), findsOneWidget);
    await _continue(t);
    expect(find.text('Is this the right person?'), findsOneWidget);
    await t.tap(_control('Yes, save it'));
    await _settle(t);
    expect(find.text('BANK ACCOUNTS'), findsOneWidget);
    expect(_all('${Brand.bank}, 2103 4417 9621 4455'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('add another bank’s account: the name on it is typed', (t) async {
    await _pump(t);
    await _open(t, 'Imran Talukdar');
    await t.tap(_control('Bank account'));
    await _settle(t);
    await _type(t, '1501009988223');
    await _continue(t);
    await t.tap(_all('BRAC Bank').first);
    await _settle(t);
    // Another bank: its branch, its own card.
    expect(find.text('Which branch?'), findsOneWidget);
    expect(_startsWith('Bank: BRAC Bank'), findsOneWidget);
    await t.tap(_control('Gulshan branch'));
    await _settle(t);
    expect(find.text('What’s the name on it?'), findsOneWidget);
    expect(_startsWith('Branch: Gulshan'), findsOneWidget);
    expect(_startsWith('Bank: BRAC Bank'), findsOneWidget); // unchanged by the branch
    expect(find.textContaining('Other banks can’t confirm it.'), findsOneWidget);
    expect(find.text('IMRAN TALUKDAR'), findsOneWidget); // offered: the Benny's own name
    // A new bank clears the branch; the number stays.
    await t.tap(_startsWith('Bank: BRAC Bank'));
    await _settle(t);
    await t.tap(_all('City Bank').first);
    await _settle(t);
    expect(find.text('Which branch?'), findsOneWidget);
    expect(_anyStarts('Branch:'), findsNothing);
    expect(_startsWith('Account number: 1501 0099 8822 3'), findsOneWidget);
    await t.tap(_control('Banani branch'));
    await _settle(t);
    await _continue(t);
    expect(find.text('BANK ACCOUNTS'), findsOneWidget);
    expect(_all('City Bank, 1501 0099 8822 3 · Banani branch'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('add a credit card: number, bank, holder; no add-money source to add', (t) async {
    await _pump(t);
    await _open(t, 'Imran Talukdar');
    expect(find.text('What do you want to add for Imran?'), findsOneWidget);
    expect(_all('Add-money source'), findsNothing);
    await t.tap(_control('Credit card'));
    await _settle(t);
    expect(find.text('What’s the card number?'), findsOneWidget);
    await _type(t, '4111222233334444');
    await _continue(t);
    await t.tap(_all('City Bank').first);
    await _settle(t);
    expect(find.text('What’s the name on the card?'), findsOneWidget);
    await _continue(t);
    expect(find.text('CREDIT CARDS'), findsOneWidget);
    expect(_all('City Bank credit card, •••• 4444'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('a pinned answer reopens its question; ✕ leaves the conversation', (t) async {
    await _pump(t);
    await _open(t, 'Imran Talukdar');
    await t.tap(_control('Wallet'));
    await _settle(t);
    await t.tap(_control('01655 667788'));
    await _settle(t);
    await t.tap(_startsWith('Mobile number:'));
    await _settle(t);
    expect(find.text('Which number?'), findsOneWidget);
    await t.tap(_startsWith('Adding to:'));
    await _settle(t);
    expect(find.text('What are you adding?'), findsOneWidget);
    await t.tap(_control('Close'));
    await _settle(t);
    expect(find.text('What do you want to add for Imran?'), findsOneWidget); // nothing saved
    expect(_all('More'), findsOneWidget);
  });

  testWidgets('add a Benny from a typed name: the name pinned, the number asked, then their page', (t) async {
    await _pump(t);
    await _type(t, 'tania sultana');
    await t.tap(_startsWith('New Benny, Add “tania sultana”'));
    await _settle(t);
    expect(find.text('What’s Tania’s mobile number?'), findsOneWidget);
    expect(_startsWith('Name: Tania Sultana'), findsOneWidget);
    await _type(t, '0155200');
    expect(find.text('Mobile numbers are 11 digits (7/11)'), findsOneWidget);
    await _type(t, '01711223344');
    expect(find.text('01711 223344 is already saved for Farhan'), findsOneWidget);
    // The pinned name reopens its own question, filled in, not the search.
    await t.tap(_startsWith('Name: Tania Sultana'));
    await _settle(t);
    expect(find.text('What’s their name?'), findsOneWidget);
    expect(find.text('Tania Sultana'), findsOneWidget);
    await _continue(t);
    expect(find.text('What’s Tania’s mobile number?'), findsOneWidget);
    await _type(t, '01552001122');
    await _continue(t);
    expect(find.text('Tania added to your Bennys'), findsOneWidget);
    expect(find.text('Tania Sultana'), findsOneWidget);
    expect(find.text('01552 001122'), findsOneWidget);
    expect(find.text('What do you want to add for Tania?'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    await t.tap(_control('Back'));
    await _settle(t);
    expect(_startsWith('Tania Sultana'), findsOneWidget); // on the list
  });

  testWidgets('edit a contact: name and mobile; a bad number is refused', (t) async {
    await _pump(t);
    await _open(t, 'Imran Talukdar');
    await t.tap(_control('More'));
    await _settle(t);
    expect(find.text('Merge with…'), findsOneWidget);
    await t.tap(find.text('Edit contact'));
    await _settle(t);
    expect(find.text('Edit contact'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '0165566');
    await t.tap(_control('Save'));
    await t.pump();
    expect(find.text('A name and an 11-digit mobile number are needed'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    await t.enterText(find.byType(TextField).first, 'Imran Hossain Talukdar');
    await t.enterText(find.byType(TextField).last, '01655 667799');
    await t.tap(_control('Save'));
    await _settle(t);
    expect(find.text('Imran Hossain Talukdar'), findsOneWidget);
    expect(find.text('01655 667799'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('delete a contact: asked again in an alert, then gone from the list', (t) async {
    await _pump(t);
    await _open(t, 'Imran Talukdar');
    await t.tap(_control('More'));
    await _settle(t);
    expect(find.text('Merge with…'), findsOneWidget);
    await t.tap(find.text('Edit contact'));
    await _settle(t);
    await t.tap(_control('Delete contact'));
    await _settle(t);
    expect(find.text('Delete “Imran Talukdar”?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await _settle(t);
    expect(find.text('Edit contact'), findsOneWidget); // still editing
    await t.tap(_control('Delete contact'));
    await _settle(t);
    await t.tap(find.text('Delete'));
    await _settle(t);
    expect(find.text('Imran deleted'), findsOneWidget);
    expect(find.text('Imran Talukdar'), findsNothing);
    expect(find.text('Sumaiya Rahman'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  // ── Changing the recipient stays inside the contact ──

  Future<void> keys(WidgetTester t, String digits) async {
    for (final d in digits.split('')) {
      await t.tap(_control(d));
      await t.pump();
    }
  }

  testWidgets('Transfer from a contact: the To card asks Which account?, amount and note survive', (t) async {
    await _pump(t);
    await _open(t, 'Farhan Kabir');
    await t.tap(_startsWith('BRAC Bank, 1501'));
    await _settle(t);
    await keys(t, '500');
    await _continue(t);
    await t.tap(_control('Rent'));
    await _settle(t);
    expect(find.text('Ready to send'), findsOneWidget);
    await t.tap(_startsWith('To: Farhan Kabir'));
    await _settle(t);
    expect(find.text('Which account?'), findsOneWidget);
    expect(find.text('Farhan’s saved accounts. To pay someone else, close and pick them.'), findsOneWidget);
    expect(find.text('Whom are you sending to?'), findsNothing);
    // Only what Transfer can pay: Prime NOW, other bank and wallet accounts.
    expect(_all('BRAC Bank, 1501 1037 3410 5001 · Gulshan branch, selected'), findsOneWidget);
    expect(_all('${Brand.bank}, 2118'), findsNothing); // Farhan has no ${Brand.bank} account
    for (final a in ['${Brand.app}, 2901', 'bKash, 01711', 'Nagad, 01711']) {
      expect(_startsWith(a), findsOneWidget, reason: a);
    }
    expect(find.textContaining('Grameenphone'), findsNothing);
    expect(find.textContaining('credit card'), findsNothing);
    await t.tap(_startsWith('bKash, 01711'));
    await _settle(t);
    // Back where it was, on the new account, with the amount and note kept.
    expect(find.text('Ready to send'), findsOneWidget);
    expect(find.text('bKash · 01711 223344'), findsOneWidget);
    expect(find.text('৳500'), findsWidgets);
    expect(find.text('Rent'), findsOneWidget);
    // The Wallet transfer card only says how the money goes: it can't be
    // changed here, whatever the contact has saved. The nine wallets aren't reachable.
    _expectLocked(t, 'Wallet transfer');
    await t.tap(find.text('Wallet transfer'), warnIfMissed: false);
    await _settle(t);
    expect(find.text('Which wallet?'), findsNothing);
    expect(find.text('Which account?'), findsNothing);
    // bKash to Nagad goes through the To card; the current one changes nothing.
    await t.tap(_startsWith('To: Farhan Kabir'));
    await _settle(t);
    expect(_anyStarts('Rocket'), findsNothing);
    await t.tap(_startsWith('bKash, 01711'));
    await _settle(t);
    expect(find.text('Ready to send'), findsOneWidget);
    expect(find.text('bKash · 01711 223344'), findsOneWidget);
    await t.tap(_startsWith('To: Farhan Kabir'));
    await _settle(t);
    await t.tap(_startsWith('Nagad, 01711'));
    await _settle(t);
    expect(find.text('Nagad · 01711 223344'), findsOneWidget);
    _expectLocked(t, 'Wallet transfer');
  });

  testWidgets('one account that fits the flow: the recipient cards are locked, at full strength, no pencil', (t) async {
    await _pump(t);
    await _open(t, 'Sumaiya Rahman');
    await t.tap(_startsWith('01899 887766'));
    await _settle(t);
    await t.tap(_control('Send to bKash'));
    await _settle(t);
    _expectLocked(t, 'To');
    _expectLocked(t, 'Wallet transfer');
    await t.tap(find.text('Sumaiya Rahman'), warnIfMissed: false);
    await _settle(t);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('Which account?'), findsNothing);
    expect(find.text('Whom are you sending to?'), findsNothing);
  });

  testWidgets('Top Up and Pay Bill from a contact: locked with one, Which account? with more, amount kept', (t) async {
    final two = Contact(
      id: 7,
      name: 'Farhan Kabir',
      phone: '01711223344',
      color: contactPastels[0],
      accounts: const [
        ContactAccount(kind: AccountKind.topup, title: 'Grameenphone', number: '01711223344', type: 'Prepaid'),
        ContactAccount(kind: AccountKind.topup, title: 'Robi', number: '01899887766', type: 'Prepaid'),
        ContactAccount(kind: AccountKind.card, title: 'City Bank credit card', number: '3764000000001002', branch: 'Motijheel'),
        ContactAccount(kind: AccountKind.card, title: 'BRAC Bank credit card', number: '4111222233334444', branch: 'Gulshan'),
        ContactAccount(kind: AccountKind.wallet, title: 'bKash', number: '01711223344'),
      ],
    );
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: ContactsScreen(contacts: [two, ...mockContacts().skip(1)])));
    await _settle(t);
    await _open(t, 'Farhan Kabir');

    // Top Up: two numbers.
    await _reachTap(t, _startsWith('01711 223344'));
    await _settle(t);
    await t.tap(_control('Top up'));
    await _settle(t);
    await t.tap(_startsWith('৳500'));
    await t.pump();
    await _continue(t);
    expect(find.text('Ready to top up'), findsOneWidget);
    await t.tap(_startsWith('To: Farhan Kabir'));
    await _settle(t);
    expect(find.text('Which account?'), findsOneWidget);
    expect(_startsWith('Grameenphone, 01711 223344 · Prepaid, selected'), findsOneWidget);
    expect(find.textContaining('credit card'), findsNothing); // top-up numbers only
    expect(_anyStarts('bKash'), findsNothing);
    await _reachTap(t, _startsWith('Robi, 01899'));
    await _settle(t);
    expect(find.text('Ready to top up'), findsOneWidget); // the amount survived
    expect(find.textContaining('01899 887766'), findsWidgets);
    expect(find.text('৳500'), findsWidgets);
    await t.tap(_control('Close'));
    await _settle(t);
    expect(_all('More'), findsOneWidget); // back on the contact's page

    // Pay Bill: two cards.
    await _reachTap(t, _startsWith('City Bank credit card'));
    await _settle(t);
    await keys(t, '2500');
    await _continue(t);
    await t.tap(_control('Skip'));
    await _settle(t);
    expect(find.text('Ready to pay'), findsOneWidget);
    await t.tap(_startsWith('Credit Card: Credit Card Bill Payment'));
    await _settle(t);
    expect(find.text('Which account?'), findsOneWidget);
    expect(find.text('Which bill are you paying?'), findsNothing);
    expect(find.textContaining('Grameenphone'), findsNothing); // cards only
    await t.tap(_startsWith('BRAC Bank credit card'));
    await _settle(t);
    expect(find.text('Ready to pay'), findsOneWidget);
    expect(find.textContaining('4444'), findsWidgets);
    expect(find.text('৳2,500'), findsWidgets);
    await t.tap(_control('Close'));
    await _settle(t);

    // One top-up number, one card: nothing to change to.
    await t.tap(_control('Back'));
    await _settle(t);
    await _open(t, 'Sumaiya Rahman');
    await _reachTap(t, _startsWith('01899 887766'));
    await _settle(t);
    await t.tap(_control('Top up'));
    await _settle(t);
    _expectLocked(t, 'To');
    await t.tap(_control('Close'));
    await _settle(t);
    await t.tap(_control('Back'));
    await _settle(t);
    await _open(t, 'Pritom Saha');
    await _reachTap(t, _startsWith('City Bank credit card'));
    await _settle(t);
    _expectLocked(t, 'Credit Card');
  });

  // ── Adding never repeats an account ──

  Future<void> adding(WidgetTester t, String who, String kind) async {
    await _pump(t);
    await _open(t, who);
    await t.tap(_control('Add an account'));
    await _settle(t);
    await t.tap(_control(kind));
    await _settle(t);
  }

  testWidgets('top-up number: their own number isn’t offered once saved, and can’t be typed again', (t) async {
    await adding(t, 'Farhan Kabir', 'Top-up number');
    expect(find.text('Which number?'), findsOneWidget);
    expect(
      find.text('Farhan’s own number, 01711 223344, is already added for top-up. Type a different one.'),
      findsOneWidget,
    );
    expect(_all('01711 223344'), findsNothing); // not offered as a pill
    expect(find.text('Mobile number'), findsOneWidget); // the field no longer says "Or type another…"
    expect(find.text('Or type another mobile number'), findsNothing);
    final go = find.widgetWithText(PNButton, 'Continue');
    await _type(t, '01711223344');
    expect(find.text('01711 223344 is already added for top-up'), findsOneWidget);
    expect(t.widget<PNButton>(go).onPressed, isNull);
    await _type(t, '01912345678');
    expect(find.textContaining('01912 345678 is already'), findsNothing);
    expect(t.widget<PNButton>(go).onPressed, isNotNull);
  });

  testWidgets('wallet: their number is still offered; wallets it already has are faded, Added, unpickable', (t) async {
    await adding(t, 'Farhan Kabir', 'Wallet');
    expect(find.text('A wallet is a mobile number.'), findsOneWidget);
    await t.tap(_control('01711 223344')); // it can still go on other wallets
    await _settle(t);
    expect(find.text('Which wallet?'), findsOneWidget);
    expect(find.text('bKash and Nagad are already saved for this number.'), findsOneWidget);
    for (final w in ['bKash', 'Nagad']) {
      final pill = t.widget<PNPressable>(_control('$w, added'));
      expect(pill.onTap, isNull, reason: w);
    }
    expect(find.text('Added'), findsNWidgets(2));
    expect(_all('Rocket'), findsOneWidget); // the rest as normal
    await t.tap(_control('bKash, added'), warnIfMissed: false);
    await _settle(t);
    expect(find.text('Which wallet?'), findsOneWidget); // nothing saved
    await t.tap(_control('Rocket'));
    await _settle(t);
    expect(find.text('Saved to Farhan'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('a number on all nine wallets isn’t offered for another', (t) async {
    final full = Contact(
      id: 8,
      name: 'Farhan Kabir',
      phone: '01711223344',
      color: contactPastels[0],
      accounts: [
        for (final w in wallets) ContactAccount(kind: AccountKind.wallet, title: w, number: '01711223344'),
      ],
    );
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: ContactsScreen(contacts: [full])));
    await _settle(t);
    await _open(t, 'Farhan Kabir');
    await t.tap(_control('Add an account'));
    await _settle(t);
    await t.tap(_control('Wallet'));
    await _settle(t);
    expect(
      find.text('Farhan’s own number, 01711 223344, is already on all nine wallets. Type a different one.'),
      findsOneWidget,
    );
    expect(_all('01711 223344'), findsNothing);
    await _type(t, '01711223344');
    expect(find.text('01711 223344 is already on all nine wallets'), findsOneWidget);
    expect(t.widget<PNButton>(find.widgetWithText(PNButton, 'Continue')).onPressed, isNull);
  });

  testWidgets('a bank account or card they already have can’t be typed again', (t) async {
    await adding(t, 'Farhan Kabir', 'Bank account');
    final go = find.widgetWithText(PNButton, 'Continue');
    await _type(t, '1501103734105001'); // his BRAC account
    expect(find.text('This account is already saved under Farhan'), findsOneWidget);
    expect(t.widget<PNButton>(go).onPressed, isNull);
    await _type(t, '2901229004219'); // his ${Brand.app} account
    expect(find.text('This account is already saved under Farhan'), findsOneWidget);
    await _type(t, '1501009988223');
    expect(find.textContaining('already saved'), findsNothing);
    expect(t.widget<PNButton>(go).onPressed, isNotNull);

    await t.tap(_startsWith('Adding to:'));
    await _settle(t);
    await t.tap(_control('Credit card'));
    await _settle(t);
    await _type(t, '4529890000003783'); // his Meghna Bank card
    expect(find.text('This card is already saved under Farhan'), findsOneWidget);
    expect(t.widget<PNButton>(find.widgetWithText(PNButton, 'Continue')).onPressed, isNull);
  });

  // ── Long-press menus ──

  testWidgets('long-press a contact: Edit contact, Add an account, Delete contact (asked in an alert)', (t) async {
    await _pump(t);
    await t.longPress(_startsWith('Imran Talukdar'));
    await _settle(t);
    for (final row in ['Edit contact', 'Add an account', 'Delete contact']) {
      expect(find.text(row), findsOneWidget, reason: row);
    }
    await t.tap(find.text('Add an account'));
    await _settle(t);
    // Imran has none yet: his page, where adding is the question.
    expect(find.text('What do you want to add for Imran?'), findsOneWidget);
    await t.tap(_control('Back'));
    await _settle(t);

    await t.longPress(_startsWith('Imran Talukdar'));
    await _settle(t);
    await t.tap(find.text('Edit contact'));
    await _settle(t);
    expect(find.text('Mobile'), findsWidgets); // the edit sheet
    await t.tap(_control('Delete contact')); // its Delete asks the same alert
    await _settle(t);
    expect(find.text('Delete “Imran Talukdar”?'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await _settle(t);
    Navigator.of(t.element(find.text('Mobile').first)).pop();
    await _settle(t);

    await t.longPress(_startsWith('Imran Talukdar'));
    await _settle(t);
    await t.tap(find.text('Delete contact'));
    await _settle(t);
    expect(find.text('Delete “Imran Talukdar”?'), findsOneWidget);
    expect(
      find.text('Their saved accounts go with them. Past payments stay in Transactions.'),
      findsOneWidget,
    );
    await t.tap(find.text('Delete'));
    await _settle(t);
    expect(find.text('Imran Talukdar'), findsNothing);
    expect(find.text('Sumaiya Rahman'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('long-press an account: Copy number, Edit account, Move, Remove account (asked in an alert)', (t) async {
    await _pump(t);
    await _open(t, 'Farhan Kabir');
    await t.ensureVisible(_startsWith('BRAC Bank, 1501'));
    await t.pump();
    await t.longPress(_startsWith('BRAC Bank, 1501'));
    await _settle(t);
    expect(find.text('Copy number'), findsOneWidget);
    expect(find.text('Remove account'), findsOneWidget);
    expect(find.text('Edit account'), findsOneWidget);
    expect(find.text('Move to another Benny'), findsOneWidget);
    await t.tap(find.text('Copy number'));
    await t.pump();
    expect(find.text('Number copied'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));

    await t.ensureVisible(_startsWith('BRAC Bank, 1501'));
    await t.pump();
    await t.longPress(_startsWith('BRAC Bank, 1501'));
    await _settle(t);
    await t.tap(find.text('Remove account'));
    await _settle(t);
    expect(find.text('Remove BRAC Bank?'), findsOneWidget);
    expect(find.text('1501 1037 3410 5001 will no longer be saved under Farhan.'), findsOneWidget);
    await t.tap(find.text('Remove'));
    await _settle(t);
    expect(_anyStarts('BRAC Bank, 1501'), findsNothing);
    expect(_startsWith('${Brand.app}, 2901'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('long-press a phone number: Copy number, Move, Remove number with its wallets and top-up', (t) async {
    await _pump(t);
    await _open(t, 'Farhan Kabir');
    final row = _startsWith('01711 223344, bKash');
    await t.ensureVisible(row);
    await t.pump();
    await t.longPress(row);
    await _settle(t);
    expect(find.text('Copy number'), findsOneWidget);
    expect(find.text('Move to another Benny'), findsOneWidget);
    expect(find.text('Remove number'), findsOneWidget);
    expect(find.text('Edit account'), findsNothing);
    await t.tap(find.text('Copy number'));
    await t.pump();
    expect(find.text('Number copied'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));

    await t.ensureVisible(row);
    await t.pump();
    await t.longPress(row);
    await _settle(t);
    await t.tap(find.text('Remove number'));
    await _settle(t);
    expect(find.text('Remove 01711 223344?'), findsOneWidget);
    expect(find.text('bKash, Nagad, GP top up will no longer be saved under Farhan.'), findsOneWidget);
    await t.tap(find.text('Remove'));
    await _settle(t);
    expect(_anyStarts('01711 223344'), findsNothing);
    expect(find.text('PHONE NUMBERS'), findsNothing);
    expect(_startsWith('BRAC Bank, 1501'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });
}
