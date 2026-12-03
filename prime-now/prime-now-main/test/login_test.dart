import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/bills/otp_sheet.dart';
import 'package:prime_now/features/bills/paybills_status.dart' show PayBillsDemo, payBillsBook;
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/dashboard/demo_examples.dart' show DemoExamples;
import 'package:prime_now/features/dashboard/overlays/widget_sheets.dart' show GlassCircleButton;
import 'package:prime_now/features/onboarding/onboarding_data.dart';
import 'package:prime_now/features/login/login_screens.dart' show LoginGreeting;
import 'package:prime_now/features/onboarding/onboarding_flow.dart';
import 'package:prime_now/features/settings/profile_screen.dart' show ProfilePhoto;
import 'package:prime_now/features/transfer/flow_ui.dart';
import 'package:prime_now/brand/brand_config.dart';

// 3:15 in the afternoon.
final _now = DateTime(2026, 10, 15, 15, 15);

Onboarding _flow(PhoneOwner owner) => Onboarding(clock: () => _now)..owner = owner;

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
Finder _glass(String label) => find.byWidgetPredicate((w) => w is GlassCircleButton && w.label == label);

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

Future<void> _answer(WidgetTester t, String text, {String button = 'Continue'}) async {
  await t.enterText(find.byKey(const ValueKey('ob-field')).last, text);
  await t.pump();
  await _tap(t, _control(button));
}

Future<void> _pin(WidgetTester t, String digits) async {
  for (final d in digits.split('')) {
    await t.tap(_control(d));
    await t.pump();
  }
  await _settle(t, 6);
}

Future<void> _code(WidgetTester t) async {
  expect(find.byType(OtpSheet), findsOneWidget);
  await t.showKeyboard(find.byKey(const ValueKey('otp-field')));
  t.testTextInput.updateEditingValue(const TextEditingValue(text: '123456'));
  await _settle(t);
}

Future<void> _holdLogo(WidgetTester t) async {
  final g = await t.startGesture(t.getCenter(find.bySemanticsLabel('${Brand.app}').first));
  await t.pump(const Duration(milliseconds: 800));
  await g.up();
  await _settle(t);
}

