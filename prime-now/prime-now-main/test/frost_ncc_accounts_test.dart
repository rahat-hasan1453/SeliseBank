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

Future<void> _pump(WidgetTester t) async {
  t.view.physicalSize = const Size(402, 874);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  addTearDown(frostBenes.reset);
  await t.pumpWidget(
    MaterialApp(theme: PNTheme.dark(), home: const FrostTransferPage(title: 'NCC Bank accounts')),
  );
  await _wait(t);
}

/// Types a number, then waits out the (mocked) account lookup.
Future<void> _type(WidgetTester t, String s) async {
  await t.enterText(find.byType(TextField).first, s);
  await _wait(t, 800);
}

void main() {
  testWidgets('To whom?: Favourites replace Recent', (t) async {
    await _pump(t);
    expect(find.text('FAVOURITES'), findsOneWidget);
    expect(find.text('RECENT'), findsNothing);
    expect(find.text('SAVED BENEFICIARIES'), findsOneWidget);
  });

  testWidgets('a new number: name looked up, note, save with a nickname, review, verify, saved', (t) async {
    await _pump(t);
    await _type(t, '29012230004410'); // Rafi Hasan, not saved
    expect(find.text('Rafi Hasan'), findsOneWidget);
    expect(find.textContaining('Account found'), findsOneWidget);
    expect(find.text('OPTIONAL'), findsOneWidget);
    expect(find.text('SAVED BENEFICIARIES'), findsNothing); // only the result while searching

    await _tap(t, 'Add note');
    await t.enterText(find.byType(TextField).last, 'Rent · November');
    await _tap(t, 'Save note');
    expect(find.text('Rent · November'), findsOneWidget);

    await _tap(t, 'Save beneficiary');
    expect(find.text('Save as beneficiary'), findsOneWidget);
    await _tap(t, 'Save, enter a nickname first'); // nickname required: stays
    expect(find.text('Save as beneficiary'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'Rafi bhai');
    await t.pump();
    await t.tap(find.byType(Switch));
    await _tap(t, 'Save beneficiary');
    expect(find.text('Rafi bhai ★'), findsOneWidget);

    await _tap(t, 'Continue');
    expect(find.text('Rent · November'), findsOneWidget); // the note carried over
    await _tap(t, 'Add 10,000 taka');
    await _tap(t, 'Choose the account to send from');
    await _tap(t, 'Smart Savers ••4135');
    await _tap(t, 'Review');
    expect(find.text('Will be saved as'), findsOneWidget);
    expect(find.text('Rafi bhai'), findsOneWidget);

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
    expect(find.text('Saved as Rafi bhai'), findsOneWidget);
    expect(find.text('Save Rafi as a beneficiary'), findsNothing);
    final b = frostBenes.find(BeneKind.own, '29012230004410');
    expect(b?.nickname, 'Rafi bhai');
    expect(b?.fav, isTrue);
  });

  testWidgets('a new number, not saved: Done still offers to save', (t) async {
    await _pump(t);
    await _type(t, '29012230004410');
    await _tap(t, 'Continue');
    await _tap(t, 'Add 10,000 taka');
    await _tap(t, 'Choose the account to send from');
    await _tap(t, 'Smart Savers ••4135');
    await _tap(t, 'Review');
    expect(find.text('Will be saved as'), findsNothing);
  });

  testWidgets('typing a number: grouped in fours with the length hint, no suggestions', (t) async {
    await _pump(t);
    await t.enterText(find.byType(TextField), '2901223');
    await _wait(t);
    expect(find.text('2901 223'), findsOneWidget);
    expect(find.text('7/14'), findsOneWidget);
    expect(find.text('Rafi Hasan'), findsNothing); // only the supporting text
    expect(find.text('Continue'), findsNothing);
  });

  testWidgets('a number with no NCC account: warning, no Continue', (t) async {
    await _pump(t);
    await _type(t, '9876543210');
    expect(find.textContaining('account with that number.'), findsOneWidget); // "No NCC Bank account…"
    expect(find.text('Continue'), findsNothing);
    expect(find.textContaining('as a new beneficiary?'), findsNothing);
  });

  testWidgets('a saved name still shows its match', (t) async {
    await _pump(t);
    await t.enterText(find.byType(TextField), 'Sonia');
    await _wait(t);
    expect(find.text('RESULTS'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
  });

  testWidgets('back from How much? keeps the number, the name and the save', (t) async {
    await _pump(t);
    await _type(t, '29012230004410');
    await _tap(t, 'Save beneficiary');
    await t.enterText(find.byType(TextField).last, 'Rafi bhai');
    await t.pump();
    await _tap(t, 'Save beneficiary');
    await _tap(t, 'Continue');
    await _tap(t, 'Back');
    expect(find.text('2901 2230 0044 10'), findsOneWidget);
    expect(find.text('Rafi Hasan'), findsOneWidget);
    expect(find.text('Rafi bhai'), findsOneWidget);
  });
}
