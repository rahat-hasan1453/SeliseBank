import 'package:flutter/cupertino.dart' show CupertinoPicker, CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/bills/otp_sheet.dart';
import 'package:prime_now/features/transfer/transfer_data.dart';
import 'package:prime_now/features/transfer/transfer_keypad.dart';
import 'package:prime_now/features/transfer/transfer_screen.dart';
import 'package:prime_now/features/upcoming/upcoming_data.dart';
import 'package:prime_now/features/upcoming/upcoming_screen.dart';
import 'package:prime_now/brand/brand_config.dart';

/// Upcoming Payments: the list, details and Cancel, Activities, scheduling
/// from the module and from a success screen, and Edit. The demo's day:
/// Thu 22 Oct 2026, 9:41 AM.

DateTime _now = DateTime(2026, 10, 22, 9, 41);
late UpcomingBook _book;

Future<void> _pump(WidgetTester t, {UpcomingIntent? intent}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  _book = UpcomingBook(now: () => _now);
  upcomingBook = _book;
  addTearDown(() => upcomingBook = UpcomingBook());
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => openUpcomingPayments(context, book: _book, intent: intent),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await _settle(t);
}

Future<void> _settle(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _all(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f.last);
  await t.pump();
  await t.tap(f.last);
  await _settle(t);
}

