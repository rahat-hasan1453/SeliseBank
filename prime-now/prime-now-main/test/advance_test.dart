import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/advance/advance_data.dart';
import 'package:prime_now/features/advance/advance_screen.dart';
import 'package:prime_now/features/bills/otp_sheet.dart';
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/transfer/done_step.dart';
import 'package:prime_now/features/transfer/transfer_keypad.dart';
import 'package:prime_now/brand/brand_config.dart';

final _today = DateTime(2026, 10, 13);
final _far = DateTime(2029, 1, 15);

FixedDeposit _fd(String number, {int balance = 80000, DateTime? maturity}) =>
    FixedDeposit(number: number, balance: balance, maturity: maturity ?? _far);

/// A book with one advance on FD ••0528, plus two free fixed deposits.
MockAdvanceBook _one({
  required int amount,
  required int months,
  required DateTime takenOn,
  List<int> paid = const [],
  Set<int> missed = const {},
}) {
  final fds = [_fd('0528'), _fd('0512', balance: 40000), _fd('0487', balance: 20000)];
  return MockAdvanceBook(
    today: _today,
    deposits: fds,
    advances: [
      MockAdvanceBook.schedule(
        id: 1,
        amount: amount,
        months: months,
        takenOn: takenOn,
        fd: fds[0],
        paid: paid,
        missed: missed,
      ),
    ],
  );
}

List<String> _titles(List<PayOption> o) => [for (final x in o) x.title];

Future<void> _pump(WidgetTester t, AdvanceBook book) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: AdvanceScreen(book: book),
    ),
  );
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 14; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _control(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label).last;
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await _settle(t);
}

Future<void> _slide(WidgetTester t) async {
  final knob = find.descendant(of: find.byType(SlideToSend), matching: find.byType(GestureDetector)).first;
  await t.drag(knob, const Offset(400, 0));
  await _settle(t);
}

