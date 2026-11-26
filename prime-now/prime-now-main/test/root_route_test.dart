import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/app.dart';

/// The safety net behind every screen: the app's first route can't be popped,
/// so an extra pop never leaves an empty, black screen.
void main() {
  testWidgets('popping the first screen does nothing', (t) async {
    await t.pumpWidget(const PrimeNowApp());
    await t.pump(const Duration(seconds: 1));
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.pop();
    nav.pop();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Banking that moves with you.'), findsOneWidget);
    expect(nav.canPop(), isFalse);
  });
}
