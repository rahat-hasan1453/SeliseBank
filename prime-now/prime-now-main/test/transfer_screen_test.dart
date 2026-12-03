import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/contacts/benny_book.dart';
import 'package:prime_now/features/contacts/contacts_data.dart';
import 'package:prime_now/features/transfer/transfer_data.dart';
import 'package:prime_now/features/transfer/transfer_keypad.dart';
import 'package:prime_now/features/transfer/transfer_screen.dart';
import 'package:prime_now/features/transfer/account_directory.dart';
import 'package:prime_now/brand/brand_config.dart';

Future<void> _pump(
  WidgetTester t, {
  Favorite? to,
  List<Favorite>? favorites,
  List<Favorite>? recent,
  ContactFilter? filter,
  bool searchFirst = false,
}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: TransferScreen(
        to: to,
        favorites: favorites ?? mockFavorites,
        recent: recent ?? mockRecent,
        filter: filter,
        searchFirst: searchFirst,
      ),
    ),
  );
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _control(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label).last;

Future<void> _keys(WidgetTester t, String digits) async {
  for (final d in digits.split('')) {
    await t.tap(_control(d));
    await t.pump();
  }
}

Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));

/// Types into the Q1 field one character at a time, like the keyboard (a
/// single multi-character edit counts as a paste).
Future<void> _type(WidgetTester t, String text) async {
  await t.showKeyboard(find.byType(TextField));
  for (final ch in text.split('')) {
    final now = t.widget<TextField>(find.byType(TextField)).controller!.text;
    t.testTextInput.updateEditingValue(TextEditingValue(text: now + ch));
    await t.pump();
  }
  await t.pump();
}

