import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../tokens/pn_palette.dart';
import '../tokens/pn_tokens.dart';
import 'pn_skins.dart';

/// Semantic colours + materials for one theme. Read with `context.pn.colors`.
@immutable
class PNColors {
  const PNColors({
    required this.brightness,
    required this.canvas,
    required this.textPrimary,
    required this.textSecondary,
    required this.textOnHero,
    required this.accentWord,
    required this.link,
    required this.danger,
    required this.success,
    required this.divider,
    required this.focus,
    // Liquid glass (widgets, folders)
    required this.glassFill,
    required this.glassRimStrong,
    required this.glassRimWeak,
    required this.glassSpecular,
    required this.glassShadow,
    required this.widgetFill,
    required this.widgetBorder,
    required this.widgetShadow,
    // Overlays
    required this.scrim,
    required this.menuFill,
    required this.menuBorder,
    required this.sheetFill,
    required this.grabber,
    required this.groupFill,
    required this.groupBorder,
    // Buttons
    required this.primaryGradient,
    required this.primaryShadow,
    required this.secondaryFill,
    required this.secondaryBorder,
    required this.secondaryText,
    required this.dangerFill,
    required this.dangerBorder,
    required this.dangerText,
    required this.iconButtonFill,
    required this.iconButtonFg,
    required this.tintFill,
    // Dock
    required this.dockGradient,
    required this.dockFill,
    required this.dockFg,
    required this.dockSeparator,
    // Hero background
    required this.heroBase,
    required this.heroGradient,
    required this.heroHeight,
    required this.bodyGradient,
    required this.bottomFade,
    // Data
    required this.kvExpense,
    required this.kvIncome,
    required this.kvPositive,
    required this.breakdown,
    required this.iconSet,
    this.liquidIcons = false,
    this.moneyIn = PNPalette.neon,
    this.moneyInBar = PNPalette.neon,
    this.amberFill = const Color(0x24F5A524),
    this.amberText = const Color(0xFFF5A524),
    this.action = PNPalette.lilac,
    this.panelFill = const Color(0x12FFFFFF),
    this.labelOnCanvas = PNPalette.white,
    this.track = const Color(0x1AFFFFFF),
    this.skin = PNSkin.purple,
    this.accent = const Color(0xFF6F45F0),
    this.glowAccent = PNPalette.glowPurple,
    this.heroOverlay,
    this.heroDim = 0,
    this.bodyGlows = true,
    this.liquidOpacity = 1,
    this.primaryInk = const Color(0xFFFFFFFF),
    this.skinOverride,
  });

  final Brightness brightness;
  final Color canvas;
  final Color textPrimary;
  final Color textSecondary;
  final Color textOnHero;
  final Color accentWord; // green second word in widget titles
  final Color link;
  final Color danger;
  final Color success;
  final Color divider;
  final Color focus;

  final Gradient glassFill;
  final Color glassRimStrong;
  final Color glassRimWeak;
  final Color glassSpecular;
  final List<BoxShadow> glassShadow;

  /// Frosted widget card (Figma "Dashboard – dark" widgets): blur 32,
  /// translucent charcoal→plum fill, #7A7A7A hairline.
  final Gradient widgetFill;
  final Color widgetBorder;
  final List<BoxShadow> widgetShadow;

  final Color scrim;
  final Color menuFill;
  final Color menuBorder;
  final Gradient sheetFill;
  final Color grabber;
  final Color groupFill;
  final Color groupBorder;

  final Gradient primaryGradient;
  final List<BoxShadow> primaryShadow;
  final Color secondaryFill;
  final Color secondaryBorder;
  final Color secondaryText;
  final Color dangerFill;
  final Color dangerBorder;
  final Color dangerText;
  final Color iconButtonFill;
  final Color iconButtonFg;
  final Color tintFill; // subtle brand tint (go-arrows, segmented off state)

  final Gradient? dockGradient;
  final Color dockFill;
  final Color dockFg;
  final Color dockSeparator;

  final Color heroBase;
  final Gradient heroGradient;

