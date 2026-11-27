import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:prime_now/brand/brand_config.dart';
import 'package:prime_now/brand/feature_flags.dart';
import 'package:prime_now/design_system/theme/pn_skins.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Loads the bundled fonts so layout tests measure real Poppins, not Ahem.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final families = <String, List<String>>{};
  for (final f in Directory('assets/fonts').listSync().whereType<File>()) {
    final name = f.uri.pathSegments.last;
    if (!name.endsWith('.ttf')) continue;
    families.putIfAbsent(name.split('-').first, () => []).add(f.path);
  }
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final path in e.value) {
      loader.addFont(Future.value(ByteData.sublistView(File(path).readAsBytesSync())));
    }
    await loader.load();
  }
  // Most tests cover Prime NOW's own features, hidden in the pitch build:
  // turn every app on. Tests of the pitch build set [FeatureFlags.core].
  FeatureFlags.enabled = FeatureFlags.all;
  // The existing tests cover the legacy Home; the skeleton has its own tests.
  FeatureFlags.layout = AppLayout.legacy;
  // ...on its dark canvas, which the goldens were drawn with. The moving
  // backgrounds have their own tests.
  FeatureFlags.homeBackground = HomeBackground.off;
  // The demo brand's names, in Prime NOW's default Purple, which the
  // layout and theme tests were written against.
  Brand.current = BrandConfig(
    id: 'test',
    appName: kBrandApp,
    bankName: kBrandBank,
    legalName: kBrandLegal,
    hotline: kBrandHotline,
    markTop: BrandConfig.demo.markTop,
    markBottom: BrandConfig.demo.markBottom,
    skin: PNSkin.purple,
  );
  // Home saves to shared preferences; tests start from an empty store.
  SharedPreferences.setMockInitialValues({});
  await testMain();
}
