import 'package:flutter/material.dart';

/// The app's background colour, chosen separately from the theme
/// (Transparent / Colorful, which only changes how icons are drawn).
/// Purple is the original look and the default; Black has a white primary
/// button, and is Mono in Transparent, Onyx Green in Colorful.
enum PNSkin {
  purple('Purple'),
  blue('Blue'),
  pink('Pink'),
  black('Black');

  const PNSkin(this.label);
  final String label;

  PNSkinColors get colors => switch (this) {
    purple => PNSkins.purple,
    blue => PNSkins.blue,
    pink => PNSkins.pink,
    // Black's own look is Mono; Colorful brings the green back (Onyx Green).
    black => PNSkins.blackMono,
  };

  /// This skin's colours in Transparent or Colorful. Only Black differs:
  /// Mono in Transparent, Onyx Green in Colorful.
  PNSkinColors colorsFor({required bool colorful}) =>
      this == black && colorful ? PNSkins.black : colors;
}

/// One skin's colours: the hero, the canvas under it, sheets and menus, the
/// primary button, the accent for selected chips, and the glows.
class PNSkinColors {
  const PNSkinColors({
    required this.heroGradient,
    required this.heroBase,
    required this.canvas,
    required this.bodyGradient,
    required this.bottomFade,
    required this.sheetFill,
    required this.menuFill,
    required this.cta,
    required this.ctaSoft,
    required this.ctaShadow,
    required this.accent,
    required this.glow,
    required this.swatch,
    this.heroOverlay,
    this.heroDim = 0,
    this.bodyGlows = false,
    this.liquidOpacity = 1,
    this.amberFill,
    this.cardBase,
    this.cardSwoosh,
    this.ctaInk = const Color(0xFFFFFFFF),
    this.accentWord,
    this.greenGlow = 1,
    this.flowMotif,
  });

  /// A look's own mark behind every flow's header (Business: its faint
  /// seal, half off the top-right edge). Null for the skins.
  final Widget? flowMotif;

  /// The accent word ("Transfer **Money**"); null keeps the green.
  final Color? accentWord;

  /// The hero's green glow, 1 as designed (none on Mono).
  final double greenGlow;

  /// Text and glyphs on the primary button (near-black on Black's white one).
  final Color ctaInk;

  /// The in-app debit card's base, 135° (top-left → bottom-right), and its
  /// swoosh. Null keeps the original purple card art (Purple). The app's
  /// card only: the physical plastic card stays as designed.
  final List<Color>? cardBase;
  final Color? cardSwoosh;

  /// The card face recoloured for this skin: the artwork's tones (its shading
  /// and swoosh) mapped from its darkest to [cardBase]'s darkest and from its
  /// lightest to [cardSwoosh]. Null on Purple (the artwork as is).
  ColorFilter? get cardFilter {
    final dark = cardBase?.last, light = cardSwoosh;
    if (dark == null || light == null) return null;
    // The purple artwork's tone range (luma of its darkest and lightest
    // pixels, the white margin aside).
    const l0 = .0782, l1 = .2899, span = l1 - l0;
    const w = [.2126, .7152, .0722];
    List<double> row(double c0, double c1) {
      final d = (c1 - c0) * 255;
      return [for (final x in w) d * x / span / 255, 0, c0 * 255 - d * l0 / span];
    }

    final r = row(dark.r, light.r), g = row(dark.g, light.g), b = row(dark.b, light.b);
    return ColorFilter.matrix([
      ...r.sublist(0, 3), 0, r[4], //
      ...g.sublist(0, 3), 0, g[4],
      ...b.sublist(0, 3), 0, b[4],
      0, 0, 0, 1, 0,
    ]);
  }

  /// The hero, top to bottom (glows and the N watermark go on top).
  final Gradient heroGradient;
  final Color heroBase;

  /// A light radial over the hero (Blue's top-left).
  final Gradient? heroOverlay;

  /// A black dim over the hero so small white text stays readable (Pink).
  final double heroDim;

  /// Behind everything below the hero, and every flow's backdrop.
  final Color canvas;
  final Gradient bodyGradient;

  /// The original plum and green corner glows on the body (Purple only).
  final bool bodyGlows;
  final Gradient bottomFade;
  final Gradient sheetFill;
  final Color menuFill;

  /// The primary button: [cta] into [ctaSoft], with [ctaInk] on it.
  final Color cta;
  final Color ctaSoft;
  final Color ctaShadow;

  /// Selected chips, segments and the slide knob.
  final Color accent;

  /// The second hero glow (Purple's is pink-violet).
  final Color glow;

  /// Colorful's colour clouds behind app glyphs (toned down on Pink).
  final double liquidOpacity;

  /// Amber chips' fill when the default would vanish (Pink).
  final Color? amberFill;