  /// Design height of the hero background frame (gradient stops are relative to it).
  final double heroHeight;
  final Gradient? bodyGradient; // painted body under the hero (dark only)
  final Gradient bottomFade;

  final Color kvExpense;
  final Color kvIncome;
  final Color kvPositive;
  final List<Color> breakdown;

  /// Folder under `assets/icons/` holding this theme's app tiles.
  final String iconSet;

  /// Colorful: app icon tiles hold a drifting colour cloud ([PNLiquidColor])
  /// behind a white glyph. Transparent: white glyphs on clear glass.
  final bool liquidIcons;

  /// Money in / positive amounts as text, and as bars.
  final Color moneyIn;
  final Color moneyInBar;

  /// Amber chips and badges ("in 5 days", "On the way").
  final Color amberFill;
  final Color amberText;

  /// Text actions ("+ New transfer").
  final Color action;

  /// The Home content panel over the hero.
  final Color panelFill;

  /// Labels under icons and widgets on Home.
  final Color labelOnCanvas;

  /// Progress tracks on widgets.
  final Color track;

  /// The background colour family (Purple, Blue, Pink): see [withSkin].
  final PNSkin skin;

  /// Selected chips, segments and the slide knob (the skin's).
  final Color accent;

  /// The hero's second glow.
  final Color glowAccent;

  /// A light radial over the hero, and a black dim over it (per skin).
  final Gradient? heroOverlay;
  final double heroDim;

  /// The body's plum and green corner glows (Purple's).
  final bool bodyGlows;

  /// Colorful's colour clouds behind app glyphs (toned down on Pink).
  final double liquidOpacity;

  /// Text and glyphs on [primaryGradient]: white, or near-black on a light
  /// primary (Black's white button).
  final Color primaryInk;

  /// A look outside the four skins (Business): its colours, in place of
  /// [skin]'s. Null for the skins.
  final PNSkinColors? skinOverride;