void main() {
  // The demo's history and the session's payees are app-wide: each test starts clean.
  setUp(() {
    transferHistoryDemo = null;
    transferSessionPaid.clear();
    // Bennys are app-wide too: the sample, unless a test says Day 1.
    bennyBook.demo = BennysDemo.normal;
    bennyBook.contacts
      ..clear()
      ..addAll(devContacts());
  });

  /// Day 1: no Bennys anywhere.
  void day1() => bennyBook.demo = BennysDemo.none;

  testWidgets('opened from the bKash shortcut, Q1 lists only bKash people; Show all clears it', (t) async {
    await _pump(t, filter: ContactFilter.bkash);
    expect(find.text('bKash contacts'), findsOneWidget);
    expect(find.textContaining('Ammu'), findsWidgets); // favourite on bKash
    expect(find.textContaining('Rafi'), findsNothing); // ${Brand.bank}
    expect(find.textContaining('Rubel'), findsNothing); // Nagad
    await t.tap(_control('Show all'));
    await _settle(t);
    expect(find.text('bKash contacts'), findsNothing);
    expect(find.textContaining('Rafi'), findsWidgets);
  });

  testWidgets('bKash shortcut + new number: Send to bKash number, then straight to How much?', (t) async {
    await _pump(t, filter: ContactFilter.bkash);
    await _type(t, '01689998769');
    expect(find.text('Send to bKash number'), findsOneWidget);
    expect(find.text('01689 998769'), findsOneWidget);
    await t.tap(_control('Send to bKash number 01689 998769'));
    await _settle(t);
    // No bank list, no name question, no speed.
    expect(find.text('Which bank?'), findsNothing);
    expect(find.text('What’s their name?'), findsNothing);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('Wallet transfer'), findsOneWidget);
    // The name is found and fills the To card, with the full number.
    final holder = accountHolder('01689998769', bkash)!;
    expect(find.textContaining(holder), findsOneWidget);
    expect(find.text('bKash · 01689 998769'), findsOneWidget);
    await _keys(t, '500');
    await t.tap(find.widgetWithText(PNButton, 'Continue'));
    await _settle(t);
    expect(find.text('Speed'), findsNothing);
    // The wallet card's edit: bKash or Nagad for the same number.
    await t.tap(_startsWith('Wallet transfer:'));
    await _settle(t);
    expect(find.text('Which wallet?'), findsOneWidget);
    // Pills under the question (current one purple); no Continue.
    expect(_control('bKash, selected'), findsOneWidget);
    for (final w in wallets.skip(1)) {
      expect(find.text(w, skipOffstage: false), findsOneWidget);
    }
    expect(find.widgetWithText(PNButton, 'Continue'), findsNothing);
    // The current wallet closes the question and changes nothing.
    await t.tap(_control('bKash, selected'));
    await _settle(t);
    expect(find.text('Which wallet?'), findsNothing);
    expect(find.textContaining(holder), findsOneWidget);
    expect(find.text('bKash · 01689 998769'), findsOneWidget);
    // Another wallet commits on the tap; the amount is kept.
    await t.tap(_startsWith('Wallet transfer:'));
    await _settle(t);
    await t.tap(_control('Nagad'));
    await _settle(t);
    expect(find.text('Which wallet?'), findsNothing);
    expect(find.text('Nagad · 01689 998769'), findsOneWidget);
  });

  testWidgets('Wallet chip: wallet people only, its own hint, any number; Show all clears it', (t) async {
    expect(ContactFilter.fromAction('Wallet'), ContactFilter.anyWallet); // the Large widget's chip
    await _pump(t, filter: ContactFilter.anyWallet);
    expect(find.text('Wallet contacts'), findsOneWidget);
    expect(find.text('Name or wallet number'), findsOneWidget);
    expect(find.textContaining('Ammu'), findsWidgets); // a starred Benny with bKash
    expect(find.textContaining('Rafi'), findsNothing); // ${Brand.bank}
    // Everyone with a wallet (Rubel's Nagad too) is behind the All Bennys row.
    expect(_startsWith('All Bennys with a wallet'), findsOneWidget);
    // The filter narrows people, not what can be typed.
    await _type(t, '01912345678');
    expect(_startsWith('Send to 01912 345678, choose how'), findsOneWidget);
    await t.tap(_control('Clear'));
    await t.pump();
    await t.tap(_control('Show all'));
    await _settle(t);
    expect(find.text('Wallet contacts'), findsNothing);
    expect(find.text('Name, account or wallet number'), findsOneWidget);
    expect(find.textContaining('Rafi'), findsWidgets);
  });

  testWidgets('Wallet chip on Day 1: the first-time lines', (t) async {
    day1();
    await _pump(t, favorites: const [], recent: const [], filter: ContactFilter.anyWallet);
    // The same plain lines as any first visit; the filter bar says it's wallets.
    expect(find.text('Star Bennys you pay often to keep them here.'), findsOneWidget);
    expect(find.text('People you pay will show up here.'), findsOneWidget);
    expect(find.text('Send to any wallet'), findsNothing);
  });

  testWidgets('opened from the search bar the field is focused; otherwise it is not', (t) async {
    bool focused() => t.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus;
    await _pump(t);
    expect(focused(), isFalse);
    await t.pumpWidget(const SizedBox()); // a fresh screen
    await _pump(t, searchFirst: true);
    expect(focused(), isTrue);
    expect(find.textContaining('Rafi'), findsWidgets); // people stay above the keyboard
  });

  testWidgets('Favorites shortcut shows favourites only, no Recent', (t) async {
    await _pump(t, filter: ContactFilter.favorites);
    expect(find.textContaining('Rafi'), findsWidgets);
    expect(find.textContaining('Karim'), findsNothing); // recent, not starred
  });

  testWidgets('favourites: pick Rafi, amount, skip note, slide, PIN, done', (t) async {
    await _pump(t);
    expect(find.text('Whom are you sending to?'), findsOneWidget);
    expect(find.text('FAVORITES'), findsOneWidget);
    expect(find.text('RECENT'), findsOneWidget);
    // Rafi is a starred Benny with one account: straight to the amount.
    await t.tap(_control('Rafi'));
    await _settle(t);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('Rafi Hasan'), findsOneWidget); // pinned To card
    await _keys(t, '500');
    await t.tap(find.widgetWithText(PNButton, 'Continue'));
    await _settle(t);
    expect(find.text('Add a note?'), findsOneWidget);
    await t.tap(_control('Skip'));
    await _settle(t);
    expect(find.text('Ready to send'), findsOneWidget);
    expect(find.text('No note'), findsOneWidget);
    expect(find.text('Total'), findsOneWidget); // ${Brand.bank} (same bank): no fee, no speed question

    final knob = find.descendant(of: find.byType(SlideToSend), matching: find.byType(GestureDetector)).first;
    await t.drag(knob, const Offset(400, 0));
    await _settle(t);
    expect(find.text('Enter your PIN'), findsOneWidget);
    await _keys(t, '1234');
    await _settle(t);
    expect(find.text('Transfer successful'), findsOneWidget);
    expect(find.text('৳500'), findsOneWidget);
    expect(find.text('Arrived just now'), findsOneWidget);
    expect(find.text('In favorites'), findsOneWidget); // Rafi is a favourite
    // Done is the primary button (as on every success screen).
    expect(find.widgetWithText(PNButton, 'Done'), findsOneWidget);
    expect(_control('Schedule'), findsOneWidget);
  });

  testWidgets('opening with a person goes straight to "How much?"', (t) async {
    await _pump(t, to: mockFavorites.first);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('Last ৳500'), findsOneWidget);
  });

  testWidgets('note: chips plus an open field; Done appears once typed', (t) async {
    await _pump(t, to: mockFavorites.first);
    await t.tap(_control('Last ৳500'));
    await t.pump();
    await t.tap(find.widgetWithText(PNButton, 'Continue'));
    await _settle(t);
    expect(find.text('Add a note?'), findsOneWidget);
    expect(find.text('Write a note'), findsOneWidget); // the field is already open
    expect(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Done'), findsNothing);
    await t.enterText(find.byType(TextField), 'Eid gift');
    await t.pump();
    await t.tap(_control('Done'));
    await _settle(t);
    expect(find.text('Ready to send'), findsOneWidget);
    expect(find.text('Eid gift'), findsOneWidget);
  });

  testWidgets('over the daily limit: amber message and Continue disabled', (t) async {
    await _pump(t, to: mockFavorites.first);
    await _keys(t, '60000');
    expect(find.textContaining('daily limit for Simplified accounts'), findsOneWidget);
    expect(t.widget<PNButton>(find.widgetWithText(PNButton, 'Continue')).onPressed, isNull);
  });

  testWidgets('Q1 field: namePhonePad keyboard, no autocorrect, Paste/Scan Text menu', (t) async {
    await _pump(t);
    final field = t.widget<TextField>(find.byType(TextField));
    expect(field.keyboardType, TextInputType.name); // iOS UIKeyboardTypeNamePhonePad
    expect(field.autocorrect, isFalse);
    expect(field.textCapitalization, TextCapitalization.none);
    expect(field.smartDashesType, SmartDashesType.disabled);
    expect(field.contextMenuBuilder, isNotNull);
  });

  testWidgets('letters filter people live, highlighted; no match says so', (t) async {
    await _pump(t);
    await _type(t, 'mitu');
    expect(find.text('Whom are you sending to?'), findsNothing); // title collapses
    expect(find.text('BENNYS'), findsOneWidget);
    expect(find.textContaining('Mitu', findRichText: true), findsWidgets); // the Benny, and a recent
    expect(find.textContaining('Rafi', findRichText: true), findsNothing);
    await t.tap(_control('Clear'));
    await t.pump();
    await _type(t, 'zzz');
    expect(find.text('No one matches “zzz”.'), findsOneWidget);
  });

  testWidgets('4 digits match the last 4; 5–9 digits show the length hint', (t) async {
    await _pump(t);
    await _type(t, '4410');
    expect(_startsWith('Rafi Hasan'), findsOneWidget);
    expect(_startsWith('Mitu'), findsNothing);
    expect(find.text('Mobile numbers are 11 digits, account numbers 10–16'), findsNothing);
    await _type(t, '9');
    expect(find.text('Mobile numbers are 11 digits, account numbers 10–16'), findsOneWidget);
  });

  testWidgets('a mobile number: count hint, no card at 10 digits, then the Send to card', (t) async {
    await _pump(t);
    expect(find.text('Name, account or wallet number'), findsOneWidget);
    await _type(t, '0191234');
    expect(find.text('Mobile numbers are 11 digits (7/11)'), findsOneWidget);
    await _type(t, '567');
    expect(find.text('Mobile numbers are 11 digits (10/11)'), findsOneWidget);
    expect(_startsWith('Send to'), findsNothing); // not an account number for one keystroke
    await _type(t, '8');
    expect(_startsWith('Send to 01912 345678, choose how'), findsOneWidget);
    expect(find.text('Choose ›'), findsOneWidget);
    expect(find.text('No saved Benny has this number'), findsOneWidget);
    expect(_startsWith('Send to wallet number'), findsNothing);
    expect(_startsWith('Send to account number'), findsNothing);
  });

  testWidgets('+880 and 880 forms are the same mobile number', (t) async {
    for (final typed in ['+880 1912-345678', '8801912345678', '+8801912345678']) {
      await t.pumpWidget(const SizedBox()); // a fresh screen
      await _pump(t);
      await t.showKeyboard(find.byType(TextField));
      t.testTextInput.updateEditingValue(TextEditingValue(text: typed));
      await t.pump();
      expect(find.textContaining('No one matches'), findsNothing, reason: typed);
      expect(_startsWith('Send to 01912 345678, choose how'), findsOneWidget, reason: typed);
    }
  });

  testWidgets('mobile number: Where should it go? with nothing chosen, a wallet commits, the name is found', (t) async {
    await _pump(t);
    await _type(t, '01912345678');
    await t.tap(_startsWith('Send to 01912 345678'));
    await _settle(t);
    expect(find.text('Where should it go?'), findsOneWidget);
    expect(find.text('Which wallet?'), findsNothing);
    expect(find.text('Which bank?'), findsNothing);
    expect(find.text('Not a wallet? '), findsNothing);
    expect(find.text('01912 345678'), findsOneWidget); // the To card: the bare number
    await t.tap(_control('bKash, Instant'));
    await _settle(t);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('bKash · 01912 345678'), findsOneWidget);
    expect(find.textContaining(accountHolder('01912345678', bkash)!), findsOneWidget);
    // Reopened from the card: the wallet is ticked and the bank link is there.
    await t.tap(_startsWith('Wallet transfer:'));
    await _settle(t);
    expect(find.text('Which wallet?'), findsOneWidget);
    expect(_control('bKash, selected'), findsOneWidget);
    expect(find.text('Not a wallet? '), findsOneWidget);
  });

  testWidgets('mobile number: "Another bank" goes back to the field, empty and focused', (t) async {
    await _pump(t);
    await _type(t, '01912345678');
    await t.tap(_startsWith('Send to 01912 345678'));
    await _settle(t);
    await t.tap(_control('Another bank, Enter their account number'));
    await _settle(t);
    expect(find.text('Where should it go?'), findsNothing);
    expect(find.text('Which bank?'), findsNothing);
    expect(find.text('Whom are you sending to?'), findsOneWidget);
    final field = t.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
    expect(field.focusNode!.hasFocus, isTrue);
  });

  testWidgets('a saved wallet contact: Which wallet? has no bank link', (t) async {
    await _pump(t, to: mockFavorites.firstWhere((f) => f.bank == bkash));
    await t.tap(_startsWith('Wallet transfer:'));
    await _settle(t);
    expect(find.text('Which wallet?'), findsOneWidget);
    expect(find.text('Not a wallet? '), findsNothing);
  });

  testWidgets('shortcut screens keep their hints', (t) async {
    await _pump(t, filter: ContactFilter.bkash);
    expect(find.text('Name or bKash number'), findsOneWidget);
    await t.pumpWidget(const SizedBox()); // a fresh screen
    await _pump(t, filter: ContactFilter.bank);
    expect(find.text('Name, bank or account number'), findsOneWidget);
  });

  testWidgets('a pasted "2103-4417-9621": Send to card, last-4 match, then Which bank?', (t) async {
    await _pump(t);
    await t.showKeyboard(find.byType(TextField));
    t.testTextInput.updateEditingValue(const TextEditingValue(text: '2103-4417-9621'));
    await t.pump();
    expect(find.text('2103 4417 9621'), findsWidgets); // field + card, grouped
    expect(_startsWith('Send to 2103 4417 9621, choose how'), findsOneWidget);
    expect(_startsWith('Karim Uddin'), findsOneWidget); // ends in 9621
    await t.tap(_startsWith('Send to 2103 4417 9621'));
    await _settle(t);
    await t.tap(_control('Another bank, Instant or next working day'));
    await _settle(t);
    expect(find.text('Which bank?'), findsOneWidget);
    expect(find.text('To · via paste'), findsOneWidget);
  });

  testWidgets('Day 1: the two lists say what will show; field focused, keyboard on numbers', (t) async {
    day1();
    await _pump(t, favorites: const [], recent: const []);
    expect(find.text('FAVORITES'), findsOneWidget);
    expect(find.text('Star Bennys you pay often to keep them here.'), findsOneWidget);
    expect(find.text('RECENT'), findsOneWidget);
    expect(find.text('People you pay will show up here.'), findsOneWidget);
    expect(find.text('#'), findsNothing);
    expect(find.text('Send to any bank account'), findsNothing);
    // Information, not targets: nothing to tap there.
    expect(_startsWith('Star people'), findsNothing);
    expect(t.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus, isTrue);
    expect(
      t.widget<TextField>(find.byType(TextField)).keyboardType,
      const TextInputType.numberWithOptions(signed: true),
    );
  });

  testWidgets('no starred Bennys: the star line; Recent has no stars', (t) async {
    for (final c in bennyBook.contacts) {
      c.favourite = false;
    }
    await _pump(t);
    expect(find.text('Star Bennys you pay often to keep them here.'), findsOneWidget);
    expect(_startsWith('All Bennys with a bank or wallet'), findsOneWidget);
    expect(find.textContaining('to favorites'), findsNothing); // no star on recent rows
  });

  testWidgets('long-press a favourite: Remove from favorites unstars the Benny everywhere', (t) async {
    await _pump(t);
    await t.longPress(_control('Rafi'));
    await _settle(t);
    await t.tap(find.text('Remove from favorites'));
    await _settle(t);
    expect(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Rafi'), findsNothing);
    expect(bennyBook.contacts.firstWhere((c) => c.name == 'Rafi Hasan').favourite, isFalse);
  });

  testWidgets('demo: hold the title for who this customer has paid before', (t) async {
    Future<void> choose(String row) async {
      await t.longPress(find.textContaining('Transfer', findRichText: true).first);
      await _settle(t);
      expect(find.text('Demo only'), findsOneWidget);
      expect(find.text('Who has this customer paid before?'), findsOneWidget);
      await t.tap(find.text(row));
      await _settle(t);
    }

    await _pump(t);
    expect(find.text('Star Bennys you pay often to keep them here.'), findsNothing);
    await choose('No one yet');
    expect(find.text('People you pay will show up here.'), findsOneWidget);
    expect(find.text('Star Bennys you pay often to keep them here.'), findsOneWidget);
    expect(bennyBook.shown, isEmpty); // no Bennys anywhere, as on Day 1

    await choose('Recent people, no Bennys');
    expect(find.text('Star Bennys you pay often to keep them here.'), findsOneWidget);
    expect(find.text('People you pay will show up here.'), findsNothing);
    expect(find.text('RECENT'), findsOneWidget);

    await choose('Bennys and recent');
    expect(find.text('Star Bennys you pay often to keep them here.'), findsNothing);
    expect(bennyBook.shown, isNotEmpty);
  });

  testWidgets('demo: someone actually paid stays in Recent under any choice', (t) async {
    transferSessionPaid.add(mockFavorites.firstWhere((f) => f.firstName == 'Rafi'));
    transferHistoryDemo = TransferHistory.none;
    await _pump(t);
    expect(find.text('RECENT'), findsOneWidget);
    expect(_startsWith('Rafi'), findsWidgets);
    expect(find.text('People you pay will show up here.'), findsNothing);
    expect(find.text('Star Bennys you pay often to keep them here.'), findsOneWidget);
  });

  testWidgets('a first transfer: the payee is reported, for Recent next time', (t) async {
    final rafi = mockFavorites.firstWhere((f) => f.firstName == 'Rafi');
    final sent = <Favorite>[];
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: TransferScreen(favorites: const [], recent: const [], to: rafi, onSent: sent.add),
      ),
    );
    await _settle(t);
    await _keys(t, '500');
    await t.tap(find.widgetWithText(PNButton, 'Continue'));
    await _settle(t);
    await t.tap(_control('Skip'));
    await _settle(t);
    final knob = find.descendant(of: find.byType(SlideToSend), matching: find.byType(GestureDetector)).first;
    await t.drag(knob, const Offset(400, 0));
    await _settle(t);
    await _keys(t, '1234');
    await _settle(t);
    expect(find.text('Transfer successful'), findsOneWidget);
    expect(sent.single.account, rafi.account);
    expect(sent.single.lastAmount, 500);
  });

  testWidgets('account number: paste ${Brand.app} details, name check, speed skipped', (t) async {
    await _pump(t);
    await t.showKeyboard(find.byType(TextField));
    // A paste arrives as one edit with the whole text.
    t.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Account name: Mariah\nAccount number: 2901 2230 9621\nBank & branch: $kBrandApp · Gulshan',
      ),
    );
    await t.pump();
    expect(find.text('2901 2230 9621'), findsWidgets);
    await t.tap(_startsWith('Send to account number'));
    await _settle(t);
    expect(find.text('Is this the right person?'), findsOneWidget); // bank question skipped
    expect(find.text('MARIAH KHATUN'), findsOneWidget); // the bank's holder of 2901 2230 9621
    expect(find.textContaining('First time sending here'), findsOneWidget);
    await t.tap(_control('Yes, that’s them'));
    await _settle(t);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.textContaining('Verified · MARIAH KHATUN'), findsOneWidget);
    expect(find.text('To · via paste'), findsOneWidget);
  });

  testWidgets('typed number at another bank: Instant by default adds the fee; edit to BEFTN', (t) async {
    await _pump(t);
    await _type(t, '1501009988223');
    // Return on the keyboard sends to the account number when it's valid.
    await t.testTextInput.receiveAction(TextInputAction.search);
    await _settle(t);
    expect(find.text('Where should it go?'), findsOneWidget);
    await t.tap(_control('Another bank, Instant or next working day'));
    await _settle(t);
    // "Which bank?": BRAC from Recent (it's also in Popular and All banks).
    await t.tap(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'BRAC Bank').first);
    await _settle(t);
    // Another bank: no lookup, the name is typed.
    expect(find.text('What’s their name?'), findsOneWidget);
    await t.showKeyboard(find.byType(TextField).last);
    t.testTextInput.updateEditingValue(const TextEditingValue(text: 'Rafiqul Hasan'));
    await _settle(t);
    await t.tap(find.widgetWithText(PNButton, 'Continue'));
    await _settle(t);
    expect(find.text('RAFIQUL HASAN'), findsOneWidget); // To card, as typed
    await _keys(t, '1000');
    await t.tap(find.widgetWithText(PNButton, 'Continue'));
    await _settle(t);
    // No speed question: the Speed card shows Instant by default.
    expect(find.text('How fast?'), findsNothing);
    expect(find.text('Instant'), findsOneWidget);
    await t.tap(_control('Family'));
    await _settle(t);
    expect(find.text('Total (incl. ৳10 fee)'), findsOneWidget);
    expect(find.text('৳1,010'), findsOneWidget);
    // The Speed card's edit opens the speed choice.
    await t.tap(_startsWith('Speed:'));
    await _settle(t);
    expect(find.text('How fast?'), findsOneWidget);
    await t.tap(_control('Next working day · BEFTN'));
    await _settle(t);
    expect(find.text('৳1,000'), findsWidgets);
    expect(find.text('Total'), findsOneWidget);
    // Tapping the To card goes back to Q1 with the field cleared.
    await t.tap(_startsWith('To · typed'));
    await _settle(t);
    expect(find.text('Whom are you sending to?'), findsOneWidget);
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
  });
}
