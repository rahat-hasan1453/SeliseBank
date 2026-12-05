import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/beneficiary/frost_bene_data.dart';
import 'package:prime_now/features/transfer/frost/frost_transfer_page.dart';

Future<void> _wait(WidgetTester t, [int ms = 500]) async {
  await t.pump();
  await t.pump(Duration(milliseconds: ms));
}

Future<void> _tap(WidgetTester t, String label) async {
  final f = find.bySemanticsLabel(RegExp('^${RegExp.escape(label)}'));
  await t.tap(f.evaluate().isNotEmpty ? f.last : find.text(label).last, warnIfMissed: false);
  await _wait(t);
}

Future<void> _pump(WidgetTester t, {double height = 874}) async {
  t.view.physicalSize = Size(402, height);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  addTearDown(frostBenes.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: const FrostTransferPage(title: 'Other banks', mode: FrostTransferMode.otherBank),
    ),
  );
  await _wait(t);
}

/// Types an amount on the keypad.
Future<void> _keys(WidgetTester t, String digits) async {
  await _tap(t, 'Enter amount');
  for (final k in digits.split('')) {
    await t.tap(find.text(k).last, warnIfMissed: false);
    await t.pump();
  }
  await _wait(t);
}

Future<void> _verify(WidgetTester t) async {
  await _tap(t, 'Confirm & verify');
  for (var i = 0; i < 50; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  final g = await t.startGesture(t.getCenter(find.bySemanticsLabel('Hold to send').first));
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  await g.up();
  await _wait(t, 800);
  expect(find.textContaining('sent to'), findsOneWidget);
}

void main() {
  testWidgets('Other banks opens on To whom?: Favourites, no QR, no method first', (t) async {
    await _pump(t);
    expect(find.text('Whom are you sending to?'), findsOneWidget);
    expect(find.text('How should it go?'), findsNothing);
    expect(find.text('FAVOURITES'), findsOneWidget);
    expect(find.text('RECENT'), findsNothing);
    expect(find.bySemanticsLabel('Scan a QR code'), findsNothing);
    expect(find.textContaining('City Bank'), findsOneWidget); // the saved beneficiaries
  });

  testWidgets('Manage opens Beneficiaries on the Other banks tab', (t) async {
    await _pump(t);
    await t.ensureVisible(find.text('Manage'));
    await t.tap(find.text('Manage'));
    await _wait(t, 600);
    expect(find.text('Beneficiaries'), findsWidgets);
    expect(t.widget<PNFrostSegment>(find.byType(PNFrostSegment)).index, 1); // Other banks
  });

  testWidgets('a saved beneficiary: straight to How much?, Send by picks NPSB, BEFTN is free', (t) async {
    await _pump(t, height: 1400);
    await _tap(t, 'Send to Sarah Thompson');
    expect(find.text('SEND BY'), findsOneWidget);
    expect(find.text('Which bank?'), findsNothing);

    await _tap(t, 'Add 10,000 taka');
    await _tap(t, 'Choose the account to send from');
    await _tap(t, 'Smart Savers ••4135');
    await _tap(t, 'Review');
    expect(find.text('Instant · NPSB'), findsOneWidget); // the default when it fits

    await t.tap(find.text('Instant · NPSB')); // the Speed line: back to How much?
    await _wait(t);
    expect(find.text('SEND BY'), findsOneWidget);
    await _tap(t, 'Next working day · BEFTN');
    await _tap(t, 'Review');
    expect(find.text('Next working day · BEFTN'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);
  });

  testWidgets('Send by: over the NPSB limit greys it out and moves to BEFTN', (t) async {
    await _pump(t, height: 1400);
    await _tap(t, 'Send to Sarah Thompson');
    await _keys(t, '80000');
    expect(find.text('Over the ৳50,000 daily limit'), findsOneWidget);
    expect(find.text('For ৳1,00,000 or more'), findsOneWidget); // RTGS is for large amounts
    // the radio sits on BEFTN now; tapping greyed-out NPSB does nothing
    await _tap(t, 'Instant · NPSB');
    expect(find.text('Over the ৳50,000 daily limit'), findsOneWidget);
  });

  testWidgets('a number too short: the hint, no Continue', (t) async {
    await _pump(t);
    await t.enterText(find.byType(TextField), '88765432');
    await _wait(t);
    expect(find.text('Sending to someone new?'), findsNothing);
    expect(find.textContaining('enter their full account number'), findsOneWidget);
  });

  testWidgets('a new number: bank, details, note and save, amount, review, verify, saved', (t) async {
    await _pump(t);
    await t.enterText(find.byType(TextField), '1501009988223344');
    await _wait(t);
    expect(find.text('1501 0099 8822 3344'), findsOneWidget); // 16 digits fit here
    expect(find.text('Sending to someone new?'), findsOneWidget);
    expect(find.textContaining('No beneficiaries found. Would you like'), findsNothing);
    await _tap(t, 'Continue to their bank');

    expect(find.text('Which bank?'), findsOneWidget);
    await _tap(t, 'Dhaka Bank');
    expect(find.text('Their account details'), findsOneWidget);
    expect(find.text('Scan QR'), findsNothing);
    expect(find.text('Scan cheque'), findsNothing);
    expect(find.textContaining('Other banks can'), findsOneWidget); // the name warning stays
    expect(find.text('1501009988223344'), findsOneWidget); // carried over, and editable
    expect(t.widget<TextField>(find.byType(TextField).at(1)).enabled, isNot(false));

    await t.enterText(find.byType(TextField).at(0), 'dhan'); // the branch, typed
    await _wait(t);
    await _tap(t, 'Dhanmondi');
    await t.enterText(find.byType(TextField).at(2), 'Arshad Karim');
    await _wait(t);

    await _tap(t, 'Add note');
    await t.enterText(find.byType(TextField).last, 'School fees');
    await _tap(t, 'Save note');
    expect(find.text('School fees'), findsOneWidget);

    await _tap(t, 'Save beneficiary');
    expect(find.text('Save as beneficiary'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'Arshad');
    await t.pump();
    await t.tap(find.byType(Switch));
    await _tap(t, 'Save beneficiary');
    expect(find.text('Arshad ★'), findsOneWidget);

    await _tap(t, 'Continue');
    expect(find.text('SEND BY'), findsOneWidget);
    expect(find.text('School fees'), findsOneWidget); // the note carried over
    await _tap(t, 'Add 10,000 taka');
    await _tap(t, 'Choose the account to send from');
    await _tap(t, 'Smart Savers ••4135');
    await _tap(t, 'Review');
    expect(find.text('Will be saved as'), findsOneWidget);

    await _verify(t);
    expect(find.text('Saved as Arshad'), findsOneWidget);
    final b = frostBenes.find(BeneKind.otherBank, '1501009988223344');
    expect(b?.nickname, 'Arshad');
    expect(b?.fav, isTrue);
    expect(b?.inst?.name, 'Dhaka Bank');
  });
}