  /// Blends two themes (the Transparent ⇄ Colorful cross-fade). Switches
  /// (brightness, icon set, colour tiles) flip halfway.
  static PNColors lerp(PNColors a, PNColors b, double t) {
    final snap = t < .5 ? a : b;
    return PNColors(
      brightness: snap.brightness,
      canvas: Color.lerp(a.canvas, b.canvas, t)!,
      textPrimary: Color.lerp(a.textPrimary, b.textPrimary, t)!,
      textSecondary: Color.lerp(a.textSecondary, b.textSecondary, t)!,
      textOnHero: Color.lerp(a.textOnHero, b.textOnHero, t)!,
      accentWord: Color.lerp(a.accentWord, b.accentWord, t)!,
      link: Color.lerp(a.link, b.link, t)!,
      danger: Color.lerp(a.danger, b.danger, t)!,
      success: Color.lerp(a.success, b.success, t)!,
      divider: Color.lerp(a.divider, b.divider, t)!,
      focus: Color.lerp(a.focus, b.focus, t)!,
      glassFill: Gradient.lerp(a.glassFill, b.glassFill, t)!,
      glassRimStrong: Color.lerp(a.glassRimStrong, b.glassRimStrong, t)!,
      glassRimWeak: Color.lerp(a.glassRimWeak, b.glassRimWeak, t)!,
      glassSpecular: Color.lerp(a.glassSpecular, b.glassSpecular, t)!,
      glassShadow: BoxShadow.lerpList(a.glassShadow, b.glassShadow, t)!,
      widgetFill: Gradient.lerp(a.widgetFill, b.widgetFill, t)!,
      widgetBorder: Color.lerp(a.widgetBorder, b.widgetBorder, t)!,
      widgetShadow: BoxShadow.lerpList(a.widgetShadow, b.widgetShadow, t)!,
      scrim: Color.lerp(a.scrim, b.scrim, t)!,
      menuFill: Color.lerp(a.menuFill, b.menuFill, t)!,
      menuBorder: Color.lerp(a.menuBorder, b.menuBorder, t)!,
      sheetFill: Gradient.lerp(a.sheetFill, b.sheetFill, t)!,
      grabber: Color.lerp(a.grabber, b.grabber, t)!,
      groupFill: Color.lerp(a.groupFill, b.groupFill, t)!,
      groupBorder: Color.lerp(a.groupBorder, b.groupBorder, t)!,
      primaryGradient: Gradient.lerp(a.primaryGradient, b.primaryGradient, t)!,
      primaryShadow: BoxShadow.lerpList(a.primaryShadow, b.primaryShadow, t)!,
      secondaryFill: Color.lerp(a.secondaryFill, b.secondaryFill, t)!,
      secondaryBorder: Color.lerp(a.secondaryBorder, b.secondaryBorder, t)!,
      secondaryText: Color.lerp(a.secondaryText, b.secondaryText, t)!,
      dangerFill: Color.lerp(a.dangerFill, b.dangerFill, t)!,
      dangerBorder: Color.lerp(a.dangerBorder, b.dangerBorder, t)!,
      dangerText: Color.lerp(a.dangerText, b.dangerText, t)!,
      iconButtonFill: Color.lerp(a.iconButtonFill, b.iconButtonFill, t)!,
      iconButtonFg: Color.lerp(a.iconButtonFg, b.iconButtonFg, t)!,
      tintFill: Color.lerp(a.tintFill, b.tintFill, t)!,
      dockGradient: Gradient.lerp(a.dockGradient, b.dockGradient, t),
      dockFill: Color.lerp(a.dockFill, b.dockFill, t)!,
      dockFg: Color.lerp(a.dockFg, b.dockFg, t)!,
      dockSeparator: Color.lerp(a.dockSeparator, b.dockSeparator, t)!,
      heroBase: Color.lerp(a.heroBase, b.heroBase, t)!,
      heroGradient: Gradient.lerp(a.heroGradient, b.heroGradient, t)!,
      heroHeight: lerpDouble(a.heroHeight, b.heroHeight, t)!,
      bodyGradient: Gradient.lerp(a.bodyGradient, b.bodyGradient, t),
      bottomFade: Gradient.lerp(a.bottomFade, b.bottomFade, t)!,
      kvExpense: Color.lerp(a.kvExpense, b.kvExpense, t)!,
      kvIncome: Color.lerp(a.kvIncome, b.kvIncome, t)!,
      kvPositive: Color.lerp(a.kvPositive, b.kvPositive, t)!,
      breakdown: [
        for (var i = 0; i < a.breakdown.length; i++)
          Color.lerp(a.breakdown[i], b.breakdown[i < b.breakdown.length ? i : 0], t)!,
      ],
      iconSet: snap.iconSet,
      liquidIcons: snap.liquidIcons,
      moneyIn: Color.lerp(a.moneyIn, b.moneyIn, t)!,
      moneyInBar: Color.lerp(a.moneyInBar, b.moneyInBar, t)!,
      amberFill: Color.lerp(a.amberFill, b.amberFill, t)!,
      amberText: Color.lerp(a.amberText, b.amberText, t)!,
      action: Color.lerp(a.action, b.action, t)!,
      panelFill: Color.lerp(a.panelFill, b.panelFill, t)!,
      labelOnCanvas: Color.lerp(a.labelOnCanvas, b.labelOnCanvas, t)!,
      track: Color.lerp(a.track, b.track, t)!,
      skin: snap.skin,
      accent: Color.lerp(a.accent, b.accent, t)!,
      glowAccent: Color.lerp(a.glowAccent, b.glowAccent, t)!,
      heroOverlay: Gradient.lerp(a.heroOverlay, b.heroOverlay, t),
      heroDim: lerpDouble(a.heroDim, b.heroDim, t)!,
      bodyGlows: snap.bodyGlows,
      liquidOpacity: lerpDouble(a.liquidOpacity, b.liquidOpacity, t)!,
      primaryInk: Color.lerp(a.primaryInk, b.primaryInk, t)!,
      skinOverride: snap.skinOverride,
    );
  }

