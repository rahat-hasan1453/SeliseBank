import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/account/account_state.dart';
import 'package:prime_now/features/onboarding/onboarding_data.dart';
import 'package:prime_now/features/onboarding/onboarding_flow.dart';
import 'package:prime_now/features/transfer/flow_ui.dart';
import 'package:prime_now/features/upgrade/upgrade_data.dart';
import 'package:prime_now/features/upgrade/upgrade_screen.dart';
import 'package:prime_now/brand/brand_config.dart';

Future<void> _pump(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: home));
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

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

/// Home at [h], as Mariah (existing customer) unless [fresh].
Onboarding _home(DemoHome h, {bool fresh = false}) {
  final f = Onboarding(clock: () => DateTime(2026, 10, 15))..showHome(h);
  if (fresh) {
    f
      ..pickPersona(Persona.fresh)
      ..occupation = 'Business';
  }
  return f;
}

/// The account sheet pulled up to its large detent and scrolled to the limits.
Future<void> _toLimits(WidgetTester t) async {
  await t.drag(find.text('Available balance'), const Offset(0, -500));
  await _settle(t);
  await t.drag(find.text('Your QR'), const Offset(0, -400));
  await _settle(t);
}

/// Press and hold the "Upgrade Account" title: the demo controls.
Future<void> _holdTitle(WidgetTester t) async {
  await t.longPress(find.textContaining('Upgrade', findRichText: true).first);
  await _settle(t);
  expect(find.text('Who is upgrading?'), findsOneWidget);
}

bool _enabled(WidgetTester t, String label) => t.widget<PNPressable>(_control(label)).onTap != null;

/// Uploads one file through the iOS options (the fake picker).
Future<void> _upload(WidgetTester t, String type) async {
  await _tap(t, _control('Upload ${type.toLowerCase()}'));
  expect(find.text('Take Photo'), findsOneWidget);
  expect(find.text('Choose File'), findsOneWidget);
  await t.tap(find.text('Photo Library'));
  await _settle(t);
}

