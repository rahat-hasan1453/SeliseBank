import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/app_scope.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/dashboard/widgets/onboarding_header.dart' show OpeningSteps;
import 'package:prime_now/features/onboarding/onboarding_data.dart';
import 'package:prime_now/features/onboarding/onboarding_flow.dart';
import 'package:prime_now/features/settings/profile_screen.dart' show MyProfilePage, ProfileAvatar;
import 'package:prime_now/features/settings/settings_data.dart';
import 'package:prime_now/features/services/services_screen.dart';
import 'package:prime_now/features/settings/settings_screen.dart';
import 'package:prime_now/brand/brand_config.dart';

/// The app's settings (its theme), as the app gives them.
late AppSettings _app;

Future<void> _pump(WidgetTester t, Onboarding f) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox());
  _app = AppSettings();
  await t.pumpWidget(
    AppScope(
      settings: _app,
      child: MaterialApp(theme: PNTheme.dark(), home: OnboardingFlow(flow: f)),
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
Finder _control(String label) => _all(label).last;
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));

/// Rows further down the list are built once scrolled to.
Future<void> _scrollTo(WidgetTester t, Finder f) async {
  bool there() {
    try {
      return f.evaluate().isNotEmpty;
    } on StateError {
      return false;
    }
  }

  for (var i = 0; i < 8 && !there(); i++) {
    await t.drag(find.byType(Scrollable).last, const Offset(0, -250));
    await t.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await _scrollTo(t, f);
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

/// Settings from its icon on Home (it left the Dock for My QR).
Future<void> _openSettings(WidgetTester t) async {
  final icon = find.widgetWithText(PNAppIcon, 'Settings');
  await t.scrollUntilVisible(icon, 300, scrollable: find.byType(Scrollable).first);
  await t.tap(icon);
}

/// Home at stage 1 as Mariah (or, with [fresh], Rafiq), then Settings from its widget.
Future<Onboarding> _settings(WidgetTester t, {bool fresh = false}) async {
  final f = Onboarding(clock: () => DateTime(2026, 10, 15))..showHome(DemoHome.stage1);
  if (fresh) f.pickPersona(Persona.fresh);
  await _pump(t, f);
  await _openSettings(t);
  await _settle(t);
  expect(find.byType(SettingsView), findsOneWidget);
  return f;
}

void main() {
  testWidgets('the Settings widget opens Settings: profile, groups, log out and version', (t) async {
    await _settings(t);
    expect(find.textContaining('App', findRichText: true), findsWidgets);
    // Mariah's demo photo in place of her initials.
    expect(find.byWidgetPredicate((w) => w is ProfileAvatar && w.photo != null), findsOneWidget);
    expect(find.text('MARIAH KHATUN'), findsOneWidget);
    expect(find.text('Simplified account · •• 9621'), findsOneWidget);
    expect(_all('My profile'), findsOneWidget);
    expect(_all('My QR'), findsOneWidget);
    expect(find.text('YOUR ACCOUNT'), findsOneWidget);
    expect(find.text('•• 9621 · number, branch and limits'), findsOneWidget);
    // Stage 1's demo account has one nominee.
    expect(find.text('1 nominee · 100%'), findsOneWidget);
    expect(find.text('THIS APP'), findsOneWidget);
    expect(find.text('mPIN, username, Face ID off'), findsOneWidget);
    expect(find.text('English · Transparent · Purple · notifications on'), findsOneWidget);
    await _scrollTo(t, _control('Log out'));
    await t.ensureVisible(_control('Log out'));
    await _settle(t);
    expect(find.text('Last login ${const SettingsProfile().lastLogin}'), findsOneWidget);
    // Today's session, not a stale date.
    expect(const SettingsProfile().lastLogin, endsWith('${DateTime.now().year}'));
    expect(find.text(appVersion), findsOneWidget);
    expect(find.text('Logout and Reset Data'), findsNothing);

    // My profile opens its page (details in my_profile_test); Back returns.
    await t.drag(find.byType(Scrollable).last, const Offset(0, 2000));
    await _settle(t);
    await _tap(t, _control('My profile'));
    expect(find.byType(MyProfilePage), findsOneWidget);
    await _tap(t, _control('Back'));
    expect(find.byType(MyProfilePage), findsNothing);

    // ✕ closes it.
    await _tap(t, _control('Close'));
    expect(find.byType(SettingsView), findsNothing);
    await _settle(t, 30);
  });

  testWidgets('Settings’ My profile opens My Profile', (t) async {
    await _settings(t);
    final pill = _all('My profile');
    await t.tap(pill);
    await _settle(t);
    expect(find.byType(MyProfilePage), findsOneWidget);
    expect(find.text('My profile · coming soon'), findsNothing);
    await _tap(t, _control('Back'));
    expect(find.byType(MyProfilePage), findsNothing);
    await _settle(t, 30);
  });

  testWidgets('the name comes from the NID picked in onboarding', (t) async {
    await _settings(t, fresh: true);
    expect(find.text('RAFIQ UDDIN'), findsOneWidget);
    expect(find.text('RU'), findsOneWidget);
    await _tap(t, _control('My QR'));
    expect(find.text('Anyone can scan this to send you money.'), findsOneWidget);
    expect(find.text('Rafiq Uddin'), findsOneWidget); // Settings behind shows it in capitals
    expect(find.text('${Brand.app} •• 9621'), findsOneWidget);
    await _tap(t, _control('Share'));
    expect(find.text('Share · coming soon'), findsOneWidget);
    await _settle(t, 30);
  });

  testWidgets('Account details is the My Account sheet', (t) async {
    await _settings(t);
    await _tap(t, _startsWith('Account details'));
    expect(find.text('Available balance'), findsOneWidget);
    expect(find.textContaining('Simplified', findRichText: true), findsWidgets);
    await _settle(t, 30);
  });

  testWidgets('Login and Security: both ways in, Face ID and Touch ID; Back keeps the scroll', (t) async {
    await _settings(t);
    await t.drag(find.byType(ListView).last, const Offset(0, -200));
    await _settle(t);
    await t.ensureVisible(_startsWith('Security'));
    await _settle(t);
    final scrolled = t.state<ScrollableState>(find.byType(Scrollable).last).position.pixels;
    await _tap(t, _startsWith('Security'));
    expect(find.byType(SecurityPage), findsOneWidget);
    expect(_all('Back'), findsOneWidget);
    expect(_all('Close'), findsNothing);
    expect(find.text('LOG IN WITH'), findsOneWidget);
    expect(find.text('You log in as mariah.k'), findsOneWidget);
    expect(find.text('INSTEAD OF YOUR MPIN'), findsOneWidget);
    // The demo stages keep Face ID off; this phone has no Touch ID.
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('Not available on this phone'), findsOneWidget);
    // Tapping the row's title does nothing; the switch asks for the mPIN.
    await t.tap(find.text('Face ID'));
    await _settle(t);
    expect(find.text('Enter your mPIN'), findsNothing);

    await _tap(t, _control('Back'));
    expect(find.byType(SecurityPage), findsNothing);
    expect(find.text('mPIN, username, Face ID off'), findsOneWidget);
    expect(t.state<ScrollableState>(find.byType(Scrollable).last).position.pixels, scrolled);
    await _settle(t, 30);
  });

  testWidgets('Account services opens its page (details in account_services_test)', (t) async {
    await _settings(t);
    await _tap(t, _startsWith('Account services'));
    expect(find.byType(AccountServicesPage), findsOneWidget);
    for (final label in ['INTEREST', 'CERTIFICATES', 'TAX']) {
      expect(find.text(label), findsOneWidget);
    }
    await _settle(t, 30);
  });

  testWidgets('Preferences: language is stored; Theme is a row and a sheet; skin circles', (t) async {
    await _settings(t);
    await _tap(t, _startsWith('Preferences'));
    expect(find.text('On · change it in your phone’s Settings'), findsOneWidget);
    expect(find.text('Theme'), findsOneWidget);
    expect(find.text('Transparent'), findsOneWidget); // the row's value
    await _tap(t, _startsWith('Theme'));
    expect(find.text('Clear glass app icons'), findsOneWidget);
    expect(find.text('The same glass, with app icons in colour'), findsOneWidget);
    await _tap(t, _startsWith('Colorful'));
    expect(_app.appTheme, AppTheme.colorful);
    expect(find.text('Clear glass app icons'), findsNothing); // the pick closes it
    await _tap(t, _startsWith('Blue skin'));
    expect(_app.skin, PNSkin.blue);
    await _tap(t, _startsWith('Purple skin'));
    await _tap(t, _startsWith('Language'));
    expect(find.text('Bangla'), findsOneWidget);
    await _tap(t, _startsWith('বাংলা'));
    expect(find.text('বাংলা'), findsOneWidget);
    await _tap(t, _control('Back'));
    expect(find.text('Bangla · Colorful · Purple · notifications on'), findsOneWidget);
    await _settle(t, 30);
  });

  testWidgets('Glass style and Animations: their own pages, as released Tinted and Medium', (t) async {
    await _settings(t);
    await _tap(t, _startsWith('Preferences'));
    expect(find.text('Tinted'), findsOneWidget);
    expect(find.text('Medium'), findsOneWidget);
    await _tap(t, _startsWith('Glass style'));
    expect(find.textContaining('Choose how glass looks.'), findsOneWidget);
    await _tap(t, _startsWith('Clear'));
    expect(_app.glass, GlassLook.clear);
    expect(GlassLook.current, GlassLook.clear);
    await _tap(t, _control('Back'));
    await _tap(t, _startsWith('Animations'));
    expect(find.textContaining('Full plays every animation'), findsOneWidget);
    await _tap(t, _startsWith('Off'));
    expect(_app.motion, MotionLevel.off);
    expect(PNMotion.base, Duration.zero);
    expect(PNMotion.sheetIn, Duration.zero);
    await _tap(t, _startsWith('Full'));
    expect(PNMotion.base, const Duration(milliseconds: 220));
    _app
      ..glass = GlassLook.tinted
      ..motion = MotionLevel.medium;
    await _settle(t, 30);
  });

  testWidgets('Help and legal opens the website', (t) async {
    await _settings(t);
    await _tap(t, _startsWith('Help and legal'));
    expect(find.text('LEARN'), findsOneWidget);
    expect(find.text('LEGAL'), findsOneWidget);
    await _tap(t, _control('Privacy policy'));
    expect(find.text('Opens Privacy policy on primebank.com.bd'), findsOneWidget);
    expect(find.text('These open on primebank.com.bd.'), findsOneWidget);
    await _settle(t, 30);
  });

  testWidgets('Log out asks first, then goes to the remembered-phone login', (t) async {
    final f = await _settings(t);
    await _tap(t, _control('Log out'));
    expect(find.text('Log out of ${Brand.app}?'), findsOneWidget);
    expect(find.text('You’ll need Face ID or your mPIN to get back in.'), findsOneWidget);
    await _tap(t, _control('Cancel'));
    expect(find.byType(SettingsView), findsOneWidget);
    await _tap(t, _control('Log out'));
    await _tap(t, _control('Log out'));
    expect(find.byType(SettingsView), findsNothing);
    expect(f.screen, ObScreen.returning);
    await _settle(t, 30);
  });

  testWidgets('stage 0: no account yet; one row opens the account; no QR', (t) async {
    final f = Onboarding(clock: () => DateTime(2026, 10, 15))..showHome(DemoHome.stage0);
    await _pump(t, f);
    await _openSettings(t);
    await _settle(t);
    expect(find.text('M'), findsOneWidget);
    expect(find.text('MARIAH'), findsOneWidget);
    expect(find.text('No account yet · +880 17•• ••• 902'), findsOneWidget);
    expect(_all('My profile'), findsOneWidget);
    expect(_all('My QR'), findsNothing);
    expect(_startsWith('Account details'), findsNothing);
    expect(_startsWith('Nominees'), findsNothing);
    expect(_startsWith('Account services'), findsNothing);
    expect(_startsWith('Security'), findsOneWidget);
    await _tap(t, _startsWith('Open your account'));
    expect(find.byType(SettingsView), findsNothing);
    expect(f.screen, ObScreen.intro);
    await _settle(t, 30);
  });

  testWidgets('stage 0.x: Finish opening your account, with the steps, resumes', (t) async {
    final f = Onboarding(clock: () => DateTime(2026, 10, 15))..showHome(DemoHome.stage0x);
    await _pump(t, f);
    await _openSettings(t);
    await _settle(t);
    expect(find.text('No account yet · +880 17•• ••• 902'), findsOneWidget);
    expect(find.text('2 of 6 done · Next: Face check'), findsOneWidget);
    expect(t.widget<OpeningSteps>(find.byType(OpeningSteps)).done, 2);
    await _tap(t, _startsWith('Finish opening your account'));
    expect(find.byType(SettingsView), findsNothing);
    expect(f.screen, ObScreen.opening);
    await _settle(t, 30);
  });

  test('nominee lines', () {
    expect(nomineesLine(const []), 'None added yet');
    expect(nomineesLine(const [('A', 100)]), '1 nominee · 100%');
    expect(nomineesLine(const [('A', 60), ('B', 40)]), '2 nominees · 60% and 40%');
    expect(nomineesLine(const [('A', 50), ('B', 30), ('C', 20)]), '3 nominees · 50%, 30% and 20%');
  });
}
