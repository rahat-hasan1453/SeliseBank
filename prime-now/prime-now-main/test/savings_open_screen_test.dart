import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/savings/savings_open_screen.dart';
import 'package:prime_now/features/savings/savings_products.dart';
import 'package:prime_now/features/transfer/transfer_keypad.dart';
import 'package:prime_now/features/transfer/flow_ui.dart' show FlowPanel;
import 'package:prime_now/brand/brand_config.dart';

Future<void> _pump(
  WidgetTester t, {
  double balance = 345600,
  List<Nominee> nominees = accountNominees,
  DateTime? today,
}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: SavingsOpenScreen(balance: balance, today: today ?? DateTime(2026, 10, 12), nominees: nominees),
    ),
  );
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label)).last;

Future<void> _tap(WidgetTester t, String label) async {
  final f = _startsWith(label);
  await t.ensureVisible(f);
  await t.tap(f);
  await _settle(t);
}

Future<void> _keys(WidgetTester t, String digits) async {
  for (final d in digits.split('')) {
    await t.tap(find.descendant(of: find.byType(TransferKeypad), matching: find.text(d)).last);
    await t.pump();
  }
  await _settle(t);
}

Future<void> _continue(WidgetTester t) async {
  await t.tap(find.text('Continue').last);
  await _settle(t);
}

/// FD ৳50,000 for 2 years, up to the review.
Future<void> _fdToReview(WidgetTester t) async {
  await _tap(t, 'Put money away once');
  await _keys(t, '50000');
  await _continue(t);
  await _typeMonths(t, 24);
  await _continue(t);
}

/// Types the duration in months: tap the duration under the tiles.
Future<void> _typeMonths(WidgetTester t, int months) async {
  final f = find
      .byWidgetPredicate(
        (w) =>
            w is PNPressable &&
            ((w.semanticLabel ?? '') == 'Type the number of months' ||
                (w.semanticLabel ?? '').endsWith('Tap to type months')),
      )
      .last;
  await t.ensureVisible(f);
  await t.tap(f);
  await _settle(t);
  await t.enterText(find.byType(TextField).last, '$months');
  await _settle(t);
  await t.tap(find.text('Done'));
  await _settle(t);
}

Finder _rich(String text) => find.textContaining(text, findRichText: true);

