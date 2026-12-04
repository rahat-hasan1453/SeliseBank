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
    MaterialApp(theme: PNTheme.dark(), home: const FrostTransferPage(title: 'NCC Bank accounts')),
  );
  await _wait(t);
}

void main() {
  testWidgets('NCC Bank accounts: a new beneficiary (bank filled in), amount, schedule, review, verify, save', (t) async {
    await _pump(t);
    await t.enterText(find.byType(TextField), '29012230004410'); // not saved
    await _wait(t);
    expect(find.textContaining('as a new beneficiary?'), findsOneWidget);
    expect(find.text('RECENT'), findsNothing); // only the result while searching
    expect(find.text('SAVED BENEFICIARIES'), findsNothing);
    await _tap(t, 'Add as a new beneficiary');

    // their details: the bank is ours and fixed, the typed number carried over
    expect(find.text('NCC Bank'), findsOneWidget);
    expect(find.text('Tap to change bank'), findsNothing);
    expect(find.text('29012230004410'), findsOneWidget);
    await _tap(t, 'Add and continue'); // no name yet: stays
    expect(find.text('Their account details'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'Rafi Hasan');
    await _wait(t);
    await _tap(t, 'Add and continue');

    await _tap(t, 'Add 10,000 taka');
    await _tap(t, 'Choose the account to send from');
    await _tap(t, 'Smart Savers ••4135');
    await _tap(t, 'Schedule transfer');
    await _tap(t, 'Start from');
    await t.tap(find.text('OK'));
    await _wait(t);
    await _tap(t, 'End on');
    await t.tap(find.text('OK'));
    await _wait(t);
    await _tap(t, 'Save schedule');
    expect(find.textContaining('Monthly, '), findsOneWidget);

    await _tap(t, 'Review');
    expect(find.text('Schedule'), findsOneWidget);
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
    expect(find.text('Save Rafi as a beneficiary'), findsOneWidget); // not saved yet: offered
  });

  testWidgets('typing a number: grouped in fours with the length hint, no suggestions', (t) async {
    await _pump(t);
    await t.enterText(find.byType(TextField), '2901223');
    await _wait(t);
    expect(find.text('2901 223'), findsOneWidget);
    expect(find.text('7/14'), findsOneWidget);
    expect(find.text('Rafi Hasan'), findsNothing); // only the supporting text
  });

  testWidgets('no match: Add opens only for a whole, valid number', (t) async {
    await _pump(t);
    PNPressable add() => t.widget<PNPressable>(find.ancestor(of: find.text('Add'), matching: find.byType(PNPressable)).first);
    await t.enterText(find.byType(TextField), 'Arshad');
    await _wait(t);
    expect(find.text('RESULTS'), findsNothing);
    expect(add().onTap, isNull); // a name can't be added
    await t.enterText(find.byType(TextField), '987654321');
    await _wait(t);
    expect(add().onTap, isNull); // too short
    await t.enterText(find.byType(TextField), '9876543210');
    await _wait(t);
    expect(add().onTap, isNotNull);
    await _tap(t, 'Add as a new beneficiary');
    expect(find.text('Their account details'), findsOneWidget);
  });

  testWidgets('a saved name still shows its match, no add', (t) async {
    await _pump(t);
    await t.enterText(find.byType(TextField), 'Sonia');
    await _wait(t);
    expect(find.text('RESULTS'), findsOneWidget);
    expect(find.textContaining('as a new beneficiary?'), findsNothing);
  });
}
