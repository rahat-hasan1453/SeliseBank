import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/beneficiary/frost_bene_data.dart';
import 'package:prime_now/features/beneficiary/frost_bene_page.dart';
import 'package:prime_now/features/home/home_frost.dart';
import 'package:prime_now/features/topup/frost/frost_recharge_page.dart';

Future<void> _wait(WidgetTester t, [int ms = 500]) async {
  await t.pump();
  await t.pump(Duration(milliseconds: ms));
}

Future<void> _tap(WidgetTester t, String label) async {
  final f = find.bySemanticsLabel(RegExp('^${RegExp.escape(label)}'));
  await t.tap(f.evaluate().isNotEmpty ? f.last : find.text(label).last, warnIfMissed: false);
  await _wait(t);
}

Future<void> _pump(WidgetTester t, Widget home) async {
  t.view.physicalSize = const Size(402, 874);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  addTearDown(frostBenes.reset);
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: home));
  await _wait(t);
}

Future<void> _search(WidgetTester t, String s) async {
  await t.enterText(find.byType(TextField).first, s);
  await _wait(t);
}

/// Amount, Review, the code, Done.
Future<void> _pay(WidgetTester t) async {
  await t.enterText(find.byType(TextField).last, '100');
  await _wait(t);
  await _tap(t, 'Review');
  await _tap(t, 'Confirm & verify');
  for (var i = 0; i < 50; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  final g = await t.startGesture(t.getCenter(find.bySemanticsLabel('Hold to pay').first));
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  await g.up();
  await _wait(t, 800);
  expect(find.textContaining('recharged to'), findsOneWidget);
}

void main() {
  testWidgets('Who: Favourites, My number and Saved numbers replace Recent', (t) async {
    await _pump(t, const FrostRechargePage());
    expect(find.text('Who are you recharging?'), findsOneWidget);
    expect(find.text('FAVOURITES'), findsOneWidget);
    expect(find.text('MY NUMBER'), findsOneWidget);
    expect(find.text('SAVED NUMBERS'), findsOneWidget);
    expect(find.text('RECENT NUMBERS'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Recharge Sonia Khan')), findsOneWidget); // a starred number's face
    expect(find.bySemanticsLabel(RegExp('^Recharge Emily Zhang')), findsNothing); // not starred
    expect(find.text('Emily Zhang'), findsOneWidget); // but saved
  });

  testWidgets('a saved number goes straight to the amount', (t) async {
    await _pump(t, const FrostRechargePage());
    await _tap(t, 'Emily Zhang');
    expect(find.text('Who are you recharging?'), findsNothing);
    await _pay(t);
    expect(find.text('৳100 recharged to Emily Zhang'), findsOneWidget);
  });

  testWidgets('searching a name shows its match', (t) async {
    await _pump(t, const FrostRechargePage());
    await _search(t, 'Sonia');
    expect(find.text('RESULTS'), findsOneWidget);
    expect(find.text('Sonia Khan'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
  });

  testWidgets('a part of a number: the digits hint, no Continue', (t) async {
    await _pump(t, const FrostRechargePage());
    await _search(t, '01855');
    expect(find.text('11 digits, starts with 01 (5/11)'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
  });

  testWidgets('not a Bangladesh number: a warning, no Continue', (t) async {
    await _pump(t, const FrostRechargePage());
    await _search(t, '01212345678');
    expect(find.textContaining('isn’t a Bangladesh mobile number'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
  });

  testWidgets('a new number: operator, save with a nickname, review, verify, saved', (t) async {
    await _pump(t, const FrostRechargePage(start: FrostRechargeStart.newNumber));
    await _search(t, '01812345678');
    expect(find.text('NEW NUMBER'), findsOneWidget);
    expect(find.text('Robi'), findsOneWidget);
    expect(find.text('Found from 018'), findsOneWidget);

    await _tap(t, 'Save number');
    expect(find.text('Save number'), findsWidgets); // the sheet's title
    await _tap(t, 'Save, enter a nickname first'); // required: stays open
    expect(find.text('Pick a name you’ll recognise next time.'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'Office');
    await t.pump();
    await t.tap(find.byType(Switch));
    await _tap(t, 'Save beneficiary');
    expect(find.text('Office ★'), findsOneWidget);

    await _tap(t, 'Continue');
    await t.enterText(find.byType(TextField).last, '100');
    await _wait(t);
    await _tap(t, 'Review');
    expect(find.text('Will be saved as'), findsOneWidget);
    expect(find.text('Office'), findsWidgets);

    await _tap(t, 'Back');
    await _tap(t, 'Back'); // back on Who: the number and the save are kept
    expect(find.text('Office ★'), findsOneWidget);
    await _tap(t, 'Continue');
    await _pay(t);
    expect(find.text('৳100 recharged to Office'), findsOneWidget);
    expect(find.text('Office ★'), findsOneWidget); // Saved as
    final b = frostBenes.find(BeneKind.mobile, '01812345678');
    expect(b?.title, 'Office');
    expect(b?.fav, isTrue);
  });

  testWidgets('a new number, not saved: nothing is saved', (t) async {
    await _pump(t, const FrostRechargePage());
    await _search(t, '01812345678');
    await _tap(t, 'Continue');
    await _pay(t);
    expect(find.text('Saved as'), findsNothing);
    expect(frostBenes.find(BeneKind.mobile, '01812345678'), isNull);
  });

  testWidgets('Beneficiaries has a Mobile tab; Recharge opens on the amount', (t) async {
    await _pump(t, const FrostBenePage(kind: BeneKind.mobile));
    expect(find.text('Mobile'), findsOneWidget);
    expect(find.text('Sonia Khan'), findsOneWidget);
    await _tap(t, 'Sonia Khan');
    expect(find.text('Operator'), findsOneWidget);
    expect(find.text('Robi'), findsOneWidget);
    await _tap(t, 'Recharge');
    await _wait(t, 600);
    expect(find.text('Who are you recharging?'), findsNothing);
    expect(find.text('Amount'), findsWidgets); // the trail's current step
  });

  testWidgets('Done: an unsaved number offers Save number (nickname, then the code)', (t) async {
    await _pump(t, const FrostRechargePage());
    await _search(t, '01812345678');
    await _tap(t, 'Continue');
    await _pay(t);
    expect(find.text('Save number'), findsOneWidget);
    await _tap(t, 'Save number');
    await t.enterText(find.byType(TextField).last, 'Driver');
    await t.pump();
    await _tap(t, 'Save beneficiary');
    for (var i = 0; i < 50; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final g = await t.startGesture(t.getCenter(find.bySemanticsLabel('Hold to save').first));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await g.up();
    await _wait(t, 800);
    expect(frostBenes.find(BeneKind.mobile, '01812345678')?.title, 'Driver');
    expect(find.text('Saved as'), findsOneWidget);
    expect(find.text('Save number'), findsNothing);
    await t.pump(const Duration(seconds: 4)); // the toast goes
  });

  testWidgets('Done: a saved number that isn’t starred offers Add to favourites', (t) async {
    await _pump(t, const FrostRechargePage());
    await _tap(t, 'Emily Zhang');
    await _pay(t);
    expect(find.text('Save number'), findsNothing);
    await _tap(t, 'Add to favourites');
    expect(frostBenes.find(BeneKind.mobile, '01632519907')?.fav, isTrue);
    expect(find.text('Add to favourites'), findsNothing);
    await t.pump(const Duration(seconds: 4)); // the toast goes
  });

  testWidgets('Hub › Recharge: Favourites (starred numbers), See all opens Beneficiaries › Mobile', (t) async {
    t.view.physicalSize = const Size(402, 874) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    addTearDown(frostBenes.reset);
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const HomeFrost()));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.bySemanticsLabel(RegExp('Hub services')));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    for (var n = 0; n < 3; n++) {
      await t.dragFrom(t.getCenter(find.bySemanticsLabel('Services wheel')), const Offset(-80, 0));
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }
    expect(find.text('Scheduled recharges'), findsOneWidget);
    expect(find.text('Recent numbers'), findsNothing);
    expect(find.text('Favourites'), findsWidgets);
    expect(find.text('Minhaz'), findsWidgets); // starred
    await t.tap(find.text('See all').last);
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Beneficiaries'), findsWidgets);
    expect(t.widget<PNFrostSegment>(find.byType(PNFrostSegment)).index, BeneKind.mobile.index);
  });
}