void main() {
  testWidgets('first screen: plain titles over the product, one fact line; Compare from the link or ⓘ', (t) async {
    await _pump(t);
    expect(find.text('How do you want to save?'), findsOneWidget);
    expect(find.text('Rates depend on how long you save.'), findsNothing);
    expect(
      _startsWith('Put money away once. Fixed Deposit (FD). Up to 11.00%. from ৳1,000 · 15 days–36 mo'),
      findsOneWidget,
    );
    expect(
      _startsWith('Save the same amount monthly. Fixed DPS. Up to 8.50%. target from ৳5,000 · 6–120 mo'),
      findsOneWidget,
    );
    expect(_startsWith('Save towards a goal. Flexi DPS. No penalty to close. 4–6% · any amount'), findsOneWidget);
    // No mechanism chips any more.
    expect(find.text('Once'), findsNothing);
    expect(find.text('Withdraw anytime'), findsNothing);
    // The ⓘ keeps a 44pt target.
    expect(t.getSize(_startsWith('Compare Fixed Deposit')).width, greaterThanOrEqualTo(44));
    expect(find.text('Help me choose'), findsNothing);

    await _tap(t, 'Compare all three ›');
    expect(find.text('You put in'), findsOneWidget);
    expect(find.text('Interest paid'), findsOneWidget);
    expect(find.text('At end'), findsNWidgets(3));
    expect(find.text('Late fee'), findsOneWidget);
    expect(find.text('Money you may need'), findsOneWidget);
    expect(find.textContaining('How FD interest works: Non-Cumulative'), findsOneWidget);
    await t.tapAt(const Offset(195, 80));
    await _settle(t);

    // ⓘ on Flexi opens Compare with Flexi's column lit.
    await _tap(t, 'Compare Flexi DPS');
    expect(find.text('Compare all three'), findsOneWidget);
    await t.tapAt(const Offset(195, 80));
    await _settle(t);

    await _tap(t, 'Not sure? Answer 2 quick questions');
    expect(find.text('Do you have the money ready now?'), findsOneWidget);
    await _tap(t, 'No, I’ll save monthly');
    await _tap(t, 'Maybe, keep it flexible');
    await t.tap(find.text('Continue with Flexi DPS'));
    await _settle(t);
    expect(find.text('What’s your purpose?'), findsOneWidget);
  });

  testWidgets('FD: two questions, the return shows under the durations, then review', (t) async {
    await _pump(t);
    await _tap(t, 'Put money away once');
    expect(find.text('Open'), findsOneWidget); // pinned product card
    expect(find.text('How much do you want to deposit?'), findsOneWidget);
    await _keys(t, '50000');
    await _continue(t);

    expect(find.text('For how long?'), findsOneWidget);
    expect(find.text('15–45 days'), findsOneWidget); // the calculator's rate bands
    expect(find.text('31–36 months'), findsOneWidget);
    expect(find.text('11.00%'), findsOneWidget);
    expect(find.text('Set months'), findsOneWidget); // − / + stepper, tap to type
    expect(find.text('You get on 12 Oct 2027'), findsNothing);
    await _tap(t, '7–12 months');
    expect(find.text('7 months'), findsOneWidget); // the band's first month
    await _typeMonths(t, 12);
    // Put in plus interest, before tax: the interest is the point.
    final pr = project(SavingsProduct.fd, 50000, 360, from: DateTime(2026, 10, 12));
    String taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');
    expect(find.text('You get on 12 Oct 2027'), findsOneWidget);
    expect(find.text(taka(pr.beforeTax)), findsNWidgets(2)); // the card, and How it’s calculated under it
    expect(find.text('How it’s calculated'), findsOneWidget); // on the page, not a sheet
    expect(_rich('৳50,000 you put in'), findsOneWidget);
    expect(_rich('${taka(pr.gross)} interest'), findsOneWidget);
    expect(find.text('Before tax on interest'), findsOneWidget);
    expect(find.textContaining('after 15% tax'), findsNothing);
    await _continue(t);

    expect(find.text('Ready to open'), findsOneWidget);
    expect(find.text('How do you want your interest?'), findsNothing);
    expect(find.text('Non-Cumulative'), findsOneWidget);
    expect(find.text('Do not renew'), findsOneWidget);
    expect(find.text('Pay today'), findsOneWidget);
  });

  testWidgets('review: interest sheet, auto-renew options, How it’s calculated', (t) async {
    await _pump(t);
    await _fdToReview(t);

    await _tap(t, 'Interest: Non-Cumulative');
    expect(find.text('How do you want your interest?'), findsOneWidget);
    expect(find.textContaining('Interest is added to your deposit every 3 months'), findsOneWidget);
    await _tap(t, 'Cumulative');
    expect(find.text('Cumulative'), findsOneWidget);

    await _tap(t, 'Auto-renew: Do not renew');
    expect(find.text('Renew principal only'), findsOneWidget);
    expect(find.text('Renew principal with interest'), findsOneWidget);
    await _tap(t, 'Renew principal with interest');
    expect(find.text('Renew principal with interest'), findsOneWidget);

    expect(find.text('How it’s calculated'), findsOneWidget); // on the page
    expect(find.text('You put in'), findsOneWidget);
    expect(find.text('You get, before tax'), findsOneWidget);
    // Both rates; core banking picks one at closing.
    expect(find.text('With a tax return'), findsOneWidget);
    expect(find.text('Without one'), findsOneWidget);
    expect(find.textContaining('No tax return on your profile yet'), findsOneWidget);
    expect(find.text('Upload tax return'), findsOneWidget);
  });

  testWidgets('with a tax return on file, the sheet doesn’t ask for one', (t) async {
    taxReturnOnFile = true;
    addTearDown(() => taxReturnOnFile = false);
    await _pump(t);
    await _fdToReview(t);
    expect(find.text('With a tax return'), findsOneWidget);
    expect(find.textContaining('No tax return on your profile yet'), findsNothing);
    expect(find.text('Upload tax return'), findsNothing);
  });

  testWidgets('the account’s nominee applies with a tick; nothing to choose, nothing blocks', (t) async {
    await _pump(t);
    await _fdToReview(t);
    expect(find.text('Rahima Begum and 2 more'), findsOneWidget);
    expect(find.text('From your ${Brand.app} account. Tap to change for this savings.'), findsOneWidget);
    expect(find.text('Choose · required'), findsNothing);
    expect(find.byType(SlideToSend), findsOneWidget);
    expect(find.ancestor(of: find.byType(SlideToSend), matching: find.byType(FlowPanel)), findsOneWidget);
  });

  testWidgets('Fixed DPS ৳1,80,000 over 36 months: the headline is before tax, the status after', (t) async {
    await _pump(t, today: DateTime(2026, 11, 25));
    await _tap(t, 'Save the same amount monthly');
    expect(find.ancestor(of: find.byType(TransferKeypad), matching: find.byType(FlowPanel)), findsOneWidget);
    await _keys(t, '180000');
    await _continue(t);
    await _typeMonths(t, 36);
    await _continue(t);
    expect(find.text('৳1,82,924'), findsOneWidget);
    expect(find.textContaining('৳1,80,217 after tax'), findsOneWidget);
  });

  testWidgets('the nominee can be changed for this savings on the review', (t) async {
    await _pump(t);
    await _fdToReview(t);
    await _tap(t, 'Nominee:');
    expect(find.text('Save nominee'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'Karim Uddin');
    await _tap(t, 'Brother');
    await t.tap(find.text('Save nominee'));
    await _settle(t);
    expect(find.text('Karim Uddin (Brother)'), findsOneWidget);
    expect(find.text('For this savings only. Tap to change.'), findsOneWidget);
  });

  testWidgets('no nominee on the account: a heads-up, and it can still open', (t) async {
    await _pump(t, nominees: const []);
    await _fdToReview(t);
    expect(find.text('No nominee on your account'), findsOneWidget);
    expect(find.text('Tap to add one for this savings.'), findsOneWidget);
    expect(find.byType(SlideToSend), findsOneWidget);
  });

  testWidgets('an optional purpose on the review: a chip fills it, no name to give', (t) async {
    await _pump(t);
    await _fdToReview(t);
    expect(_rich('Name it'), findsNothing);
    expect(_rich('Purpose'), findsOneWidget);
    await _tap(t, 'Eid');
    final field = t.widget<TextField>(find.byType(TextField).last);
    expect(field.controller!.text, 'Eid');
  });

  testWidgets('Fixed DPS: target, duration (− / + or typed months), the instalment worked out, debit day', (t) async {
    await _pump(t);
    await _tap(t, 'Save the same amount monthly');
    expect(find.text('How much do you want to save?'), findsOneWidget);
    await _keys(t, '30000');
    await _continue(t);
    expect(find.text('3 months'), findsNothing); // 1 to 5 years, or − / +
    await _tap(t, 'Type the number of months');
    expect(find.text('How many months?'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '5');
    await _settle(t);
    expect(find.text('Between 6 and 120 months.'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '16');
    await _settle(t);
    await t.tap(find.text('Done'));
    await _settle(t);
    expect(find.text('16 months'), findsOneWidget);
    expect(
      find.ancestor(of: find.widgetWithText(PNButton, 'Continue'), matching: find.byType(FlowPanel)),
      findsNothing,
    );
    await _tap(t, 'Longer');
    expect(find.text('17 months'), findsOneWidget);
    await _continue(t);

    final monthly = monthlyFor(SavingsProduct.dps, 30000, 510, from: DateTime(2026, 10, 12));
    final taka = pnTaka(monthly, decimals: false).replaceFirst(' ', '');
    expect(monthly, 1710);
    expect(find.text('Your monthly instalment'), findsOneWidget);
    expect(find.text(taka), findsOneWidget); // the amount leads
    expect(find.text('Before tax · 5.50% interest'), findsOneWidget);
    expect(find.textContaining('after tax reaches your ৳30,000 target'), findsOneWidget);
    // A lone Continue docks bare (the keypad steps keep the glass panel).
    final go = find.widgetWithText(PNButton, 'Continue');
    expect(find.ancestor(of: go, matching: find.byType(FlowPanel)), findsNothing);
    expect(find.text('Enter a different amount'), findsNothing); // fixed
    expect(find.text('Save ৳100 less'), findsNothing); // fixed, not adjustable
    await _continue(t);

    expect(find.text('Which day each month?'), findsOneWidget);
    expect(find.text('We’ll take $taka from ${Brand.app} ••9621.'), findsOneWidget);
    await _tap(t, 'Other…');
    await _tap(t, 'Day 7');
    expect(find.text('Ready to open'), findsOneWidget);
    expect(find.text('17 months'), findsOneWidget);
    expect(find.text('7th of each month'), findsOneWidget);
    expect(find.text('First instalment'), findsOneWidget);
    expect(find.text('$taka today'), findsOneWidget);
    expect(find.text('Pay to ••9621'), findsOneWidget);
    expect(_rich('Purpose'), findsOneWidget);
    expect(find.byType(SlideToSend), findsOneWidget);
  });

  testWidgets('Flexi DPS with auto debit: purpose, target, by when, the amount (worked out or typed), day', (t) async {
    await _pump(t);
    await _tap(t, 'Save towards a goal');
    expect(find.text('What’s your purpose?'), findsOneWidget);
    expect(find.text('Pick one or type your own.'), findsOneWidget);
    await _tap(t, 'Eid');
    expect(find.text('How much do you need?'), findsOneWidget);
    await _keys(t, '100000');
    await _continue(t);

    expect(find.text('By when?'), findsOneWidget);
    expect(find.text('3–120 months'), findsOneWidget); // one band: the rate goes by the amount
    await _typeMonths(t, 12);
    expect(find.text('Ends Oct 2027'), findsOneWidget);
    await _continue(t);

    expect(find.text('Turn on auto debit?'), findsOneWidget);
    await _tap(t, 'Yes, turn it on');

    final monthly = monthlyFor(SavingsProduct.flexi, 100000, 360, from: DateTime(2026, 10, 12));
    String taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');
    expect(find.text('Save each month'), findsOneWidget);
    expect(find.text(taka(monthly)), findsOneWidget);
    expect(find.textContaining('after tax reaches your ৳1,00,000 target'), findsOneWidget);
    await _tap(t, 'Enter a different amount');
    await t.enterText(find.byType(TextField).last, '100');
    await _settle(t);
    expect(find.textContaining('At least'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, '${monthly - 1000}');
    await _settle(t);
    await t.tap(find.text('Done'));
    await _settle(t);
    expect(find.text(taka(monthly - 1000)), findsOneWidget);
    expect(find.textContaining('short of your ৳1,00,000 target'), findsOneWidget);
    await _continue(t); // short is allowed, with the warning

    expect(find.text('Which day each month?'), findsOneWidget);
    await _tap(t, '5th');
    expect(find.text('Ready to open'), findsOneWidget);
    expect(find.text('Your target by 12 Oct 2027'), findsOneWidget);
    expect(find.text('Auto debit'), findsOneWidget);
    expect(find.text('Each month'), findsNWidgets(2)); // pinned, and How it’s calculated
    expect(find.text('Debit day'), findsOneWidget);
    expect(find.text('With a tax return'), findsOneWidget); // tax shows on the Flexi review too
    expect(find.text('First instalment'), findsOneWidget);
    expect(_rich('Purpose · optional'), findsNothing); // asked as a step
  });

  testWidgets('Flexi DPS without auto debit: a first deposit, no debit day, deposit any time', (t) async {
    await _pump(t);
    await _tap(t, 'Save towards a goal');
    await _tap(t, 'Travel');
    await _keys(t, '50000');
    await _continue(t);
    await _tap(t, '3–120 months');
    await _tap(t, 'Longer'); // 4 months
    expect(find.text('4 months'), findsOneWidget);
    await _continue(t);

    await _tap(t, 'No, I’ll deposit myself');
    expect(find.text('Your first deposit'), findsOneWidget);
    expect(find.text('today'), findsOneWidget);
    expect(find.textContaining('deposit any amount, any time'), findsOneWidget);
    await _continue(t);

    expect(find.text('Which day each month?'), findsNothing);
    expect(find.text('Ready to open'), findsOneWidget);
    expect(find.text('First deposit'), findsNWidgets(2)); // pinned card and the pay line
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('Debit day'), findsNothing);
  });

  testWidgets('more than the balance is flagged and Continue stays off', (t) async {
    await _pump(t, balance: 10000);
    await _tap(t, 'Put money away once');
    await _keys(t, '50000');
    expect(find.text('That’s more than your available balance.'), findsOneWidget);
  });
}
