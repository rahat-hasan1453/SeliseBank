import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/addmoney/add_money_data.dart';
import 'package:prime_now/features/addmoney/add_money_screen.dart';
import 'package:prime_now/features/bills/otp_sheet.dart';
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/transfer/done_step.dart';
import 'package:prime_now/features/transfer/flow_ui.dart';
import 'package:prime_now/features/transfer/transfer_keypad.dart';
import 'package:prime_now/brand/brand_config.dart';

final _now = DateTime(2026, 10, 13, 9, 41);

AddMoneyBook _sample() => AddMoneyBook.sample(now: _now);

Future<void> _pump(
  WidgetTester t,
  AddMoneyBook book, {
  AddMoneyStart start = AddMoneyStart.sources,
  ThemeData? theme,
  Size size = const Size(390, 844),
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(
    MaterialApp(
      theme: theme ?? PNTheme.dark(),
      // Under a first page, so Close and Done have somewhere to return to.
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AddMoneyScreen(book: book, start: start, today: _now),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 14; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _all(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _control(String label) => _all(label).last;
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

Future<void> _number(WidgetTester t, String digits) async {
  await t.enterText(find.byKey(const ValueKey('source-number')), digits);
  await t.pump();
}

Future<void> _amount(WidgetTester t, String digits) async {
  for (final d in digits.split('')) {
    await t.tap(_control(d));
    await t.pump();
  }
}

Future<void> _slide(WidgetTester t) async {
  final knob = find.descendant(of: find.byType(SlideToSend), matching: find.byType(GestureDetector)).first;
  await t.drag(knob, const Offset(400, 0));
  await _settle(t);
}

Future<void> _code(WidgetTester t) async {
  expect(find.byType(OtpSheet), findsOneWidget);
  await t.showKeyboard(find.byKey(const ValueKey('otp-field')));
  t.testTextInput.updateEditingValue(const TextEditingValue(text: '123456'));
  await _settle(t);
}

Future<void> _security(WidgetTester t, {String expiry = '0829', String cvv = '314'}) async {
  await t.enterText(find.byKey(const ValueKey('expiry')), expiry);
  await t.enterText(find.byKey(const ValueKey('cvv')), cvv);
  await t.pump();
}

/// New source → Prime Bank → [kind] → [digits] → "Yes, that's mine".
Future<void> _newPrime(WidgetTester t, String digits, {bool card = false}) async {
  await _tap(t, _control('New source'));
  await _tap(t, _startsWith('${Brand.bank}'));
  await _tap(t, _startsWith(card ? 'Card,' : 'Account,'));
  await _number(t, digits);
  await _tap(t, _control('Continue'));
  await _tap(t, _control('Yes, that’s mine'));
}

/// From "How much?" to the review.
Future<void> _toReview(WidgetTester t, String amount, {String note = 'Skip'}) async {
  await _amount(t, amount);
  await _tap(t, find.widgetWithText(PNButton, 'Continue'));
  await _tap(t, _control(note));
  expect(find.text('Ready to add'), findsOneWidget);
}

SuccessPage _page(WidgetTester t) => t.widget<SuccessPage>(find.byType(SuccessPage));

/// The pinned cards, top to bottom, as "Label: value".
List<String> _pinned(WidgetTester t) {
  final cards = t.widgetList<PinnedCard>(find.byType(PinnedCard)).toList()
    ..sort((a, b) => t.getTopLeft(find.byWidget(a)).dy.compareTo(t.getTopLeft(find.byWidget(b)).dy));
  return [for (final c in cards) '${c.label}: ${c.value}'];
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('the rules', () {
    test('a number is asked for its kind: 13 digits for an account, 16 for a card', () {
      expect((SourceKind.account.digits, SourceKind.card.digits), (13, 16));
      expect(numberHint(SourceKind.account, ''), '');
      expect(numberHint(SourceKind.account, '21053'), 'Account numbers are 13 digits (5/13)');
      expect(numberHint(SourceKind.account, '2105318802764'), '');
      expect(numberHint(SourceKind.card, '4594'), 'Card numbers are 16 digits (4/16)');
      expect(numberHint(SourceKind.card, '4594120077315508'), '');
    });

    test('an expiry must be a real month that hasn’t passed', () {
      expect(expiryIssue('08', _now), isNull); // not finished yet
      expect(expiryIssue('13/29', _now), 'That month doesn’t exist');
      expect(expiryIssue('00/29', _now), 'That month doesn’t exist');
      expect(expiryIssue('09/26', _now), 'This card has expired');
      expect(expiryIssue('10/26', _now), isNull); // this month still counts
      expect(expiryIssue('08/29', _now), isNull);
    });

    test('the sample: the customer’s own accounts and cards, saved; no other people', () {
      final book = _sample();
      expect([for (final s in book.accounts) (s.shortLine, s.line)], [
        ('Account •• 5267', '•• 5267 · Mariah Khatun'),
      ]);
      expect([for (final s in book.cards) (s.shortLine, s.title)], [
        ('Visa •• 4242', '${Brand.bank} Visa card'),
        ('Mastercard •• 3346', '${Brand.bank} Mastercard card'),
      ]);
      expect(book.saved.map((s) => s.name).toSet(), {'MARIAH KHATUN'});
      expect(book.nothingSaved, isFalse);
      expect(AddMoneyBook().nothingSaved, isTrue);
      expect({for (final r in book.history) monthLabel(r.at)}.toList(), [
        'October 2026',
        'September 2026',
        'August 2026',
      ]);
      // Saving and removing; nothing to keep from the payment page.
      final visa = book.cards.first;
      book.remove(visa);
      expect(book.isSaved(visa), isFalse);
      book.save(visa);
      book.save(visa);
      expect(book.cards, hasLength(2));
      book.save(const MoneySource.other(method: 'bKash'));
      expect(book.saved, hasLength(3));
    });

    test('the mock bank: the customer’s name for any number of the kind asked, none for one ending 0000', () async {
      const bank = MockAddMoneyBank(holder: 'MARIAH KHATUN');
      final account = await bank.lookup('2105318802764', SourceKind.account);
      expect((account!.name, account.kindLabel), ('MARIAH KHATUN', '${Brand.bank} account'));
      expect((await bank.lookup('4594120077315508', SourceKind.card))!.kindLabel, '${Brand.bank} Visa card');
      expect((await bank.lookup('5412750019283346', SourceKind.card))!.kindLabel, '${Brand.bank} Mastercard card');
      expect(await bank.lookup('2105318800000', SourceKind.account), isNull);
      expect(await bank.lookup('2105318802764', SourceKind.card), isNull); // 13 digits isn't a card
      expect(await bank.debit(account, 500), isNull);
      expect(
        await bank.debit(const MoneySource(kind: SourceKind.account, number: '2105318801111'), 500),
        'Not enough money in this account',
      );
    });
  });

  testWidgets('the first page: your saved accounts and cards, New source docked, history at the top', (t) async {
    await _pump(t, _sample());
    expect(find.text('Where’s it coming from?'), findsOneWidget);
    expect(find.text('It goes into your ${Brand.app} account •• 9621.'), findsOneWidget);
    expect(find.text('YOUR ${Brand.bank.toUpperCase()} ACCOUNTS'), findsOneWidget);
    expect(find.text('YOUR ${Brand.bank.toUpperCase()} CARDS'), findsOneWidget);
    for (final row in ['Account •• 5267', 'Visa •• 4242', 'Mastercard •• 3346']) {
      expect(find.text(row), findsOneWidget, reason: row);
    }
    expect(find.text('Mariah Khatun'), findsNWidgets(3));
    final cardsTop = t.getTopLeft(find.text('YOUR ${Brand.bank.toUpperCase()} CARDS')).dy;
    expect(t.getTopLeft(find.text('YOUR ${Brand.bank.toUpperCase()} ACCOUNTS')).dy, lessThan(cardsTop));
    // No favourites, no recents, no other people.
    expect(find.text('FAVORITES'), findsNothing);
    expect(find.text('RECENT'), findsNothing);
    expect(_control('New source'), findsOneWidget);
    expect(_control('Add Money history'), findsOneWidget);
    expect(find.byType(PinnedCard), findsNothing);
    // Only one kind saved: only that group.
    final book = _sample();
    for (final c in book.cards) {
      book.remove(c);
    }
    await _pump(t, book);
    expect(find.text('YOUR ${Brand.bank.toUpperCase()} ACCOUNTS'), findsOneWidget);
    expect(find.text('YOUR ${Brand.bank.toUpperCase()} CARDS'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('nothing saved: “Where’s the new source?” answers are the page, with no bar', (t) async {
    await _pump(t, AddMoneyBook());
    expect(find.text('Where’s it coming from?'), findsOneWidget);
    expect(_startsWith('${Brand.bank}, An account or a card'), findsOneWidget);
    expect(_startsWith('Another bank, card or wallet'), findsOneWidget);
    expect(_all('New source'), findsNothing);
    expect(find.text('YOUR ${Brand.bank.toUpperCase()} ACCOUNTS'), findsNothing);
    await _tap(t, _startsWith('${Brand.bank}, An account'));
    expect(find.text('Account or card?'), findsOneWidget);
    expect(_pinned(t), ['From: ${Brand.bank}']);
    // From reopens the first page's question when nothing is saved.
    await _tap(t, _startsWith('From: ${Brand.bank}'));
    expect(find.text('Where’s it coming from?'), findsOneWidget);
  });

  testWidgets('a saved account: one card, straight to the amount; the review; the code; Save source', (t) async {
    final book = _sample();
    await _pump(t, book);
    // A tap lights the row and fades the rest before the next turn.
    await t.tap(_startsWith('Account •• 5267'));
    await t.pump(const Duration(milliseconds: 80));
    expect(find.text('Where’s it coming from?'), findsOneWidget);
    final dock = find.ancestor(of: _all('New source'), matching: find.byType(AnimatedOpacity)).first;
    final bar = t.widget<AnimatedOpacity>(dock);
    expect(bar.opacity, lessThan(1));
    await _settle(t);
    expect(find.text('How much?'), findsOneWidget);
    expect(_pinned(t), ['From: ${Brand.bank} account']);
    expect(find.text('•• 5267 · Mariah Khatun'), findsOneWidget);
    await _toReview(t, '5000', note: 'Rent');
    expect(_pinned(t), ['From: ${Brand.bank} account', 'Amount: ৳5,000', 'Note: Rent']);
    // No To card: a line in the panel.
    expect(find.text('${Brand.app} Transaction Account'), findsNothing);
    expect(find.text('To'), findsOneWidget);
    expect(find.text('${Brand.app} account •• 9621'), findsOneWidget);
    expect(find.text('You’re adding'), findsOneWidget);
    expect(find.text('Next, we text a code to your registered number.'), findsOneWidget);
    expect(t.widget<SlideToSend>(find.byType(SlideToSend)).label, 'Slide to add');
    await _slide(t);
    expect(find.textContaining('Sent by SMS to your registered number,'), findsOneWidget);
    expect(find.textContaining('+880 17•• ••• 344'), findsOneWidget);
    await _code(t);
    expect(find.text('Money added'), findsOneWidget);
    expect((_page(t).from!.title, _page(t).from!.detail), ('${Brand.bank} account', '•• 5267 · Mariah Khatun'));
    expect(find.text('Rent'), findsOneWidget);
    expect(find.textContaining('favorites'), findsNothing);
    expect(find.text('Schedule'), findsNothing);
    // Saved before this add: the saved state, and a toast on tapping it.
    expect(_control('Source saved'), findsOneWidget);
    await t.tap(_control('Source saved'));
    await t.pump();
    expect(find.text('Already saved'), findsOneWidget);
    expect(book.saved, hasLength(3));
    await t.pump(const Duration(seconds: 3));
    await _tap(t, _control('Done'));
    expect(find.byType(AddMoneyScreen), findsNothing);
  });

  testWidgets('a saved card goes straight to the amount: no expiry, no CVV', (t) async {
    await _pump(t, _sample());
    await _tap(t, _startsWith('Visa •• 4242'));
    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('Expiry and CVV?'), findsNothing);
    expect(_pinned(t), ['From: ${Brand.bank} Visa card']);
  });

  testWidgets('a new account: one card per answer, beneath the last, none of them changing', (t) async {
    final book = _sample();
    await _pump(t, book);
    await _tap(t, _control('New source'));
    expect(find.text('Where’s the new source?'), findsOneWidget);
    expect(find.byType(PinnedCard), findsNothing);
    expect(_control('Back'), findsOneWidget);
    expect(_all('Add Money history'), findsNothing);
    await _tap(t, _control('Back'));
    expect(find.text('YOUR ${Brand.bank.toUpperCase()} ACCOUNTS'), findsOneWidget);
    await _tap(t, _control('New source'));
    await _tap(t, _startsWith('${Brand.bank}'));

    expect(find.text('Account or card?'), findsOneWidget);
    expect(_pinned(t), ['From: ${Brand.bank}']);
    expect(_startsWith('Account, A ${Brand.bank} account number'), findsOneWidget);
    expect(_startsWith('Card, A ${Brand.bank} debit or credit card'), findsOneWidget);
    final from = t.getRect(find.byType(PinnedCard).first);
    await _tap(t, _startsWith('Account,'));

    expect(find.text('What’s the account number?'), findsOneWidget);
    expect(find.text('13 digits.'), findsOneWidget);
    expect(_pinned(t), ['From: ${Brand.bank}', 'Account or card: Account']);
    expect(t.getRect(find.byType(PinnedCard).first), from); // earlier cards stay put
    bool canContinue() => t.widget<FlowChip>(find.widgetWithText(FlowChip, 'Continue')).onTap != null;
    await _number(t, '21053');
    expect(find.text('2105 3'), findsOneWidget);
    expect(find.text('Account numbers are 13 digits (5/13)'), findsOneWidget);
    expect(canContinue(), isFalse);
    await _number(t, '21053188027649999'); // never more than 13
    expect(find.text('2105 3188 0276 4'), findsOneWidget);
    expect(canContinue(), isTrue);
    // Not found: stays, in the error colour.
    await _number(t, '2105318800000');
    await _tap(t, _control('Continue'));
    final error = find.text('No ${Brand.bank} account has this number. Check it and try again.');
    expect(error, findsOneWidget);
    expect(t.widget<Text>(error).style!.color, t.element(error).pn.colors.danger);
    await _number(t, '2105318802764');
    expect(error, findsNothing);
    await _tap(t, _control('Continue'));

    expect(find.text('Is this the right account?'), findsOneWidget);
    expect(find.text('It’s already one of your saved accounts.'), findsNothing);
    expect(_pinned(t), ['From: ${Brand.bank}', 'Account or card: Account', 'Account number: 2105 3188 0276 4']);
    expect(find.text('MARIAH KHATUN'), findsOneWidget); // waiting in the panel
    expect(find.text('${Brand.bank} account •• 2764'), findsOneWidget);
    // No: back to the number, still in the field.
    await _tap(t, _control('No, edit number'));
    expect(find.text('What’s the account number?'), findsOneWidget);
    expect(find.text('2105 3188 0276 4'), findsOneWidget);
    await _tap(t, _control('Continue'));
    await _tap(t, _control('Yes, that’s mine'));

    expect(find.text('How much?'), findsOneWidget);
    expect(_pinned(t), [
      'From: ${Brand.bank}',
      'Account or card: Account',
      'Account number: 2105 3188 0276 4',
      'Account name: ✓ Verified · MARIAH KHATUN',
    ]);
    expect(_startsWith('Account name:'), findsNothing); // locked: not a control
    final go = find.widgetWithText(PNButton, 'Continue');
    await _amount(t, '500001');
    expect(find.text('That’s more than the ৳5,00,000 you can add at once'), findsOneWidget);
    expect(t.widget<PNButton>(go).onPressed, isNull);
    await t.tap(_control('Delete'));
    await t.pump();
    await _tap(t, go);
    expect(find.text('Add a note?'), findsOneWidget);
    await _tap(t, _control('Skip'));
    expect(find.text('Ready to add'), findsOneWidget);
    expect(_pinned(t).last, 'Note: No note');

    // Editing: Amount reopens and comes straight back.
    await _tap(t, _startsWith('Amount: ৳50,000'));
    expect(find.text('How much?'), findsOneWidget);
    await t.tap(_control('Delete'));
    await _tap(t, go);
    expect(find.text('Ready to add'), findsOneWidget);
    // The number reopens with the number filled and clears the name until confirmed again.
    await _tap(t, _startsWith('Account number:'));
    expect(find.text('What’s the account number?'), findsOneWidget);
    expect(_pinned(t), ['From: ${Brand.bank}', 'Account or card: Account', 'Amount: ৳5,000', 'Note: No note']);
    await _tap(t, _control('Continue'));
    await _tap(t, _control('Yes, that’s mine'));
    expect(find.text('Ready to add'), findsOneWidget);

    await _slide(t);
    await _code(t);
    expect(find.text('Money added'), findsOneWidget);
    // One tap saves the source, a second undoes it.
    await _tap(t, _control('Save source'));
    expect(_control('Source saved'), findsOneWidget);
    expect(book.accounts.last.last4, '2764');
    await _tap(t, _control('Source saved'));
    expect(_control('Save source'), findsOneWidget);
    expect(book.saved, hasLength(3));
    expect(t.takeException(), isNull);
  });

  testWidgets('a new card: its number, name, then expiry and CVV, pinned without the CVV', (t) async {
    final book = _sample();
    await _pump(t, book);
    await _newPrime(t, '4594120077315508', card: true);
    expect(find.text('Expiry and CVV?'), findsOneWidget);
    expect(find.text('Both are on the card. Save the card afterwards and you won’t be asked again.'), findsOneWidget);
    expect(_pinned(t).sublist(1), [
      'Account or card: Card',
      'Card number: 4594 1200 7731 5508',
      'Name on card: ✓ Verified · MARIAH KHATUN',
    ]);
    final go = find.widgetWithText(PNButton, 'Continue');
    await _security(t, expiry: '1329');
    expect(find.text('That month doesn’t exist'), findsOneWidget);
    expect(t.widget<PNButton>(go).onPressed, isNull);
    await _security(t, expiry: '0926');
    expect(find.text('This card has expired'), findsOneWidget);
    await _security(t);
    expect(t.widget<TextField>(find.byKey(const ValueKey('cvv'))).obscureText, isTrue);
    await _tap(t, go);
    expect(_pinned(t).last, 'Expiry and CVV: 08/29 · •••');
    await _toReview(t, '900');
    expect(find.textContaining('314'), findsNothing);
    // Expiry and CVV reopens; the CVV is asked again.
    await _tap(t, _startsWith('Expiry and CVV:'));
    expect(find.text('Expiry and CVV?'), findsOneWidget);
    expect(find.text('08/29'), findsOneWidget);
    expect(t.widget<PNButton>(go).onPressed, isNull);
    await _security(t);
    await _tap(t, go);
    expect(find.text('Ready to add'), findsOneWidget);
    // Account or card reopens that question and resets what followed it; amount and note stay.
    await _tap(t, _startsWith('Account or card: Card'));
    expect(find.text('Account or card?'), findsOneWidget);
    await _tap(t, _startsWith('Account,'));
    expect(find.text('What’s the account number?'), findsOneWidget);
    expect(_pinned(t), ['From: ${Brand.bank}', 'Account or card: Account', 'Amount: ৳900', 'Note: No note']);
    await _number(t, '2105318802764');
    await _tap(t, _control('Continue'));
    await _tap(t, _control('Yes, that’s mine'));
    expect(find.text('Ready to add'), findsOneWidget);
    // From reopens "Where's the new source?"; another bank keeps the amount and note.
    await _tap(t, _startsWith('From: ${Brand.bank}'));
    expect(find.text('Where’s the new source?'), findsOneWidget);
    await _tap(t, _startsWith('Another bank'));
    expect(find.text('Ready to add'), findsOneWidget);
    expect(_pinned(t), ['From: Another bank, card or wallet', 'Amount: ৳900', 'Note: No note']);
    expect(find.text('Slide to pay securely'), findsOneWidget);
  });

  testWidgets('a saved card’s number typed in again: said so, and no expiry or CVV', (t) async {
    await _pump(t, _sample());
    await _tap(t, _control('New source'));
    await _tap(t, _startsWith('${Brand.bank}'));
    await _tap(t, _startsWith('Card,'));
    expect(find.text('What’s the card number?'), findsOneWidget);
    expect(find.text('16 digits, on the front of the card.'), findsOneWidget);
    await _number(t, '4242424242424242');
    await _tap(t, _control('Continue'));
    expect(find.text('Is this the right card?'), findsOneWidget);
    expect(find.text('It’s already one of your saved cards.'), findsOneWidget);
    expect(find.text('${Brand.bank} Visa card •• 4242'), findsOneWidget);
    await _tap(t, _control('Yes, that’s mine'));
    expect(find.text('How much?'), findsOneWidget);
    // A saved account from the first page: From goes back there.
    await _pump(t, _sample());
    await _tap(t, _startsWith('Account •• 5267'));
    await _toReview(t, '100');
    await _tap(t, _startsWith('From: ${Brand.bank} account'));
    expect(find.text('YOUR ${Brand.bank.toUpperCase()} ACCOUNTS'), findsOneWidget);
    await _tap(t, _startsWith('Mastercard •• 3346'));
    expect(find.text('Ready to add'), findsOneWidget); // amount and note kept
    expect(_pinned(t).first, 'From: ${Brand.bank} Mastercard card');
  });

  testWidgets('press and hold a saved source: Remove saved source', (t) async {
    final book = _sample();
    await _pump(t, book);
    await t.longPress(_startsWith('Visa •• 4242'));
    await _settle(t);
    expect(find.text('Remove saved source'), findsOneWidget);
    expect(find.text('Edit nickname'), findsNothing);
    await t.tap(find.text('Remove saved source'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Removed from your saved sources'), findsOneWidget);
    expect(find.text('Visa •• 4242'), findsNothing);
    expect(book.cards, hasLength(1));
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('another bank, card or wallet: paid on the payment page, share only', (t) async {
    final book = _sample();
    await _pump(t, book);
    await _tap(t, _control('New source'));
    await _tap(t, _startsWith('Another bank, card or wallet'));
    expect(find.text('How much?'), findsOneWidget);
    expect(_pinned(t), ['From: Another bank, card or wallet']);
    expect(find.text('You’ll choose on the secure payment page'), findsOneWidget);
    await _toReview(t, '2000');
    expect(
      find.text('Next, you pay on our payment partner’s secure page. It opens here, inside the app.'),
      findsOneWidget,
    );
    await _slide(t);
    expect(find.byType(OtpSheet), findsNothing);
    expect(find.text('Secure payment page'), findsOneWidget);
    expect(find.text('BDT 2,000.00'), findsOneWidget);
    await _tap(t, _control('It’s paid'));
    expect(find.text('Money added'), findsOneWidget);
    expect((_page(t).from!.title, _page(t).from!.detail), ('Visa card •• 1881', 'Paid on the secure payment page'));
    expect(_control('Share'), findsOneWidget);
    expect(_all('Save source'), findsNothing);
    expect(book.saved, hasLength(3));
  });

  testWidgets('declined, closed and unanswered on the payment page', (t) async {
    final book = _sample();
    final before = book.history.length;
    await _pump(t, book, start: AddMoneyStart.other);
    expect(find.text('How much?'), findsOneWidget); // the account sheet's "bKash / Nagad"
    expect(_pinned(t), ['From: Another bank, card or wallet']);
    await _toReview(t, '2000', note: 'Bills');

    await _slide(t);
    await _tap(t, _control('Close the payment page'));
    expect(find.text('Payment cancelled. Nothing was added.'), findsOneWidget);
    expect(find.text('Ready to add'), findsOneWidget);
    expect(book.history, hasLength(before));
    await t.pump(const Duration(seconds: 3));

    await _slide(t);
    await _tap(t, _control('It’s declined'));
    expect(find.text('Couldn’t add money'), findsOneWidget);
    expect(find.text('Declined by your bank'), findsOneWidget);
    expect(find.text('If the money left your bank or wallet, it is returned to you automatically.'), findsOneWidget);
    expect((_page(t).mark, _page(t).secondary!.label), (ResultMark.failure, 'Close'));
    expect(_all('Share'), findsNothing);
    await _tap(t, _control('Try again'));
    expect(find.text('Ready to add'), findsOneWidget);
    expect(_pinned(t), ['From: Another bank, card or wallet', 'Amount: ৳2,000', 'Note: Bills']);

    await _slide(t);
    await _tap(t, _control('No answer comes back'));
    expect(find.text('Confirming your payment'), findsOneWidget);
    expect(find.textContaining('Please don’t pay again.'), findsOneWidget);
    expect(_page(t).mark, ResultMark.pending);
    expect(_all('Try again'), findsNothing);
    expect(_page(t).secondary, isNull);
    await _tap(t, _control('Done'));
    expect(find.byType(AddMoneyScreen), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('a ${Brand.bank} source that fails after the code; a new card re-asks its CVV on Try again', (t) async {
    await _pump(t, _sample());
    await _newPrime(t, '2105318801111');
    await _toReview(t, '15000');
    await _slide(t);
    await _code(t);
    expect(find.text('Couldn’t add money'), findsOneWidget);
    expect(find.text('Not enough money in this account'), findsOneWidget);
    expect(find.textContaining('returned to you automatically'), findsNothing);
    await _tap(t, _control('Try again'));
    expect(find.text('Ready to add'), findsOneWidget);
    expect(_pinned(t).take(4).toList(), [
      'From: ${Brand.bank}',
      'Account or card: Account',
      'Account number: 2105 3188 0111 1',
      'Account name: ✓ Verified · MARIAH KHATUN',
    ]);
    await _pump(t, _sample());
    await _newPrime(t, '4594120077311111', card: true);
    await _security(t);
    await _tap(t, find.widgetWithText(PNButton, 'Continue'));
    await _toReview(t, '900');
    await _slide(t);
    await _code(t);
    expect(find.text('Not enough money on this card'), findsOneWidget);
    await _tap(t, _control('Try again'));
    expect(find.text('Expiry and CVV?'), findsOneWidget);
  });

  testWidgets('history: by month, with tags; a receipt offers Add again, a failure Try again', (t) async {
    await _pump(t, _sample());
    await _tap(t, _control('Add Money history'));
    expect(find.text('History'), findsOneWidget);
    for (final m in ['OCTOBER 2026', 'SEPTEMBER 2026', 'AUGUST 2026']) {
      expect(find.text(m), findsOneWidget, reason: m);
    }
    expect(find.text('Didn’t go through'), findsOneWidget);
    expect(find.text('${Brand.bank} account •• 5267'), findsOneWidget);
    expect(find.text('${Brand.bank} Visa card •• 4242'), findsOneWidget);
    expect(find.text('bKash'), findsOneWidget);
    await _tap(t, _startsWith('৳15,000'));
    expect(find.text('Added to your account'), findsOneWidget);
    expect(_all('Done'), findsNothing);
    expect(_all('Save source'), findsNothing);
    await _tap(t, _control('Back'));
    expect(find.text('History'), findsOneWidget);
    await _tap(t, _startsWith('৳15,000'));
    await _tap(t, _control('Add again'));
    expect(find.text('Ready to add'), findsOneWidget);
    expect(_pinned(t), ['From: ${Brand.bank} account', 'Amount: ৳15,000', 'Note: Rent']);
    // A saved card goes straight to the review too.
    await _pump(t, _sample());
    await _tap(t, _control('Add Money history'));
    await _tap(t, _startsWith('৳5,000'));
    await _tap(t, _control('Add again'));
    expect(find.text('Ready to add'), findsOneWidget);
    // A failure: Try again, no Close.
    await _pump(t, _sample());
    await _tap(t, _control('Add Money history'));
    await _tap(t, find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').endsWith('go through')));
    expect(_page(t).secondary, isNull);
    await _tap(t, _control('Try again'));
    expect(_pinned(t).first, 'From: Another bank, card or wallet');
    // Empty.
    await _pump(t, AddMoneyBook(saved: _sample().saved));
    await _tap(t, _control('Add Money history'));
    expect(find.text('Nothing added yet'), findsOneWidget);
    await _tap(t, _control('Back'));
    expect(find.text('Where’s it coming from?'), findsOneWidget);
  });

  testWidgets('the account sheet’s From card opens on Account or card?', (t) async {
    await _pump(t, _sample(), start: AddMoneyStart.primeNumber);
    expect(find.text('Account or card?'), findsOneWidget);
    expect(_pinned(t), ['From: ${Brand.bank}']);
  });

  testWidgets('light theme and a narrow phone fit', (t) async {
    for (final start in AddMoneyStart.values) {
      await _pump(t, _sample(), start: start, theme: PNTheme.light(), size: const Size(320, 640));
      expect(t.takeException(), isNull, reason: start.name);
    }
    await _pump(t, _sample(), theme: PNTheme.light(), size: const Size(320, 640));
    await _newPrime(t, '4594120077315508', card: true);
    expect(t.takeException(), isNull);
    await _security(t);
    await _tap(t, find.widgetWithText(PNButton, 'Continue'));
    await _toReview(t, '900');
    expect(t.takeException(), isNull);
  });

  testWidgets('Add Money on Home opens the module', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: const DashboardScreen(),
      ),
    );
    await t.pump(const Duration(milliseconds: 100));
    final icon = find.byKey(const ValueKey('addmoney'));
    await t.ensureVisible(icon);
    await t.pump();
    await t.tap(icon);
    await _settle(t);
    expect(find.byType(AddMoneyScreen), findsOneWidget);
    expect(find.text('Where’s it coming from?'), findsOneWidget);
  });
}
