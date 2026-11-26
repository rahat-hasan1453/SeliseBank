import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/features/savings/savings_flow.dart';
import 'package:prime_now/features/savings/savings_products.dart';

final _today = DateTime(2026, 10, 12);
final _nov12 = DateTime(2026, 11, 12);
SavingsFlow _flow() => SavingsFlow(balance: 345600, today: _today);

void main() {
  group('the calculator (demo-fd-dps.vercel.app), to the paisa', () {
    test('Fixed DPS ৳1,000 × 24 months from 12 Nov 2026: 6%, ৳25,574.35', () {
      final p = project(SavingsProduct.dps, 1000, 720, from: _nov12);
      expect(p.rate, 6);
      expect(p.deposit, 24000);
      expect(p.beforeTax, closeTo(25574.35, .005));
      expect(p.maturity, DateTime(2028, 11, 12));
    });

    test('FD ৳1,00,000 for 24 months, Cumulative: 10.75%, ৳1,23,419.12', () {
      final p = project(SavingsProduct.fd, 100000, 720, payout: Payout.cumulative, from: _nov12);
      expect(p.rate, 10.75);
      expect(p.beforeTax, closeTo(123419.12, .005));
    });

    test('FD Non-Cumulative: simple interest on a 360-day year', () {
      expect(project(SavingsProduct.fd, 100000, 360, from: _nov12).beforeTax, closeTo(110000, .005));
      expect(project(SavingsProduct.fd, 100000, 90, from: _nov12).beforeTax, closeTo(102312.5, .005));
      expect(project(SavingsProduct.fd, 100000, 15, from: _nov12).maturity, DateTime(2026, 11, 27));
    });

    test('Flexi DPS ৳2,460 × 12 months: 4%, ৳30,167.48', () {
      final p = project(SavingsProduct.flexi, 2460, 360, from: _nov12);
      expect(p.rate, 4);
      expect(p.beforeTax, closeTo(30167.48, .005));
    });
  });

  group('rates', () {
    test('FD: a rate for each tenure, 15 days to 36 months', () {
      expect(fdTenures.first, 15);
      expect(fdTenures.last, 1080);
      expect(fdRate(15), 3);
      expect(fdRate(60), 7.25);
      expect(fdRate(120), 9.5);
      expect(fdRate(360), 10);
      expect(fdRate(390), 8);
      expect(fdRate(720), 10.75);
      expect(fdRate(1080), 11);
      expect(SavingsProduct.fd.highRate, 11);
    });

    test('Fixed DPS: by tenure and the total put in', () {
      expect(dpsRate(510, 30000), 5.5);
      expect(dpsRate(510, 60000), 6);
      expect(dpsRate(510, 600000), 7);
      expect(dpsRate(720, 50000), 6);
      expect(dpsRate(1800, 500000), 7.5);
      expect(dpsRate(3600, 1000000), 8.5);
    });

    test('Flexi DPS: by the balance', () {
      expect(flexiRateFor(30000), 4);
      expect(flexiRateFor(50000), 4);
      expect(flexiRateFor(50001), 4.5);
      expect(flexiRateFor(2000000), 5.5);
      expect(flexiRateFor(2000001), 6);
    });
  });

  group('projections', () {
    test('a target works back to the smallest monthly amount (৳10s) that reaches it after 15% tax', () {
      // The example: ৳30,000 over 17 months → ৳1,710 a month at 5.5%.
      expect(monthlyFor(SavingsProduct.dps, 30000, 510, from: _nov12), 1710);
      for (final p in [SavingsProduct.dps, SavingsProduct.flexi]) {
        for (final (target, days) in [(5000, 180), (100000, 720), (500000, 1800)]) {
          final m = monthlyFor(p, target, days, from: _today);
          expect(m % 10, 0);
          expect(project(p, m, days, from: _today).net, greaterThanOrEqualTo(target), reason: '$p $target');
          expect(project(p, m - 10, days, from: _today).net, lessThan(target), reason: '$p $target');
        }
      }
    });

    test('shown before tax; tax on interest is 10% or 15%, taken at closing; no excise', () {
      final p = project(SavingsProduct.fd, 273200, 360, from: _today);
      expect(p.beforeTax, closeTo(p.deposit + p.gross, .01));
      expect(p.afterTax(taxWithReturn), closeTo(p.beforeTax - p.gross * .10, .01));
      expect(p.afterTax(taxNoReturn), closeTo(p.beforeTax - p.gross * .15, .01));
      expect(p.net, p.afterTax(taxNoReturn));
      expect(p.taxReturnSaving, closeTo(p.gross * .05, .01));
      expect(p.maturity, DateTime(2027, 10, 12));
    });

    test('the growth points start at zero interest and end at the amount before tax', () {
      final p = project(SavingsProduct.dps, 2000, 1080, from: _today);
      final s = p.points;
      expect(s.length, 37);
      expect(s.first.interest, 0);
      expect(s.last.deposit + s.last.interest, closeTo(p.beforeTax, .01));
      for (var i = 1; i < s.length; i++) {
        expect(s[i].deposit + s[i].interest, greaterThanOrEqualTo(s[i - 1].deposit + s[i - 1].interest));
      }
    });

    test('labels', () {
      expect(termLabel(15), '15 days');
      expect(termLabel(75), '75 days');
      expect(termLabel(90), '3 months');
      expect(termLabel(360), '1 year');
      expect(termLabel(1080), '3 years');
      expect(termLabel(510), '17 months');
      expect(shortDate(DateTime(2027, 10, 12)), '12 Oct 2027');
    });
  });

  group('steps', () {
    test('FD: amount → duration → review; interest and auto-renew are review rows', () {
      final f = _flow();
      expect(f.step, SavingsSteps.hub);
      f.pick(SavingsProduct.fd);
      expect(f.step, SavingsSteps.amount);
      f.setAmount(50000);
      expect(f.step, SavingsSteps.term);
      f.chooseTerm(360);
      expect(f.projection!.beforeTax, 55000);
      f.confirmTerm();
      expect(f.step, SavingsSteps.review);
      expect(f.payout, Payout.nonCumulative);
      expect(f.renewal, Renewal.none);
      expect(f.payToday, 50000);
      expect(f.purpose, isNull);
      f.setPurpose('  Hajj ');
      expect(f.purpose, 'Hajj');
      f.setPurpose('');
      expect(f.purpose, isNull);
    });

    test('Fixed DPS: target → duration → monthly (worked out, fixed) → debit day → review', () {
      final f = SavingsFlow(balance: 345600, today: _nov12)..pick(SavingsProduct.dps);
      expect(f.amountIssue(4000), 'min');
      expect(f.amountIssue(900000), isNull); // a target, not paid today
      f.setAmount(30000);
      f
        ..setMonths(17)
        ..confirmTerm();
      expect(f.days, 510);
      expect(f.step, SavingsSteps.monthly);
      expect(f.draftMonthly, 1710);
      expect(f.draftPlan.rate, 5.5);
      expect(f.reachesGoal, isTrue);
      f.confirmMonthly();
      expect(f.step, SavingsSteps.day);
      f.setDebitDay(40);
      expect(f.debitDay, 28);
      f.setDebitDay(5);
      expect(f.step, SavingsSteps.review);
      expect(f.payToday, 1710);
    });

    test('Fixed DPS duration: − / + by a month, or typed, 6 to 120', () {
      final f = _flow()..pick(SavingsProduct.dps);
      f.setAmount(30000);
      expect(f.monthRange, (min: 6, max: 120));
      expect(f.setMonths(5), isFalse);
      expect(f.setMonths(121), isFalse);
      expect(f.draftDays, isNull);
      f.stepTerm(1); // nothing picked: starts at the first band (6 months)
      expect(f.draftDays, 180);
      f.stepTerm(1);
      expect(f.draftDays, 210);
      expect(f.setMonths(17), isTrue);
      expect(f.draftDays, 510);
      f.stepTerm(-1);
      expect(f.draftDays, 480);
      f.setMonths(6);
      expect(f.canStepDown, isFalse);
      f.stepTerm(-1);
      expect(f.draftDays, 180);
      f.setMonths(120);
      f.stepTerm(1);
      expect(f.draftDays, 3600);
    });

    test('FD duration: − / + through every tenure, 15 days to 36 months', () {
      final f = _flow()..pick(SavingsProduct.fd);
      f
        ..setAmount(50000)
        ..chooseTerm(90)
        ..stepTerm(-1);
      expect(f.draftDays, 75);
      f.stepTerm(1);
      f.stepTerm(1);
      expect(f.draftDays, 120); // 4 months
      expect(f.monthRange, (min: 1, max: 36));
      expect(f.setMonths(13), isTrue);
      expect(f.draftDays, 390);
      expect(f.setMonths(37), isFalse);
    });

    test('Flexi duration: − / + by a month, 3 to 120', () {
      final f = _flow()..pick(SavingsProduct.flexi);
      expect(f.monthRange, (min: 3, max: 120));
      f
        ..chooseTerm(180)
        ..stepTerm(1);
      expect(f.draftDays, 210);
    });

    test('Fixed DPS: an instalment above the balance can’t continue', () {
      final f = SavingsFlow(balance: 1000, today: _today)..pick(SavingsProduct.dps);
      f
        ..setAmount(30000)
        ..chooseTerm(360)
        ..confirmTerm();
      expect(f.monthlyTooHigh, isTrue);
    });

    test('Flexi DPS: purpose → target → by when → auto debit → amount → day (auto debit only) → review', () {
      final f = _flow()..pick(SavingsProduct.flexi);
      expect(f.step, SavingsSteps.goal);
      f.setPurpose(' Eid ');
      expect(f.purpose, 'Eid');
      expect(f.step, SavingsSteps.amount);
      f.setAmount(100000);
      f
        ..chooseTerm(360)
        ..confirmTerm();
      expect(f.step, SavingsSteps.autoDebit);
      f.setAutoDebit(true);
      expect(f.step, SavingsSteps.monthly);
      expect(f.draftMonthly, f.suggestedMonthly);
      expect(f.reachesGoal, isTrue);
      f.setDraftMonthly(f.suggestedMonthly - 100);
      expect(f.reachesGoal, isFalse); // allowed, with a warning
      f.confirmMonthly();
      expect(f.step, SavingsSteps.day);
      f.setDebitDay(10);
      expect(f.step, SavingsSteps.review);
      expect(f.payToday, f.monthly);
    });

    test('Flexi DPS without auto debit: the amount is the first deposit, no debit day', () {
      final f = _flow()..pick(SavingsProduct.flexi);
      f
        ..setPurpose('Eid')
        ..setAmount(50000)
        ..chooseTerm(180)
        ..confirmTerm()
        ..setAutoDebit(false)
        ..confirmMonthly();
      expect(f.debits, isFalse);
      expect(f.step, SavingsSteps.review);
      expect(f.payToday, f.monthly);
    });

    test('Flexi DPS: a typed amount under the ৳5,000 total or over the balance is refused', () {
      final f = _flow()..pick(SavingsProduct.flexi);
      f
        ..setPurpose('Eid')
        ..setAmount(5000)
        ..chooseTerm(180)
        ..confirmTerm();
      expect(f.minMonthly, 840);
      expect(f.monthlyIssue(830), 'min');
      expect(f.monthlyIssue(840), isNull);
      expect(f.monthlyIssue(f.balance.toInt() + 1), 'balance');
    });

    test('duration tiles are the calculator’s rate bands', () {
      expect(
        [for (final b in termBands(SavingsProduct.fd)) bandLabel(b)],
        [
          '15–45 days',
          '60 days',
          '75–90 days',
          '4 months',
          '5–6 months',
          '7–12 months',
          '13–20 months',
          '21–30 months',
          '31–36 months',
        ],
      );
      expect(
        [for (final b in termBands(SavingsProduct.dps)) bandLabel(b)],
        ['6–18 months', '19–36 months', '37–48 months', '49–60 months', '61–120 months'],
      );
      expect([for (final b in termBands(SavingsProduct.flexi)) bandLabel(b)], ['3–120 months']);
      expect(bandOf(SavingsProduct.fd, 390), (from: 390, to: 600));
    });

    test('Cumulative needs a tenure over 12 months; a shorter FD is Non-Cumulative', () {
      final f = _flow()..pick(SavingsProduct.fd);
      f
        ..setAmount(50000)
        ..chooseTerm(720)
        ..confirmTerm()
        ..setPayout(Payout.cumulative);
      expect(f.cumulativeAllowed, isTrue);
      f
        ..editTerm()
        ..chooseTerm(360)
        ..confirmTerm();
      expect(f.cumulativeAllowed, isFalse);
      expect(f.payout, Payout.nonCumulative);
    });

    test('the account’s nominees apply automatically; an account without one can still open', () {
      final f = _flow()..pick(SavingsProduct.fd);
      expect(f.nominees, accountNominees);
      expect(f.nominee, accountNominees.first);
      expect(nomineeSummary(accountNominees), 'Rahima Begum and 2 more');
      expect(nomineeSummary(accountNominees.take(1).toList()), 'Rahima Begum (Mother)');
      expect(SavingsFlow(today: _today, nominees: const []).nominee, isNull);
    });

    test('amount issues: below the minimum, or (FD) more than the balance', () {
      final f = SavingsFlow(balance: 10000, today: _today)..pick(SavingsProduct.fd);
      expect(f.amountIssue(500), 'min');
      expect(f.amountIssue(20000), 'balance');
      expect(f.amountIssue(5000), isNull);
      f.pick(SavingsProduct.flexi);
      expect(f.amountIssue(4000), 'min');
      expect(f.amountIssue(50000), isNull);
    });

    test('switching product clears the answers that depend on it', () {
      final f = _flow()..pick(SavingsProduct.fd);
      f
        ..setAmount(50000)
        ..chooseTerm(360)
        ..confirmTerm()
        ..setRenewal(Renewal.withInterest);
      f.editProduct();
      expect(f.step, SavingsSteps.hub);
      f.pick(SavingsProduct.dps);
      expect(f.amount, isNull);
      expect(f.days, isNull);
      expect(f.renewal, Renewal.none);
      expect(f.step, SavingsSteps.amount);
    });

    test('Not sure?: money now → FD; monthly + flexible → Flexi; monthly + stick → Fixed DPS', () {
      final f = _flow()..startHelp();
      expect(f.step, SavingsSteps.help1);
      f.answerMoneyNow(true);
      expect(f.step, SavingsSteps.suggestion);
      expect(f.suggested, SavingsProduct.fd);
      f.editHelp(first: true);
      f.answerMoneyNow(false);
      expect(f.step, SavingsSteps.help2);
      f.answerFlexible(true);
      expect(f.suggested, SavingsProduct.flexi);
      f.editHelp(first: false);
      f.answerFlexible(false);
      expect(f.suggested, SavingsProduct.dps);
      f.pick(f.suggested);
      expect(f.step, SavingsSteps.amount);
    });

    test('opening gives a 13-digit scheme number, which titles the plan', () {
      final f = _flow()..pick(SavingsProduct.fd);
      f
        ..setAmount(50000)
        ..chooseTerm(360)
        ..confirmTerm();
      expect(f.title, 'Fixed Deposit');
      f.markOpened();
      expect(f.step, SavingsSteps.done);
      expect(f.accountNo, hasLength(13));
      expect(f.title, 'Fixed Deposit · ${f.accountNo}');
    });
  });
}
