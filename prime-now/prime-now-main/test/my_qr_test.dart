import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/account/my_qr_card.dart';
import 'package:prime_now/features/settings/settings_screen.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:prime_now/brand/brand_config.dart';

Future<void> _open(
  WidgetTester t, {
  required String name,
  required String last4,
  bool merchant = false,
  String? data,
}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => showMyQr(context, name: name, last4: last4, merchant: merchant, data: data),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('My QR: the N, the Bangla QR logo, a generated QR, the name in Title Case and the account', (t) async {
    await _open(t, name: 'MARIAH KHATUN', last4: '9621');
    expect(find.text('My QR'), findsOneWidget);
    final card = find.byType(MyQrCard);
    expect(find.descendant(of: card, matching: find.byType(PNLogoMark)), findsOneWidget);
    final logo = t.widget<Image>(find.descendant(of: card, matching: find.byType(Image)).first);
    expect((logo.image as AssetImage).assetName, 'assets/account/bangla_qr.png');
    expect(logo.height, 34);
    final qr = t.widget<QrImageView>(find.byType(QrImageView));
    expect(qr.size, 210);
    expect(qr.errorCorrectionLevel, QrErrorCorrectLevel.H);
    expect(t.widget<MyQrCard>(find.byType(MyQrCard)).data, contains('9621'));
    expect(find.text('Mariah Khatun'), findsOneWidget);
    expect(find.text('${Brand.app} •• 9621'), findsOneWidget);
    // The sheet around it is unchanged.
    expect(find.text('Save image'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Merchant QR: the same card with the business name as it is written', (t) async {
    await _open(t, name: 'Rahman Traders', last4: '4471', merchant: true);
    expect(find.text('Merchant QR'), findsOneWidget);
    expect(find.byType(MyQrCard), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('Rahman Traders'), findsOneWidget);
    expect(find.text('${Brand.app} •• 4471'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the code carries the pay link when there is one', (t) async {
    await _open(t, name: 'MARIAH KHATUN', last4: '9621', data: 'primenow://pay?ac=290122309621');
    expect(t.widget<MyQrCard>(find.byType(MyQrCard)).data, 'primenow://pay?ac=290122309621');
  });
}