  /// This theme with [liquidIcons] switched.
  PNColors withLiquidIcons(bool? liquidIcons) => PNColors(
    brightness: brightness,
    canvas: canvas,
    textPrimary: textPrimary,
    textSecondary: textSecondary,
    textOnHero: textOnHero,
    accentWord: accentWord,
    link: link,
    danger: danger,
    success: success,
    divider: divider,
    focus: focus,
    glassFill: glassFill,
    glassRimStrong: glassRimStrong,
    glassRimWeak: glassRimWeak,
    glassSpecular: glassSpecular,
    glassShadow: glassShadow,
    widgetFill: widgetFill,
    widgetBorder: widgetBorder,
    widgetShadow: widgetShadow,
    scrim: scrim,
    menuFill: menuFill,
    menuBorder: menuBorder,
    sheetFill: sheetFill,
    grabber: grabber,
    groupFill: groupFill,
    groupBorder: groupBorder,
    primaryGradient: primaryGradient,
    primaryShadow: primaryShadow,
    secondaryFill: secondaryFill,
    secondaryBorder: secondaryBorder,
    secondaryText: secondaryText,
    dangerFill: dangerFill,
    dangerBorder: dangerBorder,
    dangerText: dangerText,
    iconButtonFill: iconButtonFill,
    iconButtonFg: iconButtonFg,
    tintFill: tintFill,
    dockGradient: dockGradient,
    dockFill: dockFill,
    dockFg: dockFg,
    dockSeparator: dockSeparator,
    heroBase: heroBase,
    heroGradient: heroGradient,
    heroHeight: heroHeight,
    bodyGradient: bodyGradient,
    bottomFade: bottomFade,
    kvExpense: kvExpense,
    kvIncome: kvIncome,
    kvPositive: kvPositive,
    breakdown: breakdown,
    iconSet: iconSet,
    liquidIcons: liquidIcons ?? this.liquidIcons,
    moneyIn: moneyIn,
    moneyInBar: moneyInBar,
    amberFill: amberFill,
    amberText: amberText,
    action: action,
    panelFill: panelFill,
    labelOnCanvas: labelOnCanvas,
    track: track,
    skin: skin,
    accent: accent,
    glowAccent: glowAccent,
    heroOverlay: heroOverlay,
    heroDim: heroDim,
    bodyGlows: bodyGlows,
    liquidOpacity: liquidOpacity,
    primaryInk: primaryInk,
    skinOverride: skinOverride,
  );

  /// This theme with its text colours replaced (a surface that needs more
  /// contrast, such as Home over its light, moving background).
  PNColors withText({Color? primary, Color? secondary}) => PNColors(
    brightness: brightness,
    canvas: canvas,
    textPrimary: primary ?? textPrimary,
    textSecondary: secondary ?? textSecondary,
    textOnHero: textOnHero,
    accentWord: accentWord,
    link: link,
    danger: danger,
    success: success,
    divider: divider,
    focus: focus,
    glassFill: glassFill,
    glassRimStrong: glassRimStrong,
    glassRimWeak: glassRimWeak,
    glassSpecular: glassSpecular,
    glassShadow: glassShadow,
    widgetFill: widgetFill,
    widgetBorder: widgetBorder,
    widgetShadow: widgetShadow,
    scrim: scrim,
    menuFill: menuFill,
    menuBorder: menuBorder,
    sheetFill: sheetFill,
    grabber: grabber,
    groupFill: groupFill,
    groupBorder: groupBorder,
    primaryGradient: primaryGradient,
    primaryShadow: primaryShadow,
    secondaryFill: secondaryFill,
    secondaryBorder: secondaryBorder,
    secondaryText: secondaryText,
    dangerFill: dangerFill,
    dangerBorder: dangerBorder,
    dangerText: dangerText,
    iconButtonFill: iconButtonFill,
    iconButtonFg: iconButtonFg,
    tintFill: tintFill,
    dockGradient: dockGradient,
    dockFill: dockFill,
    dockFg: dockFg,
    dockSeparator: dockSeparator,
    heroBase: heroBase,
    heroGradient: heroGradient,
    heroHeight: heroHeight,
    bodyGradient: bodyGradient,
    bottomFade: bottomFade,
    kvExpense: kvExpense,
    kvIncome: kvIncome,
    kvPositive: kvPositive,
    breakdown: breakdown,
    iconSet: iconSet,
    liquidIcons: liquidIcons,
    moneyIn: moneyIn,
    moneyInBar: moneyInBar,
    amberFill: amberFill,
    amberText: amberText,
    action: action,
    panelFill: panelFill,
    labelOnCanvas: labelOnCanvas,
    track: track,
    skin: skin,
    accent: accent,
    glowAccent: glowAccent,
    heroOverlay: heroOverlay,
    heroDim: heroDim,
    bodyGlows: bodyGlows,
    liquidOpacity: liquidOpacity,
    primaryInk: primaryInk,
    skinOverride: skinOverride,
  );

