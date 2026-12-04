import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/brand/brand_config.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/addmoney/frost/frost_add_page.dart';
import 'package:prime_now/features/addmoney/frost/frost_add_source_page.dart';
import 'package:prime_now/features/transfer/frost/frost_flow_shell.dart';
import 'package:prime_now/features/transfer/frost/frost_transfer_money.dart';

Future<void> _pump(WidgetTester t, {FrostAddSource source = FrostAddSource.ownBank}) async {
  t.view.physicalSize = const Size(402, 874) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: FrostAddMoneyPage(source: source)));
  await t.pump(const Duration(milliseconds: 100));
}

Future<void> _wait(WidgetTester t, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

bool _enabled(WidgetTester t, String label) =>
    t.widget<FrostCta>(find.widgetWithText(FrostCta, label)).enabled;

void main() {
  testWidgets('From NCC Bank: radios, then From, To and Amount, then Review', (t) async {
    await _pump(t);
    expect(find.text('Add money - from NCC Bank'), findsOneWidget);
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('Review'), findsNWidgets(2)); // the trail and the button
    // Two radios decide what From lists.
    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Card'), findsOneWidget);
    expect(find.text('Select account'), findsNWidgets(2)); // From (Account is on) and To
    expect(find.text('To'), findsOneWidget);
    expect(find.text('Amount'), findsOneWidget);
    expect(_enabled(t, 'Review'), isFalse);

    // Account: existing accounts and an add button, no cards.
    await t.tap(find.text('Select account').first);
    await _wait(t);
    expect(find.text('Savings account'), findsOneWidget);
    expect(find.text('Add account'), findsOneWidget);
    expect(find.text('VISA ••8080'), findsNothing);
    await t.tap(find.text('A/C ••6021'));
    await _wait(t);

    // Switching to Card clears From and lists cards.
    await t.tap(find.text('Card'));
    await _wait(t, 3);
    expect(find.text('Select card'), findsOneWidget);
    await t.tap(find.text('Select card'));
    await _wait(t);
    expect(find.text('Add card'), findsOneWidget);
    expect(find.text('A/C ••6021'), findsNothing);
    await t.tap(find.text('VISA ••8080'));
    await _wait(t);

    await t.tap(find.text('Select account').last);
    await _wait(t);
    await t.tap(find.text(frostAccounts.first.name));
    await _wait(t);
    await t.tap(find.text('10,000'));
    await _wait(t);
    expect(_enabled(t, 'Review'), isTrue);
    await t.tap(find.widgetWithText(FrostCta, 'Review'));
    await _wait(t);
    expect(find.text('Confirm & verify'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Add account opens its own page and the new account becomes the From', (t) async {
    await _pump(t);
    await t.tap(find.text('Select account').first);
    await _wait(t);
    await t.tap(find.text('Add account'));
    await _wait(t, 8);
    expect(find.text('Which account?'), findsOneWidget);
    // Holder name, account number and bank name.
    expect(find.text('Account Holder Name'), findsOneWidget);
    expect(find.text('Account Number'), findsOneWidget);
    expect(find.text('Bank Name'), findsOneWidget);
    expect(find.text(kBrandLegal), findsOneWidget);
    expect(_enabled(t, 'Add account'), isFalse);
    await t.enterText(find.byType(TextField).at(1), '1234567890123');
    await _wait(t, 2);
    expect(_enabled(t, 'Add account'), isFalse); // the name is still missing
    await t.enterText(find.byType(TextField).at(0), 'Rahim Ahmed');
    await _wait(t, 2);
    expect(_enabled(t, 'Add account'), isTrue);
    await t.tap(find.widgetWithText(FrostCta, 'Add account'));
    await _wait(t, 8);
    expect(find.text('A/C ••0123'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Add card opens its own page: number, expiry and CVV', (t) async {
    await _pump(t);
    await t.tap(find.text('Card'));
    await _wait(t, 3);
    await t.tap(find.text('Select card'));
    await _wait(t);
    await t.tap(find.text('Add card'));
    await _wait(t, 8);
    expect(find.text('Which card?'), findsOneWidget);
    expect(find.text('Card Holder Name'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(1), '4111111111111111');
    await t.enterText(find.byType(TextField).at(2), '1229');
    await t.enterText(find.byType(TextField).at(3), '123');
    await _wait(t, 2);
    expect(_enabled(t, 'Add card'), isFalse); // the holder name is still missing
    await t.enterText(find.byType(TextField).at(0), 'Rahim Ahmed');
    await _wait(t, 2);
    expect(_enabled(t, 'Add card'), isTrue);
    await t.tap(find.widgetWithText(FrostCta, 'Add card'));
    await _wait(t, 8);
    expect(find.text('VISA ••1111'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('From Another Bank: To and Amount, Proceed, payment page, OTP method, OTP, done', (t) async {
    await _pump(t, source: FrostAddSource.otherBank);
    expect(find.text('Add money - from Another Bank'), findsOneWidget);
    expect(find.text('Select card'), findsNothing); // no From: the payment page asks
    expect(find.text(frostAccounts.first.label), findsOneWidget);
    expect(find.text('Minimum: '), findsNothing);
    expect(find.textContaining('external secure payment page'), findsOneWidget);
    expect(_enabled(t, 'Proceed'), isFalse);
    await t.tap(find.text('10,000'));
    await _wait(t);
    expect(_enabled(t, 'Proceed'), isTrue);
    await t.tap(find.widgetWithText(FrostCta, 'Proceed'));
    await _wait(t, 8);

    // The payment page: card number, expiry, CVV and holder.
    expect(find.text('CARDS'), findsOneWidget);
    expect(find.text('Pay ৳10,000'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(0), '4111111111111111');
    await t.enterText(find.byType(TextField).at(1), '1229');
    await t.enterText(find.byType(TextField).at(2), '123');
    await t.enterText(find.byType(TextField).at(3), 'Rahim Ahmed');
    await _wait(t, 2);
    expect(find.text('4111 1111 1111 1111'), findsOneWidget);
    expect(find.text('12/29'), findsOneWidget);
    await t.tap(find.text('Pay ৳10,000'));
    await _wait(t, 4);

    // The card bank: how to send the OTP, then the OTP.
    expect(find.text('SMS'), findsOneWidget);
    await t.tap(find.text('SMS'));
    await t.tap(find.text('SUBMIT'));
    await _wait(t, 4);
    expect(find.text('Card Number: ************1111'), findsOneWidget);
    await t.enterText(find.byType(TextField), '123456');
    await _wait(t, 2);
    await t.tap(find.text('SUBMIT'));
    await _wait(t, 10);
    expect(find.text('VISA ••1111'), findsOneWidget);
    expect(find.textContaining('added to'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Add card: number and expiry format while typing, with errors', (t) async {
    await _pump(t);
    await t.tap(find.text('Card'));
    await _wait(t, 3);
    await t.tap(find.text('Select card'));
    await _wait(t);
    await t.tap(find.text('Add card'));
    await _wait(t, 8);
    await t.enterText(find.byType(TextField).at(0), 'Rahim Ahmed');
    await t.enterText(find.byType(TextField).at(1), '4111111111111112');
    await t.enterText(find.byType(TextField).at(2), '1329');
    await t.enterText(find.byType(TextField).at(3), '123');
    await _wait(t, 2);
    expect(find.text('4111-1111-1111-1112'), findsOneWidget);
    expect(find.text('13/29'), findsOneWidget);
    expect(find.text('Enter a month from 01 to 12'), findsOneWidget);
    expect(_enabled(t, 'Add card'), isFalse);
    await t.enterText(find.byType(TextField).at(1), '4111111111111111');
    await t.enterText(find.byType(TextField).at(2), '1229');
    await _wait(t, 2);
    expect(_enabled(t, 'Add card'), isTrue);
  });

  test('expiry: past cards are expired, this month is fine', () {
    final now = DateTime(2026, 12, 4);
    expect(frostExpiryError('11/26', now: now), 'This card has expired');
    expect(frostExpiryError('12/26', now: now), isNull);
    expect(frostExpiryError('00', now: now), isNotNull);
    expect(frostCardNumberError('9111111111111111'), isNotNull);
    expect(frostCardNumberError('5555555555554444'), isNull);
    expect(frostCardNumberError('4111111111111112'), isNull); // demo: no checksum
  });
}
