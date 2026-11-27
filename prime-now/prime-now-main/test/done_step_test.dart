import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/transfer/done_step.dart';
import 'package:prime_now/features/transfer/transfer_data.dart';
import 'package:prime_now/features/transfer/transfer_flow.dart';
import 'package:prime_now/brand/brand_config.dart';

/// A sent transfer to a new BRAC Bank account (other bank).
TransferFlow _newAccount({TransferSpeed? speed}) {
  final f = TransferFlow()
    ..enterAccount('1501009988223', source: ToSource.typed)
    ..pickBank('BRAC Bank')
    ..candidateName = 'MD. RAFIQUL HASAN'
    ..confirmName()
    ..setAmount(1000);
  if (speed != null) {
    f
      ..edit(TransferStep.speed)
      ..setSpeed(speed);
  }
  return f
    ..setNote('Rent')
    ..markSent(now: _at, random: Random(1));
}

final _at = DateTime(2026, 10, 11, 18, 48);

/// A sent transfer to Rafi, a Prime Bank favourite (same bank).
TransferFlow _favourite() => TransferFlow(to: mockFavorites.first)
  ..setAmount(500)
  ..setNote('')
  ..markSent(now: _at, random: Random(1));

Future<List<bool>> _pump(WidgetTester t, TransferFlow f, {required bool canSave}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  final saves = <bool>[];
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Scaffold(
        body: DoneStep(flow: f, canSave: canSave, onSave: saves.add, onDone: () {}),
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 1200));
  return saves;
}

Finder _control(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _actions() => find.byWidgetPredicate(
  (w) =>
      w is PNPressable &&
      [
        'Share',
        'Add to favorites',
        'In favorites',
        'Schedule',
        'Send again',
        'Save to favorites',
      ].contains(w.semanticLabel),
);

void main() {
  test('transaction ID: FT, year, day of year, five characters', () {
    expect(transactionId(DateTime(2026, 10, 8), Random(3)), matches(RegExp(r'^FT26281[A-Z0-9]{5}$')));
    expect(receiptDateTime(_at), '11 Oct 2026, 6:48 PM');
    expect(receiptDateTime(DateTime(2026, 1, 2, 0, 5)), '2 Jan 2026, 12:05 AM');
  });

  testWidgets('same bank to a favourite: amount, From → To with full accounts, no Fee, no Notes row', (t) async {
    await _pump(t, _favourite(), canSave: false);
    expect(find.text('Transfer successful'), findsOneWidget);
    expect(find.text('৳500'), findsOneWidget);
    expect(find.text('Arrived just now'), findsOneWidget);
    expect(find.text('${Brand.app} Transaction Account'), findsOneWidget);
    expect(find.text('Mariah Khatun · 2901 2230 9621'), findsOneWidget);
    expect(find.text('Rafi Hasan'), findsOneWidget);
    expect(find.text('${Brand.bank} · 2901 2230 0044 10'), findsOneWidget);
    expect(find.text('Fee'), findsNothing);
    expect(find.text('Notes'), findsNothing); // no note
    expect(find.text('11 Oct 2026, 6:48 PM'), findsOneWidget);
    // The three actions only; already a favourite.
    expect(_actions(), findsNWidgets(3));
    expect(_control('In favorites'), findsOneWidget);
    await t.tap(_control('In favorites'));
    await t.pump();
    expect(find.text('Already in favorites'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('other bank (NPSB): status says so; note shown; Add to favorites toggles', (t) async {
    final saves = await _pump(t, _newAccount(), canSave: true);
    expect(find.text('৳1,000'), findsOneWidget);
    expect(find.text('Arrived just now · NPSB'), findsOneWidget);
    expect(find.text('MD. RAFIQUL HASAN'), findsOneWidget);
    expect(find.text('BRAC Bank · 1501 0099 8822 3'), findsOneWidget);
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Rent'), findsOneWidget);
    expect(find.text('Fee'), findsNothing);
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
    await t.enterText(find.byType(TextField).last, 'Rafiqul Hasan');
    await t.pump();
    // The name, then their mobile number (a bank account: typed, 11 digits).
    await t.tap(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Next').last);
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.enterText(find.byType(TextField).last, '01712345678');
    await t.pump();
    await t.tap(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Create Benny').last);
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pump(const Duration(seconds: 3)); // the "Saved to" toast
    await t.pump();
    expect(_control('In favorites'), findsOneWidget);
    await t.tap(_control('In favorites')); // reversible
    await t.pump();
    expect(saves, [true, false]);
  });

  testWidgets('BEFTN: arrives next working day', (t) async {
    await _pump(t, _newAccount(speed: TransferSpeed.nextDay), canSave: true);
    expect(find.text('Arrives next working day · BEFTN'), findsOneWidget);
  });

  testWidgets('tapping the transaction ID copies it', (t) async {
    final f = _favourite();
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    await _pump(t, f, canSave: false);
    await t.tap(_control('Copy transaction ID ${f.reference}'));
    await t.pump(const Duration(milliseconds: 300));
    expect(copied, f.reference);
    expect(find.text('Transaction ID copied'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });
}
