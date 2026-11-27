import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/app_scope.dart';
import 'package:prime_now/brand/brand_config.dart';
import 'package:prime_now/brand/feature_flags.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';

/// The apps on a Home layout, folders opened.
Set<PNApp> _apps(List<HomeItem> items) => {
  for (final it in items)
    ...switch (it) {
      AppItem(:final app) => [app],
      FolderItem(:final apps) => apps,
      _ => <PNApp>[],
    },
};

void main() {
  late BrandConfig savedBrand;
  late Set<PNApp> savedFlags;
  setUp(() {
    savedBrand = Brand.current;
    savedFlags = FeatureFlags.enabled;
  });
  tearDown(() {
    Brand.current = savedBrand;
    FeatureFlags.enabled = savedFlags;
  });

  group('brand', () {
    test('the names come from the brand in effect', () {
      Brand.current = BrandConfig.rose;
      expect(Brand.app, 'Rose Bank');
      expect(Brand.legal, 'Rose Bank PLC');
      expect(Brand.fill('Log out of {app}? Ask {bank}.'), 'Log out of Rose Bank? Ask Rose Bank.');
    });

    test('picking a brand switches to its colours and is remembered', () {
      final s = AppSettings();
      var told = 0;
      s.addListener(() => told++);
      s.brand = BrandConfig.emerald;
      expect(Brand.current, BrandConfig.emerald);
      expect(s.skin, BrandConfig.emerald.skin);
      expect(told, greaterThan(0));
    });

    test('an unknown saved brand falls back to the demo brand', () {
      expect(BrandConfig.byId('nope'), BrandConfig.demo);
      expect(BrandConfig.byId('rose'), BrandConfig.rose);
    });

    testWidgets('the logo mark draws in its box', (t) async {
      await t.pumpWidget(
        MaterialApp(theme: PNTheme.dark(), home: const Center(child: PNLogoMark(width: 75))),
      );
      expect(t.getSize(find.byType(PNLogoMark)).aspectRatio, closeTo(PNLogoMark.aspect, .01));
      expect(t.takeException(), isNull);
    });
  });

  group('feature flags', () {
    test('the pitch build: Home holds only the core apps', () {
      FeatureFlags.enabled = FeatureFlags.core;
      final home = HomeController();
      expect(_apps(home.layout).difference(FeatureFlags.core), isEmpty);
      expect(_apps(home.layout), containsAll({PNApp.transfer, PNApp.pay, PNApp.topup, PNApp.addmoney}));
      expect(home.offHome.toSet().difference(FeatureFlags.core), isEmpty);
      expect(HomeController.fits(PNApp.loan, business: false), isFalse);
    });

    test('a saved Home that has hidden apps loses them; the rest stays', () {
      FeatureFlags.enabled = FeatureFlags.all;
      final saved = HomeController()..addWidget('savings', TileSize.m);
      final json = saved.toJson();
      expect(jsonDecode(json), isA<Map<String, Object?>>());
      FeatureFlags.enabled = FeatureFlags.core;
      final home = HomeController()..restore(json);
      expect(_apps(home.layout), isNot(contains(PNApp.savings)));
      expect(_apps(home.layout), contains(PNApp.transfer));
    });

    test('every app on: Home is as Prime NOW ships it', () {
      FeatureFlags.enabled = FeatureFlags.all;
      expect(_apps(HomeController().layout), containsAll({PNApp.savings, PNApp.loan}));
    });
  });
}
