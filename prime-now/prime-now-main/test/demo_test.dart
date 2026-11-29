import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/brand/feature_flags.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/main_demo.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(const DemoApp());
  await t.pump(const Duration(milliseconds: 200));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    FeatureFlags.layout = AppLayout.legacy;
    FeatureFlags.homeNav = HomeNavStyle.tabBar;
    FeatureFlags.moreMenu = MoreMenuStyle.grid;
    FeatureFlags.homeBackground = HomeBackground.liquid;
  });

  testWidgets('the picker lists the three versions', (t) async {
    await _pump(t);
    for (final v in DemoVersion.values) {
      expect(find.text(v.title), findsOneWidget);
    }
  });

  testWidgets('each version starts with its own navigation, and the Versions tag returns to the picker', (t) async {
    await _pump(t);
    await t.tap(find.text(DemoVersion.grid.title));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(PNNavBar), findsOneWidget);
    expect(FeatureFlags.moreMenu, MoreMenuStyle.grid);
    await t.tap(find.text('Versions'));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text(DemoVersion.rail.title), findsOneWidget);

    await t.tap(find.text(DemoVersion.wheel.title));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(PNNavBar), findsOneWidget);
    expect(FeatureFlags.moreMenu, MoreMenuStyle.wheel);
    await t.tap(find.text('Versions'));
    await t.pump(const Duration(milliseconds: 200));

    await t.tap(find.text(DemoVersion.rail.title));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(PNNavBar), findsNothing);
    expect(find.byType(PNRailNav), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the picker sets Home\'s background, for the tab bar versions too', (t) async {
    await _pump(t);
    // The background chips sit under the version list: scroll them into view.
    await t.scrollUntilVisible(find.text('Silk'), 200);
    await t.tap(find.text('Silk'));
    await t.pump(const Duration(milliseconds: 200));
    expect(FeatureFlags.homeBackground, HomeBackground.silk);
    await t.tap(find.text(DemoVersion.rail.title));
    await t.pump(const Duration(milliseconds: 500));
    expect(t.widget<PNAmbient>(find.byType(PNAmbient)).style, PNAmbientStyle.silk);
    await t.tap(find.text('Versions'));
    await t.pump(const Duration(milliseconds: 200));
    await t.scrollUntilVisible(find.text('Mesh'), 200);
    await t.tap(find.text('Mesh'));
    await t.pump(const Duration(milliseconds: 200));
    await t.tap(find.text(DemoVersion.grid.title));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(PNNavBar), findsOneWidget);
    expect(t.widget<PNAmbient>(find.byType(PNAmbient)).style, PNAmbientStyle.mesh);
    expect(find.byType(PNHeroBackground), findsNothing);
    expect(t.takeException(), isNull);
  });
}
