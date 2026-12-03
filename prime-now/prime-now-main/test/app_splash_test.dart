import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/features/splash/app_splash.dart';

/// The launch animation: the logo plays, then the app's first screen takes over.
void main() {
  // disableAnimations is on, as the app's default Medium motion sets it:
  // the splash plays anyway.
  Widget app() => const MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: AppSplash(child: Text('first screen')),
    ),
  );

  // The splash moves at most 50 ms per frame, so play it in real 60 fps frames.
  Future<void> play(WidgetTester t, int ms) async {
    for (var i = 0; i < ms ~/ 16; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
  }

  testWidgets('plays the logo, then hands over to the first screen', (t) async {
    await t.pumpWidget(app());
    expect(find.bySemanticsLabel('NCC Always'), findsOneWidget);
    expect(find.text('first screen'), findsNothing);

    await play(t, 3800);
    expect(find.text('first screen'), findsNothing, reason: 'still writing the logo');

    await play(t, 1200); // built hidden once the logo is still, then the splash fades off it
    expect(find.text('first screen'), findsOneWidget);
    expect(find.bySemanticsLabel('NCC Always'), findsNothing);
  });

  testWidgets('one long frame does not skip the animation', (t) async {
    await t.pumpWidget(app());
    await t.pump(const Duration(seconds: 3)); // a slow cold-start frame
    await play(t, 500);
    expect(find.text('first screen'), findsNothing);
  });

  testWidgets('a tap skips to the first screen', (t) async {
    await t.pumpWidget(app());
    await play(t, 500);
    await t.tap(find.byType(AppSplash));
    await play(t, 600);
    expect(find.text('first screen'), findsOneWidget);
    expect(find.bySemanticsLabel('NCC Always'), findsNothing);
  });

  testWidgets("with the phone's Reduce Motion the app follows in about a second", (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await t.pumpWidget(app());
    await play(t, 1100);
    expect(find.text('first screen'), findsOneWidget);
  });
}