  /// This theme in the Clear glass style: the glass fills let more of what's
  /// beneath show through, and the rims are a little brighter so the edges
  /// still read. Tinted (the default) is the theme as it is.
  PNColors withGlass(GlassLook look) => look == GlassLook.tinted ? this : PNColors(
    brightness: brightness,
    canvas: canvas,
    textPrimary: textPrimary,
    textSecondary: textSecondary,
    textOnHero: textOnHero,
    accentWord: accentWord,
    link: link,
    danger: danger,
    success: success,
    divider: divider,
    focus: focus,
    glassFill: _thin(glassFill, .5),
    glassRimStrong: _lift(glassRimStrong),
    glassRimWeak: _lift(glassRimWeak),
    glassSpecular: glassSpecular,
    glassShadow: glassShadow,
    widgetFill: _thin(widgetFill, .55),
    widgetBorder: _lift(widgetBorder),
    widgetShadow: widgetShadow,
    scrim: scrim,
    menuFill: _fade(menuFill, .8),
    menuBorder: _lift(menuBorder),
    sheetFill: sheetFill,
    grabber: grabber,
    groupFill: _fade(groupFill, .55),
    groupBorder: _lift(groupBorder),
    primaryGradient: primaryGradient,
    primaryShadow: primaryShadow,
    secondaryFill: secondaryFill,
    secondaryBorder: secondaryBorder,
    secondaryText: secondaryText,
    dangerFill: dangerFill,
    dangerBorder: dangerBorder,
    dangerText: dangerText,
    iconButtonFill: iconButtonFill,
    iconButtonFg: iconButtonFg,
    tintFill: tintFill,
    dockGradient: dockGradient,
    dockFill: dockFill,
    dockFg: dockFg,
    dockSeparator: dockSeparator,
    heroBase: heroBase,
    heroGradient: heroGradient,
    heroHeight: heroHeight,
    bodyGradient: bodyGradient,
    bottomFade: bottomFade,
    kvExpense: kvExpense,
    kvIncome: kvIncome,
    kvPositive: kvPositive,
    breakdown: breakdown,
    iconSet: iconSet,
    liquidIcons: liquidIcons,
    moneyIn: moneyIn,
    moneyInBar: moneyInBar,
    amberFill: amberFill,
    amberText: amberText,
    action: action,
    panelFill: panelFill,
    labelOnCanvas: labelOnCanvas,
    track: track,
    skin: skin,
    accent: accent,
    glowAccent: glowAccent,
    heroOverlay: heroOverlay,
    heroDim: heroDim,
    bodyGlows: bodyGlows,
    liquidOpacity: liquidOpacity,
    primaryInk: primaryInk,
    skinOverride: skinOverride,
  );

  static Color _fade(Color c, double k) => c.withValues(alpha: c.a * k);
  static Color _lift(Color c) => c.withValues(alpha: (c.a * 1.4).clamp(0, 1));
  static Gradient _thin(Gradient g, double k) => switch (g) {
    LinearGradient(:final begin, :final end, :final colors, :final stops) => LinearGradient(
      begin: begin,
      end: end,
      colors: [for (final c in colors) _fade(c, k)],
      stops: stops,
    ),
    _ => g,
  };


