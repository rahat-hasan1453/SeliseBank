import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/widgets/home_tiles.dart' show HomeGrid;
import 'package:prime_now/features/loan/loan_data.dart';
import 'package:prime_now/features/loan/loan_detail_screen.dart';
import 'package:prime_now/features/loan/loan_screen.dart';
import 'package:prime_now/features/loan/loan_widget.dart';
import 'package:prime_now/features/transfer/transfer_keypad.dart' show SlideToSend;

final _today = DateTime(2026, 12, 5, 10, 30);

LoanBook _book([LoanDemo d = LoanDemo.normal]) => LoanBook(clock: () => _today, demo: d);

Future<void> _settle(WidgetTester t, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _pressable(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label)).last;

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.tap(f);
  await _settle(t);
}

Future<void> _pumpScreen(WidgetTester t, Widget child) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: child));
  await _settle(t);
}

Future<List<String?>> _pumpWidget(WidgetTester t, TileSize size, LoanBook b) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  const row = 390.0 - 2 * PNSpace.edge;
  final opened = <String?>[];
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: HomeGrid.width(size, row),
            height: HomeGrid.height(size, row) - HomeGrid.labelHeight,
            child: LoanWidget(size: size, book: b, open: ([a]) => opened.add(a)),
          ),
        ),
      ),
    ),
  );
  await t.pump();
  return opened;
}

