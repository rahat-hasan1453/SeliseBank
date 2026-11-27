import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/account/account_state.dart';
import 'package:prime_now/features/bills/otp_sheet.dart';
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/dashboard/overlays/widget_sheets.dart' show GlassCircleButton;
import 'package:prime_now/features/login/login_screens.dart' show ReturningView;
import 'package:prime_now/features/login/scan_pay.dart';
import 'package:prime_now/features/onboarding/onboarding_data.dart';
import 'package:prime_now/features/onboarding/onboarding_flow.dart';
import 'package:prime_now/features/transfer/done_step.dart';
import 'package:prime_now/features/transfer/transfer_data.dart';
import 'package:prime_now/features/transfer/transfer_keypad.dart' show SlideToSend;
import 'package:prime_now/brand/brand_config.dart';

/// Scan & pay from the remembered-phone greeting: the check, the scanner,
/// paying the shop, and Home logged in.

final _now = DateTime(2026, 10, 20, 19, 41);

Future<void> _pump(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: home));
  await _settle(t);
}

/// The greeting for this phone's [owner].
Future<Onboarding> _greeting(WidgetTester t, PhoneOwner owner) async {
  final f = Onboarding(clock: () => _now)..pickOwner(owner);
  await _pump(t, OnboardingFlow(flow: f));
  expect(find.byType(ReturningView), findsOneWidget);
  return f;
}

