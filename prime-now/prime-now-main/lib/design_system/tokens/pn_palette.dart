import 'package:flutter/painting.dart';

/// Raw Prime NOW palette. Source: Figma PN20V variables + Liquid Glass 2 prototypes.
/// Screens should not use these directly — read semantic colours from [PNColors]
/// (`context.pn.colors`) so light/dark stay in sync.
abstract final class PNPalette {
  // Brand violet
  static const violet = Color(0xFF4100F5); // button-primary-CTA A (light)
  static const violetDeep = Color(0xFF5521E6); // button-primary-CTA A (dark)
  static const violetSoft = Color(0xFF8D66F9); // button-primary-CTA B
  static const primeMainA = Color(0xFF8057FF); // PN20V/prime-main-backgroundA
  static const primeMainB = Color(0xFF381F99); // PN20V/prime-main-backgroundB
  static const lilac = Color(0xFFB399FB); // PN20V/prime-main-background-light
  static const lilacText = Color(0xFFD9CCFF);

  // Neon + accents
  static const neon = Color(0xFFB8FB9B); // PN20V/prime-now-neon-light
  static const neonPale = Color(0xFFEDFFDD);
  static const neonB = Color(0xFF6EE765); // PN20V/Grads-separate/prime-now-neonB
  static const moneyInText = Color(0xFF15752A); // money in as text on light (#22A83A darkened for AA)
  static const accentPink = Color(0xFFEC0677); // PN20V/accent-pink
  static const pink = Color(0xFFFB55A6);
  static const pinkDeep = Color(0xFFC4166D);
  static const blue = Color(0xFF86AFCD);
  static const blueDeep = Color(0xFF2C6080);
  static const mint = Color(0xFF88E7B9);
  static const successA = Color(0xFF42B97F); // PN20V/accent-success-greenA
  static const successB = Color(0xFF7DD24A); // PN20V/accent-success-greenB
  static const greenWordLight = Color(0xFF2F9C43);
  static const greenWordDark = Color(0xFFA6E08E);
  static const breakdownBlue = Color(0xFF2F02F6);

  // Danger
  static const dangerLight = Color(0xFFD92127);
  static const dangerDark = Color(0xFFFF6B6F);
  static const dangerDarkText = Color(0xFFFF9A9D);

  // Neutrals
  static const black = Color(0xFF0C0C0C); // PN20V/neutral-black
  static const white = Color(0xFFFFFFFF);
  static const ink = Color(0xFF181818);
  static const textPrimary = Color(0xFF333333); // PN20V/text-primary
  static const textMuted = Color(0xFF595959);
  static const textSecondary = Color(0xFF8A8A8A); // PN20V/text-secondary
  static const surfaceGrey = Color(0xFFF8F8F8); // PN20V/surface-grey
  static const hairline = Color(0xFFEDEDED);
  static const hairlineSoft = Color(0xFFEEEEEE);
  static const containerStroke = Color(0xFFD6E1D1); // PN20V/container-stroke
  static const offWhite = Color(0xFFF5F5F5);
  static const lavender100 = Color(0xFFEDE7FE); // Colorful canvas: #8D66F9 at 10% over white
  static const lavenderTrack = Color(0xFFECE8F8); // Colorful progress tracks and dividers

  // Hero / background
  static const heroLightBase = Color(0xFF453A95);
  static const heroPlum = Color(0xFF5D1C6F);
  static const heroDarkBase = Color(0xFF05030B);
  static const heroDarkTop = Color(0xFF4D349A); // app background (dark) — top
  static const heroDarkPlum = Color(0xFF301C41); // app background (dark) — bottom / canvas
  static const heroDarkMid = Color(0xFF4E2E5E);
  static const heroDarkEnd = Color(0xFF060807);
  static const glowGreen = Color(0xFF83EA6E);
  static const glowPurple = Color(0xFFCD6EEA);

  // Debit card
  static const mcRed = Color(0xFFEB001B);
  static const mcOrange = Color(0xFFF79E1B);
  static const mcOverlap = Color(0xFFFF5A00);
}

/// Colorful "liquid glow" icon colours: a radial colour cloud (inner →
/// outer) inside each clear glass tile, behind a white glyph. Inner colours
/// are darkened from the spec where needed so the white glyph keeps ≥3:1
/// (WCAG non-text) on the blob centre over the purple background.
enum PNLiquidColor {
  gold(Color(0xFFC19400), Color(0xFFE58400)),
  pink(Color(0xFFFF5FA2), Color(0xFFE2136E)),
  orange(Color(0xFFF97400), Color(0xFFF05A0A)),
  blue(Color(0xFF7694FF), Color(0xFF5B6DFF)),
  amber(Color(0xFFF67800), Color(0xFFF2762E)),
  green(Color(0xFF45B121), Color(0xFF18B44C)),
  purple(Color(0xFFA583FF), Color(0xFF8D66F9)),
  rose(Color(0xFFFF5FAB), Color(0xFFE0488F));

  const PNLiquidColor(this.inner, this.outer);
  final Color inner;
  final Color outer;
}

/// Two-stop category gradients (Figma PN20V/Grads-separate). Used for chips,
/// avatars and fallback icon tiles.
enum PNAccent {
  violet(Color(0xFF9D7BFF), Color(0xFF4100F5)),
  pink(Color(0xFFF26CC6), Color(0xFFB0129A)),
  green(Color(0xFF7EE08A), Color(0xFF309928)),
  blue(Color(0xFF9AB1C3), Color(0xFF2C6080)),
  grey(Color(0xFFA19AC3), Color(0xFF4C4C6B)),
  orange(Color(0xFFFFB070), Color(0xFFD0582A)),
  teal(Color(0xFF6FD3D6), Color(0xFF1D7F8F)),
  rose(Color(0xFFFF7AA8), Color(0xFFD1185F)),
  clay(Color(0xFFE3A07C), Color(0xFFA0442F));

  const PNAccent(this.a, this.b);
  final Color a;
  final Color b;

  LinearGradient get gradient => LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [a, b]);
}
