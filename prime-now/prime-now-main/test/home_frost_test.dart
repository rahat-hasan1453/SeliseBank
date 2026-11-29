import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/home/home_frost.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester t) async {
  t.view.physicalSize = const Size(402, 874) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const HomeFrost()));
  await t.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('the dark Home shows the hero, the balance and the sheet', (t) async {
    await _pump(t);
    expect(find.byType(PNAmbient), findsOneWidget);
    expect(t.widget<PNAmbient>(find.byType(PNAmbient)).style, PNAmbientStyle.hero);
    expect(find.text('Mac Alister'), findsOneWidget);
    expect(find.text(pnTaka(970800)), findsNWidgets(2)); // hero and card pocket
    expect(find.text('My Cards'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('tapping outside the widget view sheet closes it', (t) async {
    await _pump(t);
    final edit = find.bySemanticsLabel('Edit card style').first;
    await t.ensureVisible(edit);
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(edit);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Change widget view'), findsOneWidget);
    await t.tapAt(const Offset(200, 120));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Change widget view'), findsNothing);
  });

  testWidgets('Edit switches My Cards between the wallet and tilted cards', (t) async {
    addTearDown(() => SharedPreferences.setMockInitialValues({})); // the pick is saved
    await _pump(t);
    expect(find.text('Debit card'), findsNothing);
    final edit = find.bySemanticsLabel('Edit card style').first;
    await t.ensureVisible(edit);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(edit);
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Change widget view'), findsOneWidget);
    await t.tap(find.text('Tilted cards'));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Apply'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Debit card'), findsWidgets); // sharp, and blurred under the tile
    expect(find.text('VISA 0989'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the sheet holds every Figma section', (t) async {
    await _pump(t);
    for (final title in [
      'Fund\nTransfer',
      'Top up',
      'Payments',
      'Card payment',
      'More',
      'Grow Your Money',
      'Offers & Vouchers',
    ]) {
      expect(find.text(title, skipOffstage: false), findsWidgets, reason: title);
    }
    await t.scrollUntilVisible(find.text('Income vs Expense'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text("Your Expense is 50% of your current month's Income"), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the eye hides and shows the balance', (t) async {
    await _pump(t);
    await t.tap(find.bySemanticsLabel('Hide balance').first);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text(pnTaka(970800)), findsNothing);
    await t.tap(find.bySemanticsLabel('Show balance').first);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text(pnTaka(970800)), findsNWidgets(2)); // hero and card pocket
  });

  testWidgets('swiping the balance moves the page dot', (t) async {
    await _pump(t);
    expect(find.bySemanticsLabel('Account 1 of 3'), findsOneWidget);
    await t.drag(find.byType(PageView), const Offset(-300, 0));
    // The hero keeps moving, so the tree never settles: pump past the page snap.
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.bySemanticsLabel('Account 2 of 3'), findsOneWidget);
  });

  testWidgets('scrolling pins the sheet and fades the header and hero', (t) async {
    await _pump(t);
    await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -900));
    await t.pump(const Duration(milliseconds: 100));
    final fade = t.widget<Opacity>(find.ancestor(of: find.text('Mac Alister'), matching: find.byType(Opacity)).first);
    expect(fade.opacity, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('More opens the services panel and wheel, and closes again', (t) async {
    await _pump(t);
    expect(find.text('Own Accounts'), findsNothing);
    await t.tap(find.bySemanticsLabel(RegExp('More services')));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Own Accounts'), findsOneWidget);
    expect(find.text('Fund Transfer'), findsWidgets);
    // Turn the wheel one slot to the left: the next service is chosen.
    await t.dragFrom(t.getCenter(find.bySemanticsLabel('Services wheel')), const Offset(-80, 0));
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Bill Payment'), findsWidgets);
    await t.tap(find.bySemanticsLabel(RegExp('More services')));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Own Accounts'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('the services panel scrolls inside itself', (t) async {
    await _pump(t);
    await t.tap(find.bySemanticsLabel(RegExp('More services')));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final grid = t.getTopLeft(find.text('Own Accounts'));
    await t.drag(find.text('History'), const Offset(0, -150));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(t.getTopLeft(find.text('Own Accounts')).dy, lessThan(grid.dy - 50));
    // The title stays put.
    expect(find.text('Fund Transfer'), findsWidgets);
    expect(t.takeException(), isNull);
  });
}
