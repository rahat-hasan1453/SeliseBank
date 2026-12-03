import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/transfer/frost/frost_transfer_page.dart';

Future<void> _wait(WidgetTester t, [int ms = 500]) async {
  await t.pump();
  await t.pump(Duration(milliseconds: ms));
}

/// Buttons by their label; the label carries the button's text after it, so match the start.
Future<void> _tap(WidgetTester t, String label) async {
  final f = find.bySemanticsLabel(RegExp('^${RegExp.escape(label)}'));
  await t.tap(f.evaluate().isNotEmpty ? f.last : find.text(label).last, warnIfMissed: false);
  await _wait(t);
}

void main() {
  testWidgets('Own accounts: to which account, how much (send from, schedule), review, verify, done', (t) async {
    t.view.physicalSize = const Size(402, 874);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: const FrostTransferPage(title: 'Own accounts', mode: FrostTransferMode.ownAccounts),
      ),
    );
    await _wait(t);

    expect(find.text('To which account?'), findsOneWidget);
    expect(find.text('ACCOUNTS'), findsOneWidget);
    expect(find.text('CARDS'), findsOneWidget);
    await t.tap(find.textContaining('Kotipoti').first);
    await _wait(t);

    // How much: the account it goes to can't also be the one it leaves from
    await _tap(t, 'Add 10,000 taka');
    expect(find.text('Ten thousand taka only'), findsOneWidget);
    await _tap(t, 'Choose the account to send from');
    await t.tap(find.bySemanticsLabel(RegExp('Kotipoti ••8056')).last, warnIfMissed: false);
    await _wait(t);
    expect(find.text('Send from'), findsWidgets); // greyed out: the sheet stays open
    await _tap(t, 'Smart Savers ••4135');
    expect(find.text('Smart Savers ••4135'), findsOneWidget);

    await _tap(t, 'Schedule transfer');
    await _tap(t, 'Start from');
    await t.tap(find.text('OK'));
    await _wait(t);
    await _tap(t, 'End on');
    await t.tap(find.text('OK'));
    await _wait(t);
    await _tap(t, 'Save schedule');
    expect(find.textContaining('Monthly, '), findsOneWidget); // the chip shows it

    await _tap(t, 'Review');
    expect(find.text('Schedule'), findsOneWidget);
    expect(find.textContaining('Monthly, '), findsOneWidget);
    expect(find.text('৳10,100'), findsOneWidget); // total with the 1% fee

    await _tap(t, 'Confirm & verify');
    for (var i = 0; i < 50; i++) {
      await t.pump(const Duration(milliseconds: 100)); // the code fills in and verifies
    }
    final g = await t.startGesture(t.getCenter(find.bySemanticsLabel('Hold to send').first));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await g.up();
    await _wait(t, 800);
    expect(find.textContaining('sent to'), findsOneWidget);
  });
}