  /// This (dark) theme in [skin]'s colours: the hero, the canvas and body,
  /// sheets and menus, the primary button, the accent and the glows. Glass,
  /// white glyphs, the green accent word and status colours stay.
  PNColors withSkin(PNSkin skin) => _withColors(skin.colorsFor(colorful: liquidIcons), skin);

  /// This (dark) theme in a look of its own (Business), outside the skins.
  /// It behaves as [like] wherever a skin decides something (Black: a white
  /// button with dark ink).
  PNColors withSkinColors(PNSkinColors k, {PNSkin like = PNSkin.black}) => _withColors(k, like, override: k);

  PNColors _withColors(PNSkinColors k, PNSkin skin, {PNSkinColors? override}) {
    return PNColors(
      brightness: brightness,
      canvas: k.canvas,
      textPrimary: textPrimary,
      textSecondary: textSecondary,
      textOnHero: textOnHero,
      accentWord: k.accentWord ?? accentWord,
      link: link,
      danger: danger,
      success: success,
      divider: divider,
      focus: focus,
      glassFill: glassFill,
      glassRimStrong: glassRimStrong,
      glassRimWeak: glassRimWeak,
      glassSpecular: glassSpecular,
      glassShadow: glassShadow,
      widgetFill: widgetFill,
      widgetBorder: widgetBorder,
      widgetShadow: widgetShadow,
      scrim: scrim,
      menuFill: k.menuFill,
      menuBorder: menuBorder,
      sheetFill: k.sheetFill,
      grabber: grabber,
      groupFill: groupFill,
      groupBorder: groupBorder,
      primaryGradient: LinearGradient(
        begin: const Alignment(-.054, 1),
        end: const Alignment(.054, -1),
        colors: [k.cta, k.ctaSoft],
        stops: const [.346, 1],
      ),
      primaryShadow: [BoxShadow(color: k.ctaShadow, offset: const Offset(0, 6), blurRadius: 16)],
      secondaryFill: secondaryFill,
      secondaryBorder: secondaryBorder,
      secondaryText: secondaryText,
      dangerFill: dangerFill,
      dangerBorder: dangerBorder,
      dangerText: dangerText,
      iconButtonFill: iconButtonFill,
      iconButtonFg: iconButtonFg,
      tintFill: tintFill,
      dockGradient: dockGradient,
      dockFill: dockFill,
      dockFg: dockFg,
      dockSeparator: dockSeparator,
      heroBase: k.heroBase,
      heroGradient: k.heroGradient,
      heroHeight: heroHeight,
      bodyGradient: k.bodyGradient,
      bottomFade: k.bottomFade,
      kvExpense: kvExpense,
      kvIncome: kvIncome,
      kvPositive: kvPositive,
      breakdown: breakdown,
      iconSet: iconSet,
      liquidIcons: liquidIcons,
      moneyIn: moneyIn,
      moneyInBar: moneyInBar,
      amberFill: k.amberFill ?? amberFill,
      amberText: amberText,
      action: action,
      panelFill: panelFill,
      labelOnCanvas: labelOnCanvas,
      track: track,
      skin: skin,
      accent: k.accent,
      glowAccent: k.glow,
      heroOverlay: k.heroOverlay,
      heroDim: k.heroDim,
      bodyGlows: k.bodyGlows,
      liquidOpacity: k.liquidOpacity,
      primaryInk: k.ctaInk,
      skinOverride: override,
    );
  }

  /// Colorful: Transparent's look (dark hero, clear glass, white text) with
  /// liquid colour icon tiles.
  static final colorful = dark.withLiquidIcons(true);

  bool get isDark => brightness == Brightness.dark;

  /// The skin's colours as this theme shows them (Black: Mono or Onyx Green).
  PNSkinColors get skinColors => skinOverride ?? skin.colorsFor(colorful: liquidIcons);

  /// Primary CTA gradient — CSS `linear-gradient(3.1deg, A 34.6%, B 103.5%)`.
  static LinearGradient _cta(Color a) => LinearGradient(
    begin: const Alignment(-.054, 1),
    end: const Alignment(.054, -1),
    colors: [a, PNPalette.violetSoft],
    stops: const [.346, 1],
  );

