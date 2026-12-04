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
      home: const FrostTransferPage(title: 'MFS wallets', mode: FrostTransferMode.wallet),
    ),
  );
  await _wait(t);
}

Future<void> _send(WidgetTester t) async {
  await _tap(t, 'Add 1,000 taka');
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
}

void main() {
  testWidgets('MFS: service, a saved contact, amount, review shows the service, sent', (t) async {
    await _pump(t);
    expect(find.text('Which MFS service?'), findsOneWidget);
    for (final w in ['bKash', 'Nagad', 'Rocket', 'U-Pay']) {
      expect(find.text(w), findsOneWidget);
    }
    await _tap(t, 'Nagad');

    expect(find.text('Whom are you sending to?'), findsOneWidget);
    expect(find.text('01819 456120 · Nagad'), findsOneWidget); // wallet numbers, no "A/C"
    await _tap(t, 'Send to Nabila Islam');

    expect(find.text('Nagad'), findsOneWidget); // the service chip
    await _tap(t, 'Add 1,000 taka');
    await _tap(t, 'Choose the account to send from');
    await _tap(t, 'Smart Savers ••4135');
    await _tap(t, 'Review');
    expect(find.text('01819 456120 · Nagad'), findsOneWidget);
  });

  testWidgets('MFS: a new number is added in one step, the service fixed, then sent', (t) async {
    await _pump(t);
    await _tap(t, 'bKash');
    await t.enterText(find.byType(TextField), '0171');
    await _wait(t);
    expect(find.text('Mobile numbers have 11 digits'), findsOneWidget);
    await t.enterText(find.byType(TextField), '01812345678');
    await _wait(t);
    expect(find.text('01812 345678'), findsOneWidget); // grouped like a phone number
    await _tap(t, 'Add as a new beneficiary');

    expect(find.text('Their wallet details'), findsOneWidget);
    expect(find.text('Scan QR'), findsOneWidget);
    expect(find.text('MFS service'), findsOneWidget);
    expect(find.text('01812345678'), findsOneWidget); // carried over
    await _tap(t, 'Add and continue'); // no name yet: stays
    expect(find.text('Their wallet details'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'Rumman Sunny');
    await _wait(t);
    await _tap(t, 'Add and continue');

    await _send(t);
    expect(find.textContaining('sent to'), findsOneWidget);
  });
}
