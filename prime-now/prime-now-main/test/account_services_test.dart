import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/account/account_state.dart';
import 'package:prime_now/features/bills/otp_sheet.dart';
import 'package:prime_now/features/onboarding/onboarding_ui.dart' show ObPage;
import 'package:prime_now/features/savings/savings_data.dart';
import 'package:prime_now/features/savings/savings_products.dart';
import 'package:prime_now/features/services/certificate_flow.dart';
import 'package:prime_now/features/services/services_data.dart';
import 'package:prime_now/features/services/services_screen.dart';
import 'package:prime_now/features/services/services_ui.dart';
import 'package:prime_now/features/services/tax_return_flow.dart';
import 'package:prime_now/features/settings/settings_data.dart';
import 'package:prime_now/features/transfer/flow_ui.dart';
import 'package:prime_now/features/upgrade/upgrade_data.dart' show ProofFile;
import 'package:prime_now/features/upgrade/upgrade_screen.dart' show pickProofFile, proofPicker;
import 'package:prime_now/brand/brand_config.dart';

final _today = DateTime(2026, 10, 18, 11, 42);

late AccountServices _s;

/// App Settings with a button into Account Services (so the page can close
/// back to it).
Future<void> _pump(WidgetTester t, {SettingsStage stage = SettingsStage.open}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  final settings = SettingsState(SettingsProfile(stage: stage));
  final account = AccountState();
  final book = SavingsBook(fixedToday: _today);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                CupertinoPageRoute<void>(
                  builder: (_) => ObPage(
                    child: AccountServicesPage(settings: settings, account: account, services: _s, book: book),
                  ),
                ),
              ),
              child: const Text('App Settings'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('App Settings'));
  await _settle(t);
}

