import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/onboarding/onboarding_ui.dart';
import 'package:prime_now/features/settings/security_screen.dart';
import 'package:prime_now/features/settings/settings_data.dart';
import 'package:prime_now/features/transfer/flow_ui.dart' show PinnedCard;
import 'package:prime_now/brand/brand_config.dart';

/// Settings → Login and Security: Change mPIN, Reset username, Face ID and
/// Touch ID (the approved prototype's behaviour).

late SettingsState _s;
final _checks = <Biometric>[];

Future<void> _pump(WidgetTester t, {BioOutcome outcome = BioOutcome.ok, SettingsProfile? profile}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  _checks.clear();
  _s = SettingsState(profile ?? const SettingsProfile(biometricOn: false));
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: ObPage(
        child: SecurityPage(
          settings: _s,
          bioCheck: (b) async {
            _checks.add(b);
            return outcome;
          },
        ),
      ),
    ),
  );
  await _settle(t);
}

Future<void> _settle(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _all(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f.last);
  await t.pump();
  await t.tap(f.last);
  await _settle(t);
}

/// Six (or four) digits on the keypad.
Future<void> _keys(WidgetTester t, String digits) async {
  for (final d in digits.split('')) {
    await t.tap(_all(d).last);
    await t.pump(const Duration(milliseconds: 50));
  }
  await _settle(t, 6);
}

Finder get _field => find.byKey(const ValueKey('ob-field'));

Future<void> _type(WidgetTester t, String text) async {
  await t.enterText(_field.last, text);
  await t.pump();
}

String _typed(WidgetTester t) => t.widget<TextField>(_field.last).controller!.text;

/// The Continue button in the docked field.
PNButton _continue(WidgetTester t) => t.widget<PNButton>(find.widgetWithText(PNButton, 'Continue').last);

Future<void> _answer(WidgetTester t, String text) async {
  await _type(t, text);
  await _tap(t, find.widgetWithText(PNButton, 'Continue').last);
}

/// The intro, then every identity question answered (card expiry by default).
Future<void> _identity(WidgetTester t, {bool card = true}) async {
  await _tap(t, find.widgetWithText(PNButton, 'Start'));
  await _answer(t, 'Sumaiya Akter');
  await _answer(t, '15032001');
  await _answer(t, '1990321456789');
  if (card) await _answer(t, '0328');
  await _settle(t, 12);
}

Future<void> _otp(WidgetTester t) async {
  await t.enterText(find.byType(TextField).last, '123456');
  await _settle(t, 14);
}

String _texts(WidgetTester t) => [
  for (final w in t.widgetList<Widget>(find.byWidgetPredicate((w) => w is Text || w is RichText)))
    if (w is Text) w.data ?? w.textSpan?.toPlainText() ?? '' else (w as RichText).text.toPlainText(),
].join('\n');

