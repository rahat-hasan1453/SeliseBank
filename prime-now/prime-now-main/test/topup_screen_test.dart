import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/topup/topup_data.dart';
import 'package:prime_now/features/topup/topup_screen.dart';
import 'package:prime_now/features/transfer/transfer_keypad.dart';
import 'package:prime_now/brand/brand_config.dart';

Future<void> _pump(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: TopUpScreen(
        memory: {},
        directory: const MockTopUpDirectory(delay: Duration(milliseconds: 100)),
      ),
    ),
  );
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _all(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _control(String label) => _all(label).last;
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label)).first;

Future<void> _type(WidgetTester t, String text) async {
  await t.showKeyboard(find.byType(TextField).last);
  t.testTextInput.updateEditingValue(TextEditingValue(text: text));
  await _settle(t);
}

void main() {
  testWidgets('Q1: You first, recent with operator; phone contacts open from the field', (t) async {
    await _pump(t);
    expect(find.text('Who are you topping up?'), findsOneWidget);
    expect(_all('You, your own'), findsOneWidget); // my number, labelled You
    expect(find.text('01911 334455 · Prepaid'), findsOneWidget);
    expect(find.text('Allow contacts'), findsNothing); // no longer a section on the page
    await t.tap(_control('Phone contacts'));
    await _settle(t);
    expect(find.text('Phone contacts'), findsWidgets); // the sheet
    expect(find.text('Abir Hossain'), findsOneWidget);
  });

  testWidgets('typing: a counter, then the detected number card; bad prefix says so', (t) async {
    await _pump(t);
    await _type(t, '01845223');
    expect(find.text('8/11 digits'), findsOneWidget);
    await _type(t, '+880 1845 223190');
    expect(_startsWith('Top up this number 01845 223190, Robi'), findsOneWidget);
    await _type(t, '01245223190');
    expect(find.text('That doesn’t look like a Bangladeshi mobile number.'), findsOneWidget);
  });

  testWidgets('new number: prepaid or postpaid, operator change, amount tiles, review', (t) async {
    await _pump(t);
    await _type(t, '01712345678');
    await t.tap(_startsWith('Top up this number'));
    await _settle(t);
    expect(find.text('Prepaid or postpaid?'), findsOneWidget);
    expect(_startsWith('Skitto'), findsOneWidget); // GP
    // The To card opens "Which operator?"
    await t.tap(_startsWith('To:'));
    await _settle(t);
    expect(find.text('Which operator?'), findsOneWidget);
    await t.tap(_control('Robi'));
    await t.pump();
    await t.tap(_control('Done'));
    await _settle(t);
    expect(_all('Skitto, GP digital SIM'), findsNothing);
    await t.tap(_startsWith('Prepaid'));
    await _settle(t);
    expect(find.text('What do you want to add?'), findsOneWidget);
    expect(find.text('৳20 to ৳1,000'), findsOneWidget);
    expect(find.text('Popular'), findsOneWidget);
    await t.tap(_startsWith('৳100'));
    await t.pump();
    await t.tap(find.widgetWithText(PNButton, 'Continue'));
    await _settle(t);
    expect(find.text('Ready to top up'), findsOneWidget);
    expect(find.text('Total · no fee'), findsOneWidget);
    expect(find.byType(SlideToSend), findsOneWidget);
  });

  testWidgets('My number: Internet packs filter by validity; a pack goes to review', (t) async {
    await _pump(t);
    await t.tap(_control('You, your own'));
    await _settle(t);
    expect(find.text('Last'), findsOneWidget); // ৳200 last time
    await t.tap(_startsWith('Internet'));
    await _settle(t);
    expect(find.text('10 GB'), findsOneWidget);
    expect(find.text('Best value'), findsOneWidget);
    await t.tap(_control('30 days'));
    await t.pump();
    expect(find.text('1 GB'), findsNothing);
    await t.tap(_startsWith('10 GB'));
    await _settle(t);
    expect(find.text('Ready to top up'), findsOneWidget);
    expect(find.text('10 GB · 30 days · ৳298'), findsOneWidget);
    // Paid: the price is the figure, the pack a details row; your own number is a favourite already.
    final knob = find.descendant(of: find.byType(SlideToSend), matching: find.byType(GestureDetector)).first;
    await t.drag(knob, const Offset(400, 0));
    await _settle(t);
    expect(find.textContaining('to send ৳'), findsOneWidget); // PIN wording: unchanged for Top Up
    for (final d in '1234'.split('')) {
      await t.tap(_control(d));
      await t.pump();
    }
    await _settle(t);
    expect(find.text('Top-up successful'), findsOneWidget);
    expect(find.text('৳298'), findsOneWidget);
    expect(find.text('Internet pack'), findsOneWidget);
    expect(find.text('10 GB · 30 days'), findsOneWidget);
    expect(find.text('10 GB added'), findsNothing);
    expect(_all('In favorites'), findsOneWidget);
    await t.tap(_control('In favorites'));
    await t.pump();
    expect(find.text('Already in favorites'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('postpaid: pack tabs dimmed with a note', (t) async {
    await _pump(t);
    await t.tap(_startsWith('Nasrin Sultana'));
    await _settle(t);
    expect(find.text('Packs are for prepaid numbers only'), findsOneWidget);
    expect(_all('Internet, unavailable'), findsOneWidget);
  });

  testWidgets('pay: slide, PIN, then Transfer’s success layout with Share, Add to favorites and Schedule', (t) async {
    await _pump(t);
    await _type(t, '01845223190');
    await t.tap(_startsWith('Top up this number'));
    await _settle(t);
    await t.tap(_startsWith('Prepaid'));
    await _settle(t);
    await t.tap(_startsWith('৳50'));
    await t.pump();
    await t.tap(find.widgetWithText(PNButton, 'Continue'));
    await _settle(t);
    final knob = find.descendant(of: find.byType(SlideToSend), matching: find.byType(GestureDetector)).first;
    await t.drag(knob, const Offset(400, 0));
    await _settle(t);
    for (final d in '1234'.split('')) {
      await t.tap(_control(d));
      await t.pump();
    }
    await _settle(t);
    expect(find.text('Top-up successful'), findsOneWidget);
    expect(find.text('৳50'), findsOneWidget);
    expect(find.text('Added just now'), findsOneWidget);
    expect(find.text('${Brand.app} Transaction Account'), findsOneWidget);
    expect(find.text('01845 223190'), findsOneWidget); // no name: the number is the title
    expect(find.text('Robi · Prepaid · 01845 223190'), findsOneWidget);
    expect(find.text('Transaction ID'), findsOneWidget);
    expect(find.text('Date & time'), findsOneWidget);
    for (final gone in ['৳50 added', 'Number', 'Operator', 'Amount', 'Paid', 'Reference']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    for (final gone in ['Save to favorites', 'Top up again', 'Share receipt']) {
      expect(_all(gone), findsNothing, reason: gone);
    }
    expect(_all('Share'), findsOneWidget);
    // Add to favorites saves the number; a second tap takes it back.
    await t.tap(_control('Add to favorites'));
    // Nobody's in My Bennys has it: whose is it? Someone new, then it's a favourite.
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Who does it belong to?'), findsOneWidget);
    await t.tap(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Someone new, create a Benny'));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.enterText(find.byType(TextField).last, 'Robi friend');
    await t.pump();
    // The name, then their mobile number (filled in from the top-up number).
    await t.tap(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Next').last);
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.tap(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Create Benny').last);
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pump(const Duration(seconds: 3)); // the "Saved to" toast
    await t.pump();
    expect(_all('In favorites'), findsOneWidget);
    await t.tap(_control('In favorites'));
    await t.pump();
    expect(_all('Add to favorites'), findsOneWidget);
    // Only transfers and bills can be scheduled.
    expect(_all('Schedule'), findsNothing);
  });
}