Future<void> _settle(WidgetTester t, [int n = 14]) async {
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

PinnedCard _pin(WidgetTester t, String label) =>
    t.widget<PinnedCard>(find.byWidgetPredicate((w) => w is PinnedCard && w.label == label));

void main() {
  setUp(() {
    _s = AccountServices(clock: () => _today);
    taxReturnOnFile = false;
    proofPicker = (s) async => const ProofFile(name: 'Acknowledgement_2025-26.pdf', bytes: 348160);
  });
  tearDown(() {
    taxReturnOnFile = false;
    proofPicker = pickProofFile;
  });

  testWidgets('the page: interest, four certificates, the upload, the note', (t) async {
    await _pump(t);
    expect(find.text('Paid into your Transaction Account every month'), findsOneWidget);
    for (final c in Cert.values) {
      expect(find.text('${c.title} certificate'), findsOneWidget);
    }
    expect(find.text('Your balance right now, on ${Brand.bank} letterhead'), findsOneWidget);
    expect(find.text('Your proof of submission for this year'), findsOneWidget);
    expect(find.text('Certificates are free and ready in seconds, as a PDF you can share or save.'), findsOneWidget);
  });

  testWidgets('monthly interest: the switch asks first, then an OTP; off, it explains', (t) async {
    await _pump(t);
    await t.tap(find.byType(CupertinoSwitch));
    await _settle(t);
    // It didn't flip: it asked.
    expect(_s.interestOn, isTrue);
    expect(find.text('Stop monthly interest?'), findsOneWidget);
    expect(find.text('We’ll send a code to +880 17•• ••• 902 to confirm it’s you.'), findsOneWidget);
    await _tap(t, _all('Keep earning interest'));
    expect(_s.interestOn, isTrue);

    await t.tap(find.byType(CupertinoSwitch));
    await _settle(t);
    await _tap(t, _all('Stop interest'));
    expect(find.byType(OtpSheet), findsOneWidget);
    expect(find.text('Sent by SMS to +880 17•• ••• 902'), findsOneWidget);
    await t.showKeyboard(find.byKey(const ValueKey('otp-field')));
    t.testTextInput.updateEditingValue(const TextEditingValue(text: '123456'));
    await _settle(t);
    expect(_s.interestOn, isFalse);
    expect(find.text('Monthly interest is off'), findsOneWidget); // the toast
    expect(find.text('Off since 18 Oct 2026 · turn it on again at a branch'), findsOneWidget);
    await _settle(t, 30);

    // Off: the row explains how to turn it back on (not in the app).
    await _tap(t, _startsWith('Monthly interest'));
    expect(find.text('Since 18 Oct 2026. Your Transaction Account doesn’t earn interest.'), findsOneWidget);
    expect(find.text('To turn it back on, visit any ${Brand.bank} branch or call ${Brand.hotline}.'), findsOneWidget);
    await _tap(t, find.widgetWithText(PNButton, 'Got it'));
    expect(_s.interestOn, isFalse);
  });

  testWidgets('one account only: the account question is skipped and its pin locked', (t) async {
    _s.onlyTransaction = true;
    await _pump(t);
    expect(find.text('You don’t have an FD or DPS yet'), findsOneWidget);
    await _tap(t, _startsWith('Tax certificate'));
    final pin = _pin(t, 'Account');
    expect(pin.value, 'Transaction Account •• 9621');
    expect(pin.locked, isTrue);
    expect(pin.onEdit, isNull);
    expect(pin.detail, onlyOne);
    expect(find.text('Which financial year?'), findsOneWidget);
    expect(find.text('Which account?'), findsNothing);

    await t.tap(_startsWith('2025–26').last);
    // The pick settles (~0.35s); then a second of preparing.
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(_pin(t, 'Financial year').detail, 'Jul 2025 – Jun 2026');
    expect(find.text('Preparing your certificate…'), findsOneWidget);
    expect(find.byType(PaperPlaceholder), findsOneWidget);
    await _settle(t);
    expect(find.text('Your certificate is ready'), findsOneWidget);
    expect(find.text('TAX CERTIFICATE'), findsOneWidget);
    // No return on file: 15%.
    expect(find.text('৳963 · 15%'), findsOneWidget);
    expect(find.text('6918 0082 8215'), findsWidgets);
    expect(find.widgetWithText(PNButton, 'Share'), findsOneWidget);
    expect(_all('Save to Files'), findsOneWidget);

    // Changing the year asks it again and makes it again.
    await _tap(t, _startsWith('Financial year'));
    expect(find.text('Which financial year?'), findsOneWidget);
    expect(find.text('Your certificate is ready'), findsNothing);
    await _settle(t, 30);
  });

  testWidgets('scheme with no FD or DPS: a sheet instead of the flow', (t) async {
    _s.onlyTransaction = true;
    await _pump(t);
    await _tap(t, _startsWith('Scheme certificate'));
    expect(find.text('No FD or DPS yet'), findsOneWidget);
    expect(find.byType(CertificateFlow), findsNothing);
    await _tap(t, _all('Not now'));
    expect(find.text('No FD or DPS yet'), findsNothing);
  });

  testWidgets('a picked answer lands as a pin; pins already there don’t animate again', (t) async {
    await _pump(t);
    await _tap(t, _startsWith('Tax certificate'));
    expect(find.text('Which account?'), findsOneWidget);
    await _tap(t, _startsWith('Fixed Deposit'));
    LandingPin landing(String label) => t.widget<LandingPin>(
      find.ancestor(
        of: find.byWidgetPredicate((w) => w is PinnedCard && w.label == label),
        matching: find.byType(LandingPin),
      ),
    );
    expect(landing('Account').landed, isTrue);
    expect(_pin(t, 'Account').onEdit, isNotNull);
    await _tap(t, _startsWith('2024–25'));
    expect(landing('Account').landed, isFalse);
    expect(landing('Financial year').landed, isTrue);
    await _settle(t, 30);
  });

  testWidgets('solvency: everything counted to begin with, a live total, one certificate', (t) async {
    await _pump(t);
    await _tap(t, _startsWith('Solvency certificate'));
    expect(find.text('Which accounts should count?'), findsOneWidget);
    final state = t.state(find.byType(CertificateFlow));
    expect(state, isNotNull);
    // Transaction Account ৳86,000.35 + My Savings' four active holdings.
    expect(find.text('৳3,32,500.35'), findsOneWidget);
    await _tap(t, _startsWith('Fixed Deposit · 2104410584302, '));
    expect(find.text('৳1,82,500.35'), findsOneWidget);
    await _tap(t, find.widgetWithText(PNButton, 'Continue'));
    expect(_pin(t, 'Counted').value, '4 accounts · ৳1,82,500.35');
    await _settle(t);
    expect(find.text('SOLVENCY CERTIFICATE'), findsOneWidget);
    expect(find.text('Accounts counted'), findsOneWidget);
    expect(find.text('৳1,82,500.35'), findsWidgets);
    expect(find.text('Scan to verify'), findsOneWidget);
    expect(find.text('It carries a QR code embassies can scan to check it.'), findsOneWidget);
    // One combined amount on one paper, every counted account listed.
    expect(find.text('ACCOUNTS CONSIDERED'), findsOneWidget);
    expect(find.byType(CertificatePaper), findsOneWidget);

    // Nothing ticked: Continue is off.
    await _tap(t, _startsWith('Counted'));
    for (final label in ['Transaction Account', 'Fixed DPS', 'Flexi DPS', 'Fixed Deposit']) {
      for (final e in _startsWith(label).evaluate().toList()) {
        if ((e.widget as PNPressable).semanticLabel!.endsWith(', counted')) {
          await t.tap(find.byWidget(e.widget));
          await t.pump();
        }
      }
    }
    await _settle(t);
    expect(t.widget<PNButton>(find.widgetWithText(PNButton, 'Continue')).onPressed, isNull);
    await _settle(t, 30);
  });

  testWidgets('the certificate opens full size, with Share and Save to Files', (t) async {
    await _pump(t);
    await _tap(t, _startsWith('Balance certificate'));
    await _tap(t, _startsWith('Transaction Account'));
    await _settle(t);
    expect(find.text('BALANCE CONFIRMATION CERTIFICATE'), findsOneWidget);
    expect(find.text('18 Oct 2026, 11:42 AM'), findsWidgets);
    await _tap(t, _all('Open the certificate full size'));
    expect(find.byType(CertificatePaper), findsNWidgets(2));
    expect(find.byWidgetPredicate((w) => w is CertificatePaper && w.large), findsOneWidget);
    expect(find.widgetWithText(PNButton, 'Share'), findsWidgets);
    await _settle(t, 30);
  });

  test('the certificate is a real PDF', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final s = AccountServices(clock: () => _today);
    final c = makeCertificate(
      Cert.solvency,
      s: s,
      name: 'Mariah Khatun',
      address: 'House 20/3, Road 03, Dhanmondi, Dhaka 1209',
      accounts: const [
        ServiceAccount(
          id: 'a',
          title: 'Transaction Account',
          line: '',
          number: '2901 2230 9621',
          balance: 86000.35,
          yearInterest: 0,
        ),
      ],
    );
    expect(c.fileName, 'Solvency_Certificate_SOL-2026-00715.pdf');
    final bytes = await certificatePdf(c);
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  testWidgets('tax return with the TIN on file: locked TIN, year, slip, submit, being checked', (t) async {
    await _pump(t);
    await _tap(t, _startsWith('Upload tax return'));
    final tin = _pin(t, 'TIN');
    expect((tin.value, tin.locked, tin.detail), ('6918 0082 8215', true, 'From your ${Brand.bank} record'));
    expect(find.text('Which year’s return is it?'), findsOneWidget);
    await _tap(t, _startsWith('2025–26'));
    expect(_pin(t, 'Income year').detail, 'Return due by 30 Nov 2026');
    expect(find.text('Add your acknowledgement slip'), findsOneWidget);
    expect(t.widget<PNButton>(find.widgetWithText(PNButton, 'Submit')).onPressed, isNull);

    await _tap(t, _all('Upload the slip'));
    await t.tap(find.text('Choose File'));
    await _settle(t);
    expect(find.text('Acknowledgement_2025-26.pdf'), findsOneWidget);
    expect(find.text('PDF · 340 KB'), findsOneWidget);
    await _tap(t, _all('Remove this file'));
    expect(find.text('Acknowledgement_2025-26.pdf'), findsNothing);
    await _tap(t, _all('Upload the slip'));
    await t.tap(find.text('Choose File'));
    await _settle(t);

    await _tap(t, find.widgetWithText(PNButton, 'Submit'));
    expect(find.text('We’ll check your 2025–26 slip within 2 working days and let you know.'), findsOneWidget);
    expect(taxReturnOnFile, isTrue);
    await _tap(t, find.widgetWithText(PNButton, 'Done'));
    expect(find.text('2025–26 · being checked'), findsOneWidget);
    expect(find.text('Checking'), findsOneWidget);
    _s.verifyReturn();
    await _settle(t);
    expect(find.text('2025–26 · on file'), findsOneWidget);
  });

  testWidgets('tax return without a TIN: asked first, 12 digits, then pinned', (t) async {
    _s.tinOnFile = false;
    await _pump(t);
    await _tap(t, _startsWith('Upload tax return'));
    expect(find.text('What’s your TIN?'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('ob-field')), '69180082');
    await t.pump();
    expect(t.widget<PNButton>(find.widgetWithText(PNButton, 'Continue')).onPressed, isNull);
    await t.enterText(find.byKey(const ValueKey('ob-field')), '691800828299');
    await t.pump();
    await _tap(t, find.widgetWithText(PNButton, 'Continue'));
    final tin = _pin(t, 'TIN');
    expect((tin.value, tin.locked), ('6918 0082 8299', false));
    expect(find.text('Which year’s return is it?'), findsOneWidget);
    await _settle(t, 30);
  });

  testWidgets('stage guard: without an account, Account Services closes back', (t) async {
    await _pump(t, stage: SettingsStage.noAccount);
    expect(find.byType(AccountServicesPage), findsNothing);
    expect(find.text('App Settings'), findsOneWidget);
  });

  testWidgets('the demo sheet: hold the title; the cases switch', (t) async {
    await _pump(t);
    await t.longPress(find.byType(PNAccentTitle).last);
    await _settle(t);
    expect(find.text('What does Mariah hold?'.toUpperCase()), findsOneWidget);
    await _tap(t, _startsWith('Only the Transaction Account'));
    expect(_s.onlyTransaction, isTrue);
    // The sheet stays open: several cases can be set at once.
    await _tap(t, _startsWith('Already turned off'));
    expect(_s.interestOn, isFalse);
    await t.tapAt(const Offset(195, 100)); // close it
    expect(find.text('Off since 2 Sep 2026 · turn it on again at a branch'), findsOneWidget);
    expect(find.byType(TaxReturnFlow), findsNothing);
  });
}
