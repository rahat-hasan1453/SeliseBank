import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/bills/otp_sheet.dart';

/// The shared code sheet: a wrong code, an expired one, and too many wrong
/// codes (every module that asks for a code gets these).

final _results = <bool?>[];

Future<void> _pump(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  _results.clear();
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async => _results.add(await showOtpSheet(context)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await _settle(t);
}

Future<void> _settle(WidgetTester t, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _code(WidgetTester t, String code) async {
  await t.enterText(find.byKey(const ValueKey('otp-field')), code);
  await _settle(t);
}

String _field(WidgetTester t) => t.widget<TextField>(find.byKey(const ValueKey('otp-field'))).controller!.text;

void main() {
  testWidgets('a wrong code says how many tries are left and clears; the third closes with false', (t) async {
    await _pump(t);
    await _code(t, wrongOtp);
    expect(find.byType(OtpSheet), findsOneWidget);
    expect(find.text('That code isn’t right. 2 tries left.'), findsOneWidget);
    expect(_field(t), isEmpty);
    // Typing again clears the message.
    await _code(t, '12');
    expect(find.textContaining('isn’t right'), findsNothing);
    await _code(t, wrongOtp);
    expect(find.text('That code isn’t right. 1 try left.'), findsOneWidget);
    await _code(t, wrongOtp);
    expect(find.byType(OtpSheet), findsNothing);
    expect(find.text('Too many wrong codes'), findsOneWidget);
    await t.tap(find.text('OK'));
    await _settle(t);
    expect(_results, [false]);
  });

  testWidgets('an expired code isn’t an attempt, and Resend is ready at once', (t) async {
    await _pump(t);
    expect(find.textContaining('Resend code in'), findsOneWidget);
    await _code(t, expiredOtp);
    expect(find.text('That code has expired. Tap Resend code for a new one.'), findsOneWidget);
    expect(find.text('Resend code'), findsOneWidget);
    await _code(t, wrongOtp);
    expect(find.text('That code isn’t right. 2 tries left.'), findsOneWidget);
    await _code(t, '246810');
    expect(find.byType(OtpSheet), findsNothing);
    expect(_results, [true]);
  });

  testWidgets('closing it returns null and shows nothing', (t) async {
    await _pump(t);
    await t.tapAt(const Offset(195, 60));
    await _settle(t);
    expect(find.byType(OtpSheet), findsNothing);
    expect(find.text('Too many wrong codes'), findsNothing);
    expect(_results, [null]);
  });
}