void main() {
  test('greetings follow the time of day', () {
    expect(greetingFor(DateTime(2026, 1, 1, 8)), 'Good morning');
    expect(greetingFor(DateTime(2026, 1, 1, 13)), 'Good afternoon');
    expect(greetingFor(DateTime(2026, 1, 1, 19)), 'Good evening');
  });

  testWidgets('Welcome: Log in reveals the login page; Log In opens Home', (t) async {
    final f = _flow(PhoneOwner.fresh);
    await _pump(t, f);
    expect(find.text('Banking, always with you'), findsOneWidget);
    await _tap(t, _control('Log in'));
    expect(find.text('Welcome to'), findsOneWidget);
    expect(find.text(Brand.app), findsOneWidget);
    await t.enterText(find.byType(TextField).first, 'mariah.k'); // fails unless the page took focus
    await _tap(t, _control('Log In'));
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(f.owner, PhoneOwner.pin);
  });

  testWidgets('Welcome: Back slides the landing down again; Register signs up', (t) async {
    final f = _flow(PhoneOwner.fresh);
    await _pump(t, f);
    await _tap(t, _control('Log in'));
    await _tap(t, _control('Back'));
    await _tap(t, _control('Log in'));
    await _tap(t, _control('Register'));
    expect(find.text('What should we call you?'), findsOneWidget);
  });

  testWidgets('A · new to this phone: username, a check, mPIN, the Face ID offer, Home', (t) async {
    final f = _flow(PhoneOwner.fresh)..screen = ObScreen.login;
    await _pump(t, f);
    expect(find.text('What’s your username?'), findsOneWidget);
    expect(find.text('The one you created when you joined ${Brand.app}.'), findsOneWidget);
    expect(_glass('Close'), findsOneWidget);
    expect(_glass('Back'), findsNothing);
    await _tap(t, _control('Having trouble?'));
    expect(find.text('Coming soon'), findsOneWidget);
    await _settle(t, 30);

    await _answer(t, 'mariah90');
    expect(find.text('Checking your username'), findsOneWidget);
    await _settle(t, 15);
    expect(find.textContaining('Welcome back,', findRichText: true), findsOneWidget);
    expect(find.text('Enter your 6-digit mPIN to log in.'), findsOneWidget);
    expect(_all('Forgot mPIN?'), findsOneWidget);
    await _pin(t, '135790'); // logs in on the sixth digit
    expect(find.text('Log in with Face ID next time?'), findsOneWidget);
    expect(find.widgetWithText(PNButton, 'Use Face ID'), findsOneWidget);
    await _tap(t, _control('Use Face ID'));
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(f.owner, PhoneOwner.face);
  });

  testWidgets('C · old-app customer: intro, How it works, the update with mismatches, Home', (t) async {
    final f = _flow(PhoneOwner.migrate);
    await _pump(t, f);
    await _tap(t, _control('Log in'));
    await _tap(t, _control('Log In'));
    expect(find.textContaining('Same account.', findRichText: true), findsOneWidget);
    expect(find.textContaining('same app and the same account'), findsOneWidget);
    expect(find.textContaining('new app'), findsNothing);

    // How it works; Back returns to Welcome with the intro open again.
    await _tap(t, _control('Show me how'));
    expect(find.text('Start with the one you’ve always used.'), findsOneWidget);
    expect(find.text('Everything just where you left it.'), findsOneWidget);
    expect(_glass('Back'), findsOneWidget);
    await _tap(t, _glass('Back'));
    expect(find.textContaining('Same account.', findRichText: true), findsOneWidget);
    await _tap(t, _control('Show me how'));
    await _tap(t, _control('Let’s start'));

    expect(find.text('The one you’ve always logged in with.'), findsOneWidget);
    expect(find.text('Step 1 of 5 · Find your account'), findsOneWidget);
    // "?" reopens How it works; its Back comes straight back here.
    await _tap(t, _control('How it works'));
    expect(find.text('Start with the one you’ve always used.'), findsOneWidget);
    await _tap(t, _glass('Back'));
    expect(find.text('The one you’ve always logged in with.'), findsOneWidget);

    await _answer(t, 'arshad.old');
    await _settle(t, 15);
    expect(find.textContaining('the number on your bank record'), findsOneWidget);
    await _code(t);
    expect(find.text('Thanks, Mariah. Let’s secure your account'), findsOneWidget);
    expect(find.text('Same account, same balance'), findsOneWidget);
    expect(_glass('Close'), findsOneWidget);
    await _tap(t, _control('Set them up'));

    expect(find.text('Pick your new username'), findsOneWidget);
    await _tap(t, _control('mariah.dhaka'));
    await _tap(t, _control('Continue'));
    expect(f.newUsername, 'mariah.dhaka');

    // The mPIN, with the same handling as sign-up.
    expect(find.text('Set a new 6-digit mPIN'), findsOneWidget);
    await _pin(t, '111111');
    expect(find.text('Too easy to guess. Try another.'), findsOneWidget);
    await _pin(t, '135790');
    expect(find.text('Enter it once more'), findsOneWidget);
    await _pin(t, '000000');
    expect(find.text('That doesn’t match. 2 tries left, or set a different mPIN.'), findsOneWidget);
    await _pin(t, '000000');
    expect(find.text('That doesn’t match. 1 try left, or set a different mPIN.'), findsOneWidget);
    await _pin(t, '000000');
    expect(find.text('Set a new 6-digit mPIN'), findsOneWidget);
    expect(find.text('Let’s set a new one you’ll remember.'), findsOneWidget);
    await _pin(t, '246813');
    expect(_all('Set a different mPIN'), findsOneWidget);
    await _pin(t, '246813');
    expect(_startsWith('New username: mariah.dhaka'), findsOneWidget);
    expect(_startsWith('New mPIN: ••••••'), findsOneWidget);

    expect(find.text('Log in with Face ID next time?'), findsOneWidget);
    await _tap(t, _control('Not now'));
    expect(find.textContaining('You’re all set,', findRichText: true), findsOneWidget);
    await _settle(t, 20);
    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(f.owner, PhoneOwner.pin);
  });

  testWidgets('C · Close in the update asks first, then starts again from Welcome', (t) async {
    final f = _flow(PhoneOwner.migrate)
      ..loginUsername = 'arshad.old'
      ..updateStep = UpdateStep.newUsername
      ..screen = ObScreen.update;
    await _pump(t, f);
    await _tap(t, _glass('Close'));
    expect(find.text('Leave the update?'), findsOneWidget);
    expect(find.text('You’ll need to start it again next time.'), findsOneWidget);
    await _tap(t, _control('Cancel'));
    expect(find.text('Pick your new username'), findsOneWidget);
    await _tap(t, _glass('Close'));
    await _tap(t, _control('Leave'));
    expect(find.text('Banking, always with you'), findsOneWidget);
    expect(f.owner, PhoneOwner.migrate);
    expect(f.loginUsername, isEmpty);
  });

  testWidgets('C · Back from step 3 shows step 1 finished; Back from step 4 goes to step 3', (t) async {
    final f = _flow(PhoneOwner.migrate)
      ..loginUsername = 'arshad.old'
      ..codeVerified = true
      ..updateStep = UpdateStep.newUsername
      ..screen = ObScreen.update;
    await _pump(t, f);
    await _tap(t, _glass('Back'));
    expect(find.text('Thanks, Mariah. Let’s secure your account'), findsOneWidget);
    await _tap(t, _glass('Back'));
    expect(find.text('Account found and verified'), findsOneWidget);
    expect(_startsWith('Username: arshad.old, Verified'), findsOneWidget);
    expect(find.byType(OtpSheet), findsNothing); // no new code
    await _tap(t, _control('Continue'));
    expect(find.text('Thanks, Mariah. Let’s secure your account'), findsOneWidget);
  });

  testWidgets('A · Back from the mPIN keeps the username', (t) async {
    final f = _flow(PhoneOwner.fresh)
      ..loginUsername = 'mariah90'
      ..screen = ObScreen.loginPin;
    await _pump(t, f);
    // The new-phone mPIN has the remembered page's top: logo and greeting.
    expect(find.byType(LoginGreeting), findsOneWidget);
    await _tap(t, _glass('Back'));
    expect(find.text('What’s your username?'), findsOneWidget);
    expect(find.text('mariah90'), findsOneWidget);
  });

  testWidgets('B · remembered with Face ID: the greeting, Scan & pay, and the mPIN sheet', (t) async {
    final f = _flow(PhoneOwner.face)..pickOwner(PhoneOwner.face);
    await _pump(t, f);
    expect(find.textContaining('Good afternoon,', findRichText: true), findsOneWidget);
    expect(find.text('Log in, or scan a shop’s QR to pay.'), findsOneWidget);
    expect(_all('Scan & pay'), findsOneWidget);
    expect(_all('বাংলা'), findsOneWidget);
    await _tap(t, _control('বাংলা'));
    expect(_all('English'), findsOneWidget);
    await _settle(t, 30);

    // Use mPIN instead: the same mPIN sheet as payments, marked for logging in.
    await _tap(t, _control('Use mPIN instead'));
    expect(find.text('Enter your mPIN'), findsOneWidget);
    expect(find.text('To log in'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is PNIcon && w.glyph == PNGlyph.logIn), findsOneWidget);
    expect(_all('Forgot mPIN?'), findsOneWidget);
    // A tap outside leaves the greeting as it was.
    await t.tapAt(const Offset(195, 120));
    await _settle(t);
    expect(find.text('Enter your mPIN'), findsNothing);

    expect(find.widgetWithText(PNButton, 'Log in with Face ID'), findsOneWidget);
    await t.tap(_control('Log in with Face ID'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Face ID'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1000));
    expect(find.text('Done'), findsOneWidget);
    await _settle(t, 20);
    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('B · Touch ID and mPIN only', (t) async {
    final touch = _flow(PhoneOwner.touch)..pickOwner(PhoneOwner.touch);
    await _pump(t, touch);
    expect(_all('Log in with Touch ID'), findsOneWidget);
    expect(_all('Scan & pay'), findsOneWidget);
    expect(_all('Use mPIN instead'), findsOneWidget);

    // mPIN only: Log in with mPIN opens the sheet; no "Use mPIN instead".
    final pin = _flow(PhoneOwner.pin)..pickOwner(PhoneOwner.pin);
    await _pump(t, pin);
    expect(_all('Log in with mPIN'), findsOneWidget);
    expect(_all('Scan & pay'), findsOneWidget);
    expect(_all('Use mPIN instead'), findsNothing);
    await _tap(t, _control('Log in with mPIN'));
    expect(find.text('To log in'), findsOneWidget);
    expect(_all('Forgot mPIN?'), findsOneWidget);
    // The demo's wrong mPIN says so and stays.
    await _pin(t, '000000');
    expect(find.text('That’s not your mPIN. Try again.'), findsOneWidget);
    await _pin(t, '246813');
    await _settle(t, 6);
    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  // A black screen came from closing one screen too many.
  testWidgets('B · the mPIN sheet: extra keys never empty the screen', (t) async {
    final pin = _flow(PhoneOwner.pin)..pickOwner(PhoneOwner.pin);
    await _pump(t, pin);
    await _tap(t, _control('Log in with mPIN'));
    for (final d in '12345678'.split('')) {
      await t.tap(_control(d));
      await t.pump(const Duration(milliseconds: 20));
    }
    await _settle(t, 20);
    expect(find.byType(DashboardScreen), findsOneWidget);
  });

  testWidgets('Log out (Profile on Home) returns to the remembered greeting', (t) async {
    final f = _flow(PhoneOwner.fresh)
      ..faceId = false
      ..stage = HomeStage.two
      ..screen = ObScreen.home;
    await _pump(t, f);
    await _tap(t, _control('Profile'));
    // The Profile sheet (the Settings widget on Home shows the name too).
    expect(find.text('Mariah Khatun'), findsWidgets);
    await _tap(t, _control('Log out'));
    // Confirmed first, in an action sheet.
    expect(find.text('Log out of ${Brand.app}? You’ll need your mPIN or Face ID to come back.'), findsOneWidget);
    await _tap(t, find.text('Log out').last);
    expect(_all('Log in with mPIN'), findsOneWidget);
    expect(find.text('Logged out. This phone remembers Mariah.'), findsOneWidget);
    expect(f.owner, PhoneOwner.pin);
    await _settle(t, 30);
  });

  testWidgets('the Demo sheet picks the phone’s owner', (t) async {
    final f = _flow(PhoneOwner.migrate);
    await _pump(t, f);
    await _holdLogo(t);
    expect(find.text('Who is this phone’s owner? Then replay from the Welcome screen.'), findsOneWidget);
    expect(find.text('Demo only'), findsOneWidget);
    for (final o in PhoneOwner.values) {
      expect(find.text(o.label), findsOneWidget);
    }
    await _tap(t, _startsWith('Remembered, Touch ID on'));
    expect(f.owner, PhoneOwner.touch);
    expect(_all('Log in with Touch ID'), findsOneWidget);
    await _settle(t, 30);

    // From the greeting too.
    await _holdLogo(t);
    await _tap(t, _startsWith('A ${Brand.app} customer, new to this phone'));
    expect(find.text('Banking, always with you'), findsOneWidget);
    expect(f.owner, PhoneOwner.fresh);
    await _settle(t, 30);
  });

  testWidgets('login: Close leaves; Back only where something behind isn’t shown', (t) async {
    final cases = <(PhoneOwner, ObScreen, UpdateStep?, bool, bool)>[
      // owner, screen, update step, Close, Back
      (PhoneOwner.fresh, ObScreen.login, null, true, false),
      (PhoneOwner.migrate, ObScreen.login, null, true, false),
      (PhoneOwner.fresh, ObScreen.loginPin, null, true, true),
      (PhoneOwner.fresh, ObScreen.loginFaceId, null, false, false),
      (PhoneOwner.migrate, ObScreen.tour, null, false, true),
      (PhoneOwner.migrate, ObScreen.update, UpdateStep.secure, true, true),
      (PhoneOwner.migrate, ObScreen.update, UpdateStep.newUsername, true, true),
      (PhoneOwner.migrate, ObScreen.update, UpdateStep.pin, true, false),
      (PhoneOwner.migrate, ObScreen.update, UpdateStep.pinAgain, true, false),
      (PhoneOwner.migrate, ObScreen.update, UpdateStep.faceId, false, false),
      (PhoneOwner.face, ObScreen.returning, null, false, false),
    ];
    for (final (o, s, u, close, back) in cases) {
      final f = _flow(o)
        ..newUsername = 'mariah90'
        ..updateStep = u ?? UpdateStep.secure
        ..screen = s;
      await _pump(t, f);
      final why = '$o $s $u';
      expect(_glass('Close'), close ? findsOneWidget : findsNothing, reason: why);
      expect(_glass('Back'), back ? findsOneWidget : findsNothing, reason: why);
    }
    // The update's username step keeps "?" at the right, ✕ at the left.
    final m = _flow(PhoneOwner.migrate)..screen = ObScreen.login;
    await _pump(t, m);
    expect(t.getCenter(_glass('Close')).dx, lessThan(100));
    expect(t.getCenter(_control('How it works')).dx, greaterThan(290));
    // With both, Back is left and ✕ right.
    final p = _flow(PhoneOwner.fresh)..screen = ObScreen.loginPin;
    await _pump(t, p);
    expect(t.getCenter(_glass('Back')).dx, lessThan(100));
    expect(t.getCenter(_glass('Close')).dx, greaterThan(290));
  });

  testWidgets('login’s primary actions are the design system’s CTA', (t) async {
    Finder flatPrimary() => find.byWidgetPredicate((w) => w is FlowChip && w.primary);
    final f = _flow(PhoneOwner.migrate)..screen = ObScreen.tour;
    await _pump(t, f);
    expect(find.widgetWithText(PNButton, 'Let’s start'), findsOneWidget);
    final u = _flow(PhoneOwner.migrate)
      ..updateStep = UpdateStep.secure
      ..screen = ObScreen.update;
    await _pump(t, u);
    expect(find.widgetWithText(PNButton, 'Set them up'), findsOneWidget);
    final l = _flow(PhoneOwner.fresh)..screen = ObScreen.login;
    await _pump(t, l);
    expect(find.widgetWithText(PNButton, 'Continue'), findsOneWidget);
    expect(flatPrimary(), findsNothing);
    await _settle(t, 30);
  });

  testWidgets('Profile: the photo action sheet; Remove only with a photo; Home shows the change', (t) async {
    final f = _flow(PhoneOwner.fresh)
      ..faceId = false
      ..stage = HomeStage.two
      ..screen = ObScreen.home;
    await _pump(t, f);
    await _tap(t, _control('Profile'));
    expect(find.text('Edit photo'), findsOneWidget);
    expect(find.text('Signed in on this iPhone'), findsOneWidget);
    await _tap(t, find.text('Edit photo'));
    for (final k in ['Take Photo', 'Choose from Library', 'Remove Photo', 'Cancel']) {
      expect(find.text(k), findsOneWidget, reason: k);
    }
    await _tap(t, find.text('Remove Photo'));
    expect(find.text('Photo removed'), findsOneWidget);
    // Home's avatar (behind the sheet) and the sheet both show the initials now.
    expect(
      find.byWidgetPredicate((w) => w is ProfilePhoto && w.photo == null && w.size == 38),
      findsOneWidget,
    );
    await _tap(t, find.text('Edit photo'));
    expect(find.text('Remove Photo'), findsNothing);
    await _tap(t, find.text('Cancel'));
    await _settle(t, 30);
  });

  testWidgets('the Demo sheet on Home lists the Examples; a choice changes Home', (t) async {
    final f = _flow(PhoneOwner.fresh)
      ..faceId = false
      ..stage = HomeStage.two
      ..screen = ObScreen.home;
    await _pump(t, f);
    await _holdLogo(t);
    expect(find.text('EXAMPLES'), findsOneWidget);
    for (final k in [
      'Pay Bills widget',
      'Top Up widget',
      'My Bennys widget',
      'Feedback widget',
      'Savings',
      'Loan',
      'Test build',
    ]) {
      final row = find.descendant(of: find.byType(DemoExamples), matching: find.text(k));
      await t.scrollUntilVisible(row, 100, scrollable: find.byType(Scrollable).last);
      expect(row, findsOneWidget, reason: k);
    }
    final bills = find.descendant(of: find.byType(DemoExamples), matching: find.text('Pay Bills widget'));
    await t.scrollUntilVisible(bills, -100, scrollable: find.byType(Scrollable).last);
    await _tap(t, bills);
    expect(find.text('How the widget looks with different bills'), findsOneWidget);
    await _tap(t, find.text('All paid'));
    expect(payBillsBook.demo, PayBillsDemo.allPaid);
    expect(find.text('Pay Bills widget: All paid'), findsOneWidget);
    payBillsBook.setDemo(PayBillsDemo.normal);
    await _settle(t, 30);
  });
}
