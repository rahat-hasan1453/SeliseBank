import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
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

Future<void> _pump(WidgetTester t) async {
  t.view.physicalSize = const Size(402, 874);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: const FrostTransferPage(title: 'Other banks', mode: FrostTransferMode.otherBank),
    ),
  );
  await _wait(t);
}

Future<void> _send(WidgetTester t) async {
  await _tap(t, 'Add 10,000 taka');
  await _tap(t, 'Choose the account to send from');
  await _tap(t, 'Smart Savers ••4135');
  await _tap(t, 'Review');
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
  testWidgets('Other banks: Manage opens Beneficiaries on the Other banks tab', (t) async {
    await _pump(t);
    await _tap(t, 'Next working day · BEFTN');
    await t.ensureVisible(find.text('Manage'));
    await t.tap(find.text('Manage'));
    await _wait(t, 600);
    expect(find.text('Beneficiaries'), findsWidgets);
    expect(t.widget<PNFrostSegment>(find.byType(PNFrostSegment)).index, 1); // Other banks
  });

  testWidgets('Other banks: method, a saved beneficiary, amount, review, verify', (t) async {
    await _pump(t);
    expect(find.text('How should it go?'), findsOneWidget);
    await _tap(t, 'Next working day · BEFTN');

    expect(find.text('Whom are you sending to?'), findsOneWidget);
    expect(find.textContaining('City Bank'), findsOneWidget); // other-bank people: the saved beneficiaries
    await _tap(t, 'Sarah Thompson');

    await _tap(t, 'Add 10,000 taka');
    await _tap(t, 'Choose the account to send from');
    await _tap(t, 'Smart Savers ••4135');
    await _tap(t, 'Review');
    expect(find.text('Next working day · BEFTN'), findsOneWidget); // the method chosen first
  });

  testWidgets('Other banks: a new number picks its bank, then the details', (t) async {
    await _pump(t);
    await _tap(t, 'Instant · NPSB');
    await t.enterText(find.byType(TextField), '1501009988223344');
    await _wait(t);
    expect(find.text('1501 0099 8822 3344'), findsOneWidget); // 16 digits fit here
    await _tap(t, 'Add as a new beneficiary');

    // the same "Which bank?" page as Beneficiaries, then one step of details
    expect(find.text('Which bank?'), findsOneWidget);
    await _tap(t, 'Dhaka Bank');
    expect(find.text('Their account details'), findsOneWidget);
    expect(find.text('Scan QR'), findsOneWidget);
    expect(find.text('Scan cheque'), findsOneWidget);
    expect(find.text('1501009988223344'), findsOneWidget);
    await t.enterText(find.byType(TextField).at(0), 'dhan'); // the branch, typed
    await _wait(t);
    await _tap(t, 'Dhanmondi');
    await t.enterText(find.byType(TextField).last, 'Arshad Karim');
    await _wait(t);
    await _tap(t, 'Add and continue');
    await _send(t);
  });

  testWidgets('Other banks: Scan cheque fills the number, bank and branch', (t) async {
    await _pump(t);
    await _tap(t, 'Instant · NPSB');
    await t.enterText(find.byType(TextField), '8876543210');
    await _wait(t);
    await _tap(t, 'Add as a new beneficiary');
    await _tap(t, 'BRAC Bank');
    await _tap(t, 'Scan cheque');
    expect(find.text('1501009988223344'), findsOneWidget);
    expect(find.text('Dhaka Bank'), findsWidgets); // the bank row and the trail
  });
}