void main() {
  group('data', () {
    test('cost = amount × 15% × 30 / 365, to the paisa', () {
      expect(lendingCost(1500), 18.49);
      expect(lendingCost(2000), 24.66);
      expect(lendingCost(3000), 36.99);
      expect(lendingCost(2500), 30.82);
      expect(LoanConfig.annualRate, .15);
      expect(LoanConfig.termDays, 30);
    });

    test('Hishabee: ৳75,800 limit, ৳7,500 used, ৳68,300 available; 3 active, 5 repaid', () {
      final b = _book();
      expect(b.used(hishabee), 7500);
      expect(b.available(hishabee), 68300);
      expect(b.owed, 7500);
      expect(b.active.map((l) => l.invoice.no), ['RZB007', 'RZB008', 'invoice-pl-004']);
      expect(b.repaid, hasLength(5));
      expect(b.repaid.every((l) => l.repaidOn == l.due), isTrue); // on time
      final rzb007 = b.active.first;
      expect(rzb007.repay, closeTo(2024.66, 1e-9));
      expect(loanDate(rzb007.due), '7 Dec');
      expect(rzb007.chip(_today), 'Due in 2 days');
      expect(b.active[1].chip(_today), 'Active');
      expect(takaExact(b.active[1].repay), '৳3,036.99');
      expect(b.ready.map((i) => i.no), ['invoice-pl-002', 'invoice-pl-001', 'invoice-pl-003', 'RZB006']);
      expect(b.fits(b.invoice('RZB001')!), isFalse); // ৳80,000: over the limit
      expect(wegrow.live, isFalse);
      expect(b.eligible, [hishabee]);
    });

    test('each demo state: the card the widget shows, and the shortfall', () {
      expect(_book().card, LoanCard.standard); // the balance covers RZB007
      final short = _book(LoanDemo.dueSoonShort);
      expect(short.card, LoanCard.dueSoonShort);
      expect(short.shortfall(short.dueSoonShort!), 825); // ৳2,024.66 − ৳1,200, up
      final late = _book(LoanDemo.overdue);
      expect(late.card, LoanCard.overdue); // before due soon
      final pl004 = late.overdue.single;
      expect(pl004.chip(_today), 'Overdue 1 day');
      expect(pl004.late(_today), '1 day late');
      expect(late.shortfall(pl004), 1331);
      expect(late.canBorrow, isFalse);
      expect(short.canBorrow, isTrue);
      final none = _book(LoanDemo.nothingOwed);
      expect((none.card, none.owed, none.available(hishabee)), (LoanCard.standard, 0, 75800));
      final fresh = _book(LoanDemo.notSetUp);
      expect(fresh.card, LoanCard.notSetUp);
      fresh.markSetUp();
      expect(fresh.card, LoanCard.standard);
    });

    test('taking a loan pays the supplier now; repays in 30 days; the limit follows', () {
      final b = _book();
      final l = b.take(b.invoice('invoice-pl-002')!);
      expect(loanDate(l.due), '4 Jan');
      expect(l.repay, closeTo(1518.49, 1e-9));
      expect(b.available(hishabee), 66800);
      expect(b.invoice('invoice-pl-002'), isNull); // one invoice, one loan
      expect(l.id, isNot(anyOf(b.active.where((x) => x != l).map((x) => x.id))));
    });
  });

  group('Home', () {
    test('a saved Home with the Loans folder gets Loan and NOW Advance in its place', () {
      final h = HomeController();
      final saved = jsonDecode(h.toJson()) as Map<String, Object?>;
      final layout = [
        for (final m in (saved['layout'] as List).cast<Map<String, Object?>>())
          if (m['app'] == 'loan')
            {'t': 'folder', 'id': 'f1', 'name': 'Loans', 'apps': ['nowadvance', 'wegrow']}
          else if (m['app'] != 'nowadvance')
            m,
      ];
      saved['layout'] = layout;
      h.restore(jsonEncode(saved));
      final ids = [for (final i in h.layout) i.id];
      expect(h.layout.whereType<FolderItem>(), isEmpty);
      expect(ids.indexOf('nowadvance'), ids.indexOf('loan') + 1); // in place, side by side
      expect(ids.indexOf('loan'), ids.indexOf('savings') + 1);
    });

    test('WeGrow elsewhere (another folder, the Dock) becomes Loan, once', () {
      final h = HomeController();
      final saved = jsonDecode(h.toJson()) as Map<String, Object?>;
      saved['layout'] = [
        {'t': 'folder', 'id': 'f2', 'name': 'Money', 'apps': ['pay', 'wegrow']},
      ];
      saved['dock'] = ['scan', 'wegrow'];
      h.restore(jsonEncode(saved));
      expect((h.layout.first as FolderItem).apps, [PNApp.pay, PNApp.loan]);
      expect(h.dock, isEmpty); // Loan is already in the folder; the Dock is fixed
    });

    test('Loan has S, M and L', () {
      expect(widgetSizesFor(PNApp.loan), [TileSize.s, TileSize.m, TileSize.l]);
      expect(PNApp.loan.label, 'Loan');
    });
  });

  group('widget', () {
    testWidgets('S: overdue, due soon short, default, not set up', (t) async {
      var o = await _pumpWidget(t, TileSize.s, _book(LoanDemo.overdue));
      expect(find.text('Overdue'), findsOneWidget);
      expect(find.text('pl-004 · 1 day late'), findsOneWidget);
      expect(find.text('৳2,530.82'), findsOneWidget);
      await t.tap(_pressable('Add money'));
      expect(o, [LoanAction.addMoney(1331)]);

      await _pumpWidget(t, TileSize.s, _book(LoanDemo.dueSoonShort));
      expect(find.text('2 days'), findsOneWidget);
      expect(find.text('Auto-repays 7 Dec'), findsOneWidget);
      expect(find.text('Add ৳825 to ••9621'), findsOneWidget);

      await _pumpWidget(t, TileSize.s, _book());
      expect(find.text('৳68,300'), findsOneWidget);
      expect(find.text('Next repay 7 Dec'), findsOneWidget);

      o = await _pumpWidget(t, TileSize.s, _book(LoanDemo.notSetUp));
      expect(find.text('Pay suppliers now, repay later'), findsOneWidget);
      await t.tap(_pressable('See my limit'));
      expect(o, ['See my limit']);
      expect(t.takeException(), isNull);
    });

    testWidgets('M: default (Get a loan), due soon short, overdue (Get a loan paused)', (t) async {
      var o = await _pumpWidget(t, TileSize.m, _book());
      expect(find.text('3 active · next repay 7 Dec'), findsOneWidget);
      expect(find.text('Used ৳7,500'), findsOneWidget);
      expect(find.text('৳68,300 available'), findsOneWidget);
      expect(find.text('4 invoices ready to finance'), findsOneWidget);
      await t.tap(_pressable('Get a loan'));
      expect(o, [LoanAction.getLoan]);

      await _pumpWidget(t, TileSize.m, _book(LoanDemo.dueSoonShort));
      expect(find.text('৳2,024.66 on 7 Dec'), findsOneWidget);
      expect(find.text('RZB007 · auto-repays from ••9621'), findsOneWidget);
      expect(find.text('Your balance is ৳1,200. Add ৳825 before 7 Dec.'), findsOneWidget);

      o = await _pumpWidget(t, TileSize.m, _book(LoanDemo.overdue));
      expect(find.text('৳2,530.82 overdue'), findsOneWidget);
      expect(find.text('pl-004 · was due 4 Dec'), findsOneWidget);
      expect(find.text('Late fee may apply'), findsOneWidget);
      await t.tap(_pressable('Add money'));
      expect(o, [LoanAction.addMoney(1331)]);
      expect(t.takeException(), isNull);
    });

    testWidgets('L: coming up (a row opens its detail); nothing owed shows invoices to finance', (t) async {
      var o = await _pumpWidget(t, TileSize.l, _book(LoanDemo.overdue));
      expect(find.text('৳68,300'), findsOneWidget);
      expect(find.text('৳7,500'), findsOneWidget);
      expect(find.text('Limit ৳75,800'), findsOneWidget);
      expect(find.text('Auto-repays 21 Dec'), findsOneWidget);
      expect(find.text('Was due 4 Dec'), findsOneWidget);
      await t.tap(_pressable('৳2,024.66'));
      expect(o, [LoanAction.loan('01724811868101')]);

      o = await _pumpWidget(t, TileSize.l, _book(LoanDemo.nothingOwed));
      expect(find.text('৳75,800'), findsOneWidget);
      expect(find.text('Ready to finance'), findsOneWidget);
      expect(find.text('All loans repaid · 5 on time'), findsOneWidget);
      await t.tap(_pressable('Food Items, ৳2,000'));
      expect(o, [LoanAction.invoice('RZB006')]);
      expect(t.takeException(), isNull);
    });
  });

  group('screens', () {
    testWidgets('hub: what’s owed, the partners, the loans; overdue pauses Get a loan', (t) async {
      await _pumpScreen(t, LoanScreen(book: _book(), addMoney: (_) {}));
      expect(find.text('You owe in total'), findsOneWidget);
      expect(find.text('৳ 7,500.00'), findsOneWidget);
      expect(find.text('3 active loans · next due 7 Dec'), findsOneWidget);
      expect(find.text('Supplier invoices'), findsOneWidget);
      expect(find.text('Details coming soon'), findsOneWidget);
      expect(find.text('Soon'), findsOneWidget);
      expect(find.text('Active · 3'), findsOneWidget);
      expect(find.text('Repaid · 5'), findsOneWidget);
      expect(find.text('Hishabee · auto-repays ৳2,024.66 on 7 Dec'), findsOneWidget);
      expect(find.text(LoanConfig.pausedNote), findsNothing);

      await _pumpScreen(t, LoanScreen(book: _book(LoanDemo.overdue), addMoney: (_) {}));
      expect(find.text('Overdue 1 day'), findsOneWidget);
      expect(find.text('Add ৳1,331 to ••9621 to repay'), findsOneWidget);
      expect(find.text(LoanConfig.pausedNote), findsOneWidget);
      expect(t.widget<PNPressable>(_pressable('Get a loan')).onTap, isNull);
      expect(t.takeException(), isNull);
    });

    testWidgets('Get a loan: one invoice → review → terms → Slide → PIN + OTP → Supplier paid → hub', (t) async {
      final b = _book();
      await _pumpScreen(t, LoanScreen(book: b, addMoney: (_) {}));
      await _tap(t, _pressable('Get a loan'));
      expect(find.text('Which invoice?'), findsOneWidget);
      expect(find.text('Hishabee · ৳68,300 available'), findsOneWidget); // the only partner, pinned
      expect(find.text('RZB001 · over your limit'), findsOneWidget);
      await _tap(t, _pressable('Food Items, ৳1,500'));
      // Straight to the review: no Continue.
      expect(find.text('Ready to get your loan'), findsOneWidget);
      expect(find.text('invoice-pl-002 · ৳1,500'), findsOneWidget);
      expect(find.text('Food Items · invoice-pl-002'), findsOneWidget);
      expect(find.text('৳18.49'), findsOneWidget);
      expect(find.text('You repay on 4 Jan'), findsOneWidget);
      expect(find.text('৳1,518.49'), findsOneWidget);
      expect(find.text('৳66,800'), findsOneWidget);
      expect(find.text('Agree to the loan terms to continue'), findsOneWidget);
      await _tap(t, _pressable('I agree to the loan terms'));
      await t.drag(
        find.descendant(of: find.byType(SlideToSend), matching: find.byType(GestureDetector)).first,
        const Offset(400, 0),
      );
      await _settle(t);
      expect(find.text('Enter your PIN'), findsOneWidget);
      expect(find.text('to borrow ৳1,500'), findsOneWidget);
      for (final d in '1234'.split('')) {
        await t.tap(_pressable(d));
        await t.pump();
      }
      await _settle(t);
      expect(find.text('Resend code in 2:00'), findsOneWidget); // a loan's code: 6 digits, 2:00
      await t.enterText(find.byKey(const ValueKey('otp-field')), '123456');
      await _settle(t, 14);
      expect(find.text('Getting your loan'), findsOneWidget);
      await _settle(t, 25);
      expect(find.text('Supplier paid'), findsOneWidget);
      expect(find.text('৳1,500 sent to Rahim Traders'), findsOneWidget);
      expect(find.text('Hishabee limit now'), findsOneWidget);
      expect(find.text('৳66,800'), findsOneWidget);
      await _tap(t, _pressable('Done'));
      expect(find.text('Active · 4'), findsOneWidget);
      expect(find.text('3 active loans · next due 7 Dec'), findsNothing);
      expect(find.text('Used ৳9,000'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('detail: due soon and short → Add money with ৳825; overdue; repaid has no action', (t) async {
      final b = _book(LoanDemo.dueSoonShort);
      final added = <int>[];
      await _pumpScreen(t, LoanDetailScreen(book: b, loan: b.active.first, addMoney: added.add));
      expect(find.text('৳ 2,024.66'), findsOneWidget);
      expect(find.text('Due in 2 days · 7 Dec'), findsOneWidget);
      expect(find.text('RZB007 · Food Items'), findsOneWidget);
      expect(find.text('01724811868101'), findsOneWidget);
      expect(find.text('৳24.66'), findsOneWidget);
      expect(find.text('৳2,000 paid to Karim & Sons · 7 Nov'), findsOneWidget);
      expect(find.text('Auto-repay from ••9621 · 7 Dec'), findsOneWidget);
      expect(find.text('Balance ••9621 is ৳1,200. Add ৳825 before 7 Dec to avoid a late fee.'), findsOneWidget);
      await _tap(t, _pressable('Add money'));
      expect(added, [825]);

      final late = _book(LoanDemo.overdue);
      await _pumpScreen(t, LoanDetailScreen(book: late, loan: late.overdue.single, addMoney: (_) {}));
      expect(find.text('Overdue 1 day · was due 4 Dec'), findsOneWidget);
      expect(find.textContaining('We’ll repay it as soon as ••9621 has enough'), findsOneWidget);
      expect(_pressable('Add money'), findsOneWidget);

      await _pumpScreen(t, LoanDetailScreen(book: late, loan: late.repaid.first, addMoney: (_) {}));
      expect(find.text('Repaid on 31 Oct'), findsOneWidget);
      expect(
        find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Add money'),
        findsNothing,
      );
      expect(t.takeException(), isNull);
    });
  });
}