Future<void> _code(WidgetTester t) async {
  expect(find.byType(OtpSheet), findsOneWidget);
  await t.showKeyboard(find.byKey(const ValueKey('otp-field')));
  t.testTextInput.updateEditingValue(const TextEditingValue(text: '123456'));
  await _settle(t);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('the rules', () {
    test('interest is a flat 1.5%; instalments are equal, the last takes the remainder, and sum to the total', () {
      final book = MockAdvanceBook(today: _today, deposits: [_fd('0001')]);
      for (final amount in [1, 999, 5000, 10000, 12345, 18000, 33333, 50000]) {
        final interest = book.interestOn(amount);
        expect(interest, (amount * .015).round(), reason: '$amount');
        final plans = book.plansFor(book.deposits.single, amount);
        expect([for (final p in plans) p.months], [1, 2, 3]);
        for (final p in plans) {
          expect(p.total, amount + interest, reason: 'the same interest whatever the period');
          expect(p.instalment * (p.months - 1) + p.lastInstalment, p.total, reason: '$amount over ${p.months}');
          expect(p.lastInstalment - p.instalment, inInclusiveRange(0, p.months - 1));
          final a = MockAdvanceBook.schedule(
            id: 9,
            amount: amount,
            months: p.months,
            takenOn: _today,
            fd: book.deposits.single,
          );
          expect([for (final i in a.payments) i.amount], [
            for (var i = 1; i < p.months; i++) p.instalment,
            p.lastInstalment,
          ]);
          expect(a.payments.fold(0, (s, i) => s + i.amount), a.total);
        }
      }
      final uneven = book.plansFor(book.deposits.single, 10000).last;
      expect((uneven.instalment, uneven.lastInstalment, uneven.even), (3383, 3384, false));
      expect(book.lateFeeOn(10000), 390);
      expect(book.lateFeeOn(18000), 702); // 3.9% of the whole advance
    });

    test('payments are monthly on the day it was taken, kept inside short months', () {
      final a = MockAdvanceBook.schedule(id: 1, amount: 9000, months: 3, takenOn: DateTime(2026, 11, 30), fd: _fd('1'));
      expect([for (final p in a.payments) p.due], [
        DateTime(2026, 12, 30),
        DateTime(2027, 1, 30),
        DateTime(2027, 2, 28),
      ]);
      expect(a.debitDay, 30);
      expect(ordinal(1) + ordinal(2) + ordinal(3) + ordinal(11) + ordinal(13) + ordinal(22), '1st2nd3rd11th13th22nd');
    });

    test('the sample customer: taken against the limit, statuses, paid plus left is total plus fees', () {
      final book = MockAdvanceBook.sample(today: _today);
      expect((book.limit, book.taken, book.available), (50000, 30000, 20000));
      expect([for (final a in book.active) a.amount], [18000, 12000]); // overdue first
      expect([for (final a in book.repaid) a.amount], [5000]);
      final a = book.active.first;
      expect(a.takenOn, DateTime(2026, 8, 8));
      expect([for (final p in a.payments) p.status], [
        InstalmentStatus.paid,
        InstalmentStatus.overdue,
        InstalmentStatus.dueNext,
      ]);
      // Payment 2: ৳2,000 of ৳6,090 collected, the rest overdue with the whole fee.
      final p2 = a.payments[1];
      expect((p2.unpaid, p2.fee, p2.owed), (4090, 702, 4792));
      expect((a.overdueSum, a.next!.due, a.nextDebit), (4792, DateTime(2026, 11, 8), 10882));
      for (final x in [...book.active, ...book.repaid]) {
        expect(x.paid + x.left, x.total + x.fees, reason: '${x.amount}');
      }
      expect((a.paid, a.left, a.fees, a.held), (8090, 10882, 702, 10882));
      final onTrack = book.active.last;
      expect((onTrack.isOverdue, onTrack.next!.n, onTrack.left), (false, 2, 8120));
      expect(book.repaid.single.closedOn, DateTime(2026, 7, 2));
    });

    test('the sample stays overdue whatever today is', () {
      for (final today in [DateTime(2026, 1, 3), DateTime(2026, 3, 31), DateTime(2027, 12, 31)]) {
        final book = MockAdvanceBook.sample(today: today);
        expect(book.active.first.isOverdue, isTrue, reason: '$today');
        expect(book.active.first.overdue.single.n, 2, reason: '$today');
        expect(book.active.last.isOverdue, isFalse, reason: '$today');
        expect(book.repaid, hasLength(1), reason: '$today');
      }
    });

    test('a fixed deposit backs one active advance, and must outlast a first payment', () {
      final book = MockAdvanceBook.sample(today: _today);
      FixedDeposit fd(String n) => book.deposits.firstWhere((d) => d.number == n);
      expect(book.blockOn(fd('0528')), FdBlock.backing);
      expect(book.blockOn(fd('0512')), FdBlock.backing);
      expect(book.blockOn(fd('0644')), isNull);
      expect(book.blockOn(fd('0487')), isNull); // its advance was repaid
      expect(book.hasFreeDeposit, isTrue);
      // Up to the FD's own balance, and never more than is available.
      expect(book.maxFor(fd('0644')), 20000);
      expect(book.maxFor(_fd('x', balance: 8000)), 8000);
      final soon = MockAdvanceBook(
        today: _today,
        deposits: [_fd('1', maturity: DateTime(2026, 11, 12)), _fd('2', maturity: DateTime(2026, 11, 13))],
      );
      expect(soon.blockOn(soon.deposits[0]), FdBlock.maturesTooSoon);
      expect(soon.blockOn(soon.deposits[1]), isNull); // matures on the first payment's day
    });

    test('a period is unavailable when its last payment falls after the FD matures', () {
      final book = MockAdvanceBook.sample(today: _today);
      final fd = book.deposits.firstWhere((d) => d.number == '0644');
      expect(fd.maturity, DateTime(2026, 12, 20));
      final plans = book.plansFor(fd, 10000);
      expect([for (final p in plans) p.available], [true, true, false]);
      expect([for (final p in plans) p.ends], [DateTime(2026, 11, 13), DateTime(2026, 12, 13), DateTime(2027, 1, 13)]);
      expect(plans.last.blocked, 'Not available: FD ••0644 matures 20 Dec 2026, before the last payment.');
      expect(book.plansFor(_fd('far'), 10000).every((p) => p.available), isTrue);
    });

    test('taking an advance uses the limit and the FD; an overdue one elsewhere does not block it', () {
      final book = MockAdvanceBook.sample(today: _today);
      expect(book.active.first.isOverdue, isTrue);
      final fd = book.deposits.firstWhere((d) => d.number == '0644');
      var told = 0;
      book.addListener(() => told++);
      final a = book.take(fd, 10000, 2);
      expect(told, 1);
      expect((a.total, a.interest, a.takenOn), (10150, 150, _today));
      expect([for (final p in a.payments) (p.amount, p.due, p.status)], [
        (5075, DateTime(2026, 11, 13), InstalmentStatus.dueNext),
        (5075, DateTime(2026, 12, 13), InstalmentStatus.upcoming),
      ]);
      expect((book.taken, book.available), (40000, 10000));
      expect(book.blockOn(fd), FdBlock.backing);
      expect([for (final x in book.active) x.amount], [18000, 10000, 12000]);
    });

    test('what you can pay, nothing overdue: the next payment, and everything when more remains', () {
      final book = MockAdvanceBook.sample(today: _today);
      final o = book.payOptions(book.active.last);
      expect(_titles(o), ['Payment 2', 'Everything left']);
      expect([for (final x in o) x.amount], [4060, 8120]);
      expect(o.first.note, 'Due 5 Nov. Skips that auto-debit.');
      expect(o.first.lines, isEmpty); // nothing to break down
      expect(o.last.note, 'Closes the advance and frees your fixed deposit');
      expect(o.last.lines, [('Payment 2 · due 5 Nov', 4060), ('Payment 3 · due 5 Dec', 4060)]);
      // One payment left: one option, so no question.
      final single = _one(amount: 5000, months: 1, takenOn: DateTime(2026, 10, 1));
      final only = single.payOptions(single.active.single);
      expect(_titles(only), ['Payment 1']);
      expect((only.single.kind, only.single.amount), (PayKind.next, 5075));
      expect(only.single.lines, isEmpty);
    });

    test('what you can pay, one overdue: the overdue amount, with the next, everything', () {
      // Overdue and the next payment are everything left: named so, once.
      final sample = MockAdvanceBook.sample(today: _today);
      final a = sample.payOptions(sample.active.first);
      expect(_titles(a), ['The overdue amount', 'Everything left']);
      expect([for (final x in a) x.amount], [4792, 10882]);
      expect(a.first.lines, [('Payment 2, the unpaid part', 4090), ('Late fee (3.9%)', 702)]);
      expect(a.last.lines, [
        ('Payment 2 · unpaid part, incl. ৳702 late fee', 4792),
        ('Payment 3 · due 8 Nov', 6090),
      ]);
      expect((a.first.summary, a.last.summary), ('Includes ৳702 in late fees', 'Closes the advance'));
      // Two more to come: all three choices.
      final book = _one(amount: 30000, months: 3, takenOn: DateTime(2026, 9, 10), missed: {1});
      final o = book.payOptions(book.active.single);
      expect(_titles(o), ['The overdue amount', 'Overdue and payment 2', 'Everything left']);
      expect([for (final x in o) x.amount], [11320, 21470, 31620]);
      expect(o.first.lines, [('Payment 1', 10150), ('Late fee (3.9%)', 1170)]);
      expect(o[1].note, 'Also clears 10 Nov’s auto-debit');
      // Nothing but the overdue payment left: one option.
      final last = _one(amount: 5000, months: 1, takenOn: DateTime(2026, 9, 1), missed: {1});
      expect(_titles(last.payOptions(last.active.single)), ['The overdue amount']);
      expect(last.active.single.next, isNull); // no auto-debit left: pay by hand
    });

    test('what you can pay, several overdue: the oldest, everything overdue, with the next, everything', () {
      final book = _one(amount: 30000, months: 3, takenOn: DateTime(2026, 8, 10), missed: {1, 2});
      final o = book.payOptions(book.active.single);
      // Overdue and payment 3 is everything, so it is "Everything left".
      expect(_titles(o), ['Payment 1', 'Everything overdue', 'Everything left']);
      expect([for (final x in o) x.amount], [11320, 22640, 32790]);
      expect(o[0].kind, PayKind.oldest);
      expect(o[1].lines, [
        ('Payment 1 · incl. ৳1,170 late fee', 11320),
        ('Payment 2 · incl. ৳1,170 late fee', 11320),
      ]);
      expect(o[2].lines.last, ('Payment 3 · due 10 Nov', 10150));
      expect(o[1].covers, 'Payments 1 and 2, with late fees');
      // Every payment overdue: "Everything overdue" is everything.
      final all = _one(amount: 20000, months: 2, takenOn: DateTime(2026, 7, 1), missed: {1, 2});
      expect(_titles(all.payOptions(all.active.single)), ['Payment 1', 'Everything left']);
    });

    test('never two options for the same amount', () {
      final books = [
        MockAdvanceBook.sample(today: _today),
        for (final months in [1, 2, 3])
          for (final missed in [<int>{}, {1}, {1, 2}, {1, 2, 3}])
            if (missed.length <= months)
              for (final back in [1, 2, 3, 4])
                _one(
                  amount: 30000,
                  months: months,
                  takenOn: addMonths(_today, -back).add(const Duration(days: 3)),
                  missed: missed,
                ),
      ];
      for (final book in books) {
        for (final a in book.active) {
          final o = book.payOptions(a);
          expect(o, isNotEmpty);
          expect({for (final x in o) x.amount}.length, o.length, reason: '${_titles(o)}');
          expect({for (final x in o) x.title}.length, o.length, reason: '${_titles(o)}');
          // Whole payments only, and everything can always be paid.
          expect(o.last.amount, a.left);
          if (a.open.length > 1) expect(o.last.title, 'Everything left');
          for (final x in o) {
            expect(x.lines.isEmpty || x.lines.fold(0, (s, l) => s + l.$2) == x.amount, isTrue, reason: x.title);
          }
        }
      }
    });

    test('a payment updates the schedule; only repaying in full frees the limit and the fixed deposit', () {
      final book = MockAdvanceBook.sample(today: _today);
      final a = book.active.first;
      final fd = a.fd;
      book.pay(a, book.payOptions(a).first); // the overdue amount
      expect([for (final p in a.payments) p.status], [
        InstalmentStatus.paid,
        InstalmentStatus.paid,
        InstalmentStatus.dueNext,
      ]);
      expect((a.isOverdue, a.left, a.fees, a.paid + a.left), (false, 6090, 702, a.total + a.fees));
      expect((book.taken, book.available), (30000, 20000)); // part-payment frees nothing
      expect(book.blockOn(fd), FdBlock.backing);
      expect(_titles(book.payOptions(a)), ['Payment 3']);
      book.pay(a, book.payOptions(a).single);
      expect((a.closed, a.closedOn, a.left), (true, _today, 0));
      expect(book.payOptions(a), isEmpty);
      expect((book.taken, book.available), (12000, 38000));
      expect(book.blockOn(fd), isNull);
      expect([for (final x in book.repaid) x.amount], [18000, 5000]); // most recent first
      expect([for (final x in book.active) x.amount], [12000]);
    });
  });

  group('the overview', () {
    testWidgets('the sample customer: what’s available, active advances with the overdue one first, repaid', (t) async {
      await _pump(t, MockAdvanceBook.sample(today: _today));
      expect(find.text('Available to borrow'), findsOneWidget);
      expect(find.text('৳20,000'), findsOneWidget);
      expect(find.text('of ৳50,000 limit'), findsOneWidget);
      expect(find.text('ACTIVE'), findsOneWidget);
      expect(find.text('REPAID'), findsOneWidget);
      expect(find.text('FD ••0528 · 3 payments'), findsOneWidget);
      expect(find.text('Overdue'), findsOneWidget);
      expect(find.text('On track'), findsOneWidget);
      expect(t.getTopLeft(find.text('Overdue')).dy, lessThan(t.getTopLeft(find.text('On track')).dy));
      expect(find.text('৳10,882'), findsOneWidget); // the next auto-debit takes the overdue amount too
      expect(find.text('৳4,792 overdue, included above'), findsOneWidget);
      expect(find.text('FD ••0487 · repaid 2 Jul 2026'), findsOneWidget);
      expect(_control('Get an advance'), findsOneWidget);
      expect(_control('Close'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('no fixed deposit: a message and no button', (t) async {
      await _pump(t, MockAdvanceBook(today: _today));
      expect(find.text('An advance needs a fixed deposit'), findsOneWidget);
      expect(find.textContaining('you can borrow up to ৳50,000 here'), findsOneWidget);
      expect(find.text('Available to borrow'), findsNothing);
      expect(_startsWith('Get an advance'), findsNothing);
    });

    testWidgets('fixed deposits but no advance: “No advances yet” and the button', (t) async {
      await _pump(t, MockAdvanceBook(today: _today, deposits: [_fd('0528'), _fd('0512')]));
      expect(find.text('৳50,000'), findsOneWidget);
      expect(find.text('No advances yet'), findsOneWidget);
      expect(find.text('ACTIVE'), findsNothing);
      expect(_control('Get an advance'), findsOneWidget);
    });

    testWidgets('limit used, or every FD backing an advance: a note in the button’s place', (t) async {
      final fds = [_fd('0528'), _fd('0512'), _fd('0487')];
      Advance adv(int id, int amount, FixedDeposit fd) =>
          MockAdvanceBook.schedule(id: id, amount: amount, months: 3, takenOn: DateTime(2026, 10, 1), fd: fd);
      await _pump(
        t,
        MockAdvanceBook(today: _today, deposits: fds, advances: [adv(1, 30000, fds[1]), adv(2, 20000, fds[2])]),
      );
      expect(find.text('৳0'), findsOneWidget);
      expect(find.textContaining('You’ve used your full ৳50,000 limit. Repay an advance in full'), findsOneWidget);
      expect(_startsWith('Get an advance'), findsNothing);

      await _pump(
        t,
        MockAdvanceBook(
          today: _today,
          deposits: fds.sublist(0, 2),
          advances: [adv(1, 5000, fds[0]), adv(2, 5000, fds[1])],
        ),
      );
      expect(find.text('৳40,000'), findsOneWidget);
      expect(find.textContaining('Each of your fixed deposits is already backing an advance'), findsOneWidget);
      expect(_startsWith('Get an advance'), findsNothing);
    });
  });

  testWidgets('getting an advance: FD, amount, period, review, and the success page with no PIN or code', (t) async {
    final book = MockAdvanceBook.sample(today: _today);
    await _pump(t, book);
    await _tap(t, _control('Get an advance'));
    expect(find.text('Which fixed deposit backs it?'), findsOneWidget);
    // Unavailable ones stay listed, with the reason, and can't be tapped.
    expect(find.text('Backing an advance'), findsNWidgets(2));
    expect(_startsWith('FD ••0528'), findsNothing);
    expect(_startsWith('FD ••0644'), findsOneWidget);
    await _tap(t, _startsWith('FD ••0644'));

    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('Backed by'), findsOneWidget); // pinned
    expect(find.text('You can borrow up to ৳20,000'), findsOneWidget);
    expect(find.textContaining('Available'), findsNothing); // not the account balance
    for (final chip in ['৳5,000', '৳10,000', 'Max ৳20,000']) {
      expect(_control(chip), findsOneWidget, reason: chip);
    }
    final go = find.widgetWithText(PNButton, 'Continue');
    for (final d in '25000'.split('')) {
      await t.tap(_control(d));
      await t.pump();
    }
    expect(find.text('That’s more than the ৳20,000 you can borrow'), findsOneWidget);
    expect(t.widget<PNButton>(go).onPressed, isNull);
    await _tap(t, _control('৳10,000'));
    expect(t.widget<PNButton>(go).onPressed, isNotNull);
    await _tap(t, go);

    expect(find.text('Pay it back over?'), findsOneWidget);
    expect(
      find.text('Interest is a flat 1.5%, ৳150, whichever you choose. Payments are auto-debited on the 13th.'),
      findsOneWidget,
    );
    expect(find.text('One payment on 13 Nov'), findsOneWidget);
    expect(find.text('৳10,150'), findsOneWidget);
    expect(find.text('৳5,075 × 2'), findsOneWidget);
    expect(find.text('৳5,075 a month, ending 13 Dec 2026'), findsOneWidget);
    expect(find.text('Not available: FD ••0644 matures 20 Dec 2026, before the last payment.'), findsOneWidget);
    expect(_startsWith('3 months'), findsNothing);
    await _tap(t, _startsWith('2 months'));

    expect(find.text('Ready to borrow'), findsOneWidget);
    expect(find.text('Pay back over'), findsOneWidget);
    expect(find.text('৳150'), findsOneWidget);
    expect(find.text('13 Nov 2026'), findsOneWidget);
    expect(find.text('Miss a payment and a ৳390 late fee (3.9%) is added each time.'), findsOneWidget);
    expect(find.text('You get'), findsOneWidget);

    // A pinned card reopens its question, with the answer still selected; then back to review.
    await _tap(t, _startsWith('Pay back over: 2 months'));
    expect(find.text('Pay it back over?'), findsOneWidget);
    expect(_startsWith('2 months').evaluate().single.widget, isA<PNPressable>());
    expect((t.widget(_startsWith('2 months')) as PNPressable).semanticLabel, endsWith('selected'));
    await _tap(t, _startsWith('2 months'));

    await _slide(t);
    expect(find.byType(OtpSheet), findsNothing);
    expect(find.text('Advance received'), findsOneWidget);
    expect(find.text('In your account now'), findsOneWidget);
    expect(find.text('NOW Advance · ৳10,000'), findsOneWidget);
    expect(find.text('Backed by FD ••0644'), findsOneWidget);
    expect(find.text('${Brand.app} Transaction Account'), findsOneWidget);
    expect(find.text('৳5,075 × 2 months'), findsOneWidget);
    expect(find.text('First auto-debit'), findsOneWidget);
    expect(find.text('Total to repay'), findsOneWidget);
    // Share and View advance; no favourites or scheduling for a loan.
    expect(_control('Share'), findsOneWidget);
    expect(_control('View advance'), findsOneWidget);
    expect(find.text('Schedule'), findsNothing);
    expect(find.textContaining('favorites'), findsNothing);
    // From the advance to the account.
    final page = t.widget<SuccessPage>(find.byType(SuccessPage));
    expect((page.from!.title, page.toTitle), ('NOW Advance · ৳10,000', '${Brand.app} Transaction Account'));

    await _tap(t, _control('Done'));
    expect(find.text('Available to borrow'), findsOneWidget);
    expect((book.taken, book.available), (40000, 10000));
    expect(find.text('FD ••0644 · 2 payments'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('an uneven split says so, and changing the FD keeps what still fits', (t) async {
    final book = MockAdvanceBook(today: _today, deposits: [_fd('0001'), _fd('0002', maturity: DateTime(2026, 12, 20))]);
    await _pump(t, book);
    await _tap(t, _control('Get an advance'));
    await _tap(t, _startsWith('FD ••0001'));
    await _tap(t, _control('৳10,000'));
    await _tap(t, find.widgetWithText(PNButton, 'Continue'));
    expect(find.text('৳3,383 a month, ৳3,384 the last, ending 13 Jan 2027'), findsOneWidget);
    await _tap(t, _startsWith('3 months'));
    expect(find.text('Ready to borrow'), findsOneWidget);
    // The other FD matures before a third payment: the period is asked again.
    await _tap(t, _startsWith('Backed by: FD ••0001'));
    await _tap(t, _startsWith('FD ••0002'));
    expect(find.text('Pay it back over?'), findsOneWidget);
    expect(find.text('Amount'), findsOneWidget); // kept
    await _tap(t, _startsWith('1 month'));
    await _slide(t);
    expect(find.text('৳10,150 once'), findsOneWidget);
    await _tap(t, _control('View advance'));
    expect(find.text('Taken on 13 Oct 2026'), findsOneWidget);
    expect(_control('Back'), findsOneWidget);
  });

  testWidgets('an overdue advance: details, the choices with their breakdown, the code, and what is left', (t) async {
    final book = MockAdvanceBook.sample(today: _today);
    await _pump(t, book);
    await _tap(t, _startsWith('৳18,000 advance'));
    expect(find.text('Taken on 8 Aug 2026'), findsOneWidget);
    expect(
      find.text(
        '৳4,792 is overdue. It will be collected with your 8 Nov auto-debit unless you pay it sooner. '
        'Your fixed deposit stays locked until it’s paid.',
      ),
      findsOneWidget,
    );
    expect(find.text('PAYMENTS'), findsOneWidget);
    for (final tag in ['Paid', 'Due next']) {
      expect(find.text(tag), findsOneWidget, reason: tag);
    }
    expect(find.text('Overdue'), findsNWidgets(2)); // the advance and payment 2
    expect(find.text('৳2,000 collected on 8 Oct'), findsOneWidget);
    expect(find.text('৳4,090 unpaid + ৳702 late fee'), findsOneWidget);
    expect(find.text('Late fees (3.9% each)'), findsOneWidget);
    expect(find.text('৳18,972'), findsOneWidget); // total to repay, with the fee
    expect(find.text('8th of each month'), findsOneWidget);
    expect(find.text('Locked, still earning'), findsOneWidget);
    expect(find.text('The amount held goes down each time you repay.'), findsOneWidget);
    // One button for the advance; none on an instalment.
    expect(_startsWith('Make a payment'), findsOneWidget);
    expect(_startsWith('Pay'), findsNothing);

    await _tap(t, _control('Make a payment'));
    expect(find.text('What do you want to pay?'), findsOneWidget);
    expect(find.text('Paying towards'), findsOneWidget);
    expect(find.text('FD ••0528 · ৳10,882 left'), findsOneWidget);
    expect(find.text('Payment 2, the unpaid part'), findsOneWidget);
    expect(find.text('Late fee (3.9%)'), findsOneWidget);
    expect(find.text('Closes the advance and frees your fixed deposit'), findsOneWidget);
    // Nothing is selected on arrival.
    final options = find.byWidgetPredicate(
      (w) => w is PNPressable && RegExp(r'^(The overdue amount|Everything left)').hasMatch(w.semanticLabel ?? ''),
    );
    expect(options, findsNWidgets(2));
    expect(t.widgetList<PNPressable>(options).any((w) => w.semanticLabel!.endsWith('selected')), isFalse);

    await t.tap(_startsWith('The overdue amount'));
    await t.pump(const Duration(milliseconds: 100));
    // Selected for a moment, the question still up.
    expect(find.text('What do you want to pay?'), findsOneWidget);
    expect(t.widget<PNPressable>(_startsWith('The overdue amount')).semanticLabel, endsWith('selected'));
    await _settle(t);
    expect(find.text('Ready to pay'), findsOneWidget);
    expect(find.text('Includes ৳702 in late fees'), findsOneWidget);
    expect(find.text('Payment 2, the unpaid part'), findsNothing); // the breakdown was on the option
    expect(find.text('৳4,792'), findsOneWidget);

    // The pinned card reopens the question with the earlier choice selected.
    await _tap(t, _startsWith('Paying: The overdue amount'));
    expect(find.text('What do you want to pay?'), findsOneWidget);
    expect(t.widget<PNPressable>(_startsWith('The overdue amount')).semanticLabel, endsWith('selected'));
    await _tap(t, _startsWith('The overdue amount'));

    await _slide(t);
    await _code(t);
    expect(find.text('Payment successful'), findsOneWidget);
    expect(find.text('Paid just now'), findsOneWidget);
    expect(find.text('৳4,792'), findsOneWidget);
    expect(find.text('Payment 2, with late fees'), findsOneWidget);
    expect(find.text('Left to repay'), findsOneWidget);
    expect(find.text('৳6,090'), findsOneWidget);
    final page = t.widget<SuccessPage>(find.byType(SuccessPage));
    expect(page.from!.title, '${Brand.app} Transaction Account');
    expect((page.toTitle, page.toDetail), ('NOW Advance · ৳18,000', 'Backed by FD ••0528'));
    expect(find.text('Schedule'), findsNothing);

    // Done returns to the advance, now on track; part-payment frees nothing.
    await _tap(t, _control('Done'));
    expect(find.text('Taken on 8 Aug 2026'), findsOneWidget);
    expect(find.text('On track'), findsOneWidget);
    expect(find.text('Overdue'), findsNothing);
    expect(find.text('Included a ৳702 late fee'), findsOneWidget);
    expect(book.available, 20000);

    // One payment left: no question, so the review carries nothing to change.
    await _tap(t, _control('Make a payment'));
    expect(find.text('Ready to pay'), findsOneWidget);
    expect(find.text('What do you want to pay?'), findsNothing);
    expect(_startsWith('Paying: Payment 3'), findsNothing); // pinned, not editable
    expect(find.text('Payment 3'), findsOneWidget);
    expect(find.text('Due 8 Nov. Skips that auto-debit.'), findsOneWidget);
    await _slide(t);
    await _code(t);
    expect(find.text('Advance repaid in full'), findsOneWidget);
    expect(find.text('FD ••0528 released'), findsOneWidget);
    // Done returns to the overview once it is closed: the limit and the FD are free.
    await _tap(t, _control('Done'));
    expect(find.text('Available to borrow'), findsOneWidget);
    expect(find.text('৳38,000'), findsOneWidget);
    expect(find.text('FD ••0528 · repaid 13 Oct 2026'), findsOneWidget);
    // A repaid advance opens the same details, with nothing to pay.
    await _tap(t, _startsWith('৳18,000 advance'));
    expect(find.text('Repaid'), findsOneWidget);
    expect(find.text('Released'), findsOneWidget);
    expect(find.text('Amount held'), findsNothing);
    expect(_startsWith('Make a payment'), findsNothing);
    expect(t.takeException(), isNull);
  });

  testWidgets('one overdue payment and nothing else: the breakdown is on the review; no auto-debit left', (t) async {
    final book = _one(amount: 5000, months: 1, takenOn: DateTime(2026, 9, 1), missed: {1});
    await _pump(t, book);
    expect(find.text('No auto-debit left'), findsOneWidget);
    expect(find.text('৳5,270 overdue'), findsOneWidget);
    await _tap(t, _startsWith('৳5,000 advance'));
    expect(find.textContaining('There is no auto-debit left to collect it, so it needs paying'), findsOneWidget);
    expect(find.text('Auto-debit on 1 Oct didn’t go through'), findsOneWidget);
    await _tap(t, _control('Make a payment'));
    expect(find.text('Ready to pay'), findsOneWidget);
    expect(find.text('Payment 1'), findsOneWidget);
    expect(find.text('Late fee (3.9%)'), findsOneWidget);
    expect(find.text('৳195'), findsOneWidget);
    // Close goes back to the advance, then the overview.
    await _tap(t, _control('Close'));
    expect(find.text('Taken on 1 Sep 2026'), findsOneWidget);
    await _tap(t, _control('Back'));
    expect(find.text('Available to borrow'), findsOneWidget);
  });

  testWidgets('several overdue: every choice, each with its lines; light theme and a narrow phone fit', (t) async {
    final book = _one(amount: 30000, months: 3, takenOn: DateTime(2026, 8, 10), missed: {1, 2});
    await _pump(t, book);
    await _tap(t, _startsWith('৳30,000 advance'));
    await _tap(t, _control('Make a payment'));
    for (final title in ['Payment 1', 'Everything overdue', 'Everything left']) {
      expect(_startsWith(title), findsOneWidget, reason: title);
    }
    expect(find.text('Payment 1 · incl. ৳1,170 late fee'), findsNWidgets(2));
    expect(find.text('Payment 3 · due 10 Nov'), findsOneWidget);
    expect(t.takeException(), isNull);

    t.view.physicalSize = const Size(320, 640);
    for (final b in [MockAdvanceBook.sample(today: _today), book]) {
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        MaterialApp(
          theme: PNTheme.light(),
          home: AdvanceScreen(book: b),
        ),
      );
      await _settle(t);
      expect(t.takeException(), isNull);
      await _tap(t, _startsWith('৳').first);
      expect(t.takeException(), isNull);
      await _tap(t, _control('Make a payment'));
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('NOW Advance (in All Apps, as released) opens the module', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: const DashboardScreen(),
      ),
    );
    await t.pump(const Duration(milliseconds: 100));
    final appNow = find.byWidgetPredicate((w) => w is PNAppIcon && w.app == PNApp.appnow);
    await t.ensureVisible(appNow);
    await t.pump();
    await t.tap(appNow);
    await _settle(t);
    await t.tap(find.byWidgetPredicate((w) => w is PNAppIcon && w.app == PNApp.nowadvance));
    await _settle(t);
    expect(find.byType(AdvanceScreen), findsOneWidget);
    expect(find.text('Available to borrow'), findsOneWidget);
    expect(_control('Get an advance'), findsOneWidget);
  });
}
