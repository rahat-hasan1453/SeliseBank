import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/transfer/bank_data.dart';
import 'package:prime_now/features/transfer/bank_step.dart';
import 'package:prime_now/features/transfer/transfer_data.dart';

/// The faint logo behind every hero is the whole logo: the N and its dot.
/// The glows stay the N alone.
void main() {
  Future<void> pump(WidgetTester t, Widget child) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: Scaffold(body: child),
      ),
    );
  }

  testWidgets('the watermark has the dot; the glows don’t', (t) async {
    await pump(t, const PNHeroBackground());
    final shapes = t.widgetList<PNBrandShape>(find.byType(PNBrandShape)).toList();
    expect(shapes.where((s) => s.dot).length, 1);
    expect(shapes.where((s) => !s.dot).length, 2); // the green and violet glows
  });

  testWidgets('with the dot, the N keeps its box and the dot draws past it', (t) async {
    await pump(
      t,
      const Align(
        alignment: Alignment.topLeft,
        child: PNBrandShape(color: Colors.white, width: 289, height: 182, dot: true),
      ),
    );
    expect(t.getSize(find.byType(PNBrandShape)), const Size(289, 182));
    expect(t.takeException(), isNull);
  });

  testWidgets('the logo is Prime NOW’s: its plate draws the whole mark; Prime Bank’s is its name', (t) async {
    // The mark itself: the whole logo, dot included.
    await pump(t, const Center(child: PNLogoMark(width: 30)));
    expect(t.getSize(find.byType(PNLogoMark)).aspectRatio, closeTo(PNLogoMark.aspect, .01));
    // Prime NOW's plate is its logo artwork (dot included).
    await pump(t, Center(child: BankLogo(bank: bankNamed(primeNow)!, size: 38)));
    expect(find.text('Prime NOW'), findsNothing);
    // Prime Bank has a different logo: its plate is the name, like any bank's.
    await pump(t, Center(child: BankLogo(bank: bankNamed(ownBank)!, size: 38)));
    expect(find.byType(PNLogoMark), findsNothing);
    expect(find.text('PBL'), findsOneWidget);
  });
}