void main() {
  setUp(() => proofPicker = (s) async => ProofFile(name: 'image_picker_4BDE.jpg', bytes: 1258291));
  tearDown(() => proofPicker = pickProofFile);

  group('My Account follows the stage', () {
    testWidgets('stage 0: no account details, limits or upgrade; Open an account', (t) async {
      final f = _home(DemoHome.stage0);
      await _pump(t, OnboardingFlow(flow: f));
      await _tap(t, _control('My Account'));
      expect(find.text('You don’t have an account yet'), findsOneWidget);
      expect(find.text('Account limits'), findsNothing);
      expect(find.text('Available balance'), findsNothing);
      expect(_startsWith('Simplified'), findsNothing);
      expect(_all('Increase limits with Full KYC'), findsNothing);
      await _tap(t, _control('Open an account'));
      expect(f.screen, ObScreen.intro);
    });

    testWidgets('stage 0.x: Finish opening your account resumes', (t) async {
      final f = _home(DemoHome.stage0x);
      await _pump(t, OnboardingFlow(flow: f));
      await _tap(t, _control('My Account'));
      expect(find.text('You don’t have an account yet'), findsOneWidget);
      expect(find.text('Account limits'), findsNothing);
      await _tap(t, _control('Finish opening your account'));
      expect(f.screen, ObScreen.opening);
      expect(f.step, 2);
    });

    testWidgets('stage 1, Simplified: both entry points open the upgrade', (t) async {
      final f = _home(DemoHome.stage1);
      await _pump(t, OnboardingFlow(flow: f));
      await _tap(t, _control('My Account'));
      expect(find.text('You don’t have an account yet'), findsNothing);
      await _tap(t, _control('Simplified account. Upgrade'));
      expect(find.byType(UpgradeView), findsOneWidget);
      expect(find.textContaining('Send and spend', findRichText: true), findsOneWidget);
      await _tap(t, _control('Close'));
      // Back on Home: the sheet closed when the upgrade opened.
      expect(find.byType(UpgradeView), findsNothing);
      expect(find.text('Available balance'), findsNothing);

      await _tap(t, _control('My Account'));
      await _toLimits(t);
      await _tap(t, _control('Increase limits with Full KYC'));
      expect(find.byType(UpgradeView), findsOneWidget);
    });
  });

  testWidgets('existing customer: income on file, proofs, a new address, then Regular', (t) async {
    final f = _home(DemoHome.stage1);
    await _pump(t, OnboardingFlow(flow: f));
    await _tap(t, _control('My Account'));
    await _tap(t, _control('Simplified account. Upgrade'));

    // Intro: ✕ only, the limits before → after, what you'll need, the Demo pill.
    expect(_all('Back'), findsNothing);
    expect(find.text('A Regular account raises your limits. Two short steps, about 2 minutes.'), findsOneWidget);
    expect(find.textContaining('৳50,000', findRichText: true), findsOneWidget);
    expect(find.textContaining('৳5,00,000', findRichText: true), findsOneWidget);
    expect(find.textContaining('৳20,00,000', findRichText: true), findsOneWidget);
    expect(find.text('A proof of income, like a bank statement'), findsOneWidget);
    // No demo chip on screen: the demo controls are behind holding the title.
    expect(find.text('Demo'), findsNothing);
    await _tap(t, _control('Let’s go'));

    // Step 1: the record, not editable; one screen.
    expect(find.text('Step 1 of 2 · Your income'), findsOneWidget);
    expect(_all('Back'), findsNothing);
    expect(find.text('Confirm your income'), findsOneWidget);
    expect(find.text('ON FILE AT ${Brand.bank.toUpperCase()}'), findsOneWidget);
    expect(find.text('Service holder · Officer / Executive'), findsOneWidget);
    expect(find.text('৳1,20,000'), findsOneWidget);
    expect(find.text('Something changed? Visit a branch to update it first.'), findsOneWidget);
    expect(find.byType(PinnedCard), findsNothing);

    // The proof card: no type yet, so the upload button says so and does nothing.
    expect(find.text('Which one will you upload?'), findsOneWidget);
    expect(find.text('Choose the document type above'), findsOneWidget);
    expect(_enabled(t, 'Continue'), isFalse);
    await _tap(t, _control('Salary certificate'));
    expect(find.text('Upload salary certificate'), findsOneWidget);
    await _tap(t, _control('Bank statement'));
    await _upload(t, 'Bank statement');

    // Uploaded: only the chosen chip and the file row.
    expect(find.text('Bank statement photo.jpg'), findsOneWidget);
    expect(find.text('JPG · 1.2 MB'), findsOneWidget);
    expect(find.text('Salary certificate'), findsNothing);
    expect(find.text('Which one will you upload?'), findsNothing);
    expect(_enabled(t, 'Continue'), isTrue);

    // ✕ removes the file; the chips come back with the choice kept.
    await _tap(t, _control('Remove this file'));
    expect(find.text('Bank statement photo.jpg'), findsNothing);
    expect(find.text('Salary certificate'), findsOneWidget);
    expect(find.text('Upload bank statement'), findsOneWidget);
    expect(_enabled(t, 'Continue'), isFalse);
    await _upload(t, 'Bank statement');

    // ⓘ: what qualifies, and the formats.
    await _tap(t, _control('Which documents work for proof of income'));
    expect(find.text('A recent document that shows what you earn. Any one of these works:'), findsOneWidget);
    expect(find.text('From your employer, this year'), findsOneWidget);
    expect(find.text('Your latest one'), findsOneWidget);
    expect(find.text('JPG, PDF or PNG, up to 5 MB.'), findsOneWidget);
    await t.tapAt(const Offset(195, 120));
    await _settle(t);

    // Step 2: Back + ✕; the bank's address, in full.
    await _tap(t, _control('Continue'));
    expect(find.text('Step 2 of 2 · Your address'), findsOneWidget);
    expect(_all('Back'), findsOneWidget);
    expect(_all('Close'), findsOneWidget);
    expect(find.text('Confirm your address'), findsOneWidget);
    expect(find.text('House 20/3, Road 03, Block E, Dhanmondi, Dhaka 1209'), findsOneWidget);
    expect(find.text('From your ${Brand.bank} account · tap to change'), findsOneWidget);
    expect(t.widget<PinnedCard>(find.byType(PinnedCard)).wrap, isTrue);
    expect(_enabled(t, 'Apply for the upgrade'), isFalse);

    // Back keeps step 1 as it was.
    await _tap(t, _control('Back'));
    expect(find.text('Bank statement photo.jpg'), findsOneWidget);
    await _tap(t, _control('Continue'));

    // A new address, through onboarding's picker.
    await _tap(t, _startsWith('Present address:'));
    await _tap(t, _control('Dhaka'));
    await _tap(t, _control('Dhaka'));
    await _tap(t, _control('Mirpur'));
    await _tap(t, _control('Pallabi · 1216'));
    await t.enterText(find.byType(TextField).last, 'Road 5');
    await t.pump();
    await _tap(t, _control('Continue'));
    await t.enterText(find.byType(TextField).last, 'House 12');
    await t.pump();
    await _tap(t, _control('Save address'));
    expect(find.text('Present address · new'), findsOneWidget);
    expect(find.text('House 12, Road 5, Mirpur, Dhaka 1216'), findsOneWidget);
    expect(find.text('Replaces the old one once verified'), findsOneWidget);

    await _tap(t, _control('Utility bill'));
    await _upload(t, 'Utility bill');
    expect(_enabled(t, 'Apply for the upgrade'), isTrue);
    await _tap(t, _control('Apply for the upgrade'));

    // Success: Regular.
    expect(find.textContaining('account holder', findRichText: true), findsOneWidget);
    expect(find.text('Your new limits are live.'), findsOneWidget);
    await _tap(t, _control('Go to Home'));
    expect(find.byType(UpgradeView), findsNothing);
    expect(find.text('Available balance'), findsNothing);

    await _tap(t, _control('My Account'));
    expect(_all('Regular account'), findsOneWidget);
    expect(_startsWith('Simplified'), findsNothing);
    await _toLimits(t);
    expect(_all('Increase limits with Full KYC'), findsNothing);
    expect(find.textContaining('of ৳5,00,000', findRichText: true), findsOneWidget);
    expect(find.textContaining('of ৳20,00,000', findRichText: true), findsOneWidget);
  });

  testWidgets('existing customer, income not on file: answers one at a time, occupation pre-filled', (t) async {
    final account = AccountState();
    await _pump(t, UpgradeView(account: account, profile: const UpgradeProfile()));
    await _holdTitle(t);
    expect(find.text('Who is upgrading?'), findsOneWidget);
    await _tap(t, _startsWith('Existing customer, income not on file'));
    await _tap(t, _control('Let’s go'));

    // Occupation from onboarding, pinned and editable.
    expect(find.text('Service holder (private)'), findsOneWidget);
    expect(find.text('From when you opened your account'), findsOneWidget);
    expect(find.text('What’s your role?'), findsOneWidget);
    expect(find.text('As a service holder, which you told us when you opened your account.'), findsOneWidget);
    await _tap(t, _startsWith('Manager'));
    expect(find.text('Which sector?'), findsOneWidget);
    await _tap(t, _startsWith('Private sector'));
    expect(find.text('Your monthly income?'), findsOneWidget);
    for (final d in '85000'.split('')) {
      await t.tap(_control(d));
      await t.pump();
    }
    await _tap(t, _control('Continue'));
    expect(find.text('Where does it come from?'), findsOneWidget);
    await _tap(t, _startsWith('Salary'));
    expect(find.text('Confirm your income'), findsOneWidget);
    expect(find.text('ON FILE AT ${Brand.bank.toUpperCase()}'), findsNothing);
    expect(find.text('৳85,000'), findsOneWidget);
    expect(find.text('Manager'), findsOneWidget);

    // Changing the occupation asks its role again; a one-answer sector answers itself.
    await _tap(t, _startsWith('Occupation:'));
    expect(find.text('What do you do?'), findsOneWidget);
    await _tap(t, _startsWith('Student'));
    expect(find.text('What’s your role?'), findsOneWidget);
    await _tap(t, _startsWith('University'));
    expect(find.text('Confirm your income'), findsOneWidget);
    expect(find.text('Education'), findsOneWidget);
    expect(find.text('From when you opened your account'), findsNothing);
  });

  testWidgets('new customer: everything asked, address from onboarding', (t) async {
    final f = _home(DemoHome.stage1, fresh: true);
    await _pump(t, OnboardingFlow(flow: f));
    await _tap(t, _control('My Account'));
    await _tap(t, _control('Simplified account. Upgrade'));
    await _holdTitle(t);
    // The demo case follows onboarding.
    expect(_all('New customer, Everything from scratch, selected'), findsOneWidget);
    await t.tapAt(const Offset(195, 120));
    await _settle(t);
    await _tap(t, _control('Let’s go'));

    expect(find.text('Business'), findsOneWidget);
    expect(find.text('As a businessperson, which you told us when you opened your account.'), findsOneWidget);
    await _tap(t, _startsWith('Owner / proprietor'));
    await _tap(t, _startsWith('Trading'));
    for (final d in '150000'.split('')) {
      await t.tap(_control(d));
      await t.pump();
    }
    await _tap(t, _control('Continue'));
    await _tap(t, _startsWith('Business income'));
    expect(find.text('Confirm your income'), findsOneWidget);
    await _tap(t, _control('Tax return acknowledgement'));
    await _upload(t, 'Tax return acknowledgement');
    await _tap(t, _control('Continue'));

    expect(find.text('Charpara, Mymensingh Sadar, Mymensingh 2200'), findsOneWidget);
    expect(find.text('From when you opened your account · tap to change'), findsOneWidget);
  });

  testWidgets('a proof that can’t be verified: the alert, Contact support, Try again', (t) async {
    final account = AccountState();
    await _pump(t, UpgradeView(account: account, profile: const UpgradeProfile()));
    await _holdTitle(t);
    await t.tap(find.byType(CupertinoSwitch));
    await _settle(t);
    expect(t.widget<CupertinoSwitch>(find.byType(CupertinoSwitch)).value, isTrue);
    await t.tapAt(const Offset(195, 120));
    await _settle(t);
    await _tap(t, _control('Let’s go'));

    await _tap(t, _control('Bank statement'));
    await _upload(t, 'Bank statement');
    expect(find.text('Document not verified'), findsOneWidget);
    expect(
      find.text(
        'We couldn’t verify this proof of income. '
        'Make sure it’s clear, recent and in your name, then try again.',
      ),
      findsOneWidget,
    );
    expect(_all('Contact support'), findsOneWidget);
    await _tap(t, _control('Try again'));
    expect(find.text('Bank statement photo.jpg'), findsNothing);
    expect(find.text('Upload bank statement'), findsOneWidget);

    // Only the next upload fails.
    await _upload(t, 'Bank statement');
    expect(find.text('Document not verified'), findsNothing);
    expect(find.text('Bank statement photo.jpg'), findsOneWidget);
    expect(account.simplified, isTrue);
  });

  testWidgets('replaying the same Home from the demo gives a fresh Simplified account', (t) async {
    final f = _home(DemoHome.stage1);
    await _pump(t, OnboardingFlow(flow: f));
    await _tap(t, _control('My Account'));
    await _tap(t, _control('Simplified account. Upgrade'));
    await _tap(t, _control('Let’s go'));
    await _tap(t, _control('Bank statement'));
    await _upload(t, 'Bank statement');
    await _tap(t, _control('Continue'));
    await _tap(t, _control('Utility bill'));
    await _upload(t, 'Utility bill');
    await _tap(t, _control('Apply for the upgrade'));
    await _tap(t, _control('Go to Home'));

    // The logo's "Show Home as" the same stage again: no crash, Simplified again.
    f.showHome(DemoHome.stage1);
    await _settle(t);
    expect(t.takeException(), isNull);
    await _tap(t, _control('My Account'));
    expect(_all('Simplified account. Upgrade'), findsOneWidget);
    await _settle(t, 30);
  });

  test('success flips the account to Regular with the new limits', () {
    final a = AccountState();
    expect((a.simplified, a.dailyLimit, a.monthlyLimit), (true, 50000, 200000));
    a.upgradeToRegular();
    expect((a.simplified, a.dailyLimit, a.monthlyLimit), (false, 500000, 2000000));
    a.dispose();
  });

  test('a new address needs its own proof; files read as format and size', () {
    final u = Upgrade(const UpgradeProfile())..begin();
    u
      ..pickType(ProofKind.address, 'Utility bill')
      ..uploaded(ProofKind.address, const ProofFile(name: 'bill.jpeg', bytes: 300 * 1024));
    expect(u.proof(ProofKind.address).file!.detail, 'JPG · 300 KB');
    u.changeAddress(
      const BdAddress(
        division: 'Dhaka',
        district: 'Dhaka',
        thana: 'Uttara',
        postOffice: 'Uttara',
        postCode: '1230',
        road: 'Road 7',
        house: 'House 3',
      ),
    );
    expect(u.has(ProofKind.address), isFalse);
    expect(u.proof(ProofKind.address).type, 'Utility bill');
    expect(u.address, 'House 3, Road 7, Uttara, Dhaka 1230');
    u.dispose();
  });
}
