import 'package:flutter/widgets.dart';

import '../design_system/theme/pn_skins.dart';

/// Everything that makes the app one bank's app: its names, contact line,
/// logo mark and default colour family. Change [Brand.current] (or pick
/// another in Settings) and the whole app follows.
///
/// Screens never write a bank's name themselves: they read [Brand.app],
/// [Brand.bank] or [Brand.legal].
@immutable
class BrandConfig {
  const BrandConfig({
    required this.id,
    required this.appName,
    required this.bankName,
    required this.legalName,
    required this.hotline,
    required this.markTop,
    required this.markBottom,
    required this.skin,
    this.assistantName = 'Nova',
    this.assistantRing = const (Color(0xFF18C9FF), Color(0xFFFF5266)),
  });

  /// Saved on the device to remember the picked brand.
  final String id;

  /// The app's own name ("Log out of …?", "… •• 9621", receipts).
  final String appName;

  /// The bank, where the bank itself acts ("… needs proof of income").
  final String bankName;

  /// The registered name on certificates and payment receipts.
  final String legalName;

  /// The call-centre number.
  final String hotline;

  /// The logo mark's gradient, top to bottom.
  final Color markTop;
  final Color markBottom;

  /// The colour family the app opens in.
  final PNSkin skin;

  /// The chat assistant's name, and its orb's ring colours (main, accent).
  final String assistantName;
  final (Color, Color) assistantRing;

  /// The app's own brand: NCC Always.
  static const demo = BrandConfig(
    id: 'demo',
    appName: kBrandApp,
    bankName: kBrandBank,
    legalName: kBrandLegal,
    hotline: kBrandHotline,
    markTop: Color(0xFF7FB2FF),
    markBottom: Color(0xFF3D6BF2),
    skin: PNSkin.blue,
  );

  /// Sample brands for the pitch: the same app, re-branded in one tap.
  static const emerald = BrandConfig(
    id: 'emerald',
    appName: 'Emerald Bank',
    bankName: 'Emerald Bank',
    legalName: 'Emerald Bank PLC',
    hotline: '16100',
    markTop: Color(0xFF97F26F),
    markBottom: Color(0xFF3FB950),
    skin: PNSkin.black,
  );

  static const rose = BrandConfig(
    id: 'rose',
    appName: 'Rose Bank',
    bankName: 'Rose Bank',
    legalName: 'Rose Bank PLC',
    hotline: '16200',
    markTop: Color(0xFFFF9EC7),
    markBottom: Color(0xFFE0457B),
    skin: PNSkin.pink,
  );

  static const all = [demo, emerald, rose];

  static BrandConfig byId(String? id) => all.firstWhere((b) => b.id == id, orElse: () => demo);
}

/// The demo brand's names as compile-time constants, for copy that must be
/// const (sample data, enum labels). These don't follow a live brand switch;
/// everything else reads [Brand].
const kBrandApp = 'NCC Always';
const kBrandBank = 'NCC Always';
const kBrandLegal = 'NCC Bank PLC';
/// The bank's short name, for labels like "NCC Bank Accounts".
const kBrandBankShort = 'NCC Bank';
// shortcut: a placeholder call-centre number; set the bank's real one before release.
const kBrandHotline = '16000';

/// The brand in effect. Set through `AppSettings.brand`, which also rebuilds
/// the app; tests may set [current] directly.
abstract final class Brand {
  static BrandConfig current = BrandConfig.demo;

  static String get app => current.appName;
  static String get bank => current.bankName;
  static String get legal => current.legalName;
  static String get hotline => current.hotline;
  static String get assistant => current.assistantName;

  /// Fills `{app}`, `{bank}` and `{legal}` in copy that has to be written as
  /// a constant (enum labels, defaults), with the current brand's names.
  static String fill(String s) =>
      s.replaceAll('{app}', app).replaceAll('{bank}', bank).replaceAll('{legal}', legal);
}
