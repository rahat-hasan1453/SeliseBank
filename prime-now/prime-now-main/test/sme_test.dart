import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/settings/settings_data.dart';
import 'package:prime_now/features/sme/sme_data.dart';
import 'package:prime_now/features/sme/sme_screen.dart';
import 'package:prime_now/features/upgrade/upgrade_data.dart';

/// Business (SME): one business per person. Set up its access, open its
/// account in five steps, the bank's review; once open, its SME mPIN (or
/// Face ID) enters business mode. Forgot and Change SME mPIN.

late Sme _sme;
var _entered = 0;

Future<void> _pump(WidgetTester t, {SmeDemo demo = SmeDemo.active, SmePage? start}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  _entered = 0;
  _sme = Sme(demo: demo);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => openSme(
                context,
                sme: _sme,
                profile: const SettingsProfile(),
                pick: (s) async => ProofFile(name: 'doc-${s.name}.pdf', bytes: 400000),
                onEnter: () => _entered++,
                start: start,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('Open'));
  await _settle(t);
}

Future<void> _settle(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _press(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f.last);
  await t.pump();
  await t.tap(f.last);
  await _settle(t);
}

Future<void> _keys(WidgetTester t, String digits) async {
  for (final d in digits.split('')) {
    await t.tap(_press(d).last);
    await t.pump(const Duration(milliseconds: 50));
  }
  await _settle(t, 6);
}

Finder get _field => find.byKey(const ValueKey('ob-field'));

Future<void> _answer(WidgetTester t, String text, {String button = 'Continue'}) async {
  await t.enterText(_field.last, text);
  await t.pump();
  await _tap(t, find.widgetWithText(PNButton, button));
}

Future<void> _otp(WidgetTester t) async {
  await t.enterText(find.byType(TextField).last, '123456');
  await _settle(t, 14);
}

Future<void> _upload(WidgetTester t, String what) async {
  await _tap(t, _press('Upload $what'));
  await _tap(t, find.text('Choose File'));
}

