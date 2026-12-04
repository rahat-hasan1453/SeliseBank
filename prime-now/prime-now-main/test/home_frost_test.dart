import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/home/frost_sections.dart';
import 'package:prime_now/features/home/home_frost.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _pump(WidgetTester t, {FrostHomeVersion version = FrostHomeVersion.v2}) async {
  t.view.physicalSize = const Size(402, 874) * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: HomeFrost(version: version)));
  await t.pump(const Duration(milliseconds: 100));
}

/// v2's hero amount: a small ৳ and the figure, in one rich text.
final _heroAmount = find.text('৳${pnTaka(970800, symbol: false)}');

void main() {
  testWidgets('intro: header, balance, sheet and nav reveal one after another', (t) async {
    t.view.physicalSize = const Size(402, 874) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const HomeFrost(intro: true)));
    double alpha(Finder f) =>
        t.widget<FadeTransition>(find.ancestor(of: f, matching: find.byType(FadeTransition)).first).opacity.value;
    final header = find.text('Search'), sheet = find.byType(FrostSections);
    expect(alpha(header), 0);
    await t.pump(const Duration(milliseconds: 250)); // the pause before it starts
    await t.pump(const Duration(milliseconds: 500));
    expect(alpha(header), greaterThan(alpha(sheet))); // the header leads, the sheet follows
    await t.pump(const Duration(milliseconds: 1600));
    expect(alpha(header), 1);
    expect(alpha(sheet), 1);
  });

  testWidgets('the dark Home shows the hero, the balance and the sheet', (t) async {
    await _pump(t);
    expect(find.byType(PNAmbient), findsOneWidget);
    expect(t.widget<PNAmbient>(find.byType(PNAmbient)).style, PNAmbientStyle.hero);
    expect(find.text('Mariah Khatun'), findsNothing); // the header is photo | search | bell
    expect(find.bySemanticsLabel('Profile'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
    expect(find.text('Smart Savers ...4135'), findsOneWidget);
    expect(_heroAmount, findsOneWidget);
    expect(find.text('Balance'), findsOneWidget);
    expect(find.text(pnTaka(970800)), findsOneWidget); // the card pocket
    expect(find.text('My Cards'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('the header Search opens the full-page search: filter, results, pick, close', (t) async {
    Future<void> wait([int n = 8]) async {
      for (var i = 0; i < n; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await _pump(t);
    expect(find.bySemanticsLabel('Profile'), findsOneWidget);
    expect(find.bySemanticsLabel('Notifications'), findsOneWidget);
    expect(t.testTextInput.isVisible, isFalse);
    await t.tap(find.text('Search'));
    await wait();
    // The bar is focused with the keyboard up; recents and suggestions show first.
    expect(t.testTextInput.isVisible, isTrue);
    expect(find.text('Recent'), findsOneWidget);
    expect(find.text('Suggested'), findsOneWidget);
    // Words find matches; a filter keeps only its kind.
    await t.enterText(find.byType(TextField), 'sonia');
    await t.pump();
    expect(find.textContaining('NCC · Fund Transfer', findRichText: true), findsOneWidget);
    await t.tap(find.text('Bills'));
    await t.pump();
    expect(find.textContaining('No match'), findsOneWidget);
    await t.tap(find.text('All'));
    await t.enterText(find.byType(TextField), 'fund transfer');
    await t.pump();
    // A service opens the nav panel on it.
    await t.tap(find.text('Service').first);
    await wait(10);
    expect(t.testTextInput.isVisible, isFalse);
    expect(find.text('Own Accounts'), findsOneWidget);
    // Close leaves without opening anything.
    await t.tap(find.bySemanticsLabel('Home'));
    await wait();
    await t.tap(find.text('Search'));
    await wait();
    await t.tap(find.bySemanticsLabel('Close search'));
    await wait();
    expect(find.text('Suggested'), findsNothing);
    expect(t.testTextInput.isVisible, isFalse);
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

  testWidgets('tapping a tilted card opens Card details on that card, after a fling', (t) async {
    SharedPreferences.setMockInitialValues({'home.cardStyle': 'tilted'});
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    await _pump(t, version: FrostHomeVersion.v1);
    await t.pump(const Duration(milliseconds: 100)); // the saved style loads
    expect(find.text('VISA 0989'), findsOneWidget);
    // Scroll the way a quick swipe does, then let the page come to rest.
    await t.fling(find.byType(SingleChildScrollView).first, const Offset(0, -250), 1500);
    for (var i = 0; i < 30; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    // The card shows above the balance tile.
    await t.tapAt(t.getRect(find.text('VISA 0989')).center - const Offset(0, 90));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Card details'), findsOneWidget);
    expect(find.text('Available balance'), findsOneWidget); // the Debit card's face
    expect(find.text('Active'), findsOneWidget);
    // The balance hides and shows with Card info, like the number.
    expect(find.text('৳ ••••••'), findsWidgets);
    expect(find.text('৳ 9,70,800'), findsNothing);
    await t.tap(find.text('Card info'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('৳ 9,70,800'), findsOneWidget);
    expect(find.text('4211 3356 7820 0989'), findsOneWidget);
    await t.tap(find.text('Hide info'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('৳ 9,70,800'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('the second tilted card opens Card details on the blocked Credit card', (t) async {
    SharedPreferences.setMockInitialValues({'home.cardStyle': 'tilted'});
    addTearDown(() => SharedPreferences.setMockInitialValues({}));
    await _pump(t, version: FrostHomeVersion.v1);
    await t.pump(const Duration(milliseconds: 100));
    await t.drag(find.byType(SingleChildScrollView).first, const Offset(0, -250));
    await t.pump(const Duration(milliseconds: 500));
    final card = t.getRect(find.text('VISA 0989')).center - const Offset(0, 90);
    await t.dragFrom(card, const Offset(-300, 0)); // to the Credit card
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('VISA 5678'), findsOneWidget);
    await t.tapAt(card);
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Card details'), findsOneWidget);
    expect(find.text('Available limit'), findsOneWidget);
    expect(find.text('Blocked'), findsOneWidget);
    expect(find.text('Unblock'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('v1 still shows the account chip and the glass quick-action grid', (t) async {
    await _pump(t, version: FrostHomeVersion.v1);
    for (final title in ['••••••• 4135', 'Available Balance', 'Fund\nTransfer', 'Card payment', 'Add money']) {
      expect(find.text(title, skipOffstage: false), findsWidgets, reason: title);
    }
    expect(find.text(pnTaka(970800)), findsNWidgets(2)); // hero and card pocket
    expect(find.text('Smart Savers ...4135'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('v2 ⋮ opens the Hub on the services', (t) async {
    await _pump(t);
    expect(find.text('Own Accounts'), findsNothing);
    await t.tap(find.bySemanticsLabel('More services'));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Own Accounts'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the sheet holds every Figma section', (t) async {
    await _pump(t);
    for (final title in [
      'Transfer',
      'Top up',
      'Payments',
      'Hub', // the bottom bar's services button
      'Grow Your Money',
      'Offers & Vouchers',
    ]) {
      expect(find.text(title, skipOffstage: false), findsWidgets, reason: title);
    }
    await t.scrollUntilVisible(find.text('Income vs Expense'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text("Your Expense is 50% of your current month's Income"), findsOneWidget);
    expect(find.text('Top expenses'), findsOneWidget);
    for (final n in ['Groceries', 'Dining', 'Shopping']) {
      expect(find.text(n), findsOneWidget);
    }
    // Short amounts on the chips.
    for (final v in ['৳100k', '৳50k', '৳18k', '৳12.5k', '৳9.5k']) {
      expect(find.text(v), findsOneWidget);
    }
    expect(t.takeException(), isNull);
  });

  testWidgets('the eye hides and shows the balance', (t) async {
    await _pump(t);
    await t.tap(find.bySemanticsLabel('Hide balance').first);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text(pnTaka(970800)), findsNothing);
    expect(_heroAmount, findsNothing);
    await t.tap(find.bySemanticsLabel('Show balance').first);
    await t.pump(const Duration(milliseconds: 300));
    expect(_heroAmount, findsOneWidget);
    expect(find.text(pnTaka(970800)), findsOneWidget); // the card pocket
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
    // The header's fade is one of the search bar's Opacity ancestors.
    final fades = t.widgetList<Opacity>(find.ancestor(of: find.text('Search'), matching: find.byType(Opacity)));
    expect(fades.any((o) => o.opacity == 0), isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('More opens the services panel and wheel, and closes again', (t) async {
    await _pump(t);
    expect(find.text('Own Accounts'), findsNothing);
    await t.tap(find.bySemanticsLabel(RegExp('Hub services')));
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
    await t.tap(find.bySemanticsLabel(RegExp('Hub services')));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Own Accounts'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('dragging the services panel up grows it to full, then More keeps it open', (t) async {
    await _pump(t);
    await t.tap(find.bySemanticsLabel(RegExp('Hub services')));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final grid = t.getTopLeft(find.text('Own Accounts'));
    final arc = t.getCenter(find.bySemanticsLabel(RegExp('Hub services')));
    // Past halfway, the panel springs the rest of the way to full.
    await t.drag(find.text('History'), const Offset(0, -200));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(t.getTopLeft(find.text('Own Accounts')).dy, lessThan(grid.dy - 200));
    // The bar at the bottom does not move.
    expect(t.getCenter(find.bySemanticsLabel(RegExp('Hub services'))), arc);
    // A second tap on More leaves the panel open.
    await t.tap(find.bySemanticsLabel(RegExp('Hub services')));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Own Accounts'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('the Home cards and Search still open the panel after a visit to Scan', (t) async {
    await _pump(t, version: FrostHomeVersion.v1);
    Future<void> settle() async {
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    await t.tap(find.bySemanticsLabel('Scan and pay'));
    await settle();
    // Scan opens straight into the scanner; close it to get the bar back.
    await t.tap(find.bySemanticsLabel('Close scanner'));
    await settle();
    await t.tap(find.bySemanticsLabel('Home'));
    await settle();
    expect(find.text('Own Accounts'), findsNothing);
    await t.tap(find.text('Fund\nTransfer'));
    await settle();
    expect(find.text('Own Accounts'), findsOneWidget);
    // The header Search still opens with the keyboard up after the panel was used.
    await t.tap(find.bySemanticsLabel('Home'));
    await settle();
    expect(t.testTextInput.isVisible, isFalse);
    await t.tap(find.text('Search'));
    await settle();
    expect(t.testTextInput.isVisible, isTrue);
    expect(t.takeException(), isNull);
  });
}
