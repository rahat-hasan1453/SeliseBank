import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/app.dart';
import 'package:prime_now/brand/brand_config.dart';
import 'package:prime_now/brand/feature_flags.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/card/card_pocket.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Text contrast on Home over the light, moving backgrounds (WCAG 2.1 AA).
///
/// The background moves, so every text is checked against both the darkest
/// and the lightest colour the background can show under it. What's between
/// the text and the background (glass, pills, buttons) is composited on top,
/// read from the widgets around the text.
///
/// Normal text needs 4.5:1; large text (24pt+, or 18.66pt+ bold) 3:1.

/// The darkest and lightest colours [p] shows: each colour alone at full
/// weight, mixed toward the base by the palette's strength.
(Color, Color) _extremes(PNAmbientPalette p) {
  var dark = p.base, light = p.base;
  for (final c in p.colors) {
    final shown = Color.lerp(p.base, c.withValues(alpha: 1), c.a * p.strength)!;
    if (shown.computeLuminance() < dark.computeLuminance()) dark = shown;
    if (shown.computeLuminance() > light.computeLuminance()) light = shown;
  }
  return (dark, light);
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + .05) / (lo + .05);
}

Color _over(Color top, Color bottom) => Color.alphaBlend(top, bottom);

/// A surface's colour as one layer: a flat colour, or a gradient's average.
Color? _fill(Decoration? d) {
  if (d is! BoxDecoration) return null;
  if (d.color != null) return d.color;
  final g = d.gradient;
  if (g == null || g.colors.isEmpty) return null;
  double r = 0, gg = 0, b = 0, a = 0;
  for (final c in g.colors) {
    r += c.r;
    gg += c.g;
    b += c.b;
    a += c.a;
  }
  final n = g.colors.length;
  return Color.from(alpha: a / n, red: r / n, green: gg / n, blue: b / n);
}

class _Finding {
  _Finding(this.text, this.ratio, this.need, this.color, this.bg);
  final String text;
  final double ratio, need;
  final Color color, bg;
  @override
  String toString() =>
      '"$text" ${ratio.toStringAsFixed(2)}:1 (needs ${need.toStringAsFixed(1)}) '
      'text ${color.toARGB32().toRadixString(16)} on ${bg.toARGB32().toRadixString(16)}';
}

List<_Finding> _audit(WidgetTester t, PNAmbientPalette palette) {
  final (dark, light) = _extremes(palette);
  final screen = Offset.zero & t.view.physicalSize / t.view.devicePixelRatio;
  final out = <_Finding>[];
  for (final e in find.byType(RichText, skipOffstage: true).evaluate()) {
    final w = e.widget as RichText;
    final text = w.text.toPlainText().trim();
    if (text.isEmpty || text == 'Versions') continue;
    final box = e.renderObject as RenderBox;
    if (!box.hasSize || box.size.isEmpty) continue;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    if (!rect.overlaps(screen)) continue;

    // Text colour and size (the root span, or its first coloured child).
    var style = w.text.style;
    if (style?.color == null) {
      w.text.visitChildren((s) {
        if (s.style?.color != null) {
          style = s.style;
          return false;
        }
        return true;
      });
    }
    final color = style?.color;
    if (color == null || color.a < .05) continue;
    final size = style?.fontSize ?? 14;
    final bold = (style?.fontWeight?.value ?? 400) >= 700;
    final need = size >= 24 || (size >= 18.66 && bold) ? 3.0 : 4.5;

    // The layers between the text and the background, nearest first.
    final layers = <Color>[];
    var opacity = 1.0;
    var hidden = false;
    var onArt = false;
    e.visitAncestorElements((a) {
      final aw = a.widget;
      // Text printed on artwork (the payment card's face): its own picture
      // is the background, not the Home behind it.
      if (aw is PocketCard || aw is PNDebitCard) {
        onArt = true;
        return false;
      }
      if (aw is Opacity) opacity *= aw.opacity;
      if (aw is Offstage && aw.offstage) hidden = true;
      if (aw is Visibility && !aw.visible) hidden = true;
      Color? c;
      if (aw is ColoredBox) c = aw.color;
      if (aw is DecoratedBox && aw.position == DecorationPosition.background) c = _fill(aw.decoration);
      if (aw is PNNativeGlass) c = aw.tint;
      if (aw is Material && aw.type != MaterialType.transparency) c = aw.color;
      if (aw is PNAmbient) return false;
      // The page's own colour sits under the moving background: the
      // background is what's behind the text there.
      if (c != null && c.a >= .99 && c == palette.base) return false;
      if (c != null && c.a > 0) {
        layers.add(c);
        if (c.a >= .99) return false;
      }
      return true;
    });
    if (hidden || onArt || opacity < .3) continue;

    for (final base in [dark, light]) {
      var bg = base;
      for (final l in layers.reversed) {
        bg = _over(l, bg);
      }
      final shown = _over(color.withValues(alpha: color.a * opacity), bg);
      final r = _contrast(shown, bg);
      if (r < need) {
        out.add(_Finding(text, r, need, color, bg));
        break;
      }
    }
  }
  return out;
}

Future<void> _pump(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(const PrimeNowApp(onboarding: false));
  await t.pump(const Duration(milliseconds: 600));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    FeatureFlags.layout = AppLayout.legacy;
    FeatureFlags.homeBackground = HomeBackground.off;
    Brand.current = _testBrand;
  });

  for (final layout in [AppLayout.legacy, AppLayout.skeleton]) {
    for (final bg in [HomeBackground.liquid, HomeBackground.mesh, HomeBackground.silk]) {
      for (final brand in BrandConfig.all) {
        testWidgets('${layout.name} · ${bg.name} · ${brand.id}: every text on Home meets AA contrast', (t) async {
          _testBrand = Brand.current;
          Brand.current = brand;
          FeatureFlags.layout = layout;
          FeatureFlags.homeBackground = bg;
          await _pump(t);
          final palette = t.widget<PNAmbient>(find.byType(PNAmbient)).palette;
          final found = <_Finding>[];
          // Top, then scrolled: the panel's text passes under the top bar.
          found.addAll(_audit(t, palette));
          await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -400));
          await t.pump(const Duration(milliseconds: 600));
          found.addAll(_audit(t, palette));
          final seen = <String>{};
          final unique = [
            for (final f in found)
              if (seen.add(f.text)) f,
          ];
          expect(unique, isEmpty, reason: unique.join('\n'));
        });
      }
    }
  }
}

late BrandConfig _testBrand;