void main() {
  testWidgets('no business yet: intro → name → code → mPIN twice → ready → all five steps → open', (t) async {
    await _pump(t, demo: SmeDemo.notOpened);
    expect(find.text('Create SME access'), findsOneWidget);

    await _tap(t, find.text('Create SME access'));
    expect(find.text('What’s the business called?'), findsOneWidget);
    await _answer(t, 'Karim Stores');
    expect(find.text('Confirm it’s you'), findsOneWidget);
    await _tap(t, find.text('Send code'));
    await _otp(t);

    // No extra mPIN to get in: it's set here.
    expect(find.text('Create an SME mPIN'), findsOneWidget);
    await _keys(t, '482915');
    expect(find.text('Type it again'), findsOneWidget);
    await _keys(t, '482915');
    expect(find.text('Karim Stores has its own login now. Next, open its business account. It takes about 5 minutes.'),
        findsOneWidget);

    // 1 · Documents: Continue only once both are in.
    await _tap(t, find.text('Open business account'));
    expect(find.text('Upload the business documents'), findsOneWidget);
    await _upload(t, 'bin certificate');
    await _upload(t, 'trade licence');
    await _tap(t, find.widgetWithText(PNButton, 'Continue'));

    // 2 · Business details, one question at a time.
    await _tap(t, find.text('Retailer'));
    await _answer(t, '123456789012');
    await _answer(t, '2400000');
    await _answer(t, '90000');
    await _tap(t, find.text('2 to 10'));
    await _answer(t, '0');
    expect(find.text('All correct?'), findsOneWidget);
    await _tap(t, find.widgetWithText(PNButton, 'Continue'));

    // 3 · Face check.
    await _tap(t, find.text('Start face check'));
    await _settle(t, 100);

    // 4 · Nominees: the personal account's.
    expect(find.text('Who are the nominees?'), findsOneWidget);
    await _tap(t, find.text('Same as my personal account'));
    await _tap(t, find.widgetWithText(PNButton, 'Continue'));

    // 5 · Check and open.
    expect(find.text('Check and open'), findsOneWidget);
    expect(find.text('Retailer'), findsOneWidget);
    await _tap(t, find.widgetWithText(PNButton, 'Open business account'));
    await _settle(t, 20);
    expect(find.text('Show Merchant QR'), findsOneWidget);
    // It opens the Merchant QR, never the personal My QR.
    await _tap(t, find.text('Show Merchant QR'));
    await _settle(t, 8);
    expect(find.text('Merchant QR'), findsOneWidget);
    expect(find.text('My QR'), findsNothing);
    Navigator.of(t.element(find.text('Merchant QR'))).pop();
    await _settle(t, 8);
    final b = _sme.current!;
    expect(b.status, SmeStatus.open);
    expect(b.done, SmeStep.values.toSet());

    // Into business mode, at its empty state.
    await _tap(t, find.text('Go to business home'));
    expect(_entered, 1);
  });

  testWidgets('opening part-way: straight to Finish opening (no list, no mPIN); ✕ on a step keeps it', (t) async {
    await _pump(t, demo: SmeDemo.opening);
    expect(find.text('Finish opening the account'), findsOneWidget);
    expect(find.text('Your businesses'), findsNothing);
    // A plain heading: no switcher.
    expect(find.byWidgetPredicate((w) => w is PNIcon && w.glyph == PNGlyph.chevronDown), findsNothing);
    expect(find.text('Continue: Business details'), findsOneWidget);
    await _tap(t, find.text('Continue: Business details'));
    expect(find.text('What kind of business is it?'), findsOneWidget);
    await _tap(t, find.text('Trader'));
    await _tap(t, _press('Close'));
    expect(_sme.page, SmePage.home);
    expect(_sme.current!.type, 'Trader');
    await _settle(t, 50);
  });

  testWidgets('high-risk application ends at the bank’s review; approved, Business asks its SME mPIN', (t) async {
    await _pump(t, demo: SmeDemo.opening);
    _sme.reviewNext = true;
    final b = _sme.current!
      ..done.addAll({SmeStep.details, SmeStep.face, SmeStep.nominees})
      ..type = 'Trader'
      ..sameNominees = true;
    _sme.go(SmePage.review);
    await _settle(t);
    await _tap(t, find.widgetWithText(PNButton, 'Open business account'));
    await _settle(t, 20);
    expect(find.textContaining('We’re checking', findRichText: true), findsOneWidget);
    await _tap(t, find.text('Done'));
    expect(find.text('Under review'), findsOneWidget);
    _sme.approve(b);
    expect(_sme.startPage, SmePage.unlock);
    await _settle(t);
  });

  testWidgets('open: the SME mPIN every time, ✕ only; the right six digits enter business', (t) async {
    await _pump(t);
    expect(find.text('Business', findRichText: true), findsOneWidget);
    expect(find.text('Enter your 6-digit SME mPIN.'), findsOneWidget);
    expect(_press('Close'), findsOneWidget);
    expect(_press('Back'), findsNothing);
    await _keys(t, '111111');
    expect(_entered, 1);
  });

  testWidgets('no Face ID or Touch ID for business: the SME mPIN only', (t) async {
    await _pump(t);
    expect(find.text('Enter your 6-digit SME mPIN.'), findsOneWidget);
    await _settle(t, 30);
    expect(_entered, 0);
  });

  testWidgets('wrong SME mPIN shakes; Forgot resets it with a code and opens the business', (t) async {
    await _pump(t);
    _sme.wrongPinNext = true;
    await _keys(t, '111111');
    expect(find.text('Wrong SME mPIN. 2 tries left.'), findsOneWidget);
    expect(_entered, 0);
    await _tap(t, find.text('Forgot SME mPIN?'));
    expect(find.text('Reset the SME mPIN'), findsOneWidget);
    await _tap(t, find.text('Send code'));
    await _otp(t);
    expect(find.text('Set a new SME mPIN'), findsOneWidget);
    await _keys(t, '583920');
    await _keys(t, '583920');
    expect(_entered, 1);
    await _settle(t, 50);
  });

  testWidgets('from business Settings: Change SME mPIN, current then new twice, closes back', (t) async {
    await _pump(t, start: SmePage.changeCurrent);
    expect(find.text('Enter your current SME mPIN'), findsOneWidget);
    await _keys(t, '111111');
    expect(find.text('Choose a new SME mPIN'), findsOneWidget);
    await _keys(t, '583920');
    await _keys(t, '583920');
    expect(find.byType(SmeApp), findsNothing);
    expect(find.text('Open'), findsOneWidget);
    expect(_entered, 0);
    await _settle(t, 50);
  });

  testWidgets('Forgot then ✕ goes back to the locked screen, not into the business', (t) async {
    await _pump(t);
    await _tap(t, find.text('Forgot SME mPIN?'));
    expect(_press('Close'), findsNothing); // opened in place: ‹ only
    await _tap(t, find.text('Send code'));
    await _otp(t);
    await _tap(t, _press('Close'));
    expect(_sme.page, SmePage.unlock);
    expect(_entered, 0);
  });

  testWidgets('cancel the application: back to the intro', (t) async {
    await _pump(t, demo: SmeDemo.opening);
    await _tap(t, find.text('Cancel this application'));
    await _tap(t, find.text('Cancel application'));
    expect(_sme.current, isNull);
    expect(_sme.page, SmePage.intro);
    await _settle(t, 50);
  });

  testWidgets('the business name can be corrected in Business details', (t) async {
    await _pump(t, demo: SmeDemo.opening);
    await _tap(t, find.text('Continue: Business details'));
    await _tap(t, find.text('Rahman Traders'));
    await _answer(t, 'Rahman Traders Ltd');
    expect(_sme.current!.name, 'Rahman Traders Ltd');
    expect(find.text('What kind of business is it?'), findsOneWidget);
  });
}
