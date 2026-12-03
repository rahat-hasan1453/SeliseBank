import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/onboarding/fuse_journey.dart';

Future<void> _pump(WidgetTester t, {VoidCallback? onDone, VoidCallback? onExit}) async {
  t.view.physicalSize = const Size(402, 874);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(skin: PNSkin.blue),
      home: FuseJourney(onDone: onDone ?? () {}, onExit: onExit ?? () {}),
    ),
  );
  await t.pump();
}

Future<void> _wait(WidgetTester t, [int ms = 600]) async {
  await t.pump();
  await t.pump(Duration(milliseconds: ms));
}

Future<void> _tap(WidgetTester t, String label) async {
  // buttons by their text (a disabled one has no label to find); the arrow by its label
  final text = find.text(label);
  await t.tap(text.evaluate().isNotEmpty ? text.last : find.bySemanticsLabel(label).last, warnIfMissed: false);
  await _wait(t);
}

Future<void> _type(WidgetTester t, String text, {int field = 0}) async {
  await t.enterText(find.byType(TextField).at(field), text);
  await _wait(t, 50);
}

void main() {
  testWidgets('Close on the first step leaves the journey', (t) async {
    var left = false;
    await _pump(t, onExit: () => left = true);
    await t.tap(find.bySemanticsLabel('Close'));
    expect(left, isTrue);
  });

  testWidgets('sign-up and the six steps, then straight to Home (no card step)', (t) async {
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

    // the finished steps collapse into rows with their answers
    expect(find.text('Mariah'), findsOneWidget);
    expect(find.text('··5678'), findsOneWidget);
    expect(find.text('Enter the code'), findsOneWidget);
    await _type(t, '123456'); // the 6th digit moves on by itself
    await _wait(t);

    expect(find.text('Create your login'), findsOneWidget);
    await _type(t, 'mariah90');
    await _type(t, 'short', field: 1); // weak password: stays
    await _tap(t, 'Create login');
    expect(find.text('Create your login'), findsOneWidget);
    await _type(t, 'mariah2026', field: 1);
    await _tap(t, 'Create login');

    expect(find.text('Turn on Face ID'), findsWidgets);
    await _tap(t, 'Skip for now');

    expect(find.text('Let’s open your account, Mariah'), findsOneWidget);
    await _tap(t, 'Start now');

    expect(find.text('Stay compliant with us'), findsOneWidget);
    await _tap(t, 'Yes, all true');

    expect(find.text('Scan your NID'), findsOneWidget);
    await _tap(t, 'Scan front side');
    expect(find.text('Front side'), findsOneWidget);
    await _tap(t, 'Capture');
    await _tap(t, 'Scan back side');
    expect(find.text('Back side'), findsOneWidget);
    await _tap(t, 'Capture');
    await _tap(t, 'Continue');

    expect(find.text('Does this look right?'), findsOneWidget);
    await _tap(t, 'Yes, continue');

    await _tap(t, 'I am ready');
    await t.pump(const Duration(milliseconds: 4000));
    expect(find.text('Done. It’s you.'), findsOneWidget);
    await _tap(t, 'Continue');

    expect(find.text('Checking your number'), findsOneWidget);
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
    await _tap(t, 'Add another nominee');
    expect(find.text('50%'), findsNWidgets(2));
    await _tap(t, 'Continue');

    expect(find.text('Congratulations,'), findsOneWidget);
    expect(find.text('Mariah!'), findsOneWidget);
    expect(t.getCenter(find.text('Mariah!')).dx, closeTo(201, 1)); // centred on the 402-wide screen
    expect(find.bySemanticsLabel('Previous step'), findsNothing); // the account exists: no way back
    expect(find.textContaining('card'), findsNothing);
    await _tap(t, 'Go to Home');
    expect(home, isTrue);
  });

  testWidgets('Previous step goes back one; Close leaves from any step', (t) async {
    var left = false;
    await _pump(t, onExit: () => left = true);
    expect(find.bySemanticsLabel('Previous step'), findsNothing); // first step: Close only
    await _type(t, 'Mariah');
    await _tap(t, 'Next');
    expect(find.text('Your mobile number'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Previous step'));
    await _wait(t);
    expect(find.text('What should we call you?'), findsOneWidget);
    await _tap(t, 'Next');
    await t.tap(find.bySemanticsLabel('Close'));
    expect(left, isTrue);
  });

  testWidgets('a finished step settles into its row without jumping up first', (t) async {
    await _pump(t);
    await _type(t, 'Mariah');
    await t.tap(find.bySemanticsLabel('Next').last);
    final ys = <double>[];
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 16));
      final row = find.text('Mariah');
      if (row.evaluate().isNotEmpty) ys.add(t.getTopLeft(row.last).dy);
    }
    await t.pump(const Duration(milliseconds: 600));
    final settled = t.getTopLeft(find.text('Mariah').last).dy;
    expect(ys, isNotEmpty);
    for (final y in ys) {
      expect(y, greaterThanOrEqualTo(settled - 2)); // never above where it ends up
    }
  });

  testWidgets('a finished row takes you back to that step', (t) async {
    await _pump(t);
    await _type(t, 'Mariah');
    await _tap(t, 'Next');
    await t.tap(find.text('Mariah'));
    await _wait(t);
    expect(find.text('What should we call you?'), findsOneWidget);
  });
}
