import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../design_system/design_system.dart';
import '../addmoney/add_money_data.dart' show titleCase;
import '../../brand/brand_config.dart';

/// The receive QR card (white, never glass, so it always scans): the NOW
/// mark and the Bangla QR logo on top, the code, then whose it is. My QR,
/// Merchant QR and My Account's Your QR all use it. The Bangla QR logo is
/// branding only until the client supplies Bangladesh Bank's payload.
class MyQrCard extends StatelessWidget {
  const MyQrCard({super.key, required this.name, required this.last4, this.payload});
  final String name, last4;

  /// The account's pay link (null: a placeholder link).
  final String? payload;

  static const _ink = Color(0xFF1B1530);
  static const _grey = Color(0xFF8A8494);

  /// What the code carries: the account's pay link, or a placeholder.
  String get data => payload ?? 'primenow://pay?to=$last4&name=${Uri.encodeComponent(name)}';

  @override
  Widget build(BuildContext context) {
    // "MARIAH KHATUN" reads as a name; a business name keeps its own casing.
    final who = name == name.toUpperCase() ? titleCase(name) : name;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const PNLogoMark(width: 40),
              const Spacer(),
              Semantics(
                label: 'Bangla QR',
                image: true,
                child: Image.asset('assets/account/bangla_qr.png', height: 34, filterQuality: FilterQuality.high),
              ),
            ],
          ),
          const SizedBox(height: 16),
          QrImageView(
            data: data,
            size: 210,
            padding: EdgeInsets.zero,
            errorCorrectionLevel: QrErrorCorrectLevel.H,
            backgroundColor: Colors.white,
            eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: _ink),
            dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: _ink),
            semanticsLabel: 'Your ${Brand.app} QR code',
          ),
          // Whose it is, under the code: it balances the logos above.
          const SizedBox(height: 18),
          Text(
            who,
            textAlign: TextAlign.center,
            style: PNTypography.title.copyWith(color: _ink),
          ),
          const SizedBox(height: 1),
          Text('${Brand.app} •• $last4', style: PNTypography.caption1.copyWith(color: _grey)),
        ],
      ),
    );
  }
}