  /// The Appearance picker's mini gradient.
  final Gradient swatch;
}

abstract final class PNSkins {
  /// The original look: Figma 25170:6098 (unchanged).
  static const purple = PNSkinColors(
    heroBase: Color(0xFF301C41),
    heroGradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0xFF4D349A),
        Color(0xFF4B3294),
        Color(0xFF48308A),
        Color(0xFF48307F),
        Color(0xFF452C75),
        Color(0xFF3C276A),
        Color(0xFF3A255C),
        Color(0xFF372153),
        Color(0xFF341F48),
        Color(0xFF301C41),
      ],
      stops: [0, .12, .22, .30, .35, .41, .5, .65, .85, 1],
    ),
    canvas: Color(0xFF301C41),
    bodyGradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color(0x001B1E22),
        Color(0xFF1B1E22),
        Color(0xFF121316),
        Color(0xFF0D0D0E),
        Color(0xFF0D090F),
        Color(0xFF100713),
        Color(0xFF120716),
      ],
      stops: [0, .06, .11, .19, .42, .72, 1],
    ),
    bodyGlows: true,
    bottomFade: RadialGradient(
      center: Alignment.bottomCenter,
      radius: 1.1,
      colors: [Color(0xF23B1A3F), Color(0x8C321636), Color(0x00140718)],
      stops: [0, .45, 1],
    ),
    sheetFill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xD7231C2C), Color(0xC7100B16)],
      stops: [0, .25],
    ),
    menuFill: Color(0xC71C1428),
    cta: Color(0xFF5521E6),
    ctaSoft: Color(0xFF8D66F9),
    ctaShadow: Color(0x594100F5),
    accent: Color(0xFF6F45F0),
    glow: Color(0xFFCD6EEA),
    swatch: LinearGradient(
      begin: Alignment.topRight,
      end: Alignment.bottomLeft,
      colors: [Color(0xFF665399), Color(0xFF5834B9), Color(0xFF4A16DC)],
    ),
  );

  /// "NOW Colour System · Tertiary Gradient 01". SAMPLED from the reference
  /// screenshot until the Figma stops arrive: swap these values only.
  static const blue = PNSkinColors(
    heroBase: Color(0xFF14165C),
    heroGradient: LinearGradient(
      // ~100°: teal-blue on the left to electric violet-blue on the right.
      begin: Alignment(-1, -.18),
      end: Alignment(1, .18),
      colors: [Color(0xFF0D96C8), Color(0xFF1846D2), Color(0xFF3115E6), Color(0xFF3C00F0)],
      stops: [0, .5, .75, 1],
    ),
    heroOverlay: RadialGradient(
      center: Alignment(-1, -1),
      radius: 1.2,
      colors: [Color(0xFF5FAAFA), Color(0xCC1782D2), Color(0x001782D2)],
      stops: [0, .35, .7],
    ),
    canvas: Color(0xFF14165C),
    bodyGradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0x002A2FD6), Color(0xFF2A2FD6), Color(0xFF1C1F8A), Color(0xFF14165C)],
      stops: [0, .06, .45, 1],
    ),
    bottomFade: RadialGradient(
      center: Alignment.bottomCenter,
      radius: 1.1,
      colors: [Color(0xF214165C), Color(0x8C14165C), Color(0x0014165C)],
      stops: [0, .45, 1],
    ),
    sheetFill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xDB1A2270), Color(0xCC0E1240)],
      stops: [0, .25],
    ),
    menuFill: Color(0xCC161B5C),
    cta: Color(0xFF3115E6),
    ctaSoft: Color(0xFF4C63F2),
    ctaShadow: Color(0x593115E6),
    accent: Color(0xFF3B3DEB),
    glow: Color(0xFF5FAAFA),
    cardBase: [Color(0xFF1A3A9E), Color(0xFF101F6E), Color(0xFF0C1452)],
    cardSwoosh: Color(0xFF2B3FD0),
    swatch: LinearGradient(colors: [Color(0xFF0D96C8), Color(0xFF1846D2), Color(0xFF3C00F0)]),
  );

  /// Figma style `accent-magenta` (rapcLBAuTIg36lnVno3wM6 · 1:96): A #E83AB5,
  /// B #941585, as a left-to-right gradient (the Figma fill is an image).
  static const pink = PNSkinColors(
    heroBase: Color(0xFF3D0C3A),
    heroGradient: LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [Color(0xFF941585), Color(0xFFE83AB5), Color(0xFFE83AB5)],
      stops: [0, .62, 1],
    ),
    heroDim: .1,
    canvas: Color(0xFF3D0C3A),
    bodyGradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0x00A3238F), Color(0xFFA3238F), Color(0xFF5E1257), Color(0xFF3D0C3A)],
      stops: [0, .06, .45, 1],
    ),
    bottomFade: RadialGradient(
      center: Alignment.bottomCenter,
      radius: 1.1,
      colors: [Color(0xF23D0C3A), Color(0x8C3D0C3A), Color(0x003D0C3A)],
      stops: [0, .45, 1],
    ),
    sheetFill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xDB4A1046), Color(0xCC24071F)],
      stops: [0, .25],
    ),
    menuFill: Color(0xCC3A0C36),
    cta: Color(0xFF941585),
    ctaSoft: Color(0xFFB8239F),
    ctaShadow: Color(0x59941585),
    accent: Color(0xFFB0198F),
    glow: Color(0xFFFF8AD8),
    cardBase: [Color(0xFF6A1660), Color(0xFF470C42), Color(0xFF360832)],
    cardSwoosh: Color(0xFF8A1A7D),
    liquidOpacity: .7,
    amberFill: Color(0x4D3A1A00),
    swatch: LinearGradient(colors: [Color(0xFF941585), Color(0xFFE83AB5), Color(0xFFE83AB5)], stops: [0, .62, 1]),
  );

  /// Black in Colorful (Onyx Green), from the launch poster's black card: near-black
  /// canvas, a soft green glow top-left and graphite top-right, a white
  /// primary button with black text (like the metal card).
  static const black = PNSkinColors(
    heroBase: Color(0xFF0B0A0B),
    heroGradient: RadialGradient(
      center: Alignment(1, -1),
      radius: 1.1,
      colors: [Color(0x993C3C40), Color(0x003C3C40)],
      stops: [0, .7],
    ),
    heroOverlay: RadialGradient(
      center: Alignment(-1, -1),
      radius: 1.2,
      colors: [Color(0x596EC85A), Color(0x006EC85A)],
      stops: [0, .7],
    ),
    canvas: Color(0xFF0B0A0B),
    bodyGradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0x000B0A0B), Color(0xFF0B0A0B)],
      stops: [0, .06],
    ),
    bottomFade: RadialGradient(
      center: Alignment.bottomCenter,
      radius: 1.1,
      colors: [Color(0xF20B0A0B), Color(0x8C0B0A0B), Color(0x000B0A0B)],
      stops: [0, .45, 1],
    ),
    sheetFill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xE61A191B), Color(0xE0141315)],
      stops: [0, .25],
    ),
    menuFill: Color(0xE01A191B),
    cta: Color(0xFFF2F2F0),
    ctaSoft: Color(0xFFFFFFFF),
    ctaShadow: Color(0x33000000),
    ctaInk: Color(0xFF111111),
    accent: Color(0xFF3A3A3E),
    glow: Color(0xFF3C3C40),
    cardBase: [Color(0xFF1B181A), Color(0xFF0E0C0E), Color(0xFF0A090A)],
    cardSwoosh: Color(0xFF1B181A),
    liquidOpacity: .7,
    swatch: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF4A4B4E), Color(0xFF0D0D0F)],
    ),
  );

  /// Black in Transparent (Mono): Onyx without any green: a graphite sheen top-right, silver
  /// accent words. Brand marks, status colours and logos keep their colours.
  static const blackMono = PNSkinColors(
    heroBase: Color(0xFF0B0A0B),
    heroGradient: RadialGradient(
      center: Alignment(.6, -1),
      radius: 1,
      colors: [Color(0x8C504E52), Color(0x00504E52)],
      stops: [0, .7],
    ),
    greenGlow: 0,
    accentWord: Color(0xFFD9D9DB),
    canvas: Color(0xFF0B0A0B),
    bodyGradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0x000B0A0B), Color(0xFF0B0A0B)],
      stops: [0, .06],
    ),
    bottomFade: RadialGradient(
      center: Alignment.bottomCenter,
      radius: 1.1,
      colors: [Color(0xF20B0A0B), Color(0x8C0B0A0B), Color(0x000B0A0B)],
      stops: [0, .45, 1],
    ),
    sheetFill: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xE61A191B), Color(0xE0141315)],
      stops: [0, .25],
    ),
    menuFill: Color(0xE01A191B),
    cta: Color(0xFFF2F2F0),
    ctaSoft: Color(0xFFFFFFFF),
    ctaShadow: Color(0x33000000),
    ctaInk: Color(0xFF111111),
    accent: Color(0xFF3A3A3E),
    glow: Color(0xFF3C3C40),
    cardBase: [Color(0xFF1B181A), Color(0xFF0E0C0E), Color(0xFF0A090A)],
    cardSwoosh: Color(0xFF1B181A),
    liquidOpacity: .7,
    swatch: LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF4A4B4E), Color(0xFF0D0D0F)],
    ),
  );
}
