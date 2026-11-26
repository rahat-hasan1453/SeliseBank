import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/account/account_sheet.dart';
import 'package:prime_now/features/account/account_state.dart';
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/dashboard/widgets/home_tiles.dart' show homeNow;
import 'package:prime_now/features/transfer/transfer_screen.dart';

double _luminance(Color c) {
  double f(double v) => v <= .03928 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble();
  return .2126 * f(c.r) + .7152 * f(c.g) + .0722 * f(c.b);
}

double _contrast(Color a, Color b) {
  final x = _luminance(a), y = _luminance(b);
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Goldens: wait for asset images and SVGs to decode so renders are stable.
Future<void> _loadImages(WidgetTester t) async {
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  await _settle(t);
}

/// [still]: Reduce Motion on, so liquid tiles hold a static frame (goldens).
Future<void> _pump(WidgetTester t, ThemeData theme, Widget home, {bool still = true}) async {
  _phone(t);
  await t.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: still), child: child!),
      home: home,
    ),
  );
  await _settle(t);
}

void main() {
  // The goldens' day: Upcoming's due dates follow it.
  setUp(() => homeNow = () => DateTime(2026, 10, 15));
  tearDown(() => homeNow = DateTime.now);

  test('Colorful is Transparent with liquid icon tiles', () {
    final c = PNColors.colorful, d = PNColors.dark;
    expect(c.liquidIcons, isTrue);
    expect(d.liquidIcons, isFalse);
    expect(c.canvas, d.canvas);
    expect(c.textPrimary, d.textPrimary);
    expect(c.glassFill, d.glassFill);
    expect(c.heroGradient, d.heroGradient);
  });

  test('a white glyph keeps 3:1 (WCAG non-text) on every blob centre', () {
    const tile = Color(0xFF65529A); // clear glass over the purple background
    const white = Color(0xFFFFFFFF);
    for (final l in PNLiquidColor.values) {
      final centre = Color.alphaBlend(l.inner.withValues(alpha: .9), tile);
      expect(_contrast(white, centre), greaterThanOrEqualTo(3), reason: l.name);
    }
  });

  testWidgets('Colorful tiles hold a colour cloud behind a white glowing glyph; Transparent has none', (t) async {
    await _pump(t, PNTheme.colorful(), const DashboardScreen());
    final clouds = t.widgetList<PNLiquidBlob>(find.byType(PNLiquidBlob)).map((b) => b.color).toSet();
    expect(clouds, containsAll([PNLiquidColor.gold, PNLiquidColor.pink, PNLiquidColor.orange, PNLiquidColor.blue]));
    expect(find.byType(PNGlowGlyph), findsWidgets);
    await _pump(t, PNTheme.dark(), const DashboardScreen());
    expect(find.byType(PNLiquidBlob), findsNothing);
    expect(find.byType(PNGlowGlyph), findsNothing);
  });

  testWidgets('the clouds drift with motion on and hold still under Reduce Motion', (t) async {
    Finder drift() => find.descendant(of: find.byType(PNLiquidBlob), matching: find.byType(AnimatedBuilder));
    await _pump(t, PNTheme.colorful(), const DashboardScreen(), still: false);
    expect(drift(), findsWidgets);
    await _pump(t, PNTheme.colorful(), const DashboardScreen());
    expect(drift(), findsNothing);
  });

  for (final (name, theme) in [('transparent', PNTheme.dark()), ('colorful', PNTheme.colorful())]) {
    testWidgets('golden: Home, $name', (t) async {
      await _pump(t, theme, const DashboardScreen());
      await _loadImages(t);
      await expectLater(find.byType(DashboardScreen), matchesGoldenFile('goldens/theme_home_$name.png'));
    });
  }

  testWidgets('golden: Transfer, colorful', (t) async {
    await _pump(t, PNTheme.colorful(), const TransferScreen());
    await _loadImages(t);
    await expectLater(find.byType(TransferScreen), matchesGoldenFile('goldens/theme_transfer_colorful.png'));
  });

  testWidgets('golden: account sheet, colorful', (t) async {
    final account = AccountState();
    await _pump(
      t,
      PNTheme.colorful(),
      Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => showAccountSheet(ctx, account: account, toast: (_) {}),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await _settle(t);
    await _loadImages(t);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/theme_account_colorful.png'));
  });
}
