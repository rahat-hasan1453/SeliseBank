import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/features/bills/bill_data.dart';
import 'package:prime_now/features/bills/bill_flow.dart';

final _today = DateTime(2026, 10, 8);

BillFlow _flow({bool latest = true, bool historyOn = true}) => BillFlow(
  directory: MockBillDirectory(delay: Duration.zero, today: _today, latest: latest, historyOn: historyOn),
  today: _today,
);

/// Lets the mock's history reply land.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

SavedBiller _saved(String nickname) => mockSavedBillers.firstWhere((s) => s.nickname == nickname);

void main() {
  group('schema order per biller', () {
    test('DPDC postpaid: account → latest bill (no month question) → note', () async {
      final f = _flow()..pick(billerById('dpdc_post'));
      expect(f.step, 'account');
      f.answer('account', '10234471');
      expect(f.step, 'latest');
      expect(f.latestView, LatestView.loading);
      await f.loadLatest();
      expect(f.latestView, LatestView.latest);
      expect(f.bill!.month, '2026-10');
      expect(f.bill!.amount, 1350);
      f.confirmBill();
      expect(f.amount, 1350);
      expect(f.step, BillSteps.note);
      f.setNote('');
      expect(f.step, BillSteps.review);
    });

    test('prepaid: meter → amount → note', () {
      final f = _flow()..pick(billerById('desco_pre'));
      expect(f.step, 'meter');
      f.answer('meter', '98765432');
      expect(f.step, BillSteps.amount);
      f.setAmount(500);
      expect(f.step, BillSteps.note);
    });

    test('education: student → guardian mobile → month → fetch', () {
      final f = _flow()..pick(billerById('tinytots'));
      expect(f.fields.map((x) => x.key), ['student', 'mobile', 'latest']);
      expect(f.fields[1].prefix, '+880');
    });

    test('LIC and InfoLink: number → fetch, no month', () {
      expect(billerById('lic').fields.map((x) => x.kind), [FieldKind.number, FieldKind.fetch]);
      expect(billerById('infolink').fields.map((x) => x.kind), [FieldKind.number, FieldKind.fetch]);
    });

    test('credit card: card → (another card) number → holder → bank → branch → choice', () {
      final f = _flow()..pick(billerById('card'));
      expect(f.step, 'card');
      f.chooseCard('new');
      expect(f.fields.map((x) => x.key), ['card', 'cardNumber', 'holder', 'bank', 'branch']);
      f.answer('cardNumber', '4111222233334444');
      f.answer('holder', 'NUSRAT JAHAN');
      expect(f.step, 'bank');
      // A routing number gives the branch too: the branch question is skipped.
      f.pickBank('BRAC Bank', 'Gulshan');
      expect(f.step, BillSteps.amount);
      expect(f.biller!.amount, AmountMode.entered); // typed, like any entered bill
      f.setAmount(7350);
      expect(f.step, BillSteps.note);
    });
  });

  group('saved billers', () {
    test('pre-fill and start at the first unanswered step', () {
      expect((_flow()..pickSaved(_saved('Mom’s DPDC'))).step, 'latest');
      expect((_flow()..pickSaved(_saved('Ayaan’s school'))).step, 'latest');
      expect((_flow()..pickSaved(_saved('Office meter'))).step, BillSteps.amount);
      // Cards aren't saved bills: your card is picked, then the amount.
      expect((_flow()..pick(billerById('card'))..chooseCard('3346')).step, BillSteps.amount);
    });

    test('digits find saved billers by account, meter or student ID', () {
      expect(matchSaved('5512', mockSavedBillers).map((s) => s.nickname), ['Mom’s DPDC']);
      expect(mockSavedBillers.where((s) => s.biller.isCard), isEmpty); // no saved card bills
      expect(matchSaved('20231', mockSavedBillers).map((s) => s.nickname), ['Ayaan’s school']);
    });

    test('letters filter billers by name, category or type', () {
      expect(matchBillers('desco').map((b) => b.id), ['desco_pre']);
      expect(matchBillers('water').map((b) => b.id), ['wasa']);
      expect(matchBillers('postpaid').map((b) => b.id), containsAll(['dpdc_post', 'wasa', 'btcl']));
    });
  });

  test('month labels', () {
    expect(monthLabel('2026-10'), 'Oct 2026');
    expect(monthName('2026-09'), 'September');
    expect(dayMonth(DateTime(2026, 9, 18)), '18 Sep');
  });

  group('latest bill', () {
    test('all paid up: no bill, the last paid month', () async {
      final f = _flow()
        ..pick(billerById('wasa'))
        ..answer('account', '12349999');
      await f.loadLatest();
      expect(f.latestView, LatestView.allPaid);
      expect(f.latest!.lastPaid!.month, '2026-09');
      expect(f.latest!.lastPaid!.paidOn, DateTime(2026, 9, 18));
    });

    test('two unpaid: the oldest first, with its late fee', () async {
      final f = _flow()..pickSaved(_saved('Mom’s DPDC'));
      await f.loadLatest();
      expect(f.latest!.unpaid, ['2026-09', '2026-10']);
      expect(f.bill!.month, '2026-09');
      expect(f.bill!.lateFee, greaterThan(0));
    });

    test('not found: an account ending 0000', () async {
      final f = _flow()
        ..pick(billerById('btcl'))
        ..answer('account', '12340000');
      await f.loadLatest();
      expect(f.latestView, LatestView.notFound);
    });

    test('"No, change account" goes back to the account, kept as a draft', () async {
      final f = _flow()..pickSaved(_saved('Home'));
      await f.loadLatest();
      f.changeAccount();
      expect(f.step, 'account');
      expect(f.drafts['account'], '10234471');
      expect(f.bill, isNull);
    });

    test('confirming pays the bill in full', () async {
      final f = _flow()..pickSaved(_saved('Home'));
      await f.loadLatest();
      f.confirmBill();
      expect(f.amount, 1350);
      expect(f.step, BillSteps.note);
    });
  });

  group('year grid', () {
    test('preselects the latest unpaid month; future months can’t be picked', () async {
      final f = _flow()..pickSaved(_saved('Mom’s DPDC'));
      await f.loadLatest();
      await _settle();
      f.openGrid();
      expect(f.latestView, LatestView.grid);
      expect(f.gridMonth, '2026-10');
      expect(f.isFuture(2026, 11), isTrue);
      f.selectMonth(11);
      expect(f.gridMonth, '2026-10'); // unchanged
      f.selectMonth(8);
      expect(f.gridMonth, '2026-08');
    });

    test('all paid up preselects the last paid month', () async {
      final f = _flow()
        ..pick(billerById('wasa'))
        ..answer('account', '12349999');
      await f.loadLatest();
      f.openGrid();
      expect(f.gridMonth, '2026-09');
    });

    test('year arrows: two years back, never past this year', () async {
      final f = _flow()..pickSaved(_saved('Home'));
      await f.loadLatest();
      f.openGrid();
      expect(f.canYearForward, isFalse);
      f.yearForward();
      expect(f.gridYear, 2026);
      f
        ..yearBack()
        ..yearBack();
      expect(f.gridYear, 2024);
      expect(f.canYearBack, isFalse);
      f.yearBack();
      expect(f.gridYear, 2024);
      expect(f.isFuture(2024, 12), isFalse);
    });

    test('a paid month comes back paid; the month pins on the card; back to latest', () async {
      final f = _flow()..pickSaved(_saved('Home'));
      await f.loadLatest();
      await _settle();
      f
        ..openGrid()
        ..selectMonth(8);
      expect(f.history!['2026-08'], MonthStatus.paid);
      await f.getMonth();
      expect(f.values['month'], '2026-08');
      expect(f.latestView, LatestView.monthBill);
      expect(f.bill!.paid, isTrue);
      expect(f.bill!.paidOn, DateTime(2026, 8, 18));
      f.backToLatest();
      expect(f.values.containsKey('month'), isFalse);
      expect(f.bill!.month, '2026-10');
    });

    test('a biller without "latest" opens on the grid', () async {
      final f = _flow(latest: false)..pickSaved(_saved('Home'));
      await f.loadLatest();
      expect(f.latestView, LatestView.grid);
      expect(f.latest, isNull);
    });

    test('without history there are no dots', () async {
      final f = _flow(historyOn: false)..pickSaved(_saved('Home'));
      await f.loadLatest();
      await _settle();
      f.openGrid();
      expect(f.history, isNull);
    });
  });

  group('fetch (no month)', () {
    test('LIC: number → fetch; an unknown policy isn’t found', () async {
      final f = _flow()..pick(billerById('lic'));
      f.answer('policy', '1234560000');
      expect(f.step, 'fetch');
      await f.fetch();
      expect(f.fetchState, FetchState.notFound);
    });
  });

  group('credit card saving', () {
    test('a one-time card is never saved; a saved card can be saved as a biller', () {
      final oneTime = _flow()
        ..pick(billerById('card'))
        ..chooseCard('new');
      expect(oneTime.canSave, isFalse);
      final saved = _flow()
        ..pick(billerById('card'))
        ..chooseCard('3346'); // your own Mastercard
      expect(saved.canSave, isTrue);
      expect(saved.card!.bank, 'City Bank');
    });

    test('credit card is always BEFTN, no reminders', () {
      final f = _flow()..pick(billerById('card'));
      expect(f.paidVia, 'BEFTN · next working day');
      expect(f.canRemind, isFalse);
      expect((_flow()..pick(billerById('wasa'))).paidVia, isNull);
    });
  });

  group('OTP', () {
    test('from ৳5,000: 4,999 no, 5,000 yes', () {
      final f = _flow()
        ..pick(billerById('desco_pre'))
        ..answer('meter', '98765432')
        ..setAmount(4999);
      expect(f.otpRequired, isFalse);
      f.setAmount(5000);
      expect(f.otpRequired, isTrue);
    });

    test('always for credit card', () {
      final f = _flow()
        ..pick(billerById('card'))
        ..chooseCard('3346')
        ..setAmount(100);
      expect(f.otpRequired, isTrue);
    });
  });

  test('prepaid success has a 20-digit token; postpaid has none', () async {
    final pre = _flow()
      ..pickSaved(_saved('Office meter'))
      ..setAmount(500)
      ..setNote('')
      ..markPaid(random: Random(1));
    expect(pre.token, hasLength(20));
    expect(pre.step, BillSteps.done);
    final post = _flow()..pickSaved(_saved('Home'));
    await post.loadLatest();
    post
      ..confirmBill()
      ..setNote('')
      ..markPaid();
    expect(post.token, isNull);
  });
}