Future<void> _settle(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _all(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _control(String label) => _all(label).last;
Finder _glass(String label) => find.byWidgetPredicate((w) => w is GlassCircleButton && w.label == label);
bool _enabled(WidgetTester t, String label) => t.widget<PNPressable>(_control(label)).onTap != null;

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

Future<void> _keys(WidgetTester t, String digits) async {
  for (final d in digits.split('')) {
    await t.tap(_control(d == '⌫' ? 'Delete' : d));
    await t.pump();
  }
  await _settle(t, 4);
}

/// Face ID / Touch ID: the check runs ~1.4s, then the scanner.
Future<void> _biometricThenScanner(WidgetTester t) async {
  await _tap(t, _control('Scan & pay'));
  await _settle(t, 16);
  expect(find.text('Scan & Pay'), findsOneWidget);
}

/// The debug sample: a Bangla QR for Thai Emerald.
Future<void> _scanShop(WidgetTester t) async {
  await _tap(t, _control('Use a sample QR'));
  await _settle(t, 6);
}

/// The slide: drag the knob across.
Future<void> _slide(WidgetTester t) async {
  expect(t.widget<SlideToSend>(find.byType(SlideToSend)).label, 'Slide to pay');
  final knob = find.descendant(of: find.byType(SlideToSend), matching: find.byType(GestureDetector)).first;
  await t.drag(knob, const Offset(400, 0));
  await _settle(t, 6);
}

void main() {
  testWidgets('mPIN only: Scan & pay asks the mPIN sheet, then the scanner; ✕ returns', (t) async {
    await _greeting(t, PhoneOwner.pin);
    await _tap(t, _control('Scan & pay'));
    expect(find.text('Enter your mPIN'), findsOneWidget);
    expect(find.text('To scan and pay'), findsOneWidget);
    // Told apart from logging in at a glance: the QR mark, not the log-in arrow.
    expect(find.byWidgetPredicate((w) => w is PNIcon && w.glyph == PNGlyph.qrCode), findsWidgets);
    expect(find.byWidgetPredicate((w) => w is PNIcon && w.glyph == PNGlyph.logIn), findsNothing);
    await _keys(t, '246813');
    await _settle(t, 6);
    expect(find.text('Scan & Pay'), findsOneWidget);
    // QR only before login: no "Enter manually".
    expect(_all('Enter manually'), findsNothing);
    await _tap(t, _glass('Close scanner'));
    expect(find.text('Scan & Pay'), findsNothing);
    expect(find.byType(ReturningView), findsOneWidget);
  });

  testWidgets('mPIN only: extra keys on the mPIN sheet don’t close the greeting', (t) async {
    await _greeting(t, PhoneOwner.pin);
    await _tap(t, _control('Scan & pay'));
    for (final d in '24681357'.split('')) {
      await t.tap(_control(d));
      await t.pump(const Duration(milliseconds: 20));
    }
    await _settle(t, 10);
    expect(find.text('Scan & Pay'), findsOneWidget);
    await _tap(t, _glass('Close scanner'));
    expect(find.byType(ReturningView), findsOneWidget);
  });

  testWidgets('Face ID: the check, then the scanner; the shop by name, locked', (t) async {
    await _greeting(t, PhoneOwner.face);
    await _biometricThenScanner(t);
    await _scanShop(t);
    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('Thai Emerald'), findsOneWidget);
    expect(find.text('Merchant · 1023 9000 0909 0230'), findsOneWidget);
    expect(find.text('${Brand.app} Transaction Account ••9621'), findsOneWidget);
    // To and From can't change here: not buttons.
    expect(find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith('To:')), findsNothing);
    expect(
      find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith('From:')),
      findsNothing,
    );

    // ✕ in the flow: back to the greeting, nothing paid.
    await _tap(t, _glass('Close'));
    await _settle(t, 4);
    expect(find.byType(ReturningView), findsOneWidget);
    expect(find.byType(DashboardScreen), findsNothing);
  });

  testWidgets('amount: zero holds Continue; over the balance says so', (t) async {
    await _pump(
      t,
      ScanPayView(shop: parseQr(sampleShopQr)!, name: 'Mariah Khatun', account: AccountState(balance: 5000)),
    );
    expect(find.text('How much?'), findsOneWidget);
    expect(_enabled(t, 'Continue'), isFalse);
    await _keys(t, '6000');
    expect(find.text('More than your available balance.'), findsOneWidget);
    expect(_enabled(t, 'Continue'), isFalse);
    await _keys(t, '⌫⌫⌫⌫');
    await _keys(t, '500');
    expect(_enabled(t, 'Continue'), isTrue);
    await _tap(t, _control('Continue'));
    expect(find.text('Ready to pay'), findsOneWidget);
    // No fee line.
    expect(find.text('Total'), findsOneWidget);
    expect(find.textContaining('fee'), findsNothing);
    // The amount pin re-asks.
    await _tap(t, _control('Amount: ৳500, Change'));
    expect(find.text('How much?'), findsOneWidget);
  });

  testWidgets('a dynamic QR carries the amount: straight to Ready to pay', (t) async {
    final qr = parseQr(
      sampleShopQr.replaceFirst(
        '5802BD',
        '54041250'
            '5802BD',
      ),
    )!;
    await _pump(t, ScanPayView(shop: qr, name: 'Mariah Khatun', account: AccountState()));
    expect(find.text('Ready to pay'), findsOneWidget);
    expect(find.text('৳1,250'), findsWidgets);
  });

  testWidgets('a QR amount over the balance: no slide, and it says so', (t) async {
    final qr = parseQr(sampleShopQr.replaceFirst('5802BD', '54049000' '5802BD'))!;
    await _pump(t, ScanPayView(shop: qr, name: 'Mariah Khatun', account: AccountState(balance: 5000)));
    expect(find.text('Ready to pay'), findsOneWidget);
    expect(find.text('More than your available balance.'), findsOneWidget);
    expect(find.byType(SlideToSend), findsNothing);
  });

  testWidgets('pay: Slide to pay, always the code, then the receipt; Go to Home is logged in', (t) async {
    final f = await _greeting(t, PhoneOwner.touch);
    await _biometricThenScanner(t);
    await _scanShop(t);
    await _keys(t, '5000');
    await _tap(t, _control('Continue'));
    await _slide(t);
    expect(find.byType(OtpSheet), findsOneWidget);
    expect(find.textContaining('Sent by SMS to'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('otp-field')), '123456');
    await _settle(t, 6);
    expect(find.text('Paying Thai Emerald…'), findsOneWidget);
    await _settle(t, 16);
    expect(find.byType(SuccessPage), findsOneWidget);
    expect(find.text('Payment successful'), findsOneWidget);
    expect(find.text('Thai Emerald'), findsOneWidget);
    // Only transfers and bills can be scheduled.
    expect(_all('Schedule'), findsNothing);
    // A double tap on Go to Home closes the receipt once.
    await t.tap(_control('Go to Home'));
    await t.pump(const Duration(milliseconds: 30));
    await t.tap(_control('Go to Home'), warnIfMissed: false);
    await _settle(t, 10);
    // (The second tap may land on the Dock's Bangla QR, under the button.)
    expect(find.byType(SuccessPage), findsNothing);
    expect(find.byType(DashboardScreen, skipOffstage: false), findsOneWidget);
    expect(f.screen, ObScreen.home);
    await _settle(t, 30);
  });

  testWidgets('Back while paying stays; Back from the paid receipt is Go to Home; the account is debited', (t) async {
    final account = AccountState(balance: 10000);
    bool? result;
    await _pump(
      t,
      Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () async {
              result = await Navigator.of(context).push<bool>(
                MaterialPageRoute<bool>(
                  builder: (_) => ScanPayView(shop: parseQr(sampleShopQr)!, name: 'Mariah Khatun', account: account),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await _tap(t, find.text('open'));
    await _keys(t, '2500');
    await _tap(t, _control('Continue'));
    await _slide(t);
    await t.enterText(find.byKey(const ValueKey('otp-field')), '123456');
    await _settle(t, 4);
    expect(find.text('Paying Thai Emerald…'), findsOneWidget);
    // Android Back mid-payment does nothing: the money may be moving.
    await t.binding.handlePopRoute();
    await _settle(t, 16);
    expect(find.text('Payment successful'), findsOneWidget);
    expect(account.balance, 7500);
    // Android Back on the receipt: Go to Home.
    await t.binding.handlePopRoute();
    await _settle(t, 6);
    expect(result, isTrue);
  });

  testWidgets('the greeting does one thing at a time: a double tap on Scan & pay opens one check', (t) async {
    await _greeting(t, PhoneOwner.face);
    await t.tap(_control('Scan & pay'));
    await t.tap(_control('Scan & pay'), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Face ID'), findsOneWidget);
    await _settle(t, 16);
    expect(find.text('Scan & Pay'), findsOneWidget);
    await _tap(t, _glass('Close scanner'));
    expect(find.byType(ReturningView), findsOneWidget);
    // And it's free again afterwards.
    await _tap(t, _control('Scan & pay'));
    await _settle(t, 16);
    expect(find.text('Scan & Pay'), findsOneWidget);
  });

  testWidgets('mPIN only: a tap outside the Scan & pay sheet leaves the greeting', (t) async {
    await _greeting(t, PhoneOwner.pin);
    await _tap(t, _control('Scan & pay'));
    expect(find.text('To scan and pay'), findsOneWidget);
    await t.tapAt(const Offset(195, 120));
    await _settle(t);
    expect(find.text('To scan and pay'), findsNothing);
    expect(find.byType(ReturningView), findsOneWidget);
    // Not busy any more.
    await _tap(t, _control('Scan & pay'));
    expect(find.text('To scan and pay'), findsOneWidget);
  });

  testWidgets('a failed payment: Try again, or Close back out', (t) async {
    var closed = false;
    await _pump(
      t,
      Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<bool>(
                  builder: (_) => ScanPayView(
                    shop: parseQr(sampleShopQr)!,
                    name: 'Mariah Khatun',
                    account: AccountState(),
                    pay: (_) async => 'The shop’s bank didn’t respond',
                  ),
                ),
              );
              closed = true;
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await _tap(t, find.text('open'));
    await _keys(t, '200');
    await _tap(t, _control('Continue'));
    await _slide(t);
    await t.enterText(find.byKey(const ValueKey('otp-field')), '123456');
    await _settle(t, 10);
    expect(find.text('Payment didn’t go through'), findsOneWidget);
    // Try again is the primary button; Close stays plain text under it.
    expect(find.widgetWithText(PNButton, 'Try again'), findsOneWidget);
    await _tap(t, _control('Try again'));
    expect(find.text('Ready to pay'), findsOneWidget);
    await _slide(t);
    await t.enterText(find.byKey(const ValueKey('otp-field')), '123456');
    await _settle(t, 10);
    await _tap(t, _control('Close'));
    await _settle(t, 6);
    expect(closed, isTrue);
  });
}
