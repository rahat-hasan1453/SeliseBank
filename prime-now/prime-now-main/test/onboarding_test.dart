import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/app.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/bills/otp_sheet.dart';
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/dashboard/data/home_data_state.dart' as dash;
import 'package:prime_now/features/dashboard/widgets/dashboard_top.dart';
import 'package:prime_now/features/dashboard/overlays/widget_sheets.dart' show GlassCircleButton;
import 'package:prime_now/features/onboarding/onboarding_data.dart';
import 'package:prime_now/features/onboarding/onboarding_flow.dart';
import 'package:prime_now/features/transfer/flow_ui.dart';
import 'package:prime_now/features/transfer/transfer_keypad.dart';
import 'package:prime_now/brand/brand_config.dart';

final _today = DateTime(2026, 10, 15);

Onboarding _flow() => Onboarding(clock: () => _today);

Future<void> _pump(WidgetTester t, Onboarding f) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: OnboardingFlow(flow: f)));
  await _settle(t);
}

Future<void> _settle(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _all(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _control(String label) => _all(label).last;
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));

/// Home's dashed card slot, where it sits (no scrolling: it's at the top).
Future<void> _orderSlot(WidgetTester t) async {
  await t.tap(find.text('Get your free debit card'));
  await _settle(t);
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

/// Types into the docked field and taps its button.
Future<void> _answer(WidgetTester t, String text, {String button = 'Continue'}) async {
  await t.enterText(find.byKey(const ValueKey('ob-field')).last, text);
  await t.pump();
  await _tap(t, _control(button));
}

Future<void> _code(WidgetTester t) async {
  expect(find.byType(OtpSheet), findsOneWidget);
  await t.showKeyboard(find.byKey(const ValueKey('otp-field')));
  t.testTextInput.updateEditingValue(const TextEditingValue(text: '123456'));
  await _settle(t);
}

Future<void> _pin(WidgetTester t, String digits) async {
  for (final d in digits.split('')) {
    await t.tap(_control(d));
    await t.pump();
  }
  await _settle(t, 6);
}

/// Into a sheet's field (the nominee and address sheets).
Future<void> _sheetType(WidgetTester t, String text) async {
  await t.enterText(find.byType(TextField).last, text);
  await t.pump();
}

/// Signed up as Mariah, on Home at stage 0.
Onboarding _signedUp() => _flow()
  ..callName = 'Mariah'
  ..phone = '01712290902'
  ..username = 'mariah90'
  ..pin = '135790'
  ..screen = ObScreen.home;

/// Opening, past the compliance step, on the NID camera with [p] picked.
Future<void> _scan(WidgetTester t, Persona p) async {
  await _tap(t, _control('Scan the front'));
  await _tap(t, _control('Choose a photo'));
  await _tap(t, _startsWith(p == Persona.existing ? 'Mariah Khatun' : 'Rafiq Uddin'));
  await _settle(t, 30); // front, then back, snap by themselves
  expect(find.text('Is this you?'), findsOneWidget);
}

Future<void> _faceCheck(WidgetTester t) async {
  await _tap(t, _control('I’m ready'));
  // Four prompts and the match, about 4.5s; a toast after it is still up.
  await _settle(t, 50);
}

/// Adds a nominee through the sheet; a [dob] under 18 asks for a guardian.
Future<void> _addNominee(WidgetTester t, String name, String relation, String dob, {bool minor = false}) async {
  await _sheetType(t, name);
  await _tap(t, _control('Continue'));
  await _tap(t, _startsWith(relation));
  await _sheetType(t, dob);
  await _tap(t, _control('Continue'));
  await _sheetType(t, minor ? '20152692500012345' : '1234567890');
  await _tap(t, _control('Continue'));
  await _tap(t, _control('Take a photo'));
  if (minor) {
    expect(find.textContaining('is under 18. Who’s their guardian?'), findsOneWidget);
    await _sheetType(t, 'Rahim Rahman');
    await _tap(t, _control('Continue'));
    await _tap(t, _startsWith('Father'));
    await _sheetType(t, '1987654321');
    await _tap(t, _control('Continue'));
  }
  await _tap(t, _control('Add nominee'));
}

void main() {
  group('rules', () {
    test('easy mPINs, mobile numbers and usernames', () {
      expect(easyPin('111111'), isTrue);
      expect(easyPin('123456'), isTrue);
      expect(easyPin('654321'), isTrue);
      expect(easyPin('135790'), isFalse);
      expect(validMobile('01712290902'), isTrue);
      expect(validMobile('01212290902'), isFalse);
      expect(validMobile('0171229090'), isFalse);
      expect(usernameSuggestions('Mariah'), ['mariah90', 'mariah.dhaka', 'mariah2026']);
      expect(usernameSuggestions('Ali'), ['ali.dhaka']); // ali90 and ali2026 are too short
      expect(validUsername('mariah90'), isTrue);
      expect(validUsername('short'), isFalse);
      expect(validCardName('MARIAH KHATUN'), isTrue);
      expect(validCardName('MARIAH-KHATUN'), isFalse);
    });

    test('dates of birth and who is under 18', () {
      expect(parseDob('14062015', _today), DateTime(2015, 6, 14));
      expect(parseDob('31022000', _today), isNull);
      expect(parseDob('01012030', _today), isNull);
      expect(isMinor(DateTime(2015, 6, 14), _today), isTrue);
      expect(isMinor(DateTime(2008, 10, 15), _today), isFalse); // 18 today
      expect(isMinor(DateTime(2008, 10, 16), _today), isTrue);
    });

    test('shares split equally to 100 and move in 5% steps', () {
      final f = _flow();
      Nominee n(String name) => Nominee(name: name, relation: 'Sister', dob: DateTime(1990), idNumber: '1234567890');
      f.addNominee(n('A'));
      expect(f.nominees.single.share, 100);
      f.addNominee(n('B'));
      f.addNominee(n('C'));
      expect([for (final x in f.nominees) x.share], [34, 33, 33]);
      expect(totalShare(f.nominees), 100);
      f.nudgeShare(0, 5);
      expect(totalShare(f.nominees), 105);
      f.nudgeShare(1, -100);
      expect(f.nominees[1].share, 5); // never under 5
      f.splitEqually();
      expect(totalShare(f.nominees), 100);
    });
  });

  testWidgets('the app opens on Welcome; the current Home is behind onboarding: false', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const PrimeNowApp());
    await _settle(t);
    expect(find.text('Banking that moves with you.'), findsOneWidget);
    expect(find.byType(DashboardScreen), findsNothing);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(const PrimeNowApp(onboarding: false));
    await t.pump();
    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('sign-up: name, number, username, mPIN with misses, Face ID, then Home', (t) async {
    final f = _flow();
    await _pump(t, f);
    await _tap(t, _control('Get started'));
    expect(find.text('What should we call you?'), findsOneWidget);
    await _answer(t, 'Mariah');
    expect(find.text('Nice to meet you, Mariah. What’s your mobile number?'), findsOneWidget);
    await _answer(t, '01712290902', button: 'Send code');
    await _code(t);
    expect(find.text('Pick a username'), findsOneWidget);
    expect(find.text('+880 1712 290902'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);

    // A suggestion fills the field; it isn't committed until Continue.
    await _tap(t, _control('mariah.dhaka'));
    expect(find.text('Pick a username'), findsOneWidget);
    await _tap(t, _control('Continue'));
    expect(f.username, 'mariah.dhaka');

    // Easy ones are refused.
    expect(find.text('Set a 6-digit mPIN'), findsOneWidget);
    await _pin(t, '111111');
    expect(find.text('Too easy to guess. Try another.'), findsOneWidget);
    await _pin(t, '135790');
    expect(find.text('Enter it once more'), findsOneWidget);
    expect(_all('Set a different mPIN'), findsOneWidget);

    // Two misses count down; the third goes back to setting a new one.
    await _pin(t, '000000');
    expect(find.text('That doesn’t match. 2 tries left, or set a different mPIN.'), findsOneWidget);
    await _pin(t, '000000');
    expect(find.text('That doesn’t match. 1 try left, or set a different mPIN.'), findsOneWidget);
    await _pin(t, '000000');
    expect(find.text('Set a 6-digit mPIN'), findsOneWidget);
    expect(find.text('Let’s set a new one you’ll remember.'), findsOneWidget);

    await _pin(t, '246813');
    await _pin(t, '246813');
    expect(f.pin, '246813');
    expect(find.text('Log in with Face ID?'), findsOneWidget);
    expect(_startsWith('mPIN: ••••••'), findsOneWidget);
    await _tap(t, _control('Not now'));
    expect(f.faceId, isFalse);
    expect(find.textContaining('Hi Mariah!'), findsOneWidget);
    await _tap(t, _control('Go to Home'));
    expect(find.byType(DashboardScreen), findsOneWidget); // the real Home, before the account
    expect(_control('Open an account'), findsOneWidget);
  });

  testWidgets('existing customer: record fills the details, locked where it can’t change, then card', (t) async {
    final f = _signedUp();
    await _pump(t, f);
    await _tap(t, _control('Open an account'));
    expect(find.text('Six short steps · about 5 minutes · keep your NID card handy'), findsOneWidget);
    await _tap(t, _control('Let’s go'));
    expect(find.text('Step 1 of 6 · Quick compliance check'), findsOneWidget);
    await _tap(t, _control('None of these apply to me'));

    // The camera waits for a sample NID.
    await _tap(t, _control('Scan the front'));
    expect(find.text('Demo: tap the photos button to pick a sample NID'), findsOneWidget);
    await _tap(t, _control('Take photo'));
    expect(find.text('Demo: pick a sample NID first (photos button)'), findsOneWidget);
    await _tap(t, _control('Close camera'));
    await _settle(t, 30);
    await _scan(t, Persona.existing);
    expect(find.text('MARIAH KHATUN'), findsOneWidget);
    expect(_all('Scan again'), findsOneWidget);
    await _tap(t, _control('Yes, that’s me'));

    await _faceCheck(t);
    expect(find.text('Welcome back, Mariah. You already bank with us.'), findsOneWidget);
    expect(find.text('+880 17•• ••• 902'), findsOneWidget);
    await _tap(t, _control('Send the code'));
    await _code(t);

    // Everything comes from the record; parents and addresses are locked.
    expect(find.text('Is this still right?'), findsOneWidget);
    final locked = t.widgetList<PinnedCard>(find.byType(PinnedCard)).where((p) => p.locked).map((p) => p.label);
    expect(locked, ['Parents', 'Permanent address', 'Present address']);
    expect(t.widgetList<PinnedCard>(find.byType(PinnedCard)).every((p) => p.locked == (p.onEdit == null)), isTrue);
    expect(find.text('On record · tap to change'), findsNWidgets(2));

    // Marital status reopens with the recorded answer filled and tagged.
    await _tap(t, _startsWith('Marital status'));
    expect(find.text('Your record says Married. Change it if it’s different now.'), findsOneWidget);
    expect(_startsWith('Married, On record, selected'), findsOneWidget);
    await _tap(t, _startsWith('Married'));
    expect(find.text('Married · Rahim Rahman'), findsOneWidget);
    await _tap(t, _control('Looks right'));

    expect(find.text('Add your nominees'), findsOneWidget);
    await _tap(t, _startsWith('Add a nominee'));
    await _addNominee(t, 'Sumaiya Akter', 'Sister', '02031994');
    expect(find.text('Sumaiya gets 100%. Add another to share it, or tap to edit.'), findsOneWidget);
    await _tap(t, _control('Continue'));

    expect(find.textContaining('Congratulations,'), findsOneWidget);
    expect(find.text('Sumaiya 100%'), findsOneWidget);
    expect(f.stage, HomeStage.one);
    await _tap(t, _control('Go to Home'));

    await _orderSlot(t);
    expect(find.text('Pick your card'), findsOneWidget);
    expect(find.text('MARIAH KHATUN'), findsWidgets);
    await _tap(t, _startsWith('Black'));
    expect(find.text('Black · numberless Mastercard debit'), findsOneWidget);
    await _tap(t, _control('Continue'));
    expect(find.text('Where should we send it?'), findsOneWidget);
    await _tap(t, _startsWith('Where I live now'));
    await _tap(t, _startsWith('When the card arrives'));
    expect(find.text('Ready to order'), findsOneWidget);
    expect(find.text('Free'), findsOneWidget);
    final knob = find.descendant(of: find.byType(SlideToSend), matching: find.byType(GestureDetector)).first;
    await t.drag(knob, const Offset(400, 0));
    await _settle(t);
    expect(find.textContaining('on its way'), findsOneWidget);
    expect(find.textContaining('Activate it in the app when it arrives.'), findsOneWidget);
    expect(find.textContaining('the card number, expiry and CVV live safely in the app.'), findsOneWidget);
    await _tap(t, _control('Go to Home'));
    // Onboarding ends on the app's real Home.
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.textContaining('designed separately'), findsNothing);
    expect(f.stage, HomeStage.two);
    await _settle(t, 30);
  });

  testWidgets('new customer: US tax number, fix a detail, step 4 skipped, every detail asked', (t) async {
    final f = _signedUp();
    await _pump(t, f);
    await _tap(t, _control('Open an account'));
    await _tap(t, _control('Let’s go'));
    await _tap(t, _control('One or more apply to me'));
    expect(find.text('What’s your US tax number?'), findsOneWidget);
    await _answer(t, '1234');
    expect(find.text('What’s your US tax number?'), findsOneWidget); // 9 digits needed
    await _answer(t, '123456789');
    expect(f.usTaxNumber, '123456789');

    await _scan(t, Persona.fresh);
    expect(_all('Fix a detail'), findsOneWidget);
    await _tap(t, _control('Fix a detail'));
    await t.enterText(find.byKey(const ValueKey('fix-name')), 'Rafiq Uddin Ahmed');
    await _tap(t, _control('Save'));
    expect(find.text('RAFIQ UDDIN AHMED'), findsOneWidget);
    await _tap(t, _control('Yes, that’s me'));

    await _faceCheck(t);
    // No bank record: step 4 is marked done on the way past.
    expect(find.text('Your number is already verified, so step 4 is done'), findsOneWidget);
    expect(f.done, {0, 1, 2, 3});
    expect(find.text('Do you still live at your permanent address?'), findsOneWidget);
    expect(t.widgetList<PinnedCard>(find.byType(PinnedCard)).any((p) => p.locked), isFalse);
    expect(find.text('Charpara, Mymensingh Sadar, Mymensingh 2200'), findsOneWidget);

    // Somewhere else: the picker, level by level, with search.
    await _tap(t, _startsWith('No, I live somewhere else'));
    expect(find.text('Division · 1 of 6'), findsOneWidget);
    await _tap(t, _control('Mymensingh'));
    await _sheetType(t, 'mym');
    expect(_all('Jamalpur'), findsNothing);
    await _tap(t, _control('Mymensingh'));
    await _tap(t, _control('Mymensingh Sadar'));
    await _tap(t, _control('Kewatkhali · 2200'));
    // A chip goes back to its level.
    await _tap(t, _startsWith('Mymensingh Sadar, change'));
    expect(find.text('Upazila / Thana · 3 of 6'), findsOneWidget);
    await _tap(t, _control('Trishal'));
    await _tap(t, _control('Trishal · 1100'));
    await _sheetType(t, 'Station Road');
    await _tap(t, _control('Continue'));
    await _sheetType(t, 'House 7');
    await _tap(t, _control('Save address'));
    expect(find.text('House 7, Station Road, Trishal, Mymensingh 1100'), findsOneWidget);

    expect(find.text('Your marital status?'), findsOneWidget);
    await _tap(t, _startsWith('Married'));
    expect(find.text('Your spouse’s name?'), findsOneWidget);
    await _answer(t, 'Nusrat Jahan');
    expect(find.text('What do you do?'), findsOneWidget);
    await _tap(t, _startsWith('Student'));
    expect(find.text('All good?'), findsOneWidget);
    expect(find.text('Married · Nusrat Jahan'), findsOneWidget);
    await _tap(t, _control('Looks right'));
    expect(find.text('Add your nominees'), findsOneWidget);
    await _settle(t, 30);
  });

  testWidgets('leaving midway keeps everything; Resume returns to the step, Start over clears it', (t) async {
    final f = _signedUp();
    await _pump(t, f);
    await _tap(t, _control('Open an account'));
    await _tap(t, _control('Let’s go'));
    await _tap(t, _control('One or more apply to me'));
    await _answer(t, '123456789');
    expect(find.text('Now, your NID card'), findsOneWidget);

    await _tap(t, _control('Close'));
    expect(find.text('Saved. Pick up where you left off any time.'), findsOneWidget);
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.text('Next: Your NID · ~5 min left'), findsOneWidget); // our saved progress

    await _tap(t, _control('Resume'));
    expect(find.text('Now, your NID card'), findsOneWidget);
    expect(find.text('Step 2 of 6 · Your NID'), findsOneWidget);
    expect(f.usTaxNumber, '123456789');

    await _tap(t, _control('Close'));
    await _tap(t, _control('Start over'));
    expect(find.text('Start over?'), findsOneWidget);
    await _tap(t, _control('Cancel'));
    expect(find.text('Next: Your NID · ~5 min left'), findsOneWidget);
    await _tap(t, _control('Start over'));
    await _tap(t, _control('Start over'));
    expect(find.text('Six short steps · about 5 minutes · keep your NID card handy'), findsOneWidget);
    expect(f.done, isEmpty);
    expect(f.usTaxNumber, isEmpty);
    await _settle(t, 30);
  });

  testWidgets('a nominee under 18 needs a guardian; shares must total 100%', (t) async {
    final f = _signedUp()
      ..persona = Persona.existing
      ..nid = sampleNids[Persona.existing]
      ..done.addAll({0, 1, 2, 3, 4})
      ..step = 5
      ..sub = OpenSub.nominees
      ..screen = ObScreen.opening;
    await _pump(t, f);
    expect(_all('Continue'), findsNothing); // nothing to continue with yet

    await _tap(t, _startsWith('Add a nominee'));
    expect(find.text('Nominee 1'), findsOneWidget);
    await _addNominee(t, 'Ayaan Rahman', 'Son', '14062015', minor: true);
    expect(f.nominees.single.minor, isTrue);
    expect(f.nominees.single.idNumber, '20152692500012345');
    expect(find.text('Son · guardian Rahim · tap to edit'), findsOneWidget);

    // A second one shares it equally; the split has to come back to 100.
    await _tap(t, _startsWith('+ Add another nominee · 1 of 10'));
    expect(find.text('Nominee 2'), findsOneWidget);
    await _addNominee(t, 'Sumaiya Akter', 'Sister', '02031994');
    expect(find.text('50%'), findsNWidgets(2));
    expect(find.text('Total 100% ✓'), findsOneWidget);

    await _tap(t, _control('More for Ayaan Rahman'));
    expect(find.text('55%'), findsOneWidget);
    expect(find.text('Total 105% · needs to be 100%'), findsOneWidget);
    await _tap(t, _control('Continue'));
    expect(f.stage, HomeStage.zero); // disabled while it's off
    await _tap(t, _control('Less for Sumaiya Akter'));
    expect(find.text('Total 100% ✓'), findsOneWidget);
    await _tap(t, _control('More for Sumaiya Akter'));
    await _tap(t, _control('Share equally'));
    expect(find.text('Total 100% ✓'), findsOneWidget);
    await _tap(t, _control('Continue'));
    expect(f.stage, HomeStage.one);
    expect(find.text('Ayaan 50%, Sumaiya 50%'), findsOneWidget);
  });

  testWidgets('closing the nominee sheet midway adds no one; a new date of birth asks again', (t) async {
    final f = _signedUp()
      ..persona = Persona.existing
      ..nid = sampleNids[Persona.existing]
      ..step = 5
      ..sub = OpenSub.nominees
      ..screen = ObScreen.opening;
    await _pump(t, f);
    await _tap(t, _startsWith('Add a nominee'));
    await _sheetType(t, 'Ayaan Rahman');
    await _tap(t, _control('Continue'));
    await _tap(t, _startsWith('Son'));
    await _sheetType(t, '14062015');
    await _tap(t, _control('Continue'));
    expect(find.text('Under 18 · needs a guardian'), findsOneWidget);
    expect(find.text('Ayaan’s birth certificate number?'), findsOneWidget);
    await _tap(t, _startsWith('Date of birth'));
    await _sheetType(t, '14061995');
    await _tap(t, _control('Continue'));
    expect(find.text('Ayaan’s NID number?'), findsOneWidget);

    await t.tapAt(const Offset(195, 80)); // the scrim
    await _settle(t);
    expect(f.nominees, isEmpty);
    expect(find.text('Add your nominees'), findsOneWidget);
  });

  testWidgets('editing a nominee keeps their share; removing one resets the rest to equal', (t) async {
    final f = _signedUp()
      ..persona = Persona.existing
      ..nid = sampleNids[Persona.existing]
      ..step = 5
      ..sub = OpenSub.nominees
      ..screen = ObScreen.opening;
    Nominee n(String name, String rel, DateTime dob) =>
        Nominee(name: name, relation: rel, dob: dob, idNumber: '1234567890');
    f
      ..addNominee(n('Sumaiya Akter', 'Sister', DateTime(1994, 3, 2)))
      ..addNominee(n('Rahim Rahman', 'Spouse', DateTime(1988, 1, 5)))
      ..addNominee(n('Nasima Begum', 'Mother', DateTime(1962, 7, 9)));
    await _pump(t, f);
    expect(find.textContaining('Tap a nominee to edit or remove.'), findsOneWidget);
    await _tap(t, _control('More for Sumaiya Akter'));
    await _tap(t, _control('Less for Rahim Rahman'));
    expect([for (final x in f.nominees) x.share], [39, 28, 33]);

    // Edit: every detail pinned; change one; the share stays.
    await _tap(t, _control('Edit Sumaiya Akter'));
    expect(find.text('Nominee 1'), findsOneWidget);
    expect(find.text('Sumaiya’s details'), findsOneWidget);
    expect(find.text('Tap any detail to change it.'), findsOneWidget);
    await _tap(t, _startsWith('Relationship'));
    await _tap(t, _startsWith('Daughter'));
    await _tap(t, _control('Save changes'));
    expect(find.text('Sumaiya updated'), findsOneWidget);
    expect(f.nominees.first.relation, 'Daughter');
    expect(f.nominees.first.share, 39);
    await _settle(t, 30);

    // A date of birth under 18 brings in the guardian; back over 18 drops it.
    await _tap(t, _control('Edit Sumaiya Akter'));
    await _tap(t, _startsWith('Date of birth'));
    await _sheetType(t, '14062015');
    await _tap(t, _control('Continue'));
    expect(find.text('Sumaiya’s birth certificate number?'), findsOneWidget);
    await _sheetType(t, '20152692500012345');
    await _tap(t, _control('Continue'));
    expect(find.textContaining('is under 18. Who’s their guardian?'), findsOneWidget);
    await _tap(t, _startsWith('Date of birth'));
    await _sheetType(t, '02031994');
    await _tap(t, _control('Continue'));
    expect(find.text('Sumaiya’s NID number?'), findsOneWidget);
    await _sheetType(t, '1234567890');
    await _tap(t, _control('Continue'));
    expect(find.textContaining('guardian'), findsNothing);
    await _tap(t, _control('Save changes'));
    expect(f.nominees.first.minor, isFalse);
    await _settle(t, 30);

    // Remove: two left, so their shares go back to equal.
    await _tap(t, _control('Edit Rahim Rahman'));
    await _tap(t, _control('Remove nominee'));
    expect(find.text('Remove Rahim?'), findsOneWidget);
    expect(find.text('The other nominees’ shares will be reset to equal. You can change them after.'), findsOneWidget);
    await _tap(t, _control('Cancel'));
    expect(f.nominees, hasLength(3));
    await _tap(t, _control('Remove nominee'));
    await _tap(t, _control('Remove'));
    expect(find.text('Rahim removed. Shares reset to equal.'), findsOneWidget);
    expect([for (final x in f.nominees) x.share], [50, 50]);
    await _settle(t, 30);

    await _tap(t, _control('Edit Nasima Begum'));
    await _tap(t, _control('Remove nominee'));
    expect(find.text('You can add them again later.'), findsOneWidget);
    await _tap(t, _control('Remove'));
    expect(find.text('Nasima removed'), findsOneWidget);
    expect(f.nominees.single.share, 100);
    await _settle(t, 30);

    await _tap(t, _control('Edit Sumaiya Akter'));
    await _tap(t, _control('Remove nominee'));
    await _tap(t, _control('Remove'));
    expect(f.nominees, isEmpty);
    expect(find.text('Add your nominees'), findsOneWidget);
    await _settle(t, 30);
  });

  testWidgets('a failed face check offers Later and Try again; no gesture shows it', (t) async {
    final f = _signedUp()
      ..persona = Persona.existing
      ..nid = sampleNids[Persona.existing]
      ..done.addAll({0, 1})
      ..step = 2
      ..sub = OpenSub.facePrep
      ..screen = ObScreen.opening
      ..faceCheckFailures = 2;
    await _pump(t, f);
    await _tap(t, _control('I’m ready'));
    await _settle(t, 30);
    expect(find.text('We couldn’t see you clearly'), findsOneWidget);
    await _tap(t, _control('Later'));
    expect(find.text('A quick face check'), findsOneWidget);
    expect(f.done.contains(2), isFalse);

    await _tap(t, _control('I’m ready'));
    await _settle(t, 30);
    expect(find.text('We couldn’t see you clearly'), findsOneWidget);
    await _tap(t, _control('Try again'));
    await _settle(t, 50);
    expect(f.done.contains(2), isTrue);
    expect(find.textContaining('press and hold'), findsNothing);
    await _settle(t, 30);
  });

  testWidgets('press and hold the logo on the real Home opens the Demo sheet; restart from it', (t) async {
    final f = _signedUp()..stage = HomeStage.two;
    await _pump(t, f);
    expect(find.byType(DashboardScreen), findsOneWidget);
    final g = await t.startGesture(t.getCenter(find.bySemanticsLabel('${Brand.app}').first));
    await t.pump(const Duration(milliseconds: 800));
    await g.up();
    await _settle(t);
    expect(find.text('Who is this phone’s owner? Then replay from the Welcome screen.'), findsOneWidget);
    await _tap(t, _control('Restart onboarding instead'));
    expect(find.text('Banking that moves with you.'), findsOneWidget);
    expect(f.stage, HomeStage.zero);
    await _settle(t, 30);
  });

  testWidgets('Close everywhere; Back only between account-opening steps 2 to 6', (t) async {
    Finder glass(String label) => find.byWidgetPredicate((w) => w is GlassCircleButton && w.label == label);
    // Sign-up stacks its answers: the pinned cards are the way back.
    for (final step in SignStep.values) {
      final f = _signedUp()
        ..screen = ObScreen.signup
        ..signStep = step;
      await _pump(t, f);
      expect(glass('Close'), findsOneWidget, reason: '$step');
      expect(glass('Back'), findsNothing, reason: '$step');
    }
    final intro = _signedUp()..screen = ObScreen.intro;
    await _pump(t, intro);
    expect(glass('Close'), findsOneWidget);
    expect(glass('Back'), findsNothing);
    final opening = <(int, OpenSub)>[
      (0, OpenSub.compliance),
      (0, OpenSub.usTaxNumber),
      (1, OpenSub.nidPrep),
      (1, OpenSub.nidReview),
      (2, OpenSub.facePrep),
      (3, OpenSub.link),
      (4, OpenSub.present),
      (4, OpenSub.marital),
      (4, OpenSub.spouse),
      (4, OpenSub.occupation),
      (4, OpenSub.detailsReview),
      (5, OpenSub.nominees),
    ];
    for (final (step, sub) in opening) {
      final f = _signedUp()
        ..persona = Persona.existing
        ..nid = sampleNids[Persona.existing]
        ..father = 'Ruhul Amin'
        ..mother = 'Rahima Khatun'
        ..permanent = sampleNids[Persona.existing]!.permanent
        ..step = step
        ..sub = sub
        ..screen = ObScreen.opening;
      await _pump(t, f);
      expect(glass('Close'), findsOneWidget, reason: '$sub');
      expect(glass('Back'), step == 0 ? findsNothing : findsOneWidget, reason: '$sub');
    }
    for (final step in CardStep.values) {
      final f = _signedUp()
        ..nid = sampleNids[Persona.existing]
        ..stage = HomeStage.one
        ..delivery = Delivery.present
        ..activation = Activation.now;
      f
        ..orderCard()
        ..cardStep = step;
      await _pump(t, f);
      expect(glass('Close'), findsOneWidget, reason: '$step');
      expect(glass('Back'), findsNothing, reason: '$step');
      await _settle(t, 10);
    }
    for (final s in [ObScreen.hello, ObScreen.opened, ObScreen.cardDone, ObScreen.home]) {
      final f = _signedUp()
        ..nid = sampleNids[Persona.existing]
        ..stage = HomeStage.one
        ..screen = s;
      await _pump(t, f);
      expect(glass('Close'), findsNothing, reason: '$s');
      expect(glass('Back'), findsNothing, reason: '$s');
    }
  });

  testWidgets('Back goes to the previous step, finished; a new customer skips step 4', (t) async {
    Finder glass(String label) => find.byWidgetPredicate((w) => w is GlassCircleButton && w.label == label);
    final f = _signedUp()
      ..persona = Persona.fresh
      ..nid = sampleNids[Persona.fresh]
      ..usPerson = false
      ..done.addAll({0, 1, 2, 3})
      ..screen = ObScreen.opening;
    f.complete(2); // into step 5 (the details), past step 4
    await _pump(t, f);
    expect(find.text('Step 5 of 6 · A few more details'), findsOneWidget);
    await _tap(t, glass('Back'));
    expect(find.text('Step 3 of 6 · Face check'), findsOneWidget);
    expect(find.text('Face check done'), findsOneWidget);
    expect(_all('Redo'), findsOneWidget);
    await _tap(t, glass('Back'));
    expect(find.text('Is this you?'), findsOneWidget);
    expect(find.widgetWithText(PNButton, 'Continue'), findsOneWidget); // not "Yes, that's me" again
    expect(_all('Fix a detail'), findsOneWidget);
    await _tap(t, glass('Back'));
    expect(find.text('Compliance check done'), findsOneWidget);
    expect(_startsWith('US tax rules: None apply'), findsOneWidget);
    expect(glass('Back'), findsNothing);
    // Forward again through finished steps, without redoing them.
    await _tap(t, _control('Continue'));
    expect(find.text('Is this you?'), findsOneWidget);
    await _tap(t, _control('Continue'));
    expect(find.text('Face check done'), findsOneWidget);
    await _tap(t, _control('Continue'));
    expect(find.text('Do you still live at your permanent address?'), findsOneWidget);
    expect(f.done, {0, 1, 2, 3});
  });

  testWidgets('an existing customer’s Back from step 5 shows the linked account', (t) async {
    Finder glass(String label) => find.byWidgetPredicate((w) => w is GlassCircleButton && w.label == label);
    final f = _signedUp()
      ..persona = Persona.existing
      ..nid = sampleNids[Persona.existing]
      ..done.addAll({0, 1, 2, 3})
      ..screen = ObScreen.opening;
    f.complete(3);
    await _pump(t, f);
    await _tap(t, glass('Back'));
    expect(find.text('Your ${Brand.bank} account is linked'), findsOneWidget);
    expect(find.text('Verified with a code to this number'), findsOneWidget);
  });

  testWidgets('the real Home’s Profile is in the scanned NID’s name', (t) async {
    for (final (p, name) in [(Persona.existing, 'Mariah Khatun'), (Persona.fresh, 'Rafiq Uddin')]) {
      final f = _signedUp()
        ..persona = p
        ..nid = sampleNids[p]
        ..stage = HomeStage.two;
      await _pump(t, f);
      await _tap(t, _control('Profile'));
      // The Profile sheet (the Settings widget on Home shows the name too).
      expect(find.text(name), findsWidgets);
      if (p == Persona.fresh) expect(find.text('Mariah'), findsNothing);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('stage 1’s card slot opens the card order; then the card is on the way', (t) async {
    dash.HomeDataState data() => dash.HomeDataScope.maybeOf(t.element(find.byType(DashboardTopBar)))!;
    final f = _signedUp()
      ..persona = Persona.existing
      ..nid = sampleNids[Persona.existing]
      ..faceId = true
      ..stage = HomeStage.one;
    await _pump(t, f);
    expect(data().onboarding, dash.OnboardingStage.orderCard);
    await _orderSlot(t);
    expect(find.text('Pick your card'), findsOneWidget);
    await _tap(t, _control('Continue'));
    await _tap(t, _startsWith('Where I live now'));
    await _tap(t, _startsWith('Online, right away'));
    final knob = find.descendant(of: find.byType(SlideToSend), matching: find.byType(GestureDetector)).first;
    await t.drag(knob, const Offset(400, 0));
    await _settle(t);
    await _tap(t, _control('Go to Home'));
    // The first-time Home: Getting started reflects onboarding.
    final d = data();
    expect(d.onboarding, dash.OnboardingStage.none);
    expect(d.stage, dash.HomeStage.day1);
    expect(d.identityVerified, isTrue);
    expect(d.hasCard, isTrue);
    expect(d.faceIdOn, isTrue);
    await _settle(t, 30);
  });

  testWidgets('the Demo sheet shows Home at each stage', (t) async {
    dash.HomeDataState data() => dash.HomeDataScope.maybeOf(t.element(find.byType(DashboardTopBar)))!;
    final f = _flow();
    await _pump(t, f);
    final expected = {
      DemoHome.stage0: (dash.OnboardingStage.openAccount, dash.HomeStage.day1),
      DemoHome.stage0x: (dash.OnboardingStage.resume, dash.HomeStage.day1),
      DemoHome.stage1: (dash.OnboardingStage.orderCard, dash.HomeStage.day1),
      DemoHome.cardOrdered: (dash.OnboardingStage.none, dash.HomeStage.day1),
      DemoHome.funded: (dash.OnboardingStage.none, dash.HomeStage.funded),
      DemoHome.returning: (dash.OnboardingStage.none, dash.HomeStage.returning),
    };
    for (final MapEntry(key: h, value: (onb, stage)) in expected.entries) {
      final g = await t.startGesture(t.getCenter(find.bySemanticsLabel('${Brand.app}').first));
      await t.pump(const Duration(milliseconds: 800));
      await g.up();
      await _settle(t);
      await _tap(t, _startsWith(h.label));
      expect(data().onboarding, onb, reason: '$h');
      expect(data().stage, stage, reason: '$h');
      expect(find.text('Preview Home (dev)'), findsNothing);
    }
    // 0.x's Resume continues at the saved step.
    await _tap(t, _control('Profile'));
    expect(find.text('Preview Home (dev)'), findsNothing); // one demo mechanism: the Demo sheet
    await t.tapAt(const Offset(195, 60));
    await _settle(t);
  });

  testWidgets('✕ on the intro before Let’s go stays at stage 0; after it, stage 0.x', (t) async {
    dash.HomeDataState data() => dash.HomeDataScope.maybeOf(t.element(find.byType(DashboardTopBar)))!;
    final f = _signedUp()..screen = ObScreen.intro;
    await _pump(t, f);
    await _tap(t, _control('Close'));
    expect(f.screen, ObScreen.home);
    expect(f.resuming, isFalse);
    expect(data().onboarding, dash.OnboardingStage.openAccount);
    expect(find.text('Open an account'), findsOneWidget);
    expect(find.text('Saved. Pick up where you left off any time.'), findsNothing);

    // Let's go, then ✕ on the first step: now it's started (0.x).
    await _tap(t, _control('Open an account'));
    await _tap(t, _control('Let’s go'));
    await _tap(t, _control('Close'));
    expect(f.resuming, isTrue);
    expect(data().onboarding, dash.OnboardingStage.resume);
    // Resume goes back to the step, not the intro.
    await _tap(t, _control('Resume'));
    expect(f.screen, ObScreen.opening);
    await _settle(t, 30);
  });

  testWidgets('Close on sign-up asks before leaving', (t) async {
    final f = _flow();
    await _pump(t, f);
    await _tap(t, _control('Get started'));
    await _answer(t, 'Mariah');
    await _tap(t, _control('Close'));
    expect(find.text('Leave sign-up?'), findsOneWidget);
    expect(find.text('What you’ve entered won’t be saved.'), findsOneWidget);
    await _tap(t, _control('Cancel'));
    expect(find.text('Nice to meet you, Mariah. What’s your mobile number?'), findsOneWidget);
    await _tap(t, _control('Close'));
    await _tap(t, _control('Leave'));
    expect(find.text('Banking that moves with you.'), findsOneWidget);
    expect(f.callName, isEmpty);
  });

  testWidgets('primary actions are the design system’s CTA, not flat chips', (t) async {
    Finder flatPrimary() => find.byWidgetPredicate((w) => w is FlowChip && w.primary);
    final f = _flow();
    await _pump(t, f);
    expect(find.widgetWithText(PNButton, 'Get started'), findsOneWidget);
    await _tap(t, _control('Get started'));
    expect(find.widgetWithText(PNButton, 'Continue'), findsOneWidget);
    expect(flatPrimary(), findsNothing);
    final o = _signedUp()..screen = ObScreen.intro;
    await _pump(t, o);
    expect(find.widgetWithText(PNButton, 'Let’s go'), findsOneWidget);
    final n = _signedUp()
      ..persona = Persona.existing
      ..nid = sampleNids[Persona.existing]
      ..step = 5
      ..sub = OpenSub.nominees
      ..screen = ObScreen.opening;
    await _pump(t, n);
    await _tap(t, _startsWith('Add a nominee'));
    expect(find.widgetWithText(PNButton, 'Continue'), findsOneWidget);
    expect(flatPrimary(), findsNothing);
    await _settle(t, 30);
  });

  testWidgets('closing the card order keeps its answers for next time', (t) async {
    final f = _signedUp()
      ..nid = sampleNids[Persona.existing]
      ..stage = HomeStage.one;
    await _pump(t, f);
    await _orderSlot(t);
    await _tap(t, _startsWith('Black'));
    await _tap(t, _control('Continue'));
    await _tap(t, _startsWith('Where I live now'));
    await _tap(t, _control('Close'));
    expect(_control('Get your free debit card'), findsOneWidget);
    await _orderSlot(t);
    expect(find.text('When do you want to start using it?'), findsOneWidget);
    expect(find.text('Black debit card'), findsOneWidget);
  });

  testWidgets('press and hold the logo opens the Demo sheet; restart onboarding from it', (t) async {
    final f = _signedUp()..stage = HomeStage.one;
    await _pump(t, f);
    expect(_control('Get your free debit card'), findsOneWidget);
    final g = await t.startGesture(t.getCenter(find.bySemanticsLabel('${Brand.app}')));
    await t.pump(const Duration(milliseconds: 800));
    await g.up();
    await _settle(t);
    expect(find.text('Who is this phone’s owner? Then replay from the Welcome screen.'), findsOneWidget);
    await _tap(t, _control('Restart onboarding instead'));
    expect(find.text('Banking that moves with you.'), findsOneWidget);
    expect(f.callName, isEmpty);
    expect(f.stage, HomeStage.zero);
    await _settle(t, 30);
  });
}
