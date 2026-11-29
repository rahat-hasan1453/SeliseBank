import 'package:flutter/material.dart';


/// The dark "frost" look of the new Home (Figma "Selise Banking App" ›
/// Homepage, 270:28718): a navy hero frosted over moving light, a dark sheet
/// with a 48pt top radius, and dark frosted cards.
///
/// Values are taken from the Figma file. Blurs are CSS / SVG standard
/// deviations, so they map 1:1 to Flutter sigma (see [PNBlur]).
abstract final class PNFrost {
  /// Urbanist, as in Figma (bundled, SIL OFL). Bengali and the ৳ sign fall
  /// back to Noto Sans Bengali.
  static const String font = 'Urbanist';
  static const List<String> _fallback = ['NotoSansBengali'];

  // ── Canvas ────────────────────────────────────────────────────────────
  /// Where the hero fades to and what fills the page below it.
  static const Color canvas = Color(0xFF040716);

  /// L1: the grey plate frosting the hero (#2B2B2B at 50%).
  static const Color heroFrost = Color(0x802B2B2B);

  /// Height of the frosted hero (L1).
  static const double heroHeight = 575;

  /// L2: the hero is clear down to [fadeFrom] and solid [canvas] from [fadeTo]
  /// (page coordinates, Figma frame 402 wide).
  static const double fadeFrom = 308;
  static const double fadeTo = 545;

  /// The status bar's own shade: black at 65% fading to clear navy.
  static const LinearGradient statusShade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xA6000000), Color(0x00060F47)],
  );

  // ── Sheet (L4) ────────────────────────────────────────────────────────
  /// Where the sheet starts on the page.
  static const double sheetTop = 430;
  static const double sheetRadius = 48;

  /// #1B2644 at 60%.
  static const Color sheetFill = Color(0x991B2644);

  /// #040923 from clear to 12% (60% stop × 20% layer opacity), top to bottom.
  static const LinearGradient sheetShade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x00040923), Color(0x1F040923)],
  );

  /// The inner plate: rgba(8,11,18,.6).
  static const Color sheetPlate = Color(0x99080B12);

  /// The top border: white at 50%, fading down the sides.
  static const Color sheetRim = Color(0x80FFFFFF);

  /// The tint glow inside the sheet: #02304C at 12%, sigma 30.
  static const Color sheetGlow = Color(0x1F02304C);
  static const double sheetGlowBlur = 30;

  // ── Frosted card (quick actions, Grow money, Income vs Expense) ───────
  /// Base: rgba(11,18,36,.4).
  static const Color cardBase = Color(0x660B1224);

  /// Over the base: white 12.8% → 2.4%.
  static const LinearGradient cardSheen = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x21FFFFFF), Color(0x06FFFFFF)],
  );

  static const List<BoxShadow> cardShadow = [
    BoxShadow(color: Color(0x38000000), offset: Offset(0, 13), blurRadius: 36, spreadRadius: -10),
  ];

  static const double radiusLg = 28.5; // Fund Transfer
  static const double radiusMd = 22; // small quick actions
  static const double radiusGrow = 20; // Grow your money
  static const double radiusSm = 16; // Income vs Expense, offers

  // ── Glass control on the hero (header buttons, account chip) ─────────
  /// Black 20% under white 3.2% → 0.6%.
  static const Color controlBase = Color(0x33000000);
  static const LinearGradient controlSheen = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x08FFFFFF), Color(0x02FFFFFF)],
  );
  static const Color controlRim = Color(0x80FFFFFF);
  static const double controlSize = 44;

  // ── Text ──────────────────────────────────────────────────────────────
  static const Color text = Color(0xFFFFFFFF);
  static const Color textSoft = Color(0xCCFFFFFF); // 80%
  static const Color textGrey = Color(0xFFCBCBCB);
  static const Color textMuted = Color(0x7AFFFFFF); // 48%, "View all"

  static TextStyle style(double size, FontWeight weight, {Color color = text, double? height, double tracking = 0}) =>
      TextStyle(
        fontFamily: font,
        fontFamilyFallback: _fallback,
        fontSize: size,
        fontWeight: weight,
        color: color,
        height: height,
        letterSpacing: tracking,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}
