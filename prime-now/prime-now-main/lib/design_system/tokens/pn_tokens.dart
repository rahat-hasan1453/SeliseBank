import 'package:flutter/animation.dart';
import 'package:flutter/painting.dart';

/// Spacing scale (px). Screen gutters: 12 for content grid, 16 for headers/sheets.
abstract final class PNSpace {
  static const double x0_5 = 2;
  static const double x1 = 4;
  static const double x1_5 = 6;
  static const double x2 = 8;
  static const double x2_5 = 10;
  static const double x3 = 12;
  static const double x3_5 = 14;
  static const double x4 = 16;
  static const double x4_5 = 18;
  static const double x5 = 20;
  static const double x6 = 24;
  static const double x7 = 28;
  static const double x8 = 32;

  static const double gutter = 12; // content grid
  static const double navBarInset = 16; // nav bar side margin (Figma)
  static const double edge = 16; // header, sheets, lists
  static const double gridGap = 12; // column gap
  static const double gridRowGap = 14;
}

/// Corner radii.
abstract final class PNRadius {
  static const double xs = 4;
  static const double sm = 12;
  static const double md = 16; // debit card
  static const double lg = 20; // grouped lists, QR card, edge strip
  static const double xl = 24; // menus, alerts, dock
  static const double card = 30; // widgets, folders, sheets
  static const double pill = 52; // ButtonsNow
  static const double full = 999;
  static const double appIcon = 21.3; // on a 64px tile (≈ 1/3)

  static BorderRadius get cardR => BorderRadius.circular(card);
  static BorderRadius get pillR => BorderRadius.circular(pill);
}

/// Component sizes taken from the prototypes.
abstract final class PNSize {
  static const double screenWidth = 390;

  /// Apple's minimum tap target.
  static const double minTap = 44;
  static const double buttonHeight = 46;
  static const double buttonHeightLg = 48;
  static const double buttonHeightSm = 36;
  static const double tapTarget = 44;
  static const double headerButton = 41;
  static const double avatar = 99;
  static const double appIcon = 64;
  static const double appIconFolder = 46;
  static const double dockHeight = 63;
  static const double dockWidth = 138;
  static const double toastHeight = 44;
  static const double listRow = 52;
  static const double menuRow = 48;
  static const double grabberW = 40;
  static const double grabberH = 5;
  static const double heroHeight = 259;
  static const double edgeStrip = 20;
}

/// Motion. Curves mirror the CSS cubic-beziers used throughout the prototypes.
/// How much the app moves: Full plays everything, Medium keeps page and
/// sheet transitions and drops the decorative loops, Off stops all motion.
enum MotionLevel {
  full('Full'),
  medium('Medium'),
  off('Off');

  const MotionLevel(this.label);
  final String label;
}

/// How glass looks: Clear shows more of what's beneath; Tinted is more solid.
enum GlassLook {
  clear('Clear'),
  tinted('Tinted');

  const GlassLook(this.label);
  final String label;

  /// The look every glass surface draws in (App Preferences → Glass style).
  static GlassLook current = GlassLook.tinted;
}

abstract final class PNMotion {
  /// Press feedback / most UI transitions — cubic-bezier(.23,1,.32,1).
  static const Curve press = Cubic(.23, 1, .32, 1);

  /// Sheets & folders — iOS sheet curve cubic-bezier(.32,.72,0,1).
  static const Curve sheet = Cubic(.32, .72, 0, 1);

  /// App icon spring — cubic-bezier(.34,1.56,.64,1).
  static const Curve spring = Cubic(.34, 1.56, .64, 1);

  /// How much the app moves (App Preferences → Animations). Off makes every
  /// duration below zero; Medium and Full keep them (Medium only stills the
  /// decorative loops, through MediaQuery's disableAnimations).
  static MotionLevel level = MotionLevel.full;

  static Duration _ms(int ms) => level == MotionLevel.off ? Duration.zero : Duration(milliseconds: ms);

  static Duration get instant => _ms(120);
  static Duration get fast => _ms(160);
  static Duration get base => _ms(220);
  static Duration get slow => _ms(300);
  static Duration get sheetIn => _ms(380);

  /// The decorative loops (glows, floating art, previews) play: Full only.
  static bool get decorative => level == MotionLevel.full;

  static const double pressScale = .96;
  static const double iconPressScale = .9;
}

/// Blur sigmas. CSS `blur(Npx)` / SVG `stdDeviation` are already standard
/// deviations, so they map 1:1 to Flutter sigma (Figma UI values are 2×).
abstract final class PNBlur {
  static const double chip = 4;
  static const double control = 12; // header buttons
  static const double glass = 24; // widgets
  static const double frosted = 32; // Figma dashboard widget cards
  static const double menu = 30; // menus, alerts
  static const double sheet = 34; // sheets
  static const double dock = 30;
  static const double scrim = 22;
  static const double edgeStrip = 50; // body edge strip, dashboard body sheet
  static const double glow = 77; // background N glows (Figma stdDeviation 77)
}