  /// Colorful (light): Figma PrimeNOW 19833:8312. A purple hero over a light
  /// canvas, white glass widgets, colour app tiles. Built on the earlier
  /// light set, with the frame's tokens.
  static final light = PNColors(
    brightness: Brightness.light,
    canvas: PNPalette.lavender100,
    textPrimary: PNPalette.textPrimary,
    textSecondary: PNPalette.textMuted,
    textOnHero: PNPalette.white,
    accentWord: PNPalette.moneyInText,
    link: PNPalette.violet,
    danger: PNPalette.dangerLight,
    success: PNPalette.moneyInText,
    divider: PNPalette.lavenderTrack,
    focus: PNPalette.lilac,
    // Clear glass, as in Transparent: a light frost over the lavender with
    // one light-catching rim.
    glassFill: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0x2EFFFFFF), Color(0x1FFFFFFF)],
    ),
    glassRimStrong: const Color(0xCCFFFFFF),
    glassRimWeak: const Color(0x40FFFFFF),
    glassSpecular: const Color(0x1FFFFFFF),
    glassShadow: const [],
    widgetFill: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xEBFFFFFF), Color(0xC7FBF6F9)],
    ),
    widgetBorder: PNPalette.hairline,
    widgetShadow: const [
      BoxShadow(color: Color(0x0D000000), offset: Offset(0, 1), blurRadius: 4),
      BoxShadow(color: Color(0x1A381F99), offset: Offset(0, 14), blurRadius: 30),
    ],
    scrim: const Color(0x47181030),
    menuFill: const Color(0xDBFFFFFF),
    menuBorder: const Color(0xF2FFFFFF),
    sheetFill: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      // Light sheets on the Lavender 100 canvas.
      colors: [Color(0xF7F7F4FF), Color(0xF2EDE7FE)],
    ),
    grabber: Colors.black.withValues(alpha: .15),
    groupFill: const Color(0xE6FFFFFF),
    groupBorder: PNPalette.hairlineSoft,
    primaryGradient: _cta(PNPalette.violet),
    primaryShadow: const [BoxShadow(color: Color(0x474100F5), offset: Offset(0, 6), blurRadius: 16)],
    secondaryFill: const Color(0xB3FFFFFF),
    secondaryBorder: PNPalette.lilac,
    secondaryText: PNPalette.violet,
    dangerFill: const Color(0x0FD92127),
    dangerBorder: const Color(0x80D92127),
    dangerText: PNPalette.dangerLight,
    iconButtonFill: const Color(0x124100F5),
    iconButtonFg: PNPalette.ink,
    tintFill: const Color(0x144100F5),
    dockGradient: const LinearGradient(
      begin: Alignment(-1, -.55),
      end: Alignment(1, .55),
      colors: [PNPalette.violet, PNPalette.violetSoft],
    ),
    dockFill: PNPalette.violet,
    dockFg: PNPalette.white,
    dockSeparator: const Color(0x5CFFFFFF),
    heroBase: PNPalette.lavender100,
    heroGradient: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      // 904pt frame, over the Figma wash (PNHeroBackground): clear to
      // ~330pt, then fading into the Lavender 100 canvas (#EDE7FE) by ~470pt.
      colors: [Color(0x00EDE7FE), Color(0x00EDE7FE), Color(0x99EDE7FE), PNPalette.lavender100, PNPalette.lavender100],
      stops: [0, .36, .45, .52, 1],
    ),
    heroHeight: 904,
    bodyGradient: null,
    bottomFade: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0x00FFFFFF), Color(0x8CFFFFFF)],
    ),
    kvExpense: PNPalette.pinkDeep,
    kvIncome: PNPalette.blueDeep,
    kvPositive: PNPalette.moneyInText,
    breakdown: const [PNPalette.lilac, PNPalette.accentPink, PNPalette.neon, PNPalette.breakdownBlue],
    iconSet: 'light',
    liquidIcons: true,
    moneyIn: PNPalette.moneyInText,
    moneyInBar: PNPalette.neonB,
    amberFill: const Color(0xFFFFF1D6),
    amberText: const Color(0xFF965A00), // #B26B00 darkened for AA on the light fill
    action: PNPalette.violet,
    panelFill: const Color(0x99EDE7FE),
    labelOnCanvas: PNPalette.textPrimary,
    track: PNPalette.lavenderTrack,
  );

  static final dark = PNColors(
    brightness: Brightness.dark,
    canvas: PNPalette.heroDarkPlum,
    textPrimary: PNPalette.white,
    textSecondary: const Color(0xDBFFFFFF),
    textOnHero: PNPalette.white,
    accentWord: const Color(0xFFB4EC98),
    link: PNPalette.lilac,
    danger: PNPalette.dangerDark,
    success: PNPalette.neon,
    divider: Colors.white.withValues(alpha: .1),
    focus: PNPalette.lilac,
    // iOS clear glass: neutral frosted white over the background, one thin
    // light-catching edge, soft shadow.
    glassFill: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0x2EFFFFFF), Color(0x1FFFFFFF)],
    ),
    glassRimStrong: const Color(0x80FFFFFF),
    glassRimWeak: const Color(0x24FFFFFF),
    glassSpecular: const Color(0x14FFFFFF),
    glassShadow: const [], // iOS clear glass casts no visible shadow on dark
    widgetFill: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0x66222326), Color(0x662F2D3E)],
    ),
    widgetBorder: const Color(0xFF7A7A7A),
    widgetShadow: const [BoxShadow(color: Color(0x40000000), offset: Offset(0, 4), blurRadius: 10)],
    scrim: const Color(0x7308050E),
    menuFill: const Color(0xC71C1428),
    menuBorder: const Color(0x29FFFFFF),
    sheetFill: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xD7231C2C), Color(0xC7100B16)],
      stops: [0, .25],
    ),
    grabber: Colors.white.withValues(alpha: .24),
    groupFill: const Color(0x2EFFFFFF),
    groupBorder: const Color(0x1FFFFFFF),
    primaryGradient: _cta(PNPalette.violetDeep),
    primaryShadow: const [BoxShadow(color: Color(0x594100F5), offset: Offset(0, 6), blurRadius: 16)],
    secondaryFill: const Color(0x14B399FB),
    secondaryBorder: const Color(0x8CB399FB),
    secondaryText: PNPalette.lilacText,
    dangerFill: const Color(0x1AFF6B6F),
    dangerBorder: const Color(0x99FF7A7E),
    dangerText: PNPalette.dangerDarkText,
    iconButtonFill: const Color(0x1AFFFFFF),
    iconButtonFg: PNPalette.white,
    tintFill: const Color(0x1AFFFFFF),
    dockGradient: null,
    dockFill: const Color(0x33000000),
    dockFg: PNPalette.white,
    dockSeparator: const Color(0x5EBBA4A4),
    heroBase: PNPalette.heroDarkPlum,
    heroGradient: const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      // App background (approved reference, 1018pt frame): deep violet → plum.
      // Glows and the N watermark are painted on top by PNHeroBackground.
      colors: [
        PNPalette.heroDarkTop,
        Color(0xFF4B3294),
        Color(0xFF48308A),
        Color(0xFF48307F),
        Color(0xFF452C75),
        Color(0xFF3C276A),
        Color(0xFF3A255C),
        Color(0xFF372153),
        Color(0xFF341F48),
        PNPalette.heroDarkPlum,
      ],
      stops: [0, .12, .22, .30, .35, .41, .5, .65, .85, 1],
    ),
    heroHeight: 1018,
    bodyGradient: const LinearGradient(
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
    bottomFade: const RadialGradient(
      center: Alignment.bottomCenter,
      radius: 1.1,
      colors: [Color(0xF23B1A3F), Color(0x8C321636), Color(0x00140718)],
      stops: [0, .45, 1],
    ),
    kvExpense: PNPalette.pink,
    kvIncome: PNPalette.blue,
    kvPositive: PNPalette.mint,
    breakdown: const [PNPalette.lilac, PNPalette.accentPink, PNPalette.neon, PNPalette.breakdownBlue],
    iconSet: 'dark',
  );
}
