import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/app_scope.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/settings/settings_data.dart';
import 'package:prime_now/features/settings/settings_screen.dart' show SkinDiscs;
import 'package:shared_preferences/shared_preferences.dart';

/// WCAG relative luminance.
double _lum(Color c) {
  double f(double v) => v <= .03928 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble();
  return .2126 * f(c.r) + .7152 * f(c.g) + .0722 * f(c.b);
}

void main() {
  test('Purple is the original look, unchanged', () {
    final p = PNColors.dark.withSkin(PNSkin.purple);
    expect(p.canvas, PNColors.dark.canvas);
    expect(p.heroBase, PNColors.dark.heroBase);
    expect(p.heroGradient, PNColors.dark.heroGradient);
    expect(p.sheetFill, PNColors.dark.sheetFill);
    expect(p.primaryGradient, PNColors.dark.primaryGradient);
    expect(p.accent, const Color(0xFF6F45F0));
  });

  test('Blue and Pink: their canvas and button; glass, green word and status stay', () {
    for (final s in [PNSkin.blue, PNSkin.pink]) {
      final k = PNColors.colorful.withSkin(s);
      expect(k.canvas, s.colors.canvas);
      expect((k.primaryGradient as LinearGradient).colors.first, s.colors.cta);
      expect(k.accentWord, PNColors.dark.accentWord);
      expect(k.glassFill, PNColors.dark.glassFill);
      expect(k.danger, PNColors.dark.danger);
      expect(k.liquidIcons, isTrue);
      // White button text keeps AA contrast (4.5:1) on the button fill.
      final contrast = 1.05 / (_lum(s.colors.cta) + .05);
      expect(contrast, greaterThan(4.5));
    }
    expect(PNColors.dark.withSkin(PNSkin.pink).liquidOpacity, .7);
  });

  test('Black: near-black canvas, a white button with dark text, the card in black', () {
    final k = PNColors.colorful.withSkin(PNSkin.black);
    expect(PNSkin.values.last, PNSkin.black);
    expect(PNSkin.black.label, 'Black');
    expect(k.canvas, const Color(0xFF0B0A0B));
    expect((k.primaryGradient as LinearGradient).colors.first, const Color(0xFFF2F2F0));
    expect(k.primaryInk, const Color(0xFF111111));
    expect(PNColors.dark.withSkin(PNSkin.blue).primaryInk, Colors.white);
    expect(k.accentWord, PNColors.dark.accentWord);
    expect(k.liquidOpacity, .7);
    double contrast(Color a, Color b) {
      final x = _lum(a), y = _lum(b);
      return (math.max(x, y) + .05) / (math.min(x, y) + .05);
    }

    // Dark text on the white button, and the card's white number (7:1 at least).
    expect(contrast(k.primaryInk, PNSkin.black.colors.cta), greaterThan(7));
    for (final tone in PNSkin.black.colors.cardBase!) {
      expect(contrast(Colors.white, tone), greaterThan(7));
    }
    expect(PNSkin.black.colors.cardFilter, isNotNull);
    expect(
      SettingsState(const SettingsProfile()).preferencesLine('Transparent', PNSkin.black.label),
      'English · Transparent · Black · notifications on',
    );
  });

  test('Black is Mono in Transparent and Onyx Green in Colorful', () {
    final mono = PNColors.dark.withSkin(PNSkin.black);
    final onyx = PNColors.colorful.withSkin(PNSkin.black);
    // Transparent: no green; silver words, no green glow.
    expect(mono.skinColors, PNSkins.blackMono);
    expect(mono.accentWord, const Color(0xFFD9D9DB));
    expect(mono.skinColors.greenGlow, 0);
    // Colorful: the green back, and coloured glyphs.
    expect(onyx.skinColors, PNSkins.black);
    expect(onyx.accentWord, PNColors.dark.accentWord);
    expect(onyx.skinColors.greenGlow, 1);
    expect(onyx.liquidIcons, isTrue);
    // Both: the same canvas, white button and black card; status colours stay.
    for (final k in [mono, onyx]) {
      expect(k.canvas, const Color(0xFF0B0A0B));
      expect(k.primaryInk, const Color(0xFF111111));
      expect(k.success, PNColors.dark.success);
      expect(k.skinColors.cardFilter, isNotNull);
    }
    // Silver words read on the canvas.
    final x = _lum(mono.accentWord), y = _lum(mono.canvas);
    expect((x + .05) / (y + .05), greaterThan(7));
    // One Black in the picker.
    expect(PNSkin.values.where((s) => s.label == 'Black').length, 1);
  });

  test('the app card follows the skin; Purple keeps the original art', () {
    expect(PNSkin.purple.colors.cardFilter, isNull);
    expect(PNSkin.blue.colors.cardFilter, isNotNull);
    expect(PNSkin.pink.colors.cardSwoosh, const Color(0xFF8A1A7D));
  });

  test('the Preferences line names the skin', () {
    expect(
      SettingsState(const SettingsProfile()).preferencesLine('Transparent', 'Blue'),
      'English · Transparent · Blue · notifications on',
    );
  });

  testWidgets('the picker switches the skin at once and it is saved', (t) async {
    SharedPreferences.setMockInitialValues({});
    final settings = AppSettings();
    await t.pumpWidget(
      AppScope(
        settings: settings,
        child: MaterialApp(
          theme: PNTheme.dark(),
          home: const Scaffold(body: Center(child: SkinDiscs())),
        ),
      ),
    );
    await t.tap(find.text('Pink'));
    await t.pump();
    expect(settings.skin, PNSkin.pink);
    expect((await SharedPreferences.getInstance()).getString('skin'), 'pink');
    final again = AppSettings();
    await again.load();
    expect(again.skin, PNSkin.pink);
  });

  test('Glass style and Animations are saved and come back after a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = AppSettings();
    expect(settings.glass, GlassLook.tinted); // as released
    expect(settings.motion, MotionLevel.medium);
    settings
      ..glass = GlassLook.clear
      ..motion = MotionLevel.off;
    await Future<void>.delayed(Duration.zero);
    final again = AppSettings();
    await again.load();
    expect(again.glass, GlassLook.clear);
    expect(again.motion, MotionLevel.off);
    expect(PNMotion.fast, Duration.zero);
    // Clear thins the glass; Tinted is the theme as it is.
    final dark = PNColors.dark;
    expect(identical(dark.withGlass(GlassLook.tinted), dark), isTrue);
    expect(
      (dark.withGlass(GlassLook.clear).glassFill as LinearGradient).colors.first.a,
      lessThan((dark.glassFill as LinearGradient).colors.first.a),
    );
    again
      ..glass = GlassLook.tinted
      ..motion = MotionLevel.full;
  });

  testWidgets('the skin circles are full strength, never dimmed (even without an AppScope)', (t) async {
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const Scaffold(body: Center(child: SkinDiscs()))));
    final dim = find.descendant(
      of: find.byType(SkinDiscs),
      matching: find.byWidgetPredicate((w) => w is Opacity && w.opacity < 1),
    );
    expect(dim, findsNothing);
  });
}