Future<void> _pin(WidgetTester t) async {
  expect(find.text('Enter your PIN'), findsOneWidget);
  for (final d in '1234'.split('')) {
    await t.tap(_all(d).last);
    await t.pump();
  }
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

/// Turns the [i]th wheel of the picker on top to [item].
Future<void> _wheel(WidgetTester t, int i, int item) async {
  final picker = t.widget<CupertinoPicker>(find.byType(CupertinoPicker).at(i));
  picker.scrollController!.jumpToItem(item);
  await _settle(t);
}

/// The list's card for [name] (the first, for one that repeats).
Finder _card(String name) => _startsWith('$name, ');

void main() {
  setUp(() => _now = DateTime(2026, 10, 22, 9, 41));

  group('the model', () {
    test('this month: 12 payments, ৳46,230, 9 transfers and 3 bills; one-offs among them', () {
      final b = UpcomingBook(now: () => _now);
      final runs = b.thisMonth;
      expect(runs.length, 12);
      expect(b.totalOf(runs), 46230);
      expect(runs.where((r) => r.payment.repeat == null).length, 4); // Tanvir, WASA, Nadia, Mitu
      expect(runs.where((r) => r.payment.kind == PayKind.transfer).length, 9);
      expect(runs.first.payment.name, 'Rina Akter');
      // The widget's figure ignores the module's filters.
      expect(b.totalOf(b.due(kind: PayKind.bill, period: UpcomingPeriod.week)), 2130);
      expect(b.totalOf(b.thisMonth), 46230);
    });

    test('monthly on the 31st pays on the last day of shorter months', () {
      final runs = runsOf(
        start: DateTime(2026, 10, 31),
        repeat: Repeat.monthly,
        from: DateTime(2026, 10, 1),
        to: DateTime(2027, 3, 31),
      );
      expect(runs, [
        DateTime(2026, 10, 31),
        DateTime(2026, 11, 30),
        DateTime(2026, 12, 31),
        DateTime(2027, 1, 31),
        DateTime(2027, 2, 28),
        DateTime(2027, 3, 31),
      ]);
    });

    test('Sophia: payment 2 of 60 on 25 Oct, 59 left; Nabil’s 24 Oct is 6 of 6', () {
      final b = UpcomingBook(now: () => _now);
      final sophia = b.byId('sophia')!;
      expect(sophia.total, 60);
      expect(sophia.nth(DateTime(2026, 10, 25)), 2);
      expect(sophia.leftFrom(DateTime(2026, 10, 25)), 59);
      final nabil = b.byId('nabil')!;
      expect((nabil.nth(DateTime(2026, 10, 24)), nabil.total), (6, 6));
    });

    test('Activities: Paid, Failed (balance and biller), Cancelled; a stopped one isn’t listed', () {
      final b = UpcomingBook(now: () => _now);
      final h = b.history();
      expect(h.first.payment.name, 'Titas Gas');
      expect(h.first.status, RunStatus.failed);
      expect(h.first.line, '21 Oct · Titas didn’t respond');
      expect(h.where((a) => a.status == RunStatus.failed).map((a) => a.payment.id), ['titas', 'arshad']);
      expect(h.where((a) => a.status == RunStatus.cancelled).single.line, 'You stopped this schedule');
      expect(b.schedules.any((p) => p.id == 'gym'), isFalse);
      expect(b.failedUnseen, isTrue);
    });

    test('a bill asks the code when paying now would: a card, or ৳5,000 and over', () {
      final b = UpcomingBook(now: () => _now);
      final desco = b.byId('desco')!;
      expect(billNeedsCode(desco, 1350), isFalse);
      expect(billNeedsCode(desco, 5000), isTrue);
      expect(billNeedsCode(b.byId('citycc')!, 100), isTrue);
      expect(billNeedsCode(b.byId('rina')!, 50000), isFalse); // transfers: the mPIN only
    });

    test('a new customer sees only what they schedule', () {
      final b = UpcomingBook(now: () => _now)..showSeed = false;
      expect(b.thisMonth, isEmpty);
      expect(b.history(), isEmpty);
      expect(b.hasBill, isFalse);
    });
  });

  group('the list', () {
    testWidgets('summary, bar and legend; sections with subtotals; Tomorrow first', (t) async {
      await _pump(t);
      expect(find.text('To pay this month'), findsOneWidget);
      expect(find.text('৳46,230'), findsOneWidget);
      expect(find.text('12 payments · from ${Brand.app} ••9621'), findsOneWidget);
      expect(find.text('Transfers (9)'), findsOneWidget);
      expect(find.text('Bills (3)'), findsOneWidget);
      expect(find.text('2 · ৳3,500'), findsOneWidget); // tomorrow: weekly and a one-off
      expect(find.text('TOMORROW'), findsOneWidget);
      expect(find.text('NEXT 7 DAYS'), findsOneWidget);
      expect(find.text('6 · ৳26,530'), findsOneWidget);
      await t.scrollUntilVisible(find.text('LATER IN OCTOBER'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('4 · ৳16,200'), findsOneWidget);
      // One button per card, said in full.
      expect(
        _all('Sophia Rahman, ৳4,400, transfer, Sunday 25 October 10:30 AM, monthly, payment 2 of 60'),
        findsOneWidget,
      );
      expect(find.text('Monthly · 2 of 60'), findsOneWidget);
      expect(find.text('Tomorrow, 8:00 AM'), findsOneWidget);
    });

    testWidgets('filters: Bills hides the bar; Next 7 days; 6 months repeats a schedule per date', (t) async {
      await _pump(t);
      await _tap(t, _startsWith('Bills'));
      expect(find.text('৳3,330'), findsOneWidget);
      expect(find.text('3 payments · from ${Brand.app} ••9621'), findsOneWidget);
      expect(find.text('Transfers (9)'), findsNothing);
      expect(_card('Rina Akter'), findsNothing);
      await _tap(t, _startsWith('All'));
      await _tap(t, _all('Show payments for This month'));
      await _tap(t, _startsWith('Next 7 days'));
      expect(find.text('To pay in the next 7 days'), findsOneWidget);
      expect(find.text('LATER IN OCTOBER'), findsNothing);
      await _tap(t, _all('Show payments for Next 7 days'));
      await _tap(t, _startsWith('Next 6 months'));
      expect(find.text('To pay in the next 6 months'), findsOneWidget);
      await t.scrollUntilVisible(find.text('NOVEMBER 2026'), 300, scrollable: find.byType(Scrollable).first);
      // Weekly Rina: once per Friday.
      expect(_book.due(period: UpcomingPeriod.sixMonths).where((r) => r.payment.id == 'rina').length, greaterThan(20));
    });

    testWidgets('nothing scheduled: the first-time screen and Schedule a payment', (t) async {
      await _pump(t);
      _book.demoEmpty = true;
      await _settle(t);
      expect(find.text('Nothing scheduled yet'), findsOneWidget);
      expect(find.widgetWithText(PNButton, 'Schedule a payment'), findsOneWidget);
      expect(find.text('To pay this month'), findsNothing);
    });
  });

  group('details and cancel', () {
    testWidgets('a one-off: Pays on, Cancel payment; it leaves the list and Activities says so', (t) async {
      await _pump(t);
      await _tap(t, _card('Nadia Islam'));
      expect(find.text('Pays on'), findsOneWidget);
      expect(find.text('Once'), findsWidgets);
      expect(find.text('Ends'), findsNothing);
      expect(find.text('৳10'), findsOneWidget); // NPSB, once
      await _tap(t, _all('Cancel'));
      expect(find.text('Cancel this payment?'), findsOneWidget);
      expect(find.text('৳12,000 to Nadia Islam on 27 Oct won’t be paid.'), findsOneWidget);
      // Keep it closes only this sheet.
      await _tap(t, _all('Keep it'));
      expect(find.text('Cancel this payment?'), findsNothing);
      expect(find.text('Pays on'), findsOneWidget);
      await _tap(t, _all('Cancel'));
      await _tap(t, _all('Cancel payment'));
      expect(find.text('Pays on'), findsNothing);
      expect(find.text('Payment cancelled'), findsOneWidget);
      expect(_card('Nadia Islam'), findsNothing);
      final a = _book.history().first;
      expect(
        (a.payment.id, a.status, a.justNow, a.line),
        ('nadia', RunStatus.cancelled, true, 'You cancelled this payment'),
      );
      await t.pump(const Duration(seconds: 3)); // the toast
    });

    testWidgets('a repeating one: Payment 2 of 60, ends 2031, Stop schedule', (t) async {
      await _pump(t);
      await _tap(t, _card('Sophia Rahman'));
      expect(find.text('Payment 2 of 60'), findsOneWidget);
      expect(find.text('Every month on the 25th'), findsOneWidget);
      expect(find.text('25 Aug 2031 · 59 payments left'), findsOneWidget);
      expect(find.text('Instant · NPSB'), findsOneWidget);
      expect(find.text('৳10 each time'), findsOneWidget);
      await _tap(t, _all('Cancel'));
      expect(find.text('Stop this schedule?'), findsOneWidget);
      expect(find.text('No more payments to Sophia Rahman. Payments already made aren’t affected.'), findsOneWidget);
      await _tap(t, _all('Stop schedule'));
      expect(find.text('Schedule stopped'), findsOneWidget);
      expect(_book.byId('sophia'), isNull);
      expect(_book.history().first.line, 'You stopped this schedule');
      await t.pump(const Duration(seconds: 3)); // the toast
    });

    testWidgets('the last one: this is the last one; a first payment says Next payment', (t) async {
      await _pump(t);
      await _tap(t, _card('Nabil Hasan'));
      expect(find.text('Payment 6 of 6'), findsOneWidget);
      expect(find.text('24 Oct 2026 · this is the last one'), findsOneWidget);
    });
  });

  group('Activities', () {
    testWidgets('the clock’s dot says a payment failed and clears once opened; solid chips', (t) async {
      await _pump(t);
      expect(find.bySemanticsLabel('Activities, a payment failed'), findsOneWidget);
      await _tap(t, find.bySemanticsLabel('Activities, a payment failed'));
      expect(find.text('Scheduled payments that already ran. Kept for 12 months.'), findsOneWidget);
      expect(find.text('OCTOBER 2026'), findsOneWidget);
      expect(find.text('Failed'), findsWidgets);
      expect(find.text('Paid'), findsWidgets);
      expect(find.text('Cancelled'), findsOneWidget);
      expect(_book.failedUnseen, isFalse);
      await t.tapAt(const Offset(195, 30)); // the scrim
      await _settle(t);
      expect(find.bySemanticsLabel('Activities'), findsOneWidget);
    });

    testWidgets('failed for balance: why, tries, nothing taken, an Add Money link, Pay it now', (t) async {
      final arshad = UpcomingBook(now: () => _now)
          .history()
          .firstWhere((a) => a.payment.id == 'arshad' && a.why != null);
      await _pump(t, intent: OpenActivities(arshad));
      await _settle(t);
      expect(find.text('Didn’t go through'), findsOneWidget);
      expect(find.text('to Arshad · 5 Oct'), findsOneWidget);
      expect(find.text('Not enough balance'), findsOneWidget);
      expect(find.text('11:00 AM and 6:00 PM'), findsOneWidget);
      expect(find.text('Nothing'), findsOneWidget);
      expect(find.textContaining('The schedule is still on. Next: 26 Oct.'), findsOneWidget);
      expect(_all('Add Money'), findsOneWidget);
      expect(find.widgetWithText(PNButton, 'Pay it now'), findsOneWidget);
    });

    testWidgets('failed at the biller: no Add Money link; Pay it now opens Transfer filled in, then Paid', (t) async {
      await _pump(t);
      await _tap(t, find.bySemanticsLabel('Activities, a payment failed'));
      await _tap(t, _startsWith('Titas Gas, 21 Oct'));
      expect(find.text('Titas didn’t respond'), findsWidgets);
      expect(_all('Add Money'), findsNothing);
      // Leave Titas, then Activities (each sheet closes on its own).
      await t.tapAt(const Offset(195, 30));
      await _settle(t);
      await t.tapAt(const Offset(195, 30));
      await _settle(t);
      // Arshad's, from Activities: Transfer with who and how much in.
      await _tap(t, find.bySemanticsLabel('Activities'));
      await _tap(t, _startsWith('Arshad, 5 Oct'));
      await _tap(t, find.widgetWithText(PNButton, 'Pay it now'));
      expect(find.byType(TransferScreen), findsOneWidget);
      expect(find.text('Add a note?'), findsOneWidget);
      expect(find.text('৳5,000'), findsOneWidget);
      await _tap(t, _all('Skip'));
      await _slide(t);
      await _pin(t);
      expect(find.text('Transfer successful'), findsOneWidget);
      final a = _book.history().firstWhere((x) => x.payment.id == 'arshad' && x.why != null);
      expect((a.status, a.line), (RunStatus.paid, '5 Oct · you paid it'));
    });
  });

  group('demo', () {
    testWidgets('hold the title; a notice shows over Home; a tap opens Activities and the failed one', (t) async {
      await _pump(t);
      await t.longPress(find.textContaining('Upcoming', findRichText: true).first);
      await _settle(t);
      expect(find.text('Demo only'), findsOneWidget);
      await _tap(t, _startsWith('It didn’t go through'));
      expect(find.byType(UpcomingScreen), findsNothing);
      expect(find.text('Payment didn’t go through'), findsOneWidget);
      await _tap(t, _startsWith('Payment didn’t go through'));
      await _settle(t);
      expect(find.byType(UpcomingScreen), findsOneWidget);
      expect(find.text('Activities'), findsOneWidget);
      expect(find.text('Didn’t go through'), findsOneWidget);
      expect(find.text('to Arshad · 5 Oct'), findsOneWidget);
    });

    testWidgets('Nothing scheduled, then Start over brings the payments back', (t) async {
      await _pump(t);
      await t.longPress(find.textContaining('Upcoming', findRichText: true).first);
      await _settle(t);
      await t.tap(find.byType(CupertinoSwitch));
      await _settle(t);
      expect(_book.demoEmpty, isTrue);
      await _tap(t, _all('Start over'));
      expect(find.text('৳46,230'), findsOneWidget);
    });
  });

  group('scheduling from the module', () {
    Future<void> toWhen(WidgetTester t) async {
      await _pump(t);
      await _tap(t, find.widgetWithText(PNButton, '+ Schedule a payment'));
      expect(find.text('What do you want to schedule?'), findsOneWidget);
      await _tap(t, _startsWith('A transfer'));
      expect(find.textContaining('Schedule', findRichText: true), findsWidgets);
      // Mitu is a starred Benny with one account (BRAC Bank): straight on.
      await _tap(t, _all('Mitu'));
      expect(find.text('How much?'), findsOneWidget);
      for (final d in '3000'.split('')) {
        await t.tap(_all(d).last);
        await t.pump();
      }
      await _tap(t, find.widgetWithText(PNButton, 'Continue'));
      await _tap(t, _all('Skip'));
    }

    testWidgets('When: tomorrow, 10:00 AM, Just once, no Ends; Custom every 3 weeks; then Ends', (t) async {
      await toWhen(t);
      expect(find.text('When should it go?'), findsOneWidget);
      expect(_all('Date, Fri 23 Oct 2026'), findsOneWidget);
      expect(_all('Time, 10:00 AM'), findsOneWidget);
      expect(_all('Repeats, Just once'), findsOneWidget);
      expect(_startsWith('Ends'), findsNothing);
      // The speed card says what each payment costs.
      expect(find.text('Instant · NPSB'), findsOneWidget);
      expect(find.text('৳10 each time'), findsOneWidget);
      await _tap(t, _all('Repeats, Just once'));
      expect(find.text('How often?'), findsOneWidget);
      expect(find.text('On Fridays'), findsOneWidget);
      expect(find.text('On the 23rd'), findsOneWidget);
      await _tap(t, _startsWith('Custom'));
      expect(find.text('Repeat every'), findsOneWidget);
      await _tap(t, _all('More'));
      expect(find.textContaining('Fri 23 Oct, Fri 13 Nov, Fri 4 Dec', findRichText: true), findsOneWidget);
      await _tap(t, find.widgetWithText(PNButton, 'Done'));
      // Done closes both sheets.
      expect(find.text('Repeat every'), findsNothing);
      expect(find.text('How often?'), findsNothing);
      expect(_all('Repeats, Every 3 weeks'), findsOneWidget);
      expect(_all('Starts, Fri 23 Oct 2026'), findsOneWidget);
      expect(_all('Ends, Until I stop it'), findsOneWidget);
    });

    testWidgets('an end date must come after the first payment; a time today that’s gone is blocked', (t) async {
      await toWhen(t);
      await _tap(t, _all('Repeats, Just once'));
      await _tap(t, _startsWith('Every month'));
      await _tap(t, _all('Ends, Until I stop it'));
      await _tap(t, _startsWith('On a date'));
      expect(find.text('Ends on'), findsOneWidget);
      // It opens a year after the first payment (Fri 23 Oct 2027). The same day this year isn't after it.
      await _wheel(t, 2, 0); // 2026
      await _tap(t, find.widgetWithText(PNButton, 'Done'));
      expect(find.text('Pick a date after the first payment.'), findsOneWidget);
      await _wheel(t, 0, 30); // the 31st
      await _tap(t, find.widgetWithText(PNButton, 'Done'));
      expect(find.text('Ends on'), findsNothing);
      expect(_all('Ends, 31 Oct 2026'), findsOneWidget);
      // A day later, 10:00 AM today has gone.
      _now = DateTime(2026, 10, 23, 10, 30);
      await _tap(t, find.widgetWithText(PNButton, 'Continue'));
      expect(find.text('Pick a time later than now'), findsOneWidget);
      await t.pump(const Duration(seconds: 3)); // the toast
    });

    testWidgets('review: When card, back-to-review, slide to schedule, mPIN, scheduled, ringed in the list', (t) async {
      await toWhen(t);
      await _tap(t, find.widgetWithText(PNButton, 'Continue'));
      expect(find.text('Ready to schedule'), findsOneWidget);
      expect(find.text('Tomorrow · 10:00 AM'), findsOneWidget);
      expect(find.text('Just once'), findsOneWidget);
      expect(find.text('Nothing leaves your account today. It goes on Fri 23 Oct at 10:00 AM.'), findsOneWidget);
      // A pinned card's question, then straight back to the review.
      await _tap(t, _startsWith('Amount: ৳3,000'));
      expect(find.text('How much?'), findsOneWidget);
      await t.tap(_all('Delete').last);
      await t.pump();
      await _tap(t, find.widgetWithText(PNButton, 'Continue'));
      expect(find.text('Ready to schedule'), findsOneWidget);
      expect(find.text('৳300'), findsOneWidget);
      // And the When card reopens When.
      await _tap(t, _startsWith('When: Tomorrow'));
      expect(find.text('When should it go?'), findsOneWidget);
      await _tap(t, find.widgetWithText(PNButton, 'Continue'));
      await _slide(t);
      expect(find.textContaining('to schedule ৳310'), findsOneWidget);
      await _pin(t);
      expect(find.text('Transfer scheduled'), findsOneWidget);
      expect(find.text('to Mitu Akter'), findsOneWidget);
      expect(
        find.text('Nothing has left your account. We’ll tell you the day before if your balance is lower than this.'),
        findsOneWidget,
      );
      await _tap(t, find.widgetWithText(PNButton, 'Done'));
      expect(find.byType(UpcomingScreen), findsOneWidget);
      expect(find.byType(TransferScreen), findsNothing);
      final p = _book.schedules.last;
      expect(
        (p.name, p.amount, p.sub, p.speed, p.charge),
        ('Mitu Akter', 300, 'BRAC Bank · A/C ••2231', 'Instant · NPSB', 10),
      );
      expect(_card('Mitu Akter'), findsNWidgets(2)); // the new one, and the seeded one-off on 31 Oct
      expect(_book.fresh, p.id);
    });

    testWidgets('a bill under ৳5,000: Schedule Bill Payment, the mPIN only (as paying now)', (t) async {
      await _pump(t);
      await _tap(t, find.widgetWithText(PNButton, '+ Schedule a payment'));
      await _tap(t, _startsWith('A bill'));
      await _tap(t, _startsWith('Office meter'));
      await _tap(t, _all('৳500'));
      await _tap(t, find.widgetWithText(PNButton, 'Continue'));
      await _tap(t, _all('Skip'));
      expect(find.text('When should it go?'), findsOneWidget);
      await _tap(t, find.widgetWithText(PNButton, 'Continue'));
      expect(find.text('Ready to schedule'), findsOneWidget);
      await _slide(t);
      await _pin(t);
      expect(find.byType(OtpSheet), findsNothing);
      expect(find.text('Payment scheduled'), findsOneWidget);
      await _tap(t, find.widgetWithText(PNButton, 'Done'));
      final p = _book.schedules.last;
      expect((p.kind, p.name, p.amount, p.sub), (PayKind.bill, 'Office meter', 500, 'Meter 98765432'));
    });
  });

  group('scheduling from a success screen', () {
    testWidgets('Transfer: Schedule → the sheet → mPIN → Scheduled; the action turns into Scheduled', (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(t.view.reset);
      _book = UpcomingBook(now: () => _now);
      upcomingBook = _book;
      addTearDown(() => upcomingBook = UpcomingBook());
      await t.pumpWidget(
        MaterialApp(
          theme: PNTheme.dark(),
          home: TransferScreen(to: mockFavorites.first),
        ),
      );
      await _settle(t);
      await _tap(t, _all('Last ৳500'));
      await _tap(t, find.widgetWithText(PNButton, 'Continue'));
      await _tap(t, _all('Skip'));
      await _slide(t);
      await _pin(t);
      expect(find.text('Transfer successful'), findsOneWidget);
      await _tap(t, _all('Schedule'));
      expect(find.text('Schedule this transfer'), findsOneWidget);
      expect(find.text('৳500 to Rafi Hasan'), findsOneWidget);
      expect(_all('Repeats, Just once'), findsOneWidget);
      await _tap(t, find.widgetWithText(PNButton, 'Schedule'));
      await _pin(t);
      expect(find.text('Scheduled'), findsOneWidget);
      expect(find.text('৳500 to Rafi Hasan · just once, on Fri 23 Oct, 10:00 AM.'), findsOneWidget);
      expect(_all('See Upcoming Payments'), findsOneWidget);
      await _tap(t, find.widgetWithText(PNButton, 'Done'));
      expect(_all('Schedule'), findsNothing);
      expect(_all('Scheduled'), findsOneWidget);
      expect(_book.schedules.last.name, 'Rafi Hasan');
      // Scheduled opens Upcoming Payments with it ringed (it can't be scheduled twice).
      await _tap(t, _all('Scheduled'));
      expect(find.byType(UpcomingScreen), findsOneWidget);
      expect(_book.schedules.where((p) => p.name == 'Rafi Hasan').length, 1);
    });
  });

  group('edit', () {
    testWidgets('a bill raised to ৳5,000 or more: the mPIN, then the code', (t) async {
      await _pump(t);
      await _tap(t, _card('DESCO Prepaid'));
      await _tap(t, _all('Edit'));
      await _tap(t, _all('Amount, ৳1,350'));
      for (var i = 0; i < 4; i++) {
        await t.tap(_all('Delete').last);
        await t.pump();
      }
      for (final d in '6000'.split('')) {
        await t.tap(_all(d).last);
        await t.pump();
      }
      await _tap(t, find.widgetWithText(PNButton, 'Continue'));
      await _tap(t, find.widgetWithText(PNButton, 'Save changes'));
      await _pin(t);
      await _code(t);
      expect(find.text('Changes saved'), findsOneWidget);
      expect(_book.byId('desco')!.amount, 6000);
      await t.pump(const Duration(seconds: 3)); // the toast
    });

    testWidgets('Save stays off until something changes; then the check, and it updates', (t) async {
      await _pump(t);
      await _tap(t, _card('Rina Akter').first); // tomorrow's
      await _tap(t, _all('Edit'));
      expect(find.text('Edit Schedule'), findsOneWidget);
      expect(find.text('To pay someone else, stop this one and schedule a new one.'), findsOneWidget);
      expect(_all('Next payment, Fri 23 Oct 2026'), findsOneWidget);
      final save = find.widgetWithText(PNButton, 'Save changes');
      expect(t.widget<PNButton>(save).onPressed, isNull);
      await _tap(t, _all('Amount, ৳1,500'));
      await t.tap(_all('Delete').last);
      await t.pump();
      await t.tap(_all('0').last);
      await t.pump();
      await t.tap(_all('0').last);
      await t.pump();
      await _tap(t, find.widgetWithText(PNButton, 'Continue'));
      expect(_all('Amount, ৳15,000'), findsOneWidget);
      expect(t.widget<PNButton>(save).onPressed, isNotNull);
      await _tap(t, save);
      await _pin(t);
      expect(find.text('Edit Schedule'), findsNothing);
      expect(find.text('Changes saved'), findsOneWidget);
      expect(_book.byId('rina')!.amount, 15000);
      expect(_book.fresh, 'rina');
      await t.pump(const Duration(seconds: 3)); // the toast
    });
  });
}
