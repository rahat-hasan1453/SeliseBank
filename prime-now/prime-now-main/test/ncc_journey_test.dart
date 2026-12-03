import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/onboarding/ncc_journey.dart';

Future<void> _pump(WidgetTester t, {VoidCallback? onDone, VoidCallback? onExit}) async {
  t.view.physicalSize = const Size(402, 874);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(skin: PNSkin.blue),
      home: NccJourney(onDone: onDone ?? () {}, onExit: onExit ?? () {}),
    ),
  );
  await t.pump();
}

// The page change fades; the CTA's gradient keeps moving, so no pumpAndSettle.
Future<void> _wait(WidgetTester t, [int ms = 600]) async {
  await t.pump();
  await t.pump(Duration(milliseconds: ms));
}

Future<void> _tap(WidgetTester t, String text) async {
  await t.tap(find.text(text).last);
  await _wait(t);
}

Future<void> _type(WidgetTester t, String text, {int field = 0}) async {
  await t.enterText(find.byType(TextField).at(field), text);
  await _wait(t, 50);
}

void main() {
  test('password needs 8 characters, a letter and a number', () {
    expect(passwordOk('mariah2026'), isTrue);
    expect(passwordOk('mariah'), isFalse);
    expect(passwordOk('abcdefgh'), isFalse);
    expect(passwordOk('12345678'), isFalse);
  });

  test('nominee shares add up to 100', () {
    expect(nomineeShares(1), [100]);
    expect(nomineeShares(2), [50, 50]);
    expect(nomineeShares(3), [34, 33, 33]);
  });

  testWidgets('Back on the first page leaves the journey', (t) async {
    var left = false;
    await _pump(t, onExit: () => left = true);
    await t.tap(find.bySemanticsLabel('Close'));
    expect(left, isTrue);
  });

  testWidgets('sign-up, the six steps and the card, then Home', (t) async {
    var home = false;
    await _pump(t, onDone: () => home = true);

    expect(find.text('What should we call you?'), findsOneWidget);
    await _tap(t, 'Next'); // nothing typed: stays
    expect(find.text('What should we call you?'), findsOneWidget);
    await _type(t, 'Mariah');
    await _tap(t, 'Next');

    await _type(t, '0123'); // not a mobile number
    await _tap(t, 'Next');
    expect(find.text('Your mobile number'), findsOneWidget);
    await _type(t, '1712345678');
    await _tap(t, 'Next');

    expect(find.text('Enter the 6-digit code sent to +880 1712345678.'), findsOneWidget);
    await _type(t, '123456');
    await _tap(t, 'Verify');

    await _type(t, 'mariah90');
    await _type(t, 'short', field: 1); // weak password: stays
    await _tap(t, 'Continue');
    expect(find.text('Create your login'), findsOneWidget);
    await _type(t, 'mariah2026', field: 1);
    await _tap(t, 'Continue');

    expect(find.text('Turn on Face ID'), findsWidgets);
    await _tap(t, 'Skip for now');

    expect(find.text('Let’s open your account, Mariah'), findsOneWidget);
    await _tap(t, 'Start now');

    expect(find.text('Stay compliant with us'), findsOneWidget);
    await _tap(t, 'Yes, all true');

    await _tap(t, 'Continue'); // no NID yet: stays
    expect(find.text('Scan your NID'), findsOneWidget);
    await _tap(t, 'Front side');
    await _tap(t, 'Back side');
    await _tap(t, 'Continue');

    expect(find.text('Mariah'), findsWidgets); // read from the NID, and on the Name chip
    await _tap(t, 'Yes, continue');

    await _tap(t, 'I am ready');
    await t.pump(const Duration(milliseconds: 4000));
    expect(find.text('Done. It’s you.'), findsOneWidget);
    await _tap(t, 'Continue');

    expect(find.text('Almost there'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1300));
    expect(find.text('Your number is on file'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1300));
    await _wait(t);

    expect(find.text('A few more details'), findsOneWidget);
    await _tap(t, 'Continue');

    await _tap(t, 'Continue'); // no nominee yet: stays
    expect(find.text('Who will be your nominee?'), findsOneWidget);
    await _tap(t, 'Add nominee');
    expect(find.text('100%'), findsOneWidget);
    await _tap(t, 'Add nominee');
    expect(find.text('50%'), findsNWidgets(2));
    expect(find.text('Add nominee'), findsNothing);
    await _tap(t, 'Continue');

    expect(find.text('Congratulations, Mariah!'), findsOneWidget);
    await _tap(t, 'Set up my card');

    expect(find.text('MARIAH'), findsOneWidget); // the name on the card, from sign-up
    await _tap(t, 'Request my card');

    expect(find.text('Your card is on its way'), findsOneWidget);
    await _tap(t, 'Go to Home');
    expect(home, isTrue);
  });
}
