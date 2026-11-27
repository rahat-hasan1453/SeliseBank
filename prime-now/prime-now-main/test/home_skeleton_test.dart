import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/app.dart';
import 'package:prime_now/brand/feature_flags.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/home/home_skeleton.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(const PrimeNowApp());
  await t.pump(const Duration(milliseconds: 300));
}

Finder _icon(String label) => find.descendant(
  of: find.byType(PNRailNav),
  matching: find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label && w.properties.button == true),
);

Rect _rail(WidgetTester t) =>
    t.getRect(find.descendant(of: find.byType(PNRailNav), matching: find.byType(ClipRRect)).first);

/// The account block's height: the first ClipRRect in the stack that isn't the rail.
double _accountHeight(WidgetTester t) => t
    .getSize(find.ancestor(of: find.text('Account information (to design)'), matching: find.byType(ClipRRect)).first)
    .height;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FeatureFlags.layout = AppLayout.skeleton;
  });
  tearDown(() {
    FeatureFlags.layout = AppLayout.legacy;
    FeatureFlags.homeBackground = HomeBackground.liquid;
  });

  testWidgets('the app opens on the skeleton: top bar, account block, sections and the rail', (t) async {
    await _pump(t);
    expect(find.byType(HomeSkeleton), findsOneWidget);
    expect(find.text('User name'), findsOneWidget);
    expect(find.text('Account information (to design)'), findsOneWidget);
    expect(find.text('Send'), findsOneWidget);
    expect(find.text('AI insights'), findsOneWidget);
    expect(_icon('Transfer'), findsOneWidget);
    expect(_icon('Analytics'), findsOneWidget);
    expect(_icon('QR Code'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the rail sits flush right, 13pt under the account block, with the curve above it', (t) async {
    await _pump(t);
    final rail = _rail(t);
    expect(rail.right, 390);
    expect(rail.width, PNRailNav.width);
    final block = t.getRect(
      find.ancestor(of: find.text('Account information (to design)'), matching: find.byType(ClipRRect)).first,
    );
    expect(rail.top - block.bottom, moreOrLessEquals(13, epsilon: .5));
    expect(rail.bottom, 844);
  });

  testWidgets('scrolling folds the account block to 60pt; the rail grows into the space and shows more apps', (
    t,
  ) async {
    await _pump(t);
    final before = _rail(t);
    expect(_accountHeight(t), moreOrLessEquals(200, epsilon: .5));
    await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -300));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Account information (to design)'), findsOneWidget);
    final after = _rail(t);
    expect(after.top, lessThan(before.top));
    expect(after.top - before.top, moreOrLessEquals(-140, epsilon: 1));
    expect(find.bySemanticsLabel('Back to top'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('tapping an app shows a toast (nothing is wired yet)', (t) async {
    await _pump(t);
    await t.tap(_icon('Pay bills'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Opening Pay bills'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  for (final (bg, style) in [
    (HomeBackground.liquid, PNAmbientStyle.liquid),
    (HomeBackground.mesh, PNAmbientStyle.mesh),
    (HomeBackground.silk, PNAmbientStyle.silk),
  ]) {
    testWidgets('background ${bg.name}: a light moving background, light colours and a dark status bar', (t) async {
      FeatureFlags.homeBackground = bg;
      await _pump(t);
      final ambient = t.widget<PNAmbient>(find.byType(PNAmbient));
      expect(ambient.style, style);
      expect(ambient.palette.base.computeLuminance(), greaterThan(.85));
      expect(Theme.of(t.element(find.text('User name'))).brightness, Brightness.light);
      final region = t.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
        find.byWidgetPredicate((w) => w is AnnotatedRegion<SystemUiOverlayStyle>).last,
      );
      expect(region.value, SystemUiOverlayStyle.dark);
      // The boxes are glass (a shared blur), not dashed outlines.
      expect(find.byType(BackdropGroup), findsOneWidget);
      await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -300));
      await t.pump(const Duration(milliseconds: 500));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('background off: the dark canvas and no moving background', (t) async {
    FeatureFlags.homeBackground = HomeBackground.off;
    await _pump(t);
    expect(find.byType(PNAmbient), findsNothing);
    expect(Theme.of(t.element(find.text('User name'))).brightness, Brightness.dark);
  });

  testWidgets('with reduced motion the background stands still', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: PNAmbient(style: PNAmbientStyle.mesh, palette: PNAmbientPalette.liquid),
      ),
    );
    // No ticker runs, so nothing is left scheduled.
    await t.pumpAndSettle();
    expect(t.binding.hasScheduledFrame, isFalse);
  });
}
