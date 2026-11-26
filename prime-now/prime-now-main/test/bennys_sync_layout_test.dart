import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/bills/bill_data.dart';
import 'package:prime_now/features/bills/bill_pay_screen.dart';
import 'package:prime_now/features/contacts/benny_book.dart';
import 'package:prime_now/features/contacts/contacts_data.dart';
import 'package:prime_now/features/topup/topup_screen.dart';
import 'package:prime_now/features/transfer/transfer_screen.dart';

/// The Bennys sync screens at the narrowest phone (320pt) and the largest
/// text: the first screens, the New pages, All Bennys and Pick how, with no
/// overflow anywhere.

final _today = DateTime(2026, 10, 8);

Future<void> _settle(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _circle(String label) => find.byWidgetPredicate((w) => w is PNPrimaryCircle && w.label == label);
Finder _all(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));

Future<void> _host(WidgetTester t, Widget w, {required Size size, required double text}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 47, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: PNTheme.dark(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)),
        child: child!,
      ),
      home: w,
    ),
  );
  await _settle(t);
}

/// Closes the sheet on top, if any.
Future<void> _closeSheet(WidgetTester t) async {
  final nav = t.state<NavigatorState>(find.byType(Navigator).last);
  if (nav.canPop()) nav.pop();
  await _settle(t);
}

void main() {
  setUp(() {
    bennyBook.demo = BennysDemo.normal;
    bennyBook.contacts
      ..clear()
      ..addAll(devContacts());
  });

  for (final (name, size, text) in [
    ('the narrowest phone', const Size(320, 568), 1.0),
    ('the largest text', const Size(390, 844), 2.0),
  ]) {
    group('at $name', () {
      testWidgets('Transfer: first screen, All Bennys, Pick how, the New page', (t) async {
        await _host(t, const TransferScreen(), size: size, text: text);
        expect(t.takeException(), isNull, reason: 'first screen');
        await t.tap(_startsWith('All Bennys with a bank or wallet').first);
        await _settle(t);
        expect(t.takeException(), isNull, reason: 'All Bennys');
        await _closeSheet(t);
        await t.tap(_all('Farhan').first); // several accounts
        await _settle(t);
        expect(find.text('Pick how'), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'Pick how');
        await _closeSheet(t);
        await t.tap(_circle('New transfer'));
        await _settle(t);
        expect(find.text('New transfer'), findsWidgets);
        expect(t.takeException(), isNull, reason: 'New page');
      });

      testWidgets('Top Up: first screen and the New page', (t) async {
        await _host(t, const TopUpScreen(), size: size, text: text);
        expect(t.takeException(), isNull, reason: 'first screen');
        await t.tap(_circle('New number'));
        await _settle(t);
        expect(t.takeException(), isNull, reason: 'New page');
      });

      testWidgets('Pay Bill: Favorites with card pills, Saved bills, the grid', (t) async {
        await _host(
          t,
          BillPayScreen(directory: MockBillDirectory(today: _today), today: _today),
          size: size,
          text: text,
        );
        expect(t.takeException(), isNull, reason: 'first screen');
        await t.tap(_all('Deepto').first); // two cards
        await _settle(t);
        expect(find.text('Pick a card'), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'Pick a card');
      });
    });
  }
}
