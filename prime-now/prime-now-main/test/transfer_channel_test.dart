import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/contacts/benny_book.dart';
import 'package:prime_now/features/transfer/account_directory.dart';
import 'package:prime_now/features/transfer/transfer_data.dart';
import 'package:prime_now/features/transfer/transfer_flow.dart';
import 'package:prime_now/features/transfer/transfer_screen.dart';
import 'package:prime_now/brand/brand_config.dart';

/// "Whom are you sending to?" with a typed number: the Send to card (or the
/// Benny who has it), then "Where should it go?".

Future<void> _pump(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const TransferScreen()));
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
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

Finder _control(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));

double _top(WidgetTester t, Finder f) => t.getTopLeft(f).dy;

/// Types [digits] and taps the Send to card: "Where should it go?".
Future<void> _toChannels(WidgetTester t, String digits, String shown) async {
  await _pump(t);
  await _type(t, digits);
  await t.tap(_control('Send to $shown, choose how'));
  await _settle(t);
  expect(find.text('Where should it go?'), findsOneWidget);
  expect(find.text('Pick the channel for this number.'), findsOneWidget);
}

void main() {
  setUp(() {
    transferHistoryDemo = null;
    transferSessionPaid.clear();
  });

  testWidgets('a 12-digit number: the Send to card, and no saved Benny has it', (t) async {
    await _pump(t);
    await _type(t, '123456789012');
    expect(_control('Send to 1234 5678 9012, choose how'), findsOneWidget);
    expect(find.text('Send to'), findsOneWidget);
    expect(find.text('Choose ›'), findsOneWidget);
    expect(find.text('No saved Benny has this number'), findsOneWidget);
    expect(find.text('In your Bennys'), findsNothing);
    expect(_startsWith('Send to account number'), findsNothing);
  });

  testWidgets('an account number: Bank account first; the wallets dimmed, not a choice', (t) async {
    await _toChannels(t, '123456789012', '1234 5678 9012');
    expect(_top(t, find.text('BANK ACCOUNT')), lessThan(_top(t, find.text('MOBILE WALLET'))));
    final prime = _control('${Brand.bank} account, Instant · free');
    final other = _control('Another bank, Instant or next working day');
    expect(_top(t, prime), lessThan(_top(t, other)));
    expect(_control('${Brand.app} account, Linked to this mobile · Instant · free'), findsNothing);
    for (final w in [bkash, nagad]) {
      final row = _control('$w, Needs an 11-digit mobile number');
      expect(row, findsOneWidget, reason: w);
      expect(t.widget<PNPressable>(row).onTap, isNull, reason: w);
      expect(_top(t, row), greaterThan(_top(t, other)), reason: w);
    }
    // A tap on a dimmed wallet does nothing.
    await t.tap(_control('$bkash, Needs an 11-digit mobile number'), warnIfMissed: false);
    await _settle(t);
    expect(find.text('Where should it go?'), findsOneWidget);
  });

  testWidgets('an account number: ${Brand.bank} account asks Is this the right person?', (t) async {
    await _toChannels(t, '123456789012', '1234 5678 9012');
    await t.tap(_control('${Brand.bank} account, Instant · free'));
    await _settle(t);
    expect(find.text('Where should it go?'), findsNothing);
    expect(find.text('Which bank?'), findsNothing);
    expect(find.text('Is this the right person?'), findsOneWidget);
  });

  testWidgets('an account number: Another bank asks Which bank?', (t) async {
    await _toChannels(t, '123456789012', '1234 5678 9012');
    await t.tap(_control('Another bank, Instant or next working day'));
    await _settle(t);
    expect(find.text('Where should it go?'), findsNothing);
    expect(find.text('Which bank?'), findsOneWidget);
  });

  testWidgets('an unlinked mobile: Mobile wallet first, no ${Brand.app} row', (t) async {
    expect(primeNowFor('01912345678'), isNull);
    await _toChannels(t, '01912345678', '01912 345678');
    expect(_top(t, find.text('MOBILE WALLET')), lessThan(_top(t, find.text('BANK ACCOUNT'))));
    final bk = _control('$bkash, Instant');
    final ng = _control('$nagad, Instant');
    final other = _control('Another bank, Enter their account number');
    expect(_top(t, bk), lessThan(_top(t, ng)));
    expect(_top(t, ng), lessThan(_top(t, other)));
    expect(_startsWith('${Brand.app} account'), findsNothing);
    expect(_startsWith('${Brand.bank} account'), findsNothing);
    // A wallet commits: the name is found, then How much?
    await t.tap(ng);
    await _settle(t);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('$nagad · 01912 345678'), findsOneWidget);
  });

  testWidgets('a mobile: Another bank goes back to the field, empty and focused', (t) async {
    await _toChannels(t, '01912345678', '01912 345678');
    await t.tap(_control('Another bank, Enter their account number'));
    await _settle(t);
    expect(find.text('Whom are you sending to?'), findsOneWidget);
    final field = t.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
    expect(field.focusNode!.hasFocus, isTrue);
    expect(_startsWith('Send to'), findsNothing);
  });

  test('the flow: a typed mobile asks the channel; the linked ${Brand.app} takes its place', () {
    expect(primeNowFor('01711223344'), '2901229004219');
    final f = TransferFlow();
    f.enterAccount('01711223344', source: ToSource.typed, wallet: true);
    expect(f.step, TransferStep.bank);
    expect(f.askChannel, isTrue);
    f.linkedPrimeNow(primeNowFor('01711223344')!);
    expect(f.askChannel, isFalse);
    expect(f.payee!.account, '2901229004219');
    expect(f.payee!.bank, primeNow);
    expect(f.payee!.source, ToSource.typed);
  });

  testWidgets('a mobile linked to ${Brand.app}: the ${Brand.app} row, then Is this the right person?', (t) async {
    // 01711223344 is Farhan's bKash: out of the Bennys, it's a plain typed number.
    final farhan = bennyBook.contacts.firstWhere((c) => c.phone == '01711223344');
    final at = bennyBook.contacts.indexOf(farhan);
    bennyBook.contacts.remove(farhan);
    addTearDown(() => bennyBook.contacts.insert(at, farhan));
    await _toChannels(t, '01711223344', '01711 223344');
    final linked = _control('${Brand.app} account, Linked to this mobile · Instant · free');
    expect(linked, findsOneWidget);
    expect(_top(t, find.text('MOBILE WALLET')), lessThan(_top(t, find.text('BANK ACCOUNT'))));
    expect(_top(t, linked), lessThan(_top(t, _control('Another bank, Enter their account number'))));
    await t.tap(linked);
    await _settle(t);
    expect(find.text('Is this the right person?'), findsOneWidget);
    expect(find.text(accountHolder('2901229004219', primeNow)!), findsOneWidget);
  });

  testWidgets('a Benny’s number with one way: their card, straight to How much?', (t) async {
    await _pump(t);
    await _type(t, '01899887766');
    expect(find.text('In your Bennys'), findsOneWidget);
    expect(find.text('Sumaiya Rahman · $bkash'), findsOneWidget);
    expect(find.text('Send ›'), findsOneWidget);
    expect(_startsWith('Send to'), findsNothing);
    expect(find.text('No saved Benny has this number'), findsNothing);
    await t.tap(_control('Sumaiya Rahman · $bkash'));
    await _settle(t);
    expect(find.text('Where should it go?'), findsNothing);
    expect(find.text('How much?'), findsOneWidget);
  });

  testWidgets('Return on a Benny’s number does what their card does', (t) async {
    await _pump(t);
    await _type(t, '01899887766');
    await t.testTextInput.receiveAction(TextInputAction.done);
    await _settle(t);
    expect(find.text('Where should it go?'), findsNothing);
    expect(find.text('How much?'), findsOneWidget);
  });

  testWidgets('a Benny’s number with several ways: Pick how, then How much?', (t) async {
    await _pump(t);
    await _type(t, '01718090090');
    expect(find.text('Deepto · $bkash, $nagad'), findsOneWidget);
    await t.tap(_control('Deepto · $bkash, $nagad'));
    await _settle(t);
    expect(find.text('Pick how'), findsOneWidget);
    expect(find.text('Send to Deepto'), findsOneWidget);
    expect(find.text(bkash), findsOneWidget); // a row per account
    await t.tap(find.text(nagad));
    await _settle(t);
    expect(find.text('Pick how'), findsNothing);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.textContaining(nagad), findsWidgets);
  });
}