void main() {
  group('the page', () {
    testWidgets('both ways in; Face ID and Touch ID always listed; one the phone lacks is dimmed', (t) async {
      await _pump(t);
      expect(find.text('LOG IN WITH'), findsOneWidget);
      expect(find.text('The 6-digit PIN you log in with'), findsOneWidget);
      expect(find.text('You log in as mariah.k'), findsOneWidget);
      expect(find.text('INSTEAD OF YOUR MPIN'), findsOneWidget);
      expect(find.text('Face ID'), findsOneWidget);
      expect(find.text('Touch ID'), findsOneWidget);
      expect(find.text('Off'), findsOneWidget);
      expect(find.text('Not available on this phone'), findsOneWidget);
      expect(find.byType(CupertinoSwitch), findsOneWidget);
      expect(_texts(t), isNot(contains('Changing your mPIN')));

      for (final (h, switches, unavailable) in [
        (PhoneBiometrics.touch, 1, 1),
        (PhoneBiometrics.both, 2, 0),
        (PhoneBiometrics.none, 0, 2),
      ]) {
        _s.setHardware(h);
        await _settle(t, 2);
        expect(find.byType(CupertinoSwitch), findsNWidgets(switches), reason: '$h');
        expect(find.text('Not available on this phone'), findsNWidgets(unavailable), reason: '$h');
      }
      expect(_s.securityLine, 'mPIN and username');
      _s.setHardware(PhoneBiometrics.both);
      _s.setOn(Biometric.touch, true);
      expect(_s.securityLine, 'mPIN, username, Touch ID on');
    });

    testWidgets('the demo: hold the title for this phone, the card question and the failures', (t) async {
      await _pump(t);
      await t.longPress(find.text('Login and Security', findRichText: true));
      await _settle(t);
      expect(find.text('Demo only'), findsOneWidget);
      expect(find.text('THIS PHONE HAS'), findsOneWidget);
      expect(find.text('SHOW AN ERROR SCREEN'), findsOneWidget);
      await _tap(t, _startsWith('Touch ID only'));
      expect(_s.hardware, PhoneBiometrics.touch);
      await _tap(t, _startsWith('No card yet'));
      expect(_s.cardQuestion, CardQuestion.none);
      // The sheet's four switches come after the page's.
      final switches = find.byType(CupertinoSwitch);
      await t.tap(switches.at(switches.evaluate().length - 4));
      await _settle(t, 4);
      expect(_s.failIdentity, isTrue);
      await t.tapAt(const Offset(200, 30));
      await _settle(t);
      expect(find.text('Not available on this phone'), findsOneWidget);
      // No card: three questions.
      await _tap(t, _startsWith('Change mPIN'));
      expect(find.text('Answer 3 questions'), findsOneWidget);
    });
  });

  group('Change mPIN', () {
    testWidgets('the intro comes first, then one question at a time with no stepper', (t) async {
      await _pump(t);
      await _tap(t, _startsWith('Change mPIN'));
      expect(find.text('New mPIN in three steps', findRichText: true), findsOneWidget);
      expect(find.text('Your mPIN and username are how you log in, so we check it’s really you first.'), findsOneWidget);
      expect(find.text('Answer 4 questions'), findsOneWidget);
      expect(find.text('After you enter the current one'), findsOneWidget);
      expect(find.text('Sent to +880 17•• ••• 902'), findsOneWidget);
      expect(_field, findsNothing);
      await _tap(t, find.widgetWithText(PNButton, 'Start'));
      expect(find.text('What’s your nominee’s full name?'), findsOneWidget);
      expect(find.text('As written on their NID.'), findsOneWidget);
      expect(find.byType(StepBar), findsNothing);
      expect(_all('Close'), findsOneWidget);
      expect(_all('Back'), findsNothing);
    });

    testWidgets('✕ leaves the intro at once; once started it asks first', (t) async {
      await _pump(t);
      await _tap(t, _startsWith('Change mPIN'));
      await _tap(t, _all('Close'));
      expect(find.byType(SecurityPage), findsOneWidget);
      expect(find.text('Answer 4 questions'), findsNothing);
      await _tap(t, _startsWith('Change mPIN'));
      await _tap(t, find.widgetWithText(PNButton, 'Start'));
      await _tap(t, _all('Close'));
      expect(find.text('Stop changing your mPIN?'), findsOneWidget);
      await _tap(t, _all('Keep going'));
      expect(find.text('What’s your nominee’s full name?'), findsOneWidget);
      await _tap(t, _all('Close'));
      await _tap(t, _all('Leave'));
      expect(find.text('What’s your nominee’s full name?'), findsNothing);
    });

    testWidgets('masks and validation: name, date of birth, account, expiry', (t) async {
      await _pump(t);
      await _tap(t, _startsWith('Change mPIN'));
      await _tap(t, find.widgetWithText(PNButton, 'Start'));
      // Name: letters, spaces, . ' - only, and a first and last name.
      await _type(t, 'Sumaiya2 #');
      expect(_typed(t), 'Sumaiya ');
      expect(_continue(t).onPressed, isNull);
      await _answer(t, 'Sumaiya Akter');
      // Date of birth: DD MM YYYY, a real date, 18 or older.
      await _type(t, '31022001');
      expect(_typed(t), '31 02 2001');
      expect(_continue(t).onPressed, isNull);
      await _type(t, '01012015');
      expect(_continue(t).onPressed, isNull);
      await _answer(t, '15032001');
      // Account: digits only, 13 of them.
      await _type(t, '12345678901234567');
      expect(_typed(t), '1234567890123');
      await _type(t, '123456');
      expect(_continue(t).onPressed, isNull);
      await _answer(t, '1990321456789');
      // Expiry: MM / YY with a month from 01 to 12.
      await _type(t, '1328');
      expect(_typed(t), '13 / 28');
      expect(_continue(t).onPressed, isNull);
      await _type(t, '0328');
      expect(_continue(t).onPressed, isNotNull);
      // Pinned answers have pencils; tapping one asks again with the answer in.
      await _tap(t, _startsWith('Account number: 1990321456789'));
      expect(find.text('Your account number?'), findsOneWidget);
      expect(_typed(t), '1990321456789');
    });

    testWidgets('the card PIN question is 4 digits, hidden', (t) async {
      await _pump(t);
      _s.setCardQuestion(CardQuestion.pin);
      await _tap(t, _startsWith('Change mPIN'));
      await _tap(t, find.widgetWithText(PNButton, 'Start'));
      await _answer(t, 'Sumaiya Akter');
      await _answer(t, '15032001');
      await _answer(t, '1990321456789');
      expect(find.text('Your debit card’s PIN?'), findsOneWidget);
      expect(t.widget<TextField>(_field.last).obscureText, isTrue);
      await _type(t, '12345');
      expect(_typed(t), '1234');
    });

    testWidgets('identity: the answers collapse into one locked pin; a mismatch starts again', (t) async {
      await _pump(t);
      _s.setDemo(identity: true);
      await _tap(t, _startsWith('Change mPIN'));
      await _identity(t);
      expect(find.text('We couldn’t confirm it’s you'), findsOneWidget);
      // Over the spinner: no field (and no keyboard) behind the alert.
      expect(_field, findsNothing);
      expect(find.text('Checking your answers…'), findsOneWidget);
      expect(find.text('Some answers didn’t match our records. Check them and try again.'), findsOneWidget);
      await _tap(t, _all('Try again'));
      expect(find.text('What’s your nominee’s full name?'), findsOneWidget);
      expect(find.byType(PinnedCard), findsNothing);
      expect(_s.failIdentity, isFalse);
      // Second time round, they match.
      await _answer(t, 'Sumaiya Akter');
      await _answer(t, '15032001');
      await _answer(t, '1990321456789');
      await _type(t, '0328');
      await t.tap(find.widgetWithText(PNButton, 'Continue').last);
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Checking your answers…'), findsOneWidget);
      await _settle(t, 12);
      expect(find.byType(PinnedCard), findsOneWidget);
      expect(find.text('Confirmed'), findsOneWidget);
      expect(find.text('4 answers matched our records'), findsOneWidget);
      expect(find.text('Enter your current mPIN'), findsOneWidget);
      expect(find.text('0 of 6 digits'), findsOneWidget);
    });

    testWidgets('current mPIN, then onboarding’s new mPIN: too easy, mismatch, three misses', (t) async {
      await _pump(t);
      await _tap(t, _startsWith('Change mPIN'));
      await _identity(t);
      await _keys(t, '000000');
      expect(find.text('That’s not your current mPIN.'), findsOneWidget);
      await _keys(t, '482915');
      expect(find.text('Checked'), findsOneWidget);
      // Not the current one again.
      await _keys(t, '482915');
      expect(find.text('That’s your current mPIN. Choose a new one.'), findsOneWidget);
      expect(find.text('Set a 6-digit mPIN'), findsOneWidget);
      expect(find.text('Checked'), findsOneWidget);
      expect(find.text('Set a 6-digit mPIN'), findsOneWidget);
      expect(
        find.text('You’ll use it to log in and to confirm payments. Avoid 123456 or your birthday.'),
        findsOneWidget,
      );
      await _keys(t, '123456');
      expect(find.text('Too easy to guess. Try another.'), findsOneWidget);
      await _keys(t, '739214');
      expect(find.text('Enter it once more'), findsOneWidget);
      expect(find.text('Just to be sure you’ll remember it.'), findsOneWidget);
      expect(_all('Set a different mPIN'), findsOneWidget);
      await _keys(t, '111111');
      expect(find.textContaining('That doesn’t match. 2 tries left'), findsOneWidget);
      await _keys(t, '111111');
      await _keys(t, '111111');
      expect(find.text('Set a 6-digit mPIN'), findsOneWidget);
      expect(find.text('Let’s set a new one you’ll remember.'), findsOneWidget);
      await _keys(t, '739214');
      await _keys(t, '739214');
      expect(find.text('New mPIN'), findsOneWidget);
      // The code, then done; logged in on this phone.
      expect(find.text('Enter the code'), findsWidgets);
      await _otp(t);
      expect(find.textContaining('updated', findRichText: true), findsWidgets);
      expect(find.text('Use your new mPIN next time you log in.'), findsOneWidget);
      expect(find.text('You stay logged in on this phone. Any other phone is logged out.'), findsOneWidget);
      await _tap(t, find.widgetWithText(PNButton, 'Done'));
      expect(find.byType(SecurityPage), findsOneWidget);
    });
  });

  group('Reset username', () {
    testWidgets('live rules, not the current one, then the code and the new username everywhere', (t) async {
      await _pump(t, profile: const SettingsProfile(biometricOn: true));
      await _tap(t, _startsWith('Reset username'));
      expect(find.text('New username in three steps', findRichText: true), findsOneWidget);
      expect(find.text('8 to 20 characters'), findsWidgets);
      await _identity(t);
      expect(find.text('Choose a new username'), findsOneWidget);
      await _type(t, 'mk');
      expect(find.bySemanticsLabel('8 to 20 characters, not met'), findsOneWidget);
      await _type(t, 'mariah khatun');
      expect(find.bySemanticsLabel('Letters, numbers and dots only, not met'), findsOneWidget);
      expect(_continue(t).onPressed, isNull);
      await _type(t, 'mariah.k');
      expect(find.text('That’s your username now. Choose a new one.'), findsOneWidget);
      expect(_continue(t).onPressed, isNull);
      await _type(t, 'mariah.khatun');
      expect(find.bySemanticsLabel('8 to 20 characters, met'), findsOneWidget);
      expect(find.bySemanticsLabel('Letters, numbers and dots only, met'), findsOneWidget);
      await _tap(t, find.widgetWithText(PNButton, 'Continue').last);
      expect(find.text('New username'), findsOneWidget);
      await _otp(t);
      expect(find.text('Next time, log in as mariah.khatun. Face ID stays on.'), findsOneWidget);
      await _tap(t, find.widgetWithText(PNButton, 'Done'));
      expect(find.text('You log in as mariah.khatun'), findsOneWidget);
      expect(_s.username, 'mariah.khatun');
    });
  });

  group('Face ID and Touch ID', () {
    testWidgets('on: the mPIN, then the phone’s check; off: the mPIN', (t) async {
      await _pump(t);
      await t.tap(find.byType(CupertinoSwitch));
      await _settle(t);
      expect(find.text('Enter your mPIN'), findsOneWidget);
      expect(find.text('To turn on Face ID'), findsOneWidget);
      expect(_s.isOn(Biometric.face), isFalse);
      await _keys(t, '000000');
      expect(find.text('That’s not your mPIN. Try again.'), findsOneWidget);
      await _keys(t, '482915');
      await _settle(t);
      expect(_checks, [Biometric.face]);
      expect(_s.isOn(Biometric.face), isTrue);
      expect(find.text('Face ID is on'), findsOneWidget);
      expect(find.text('On · log in without your mPIN'), findsOneWidget);
      await _settle(t, 30);

      await t.tap(find.byType(CupertinoSwitch));
      await _settle(t);
      expect(find.text('To turn off Face ID'), findsOneWidget);
      await _keys(t, '482915');
      await _settle(t);
      expect(_s.isOn(Biometric.face), isFalse);
      expect(_checks.length, 1); // turning off needs no face
      expect(find.text('Face ID is off'), findsOneWidget);
      await _settle(t, 30);
    });

    testWidgets('a tap while the phone’s check is up does nothing', (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(t.view.reset);
      final pending = Completer<BioOutcome>();
      _s = SettingsState(const SettingsProfile(biometricOn: false));
      await t.pumpWidget(
        MaterialApp(
          theme: PNTheme.dark(),
          home: ObPage(child: SecurityPage(settings: _s, bioCheck: (_) => pending.future)),
        ),
      );
      await _settle(t);
      await t.tap(find.byType(CupertinoSwitch));
      await _settle(t);
      await _keys(t, '482915');
      await _settle(t);
      await t.tap(find.byType(CupertinoSwitch));
      await _settle(t);
      expect(find.text('Enter your mPIN'), findsNothing);
      pending.complete(BioOutcome.ok);
      await _settle(t);
      expect(_s.isOn(Biometric.face), isTrue);
      await _settle(t, 30);
    });

    testWidgets('not recognised: Try again or Not now', (t) async {
      await _pump(t, outcome: BioOutcome.failed);
      await t.tap(find.byType(CupertinoSwitch));
      await _settle(t);
      await _keys(t, '482915');
      await _settle(t);
      expect(find.text('Face ID setup didn’t work'), findsOneWidget);
      expect(find.text('Your face wasn’t recognised. Try again in good light.'), findsOneWidget);
      await _tap(t, _all('Try again'));
      expect(find.text('Enter your mPIN'), findsOneWidget);
    });

    testWidgets('not set up on the phone, or off for ${Brand.app}: Open phone Settings', (t) async {
      await _pump(t);
      _s.setHardware(PhoneBiometrics.touch);
      _s.setDemo(enrolled: true);
      await _settle(t, 2);
      await t.tap(find.byType(CupertinoSwitch));
      await _settle(t);
      expect(find.text('To turn on Touch ID'), findsOneWidget);
      await _keys(t, '482915');
      await _settle(t);
      expect(find.text('Set up Touch ID on your phone first'), findsOneWidget);
      expect(_s.notEnrolled, isFalse); // shown once, then off
      expect(find.text('Then come back and turn it on here.'), findsOneWidget);
      await _tap(t, _all('Open phone Settings'));
      expect(find.text('Opens ${Brand.app} in the phone’s Settings'), findsOneWidget);
      await _settle(t, 30);

      _s.setDemo(permission: true);
      await t.tap(find.byType(CupertinoSwitch));
      await _settle(t);
      await _keys(t, '482915');
      await _settle(t);
      expect(find.text('Allow ${Brand.app} to use Touch ID'), findsOneWidget);
      expect(find.text('It’s turned off for ${Brand.app} in your phone’s Settings.'), findsOneWidget);
      await _tap(t, _all('Not now'));
      expect(_s.isOn(Biometric.touch), isFalse);
      expect(_checks, isEmpty);
    });

    testWidgets('the demo’s “isn’t recognised” fails once, then the phone’s check runs', (t) async {
      await _pump(t);
      _s.setDemo(recognise: true);
      await t.tap(find.byType(CupertinoSwitch));
      await _settle(t);
      await _keys(t, '482915');
      await _settle(t);
      expect(find.text('Face ID setup didn’t work'), findsOneWidget);
      await _tap(t, _all('Try again'));
      await _keys(t, '482915');
      await _settle(t);
      expect(_s.isOn(Biometric.face), isTrue);
      await _settle(t, 30);
    });
  });

  test('the login hears which biometric is on, or none', () {
    final heard = <Biometric?>[];
    final s = SettingsState(const SettingsProfile(biometricOn: false), onBiometric: heard.add);
    s.setOn(Biometric.face, true);
    s.setOn(Biometric.face, false);
    s.setHardware(PhoneBiometrics.touch);
    s.setOn(Biometric.touch, true);
    expect(heard, [Biometric.face, null, null, Biometric.touch]);
  });

  group('masks', () {
    test('date of birth: a real date, 18 or older', () {
      final today = DateTime(2026, 10, 19);
      expect(validDobOn('15 03 2001', today), isTrue);
      expect(validDobOn('31 02 2001', today), isFalse);
      expect(validDobOn('19 10 2008', today), isTrue);
      expect(validDobOn('20 10 2008', today), isFalse);
      expect(validDobOn('15 03 1890', today), isFalse);
    });

    test('names, expiry, usernames', () {
      expect(validFullName('Sumaiya'), isFalse);
      expect(validFullName('Sumaiya Akter'), isTrue);
      expect(validExpiry('00 / 28'), isFalse);
      expect(validExpiry('12 / 28'), isTrue);
      expect(usernameLength('mariah.k'), isTrue);
      expect(usernameChars('mariah-k'), isFalse);
      // Sign-up's rule: no underscores.
      expect(usernameChars('mariah_k'), isFalse);
      expect(usernameChars('mariah.k2'), isTrue);
    });
  });
}
