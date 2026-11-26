import 'package:flutter/painting.dart';

/// Prime NOW type scale — Poppins with Noto Sans Bengali fallback.
/// Names follow the Figma text styles (PrimeNow/Body, Captions, Label, Chips, Button).
/// Colour is applied by the theme; these styles carry size/weight/height/tracking only.
class PNTypography {
  PNTypography._();

  static const family = 'Poppins';
  static const _fallback = ['NotoSansBengali'];

  static TextStyle _p(
    double size,
    FontWeight weight, {
    double height = 1.3,
    double tracking = 0, // em, like Figma %
    FontStyle style = FontStyle.normal,
  }) => TextStyle(
    fontFamily: family,
    fontFamilyFallback: _fallback,
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: size * tracking,
    fontStyle: style,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// Big balance amount — 38 SemiBold, tight.
  static final amountXL = _p(38, FontWeight.w600, height: 1.05, tracking: -.026);

  /// Hero balance on dashboard — 28 SemiBold.
  static final amountL = _p(28, FontWeight.w600, height: 1.15, tracking: -.02);

  /// Currency glyph next to amountXL.
  static final currency = _p(20, FontWeight.w600, height: 1);

  /// Greeting ("Hi! Mariah!") — 28 Bold. Dark theme swaps to Outfit 30 via [greetingDark].
  static final greeting = _p(28, FontWeight.w700, height: 1.2, tracking: -.021);
  static const greetingDark = TextStyle(
    fontFamily: 'Outfit',
    fontFamilyFallback: [family, ..._fallback],
    fontSize: 30,
    fontWeight: FontWeight.w700,
    height: 1.03,
  );

  /// Avatar initials.
  static final avatar = _p(28, FontWeight.w700, height: 1, tracking: -.036);

  /// Widget title, large (Transfer Money) — 18 SemiBold.
  static final titleL = _p(18, FontWeight.w600, height: 1.25, tracking: -.02);

  /// Body - 1 Semi — 16 SemiBold. Sheet / alert / widget titles.
  static final title = _p(16, FontWeight.w600, height: 1.3, tracking: -.02);

  /// Body - 2 Semi — 14 SemiBold. List values, row titles.
  static final bodySemi = _p(14, FontWeight.w600, height: 1.3, tracking: -.02);

  /// Body - 2 — 14 Regular.
  static final body = _p(14, FontWeight.w400, height: 1.4);

  /// Body - 2 Medium — 14 Medium. Menu rows.
  static final bodyMedium = _p(14, FontWeight.w500, height: 1.2);

  /// Label/Selected — 12 Medium, +2%.
  static final label = _p(12, FontWeight.w500, height: 1.25, tracking: .02);

  /// Caption - 1 Semi — 12 SemiBold, +2%.
  static final caption1Semi = _p(12, FontWeight.w600, height: 1.3, tracking: .02);

  /// Body copy inside widgets / alerts — 12 Regular.
  static final caption1 = _p(12, FontWeight.w400, height: 1.5);

  /// Caption - 2 — 11 Regular, +2%. Widget subtitles.
  static final caption2 = _p(11, FontWeight.w400, height: 1.4, tracking: .02);

  /// Caption - 2 Medium — 11 Medium.
  static final caption2Medium = _p(11, FontWeight.w500, height: 1.4);

  /// App label under icons — 11 SemiBold.
  static final appLabel = _p(11, FontWeight.w600, height: 1.3);

  /// Caption - 3 — 10 Regular / Semi.
  static final caption3 = _p(10, FontWeight.w400, height: 1.25);
  static final caption3Semi = _p(10, FontWeight.w600, height: 1.25);

  /// Chips/11 — 11 SemiBold Italic ("Active").
  static final chip = _p(11, FontWeight.w600, height: 1.25, style: FontStyle.italic);

  /// Chips/10 — 10 Medium Italic ("Transfer" tag).
  static final chipSm = _p(10, FontWeight.w500, height: 1.25, style: FontStyle.italic);

  /// ButtonsNow — 14 SemiBold (+1%).
  static final button = _p(14, FontWeight.w600, height: 1, tracking: .01);

  /// Button/ExtraSmall — 12 SemiBold.
  static final buttonSm = _p(12, FontWeight.w600, height: 1);

  /// Header taka pill — 20 SemiBold.
  static final taka = _p(20, FontWeight.w600, height: 1);
}
