import 'dart:math';

import 'package:flutter/foundation.dart';

import 'savings_products.dart';

/// Open Savings steps.
abstract final class SavingsSteps {
  static const hub = 'hub';
  static const help1 = 'help1';
  static const help2 = 'help2';
  static const suggestion = 'suggestion';
  static const goal = 'goal';
  static const amount = 'amount';
  static const term = 'term';
  static const autoDebit = 'autoDebit';
  static const monthly = 'monthly';
  static const day = 'day';
  static const review = 'review';
  static const done = 'done';
}

/// Open Savings' answers and which question is up. After the product (or
/// "Not sure?": two questions and a suggestion):
/// - Fixed Deposit: amount → duration → review.
/// - Fixed DPS: target → duration → the monthly instalment (worked out,
///   fixed) → debit day → review.
/// - Flexi DPS: purpose → target → by when → auto debit on or off → the
///   amount (worked out, or typed; monthly when auto debit is on, else the
///   first deposit) → debit day (auto debit only) → review.
/// How FD interest works, auto-renew and an optional purpose (FD, Fixed DPS)
/// are on the review; the account's nominees apply automatically and show
/// there, and can be changed for this savings. Tapping a pinned answer reopens its step.
class SavingsFlow extends ChangeNotifier {
  SavingsFlow({this.balance = 86000.35, DateTime? today, Random? random, List<Nominee> nominees = accountNominees})
    : today = today ?? DateTime.now(),
      _random = random ?? Random(),
      _accountNominees = nominees;

  final double balance;
  final DateTime today;
  final Random _random;

  SavingsProduct? product;

  /// "Not sure?": the answers so far.
  bool helping = false;
  bool? moneyNow;
  bool? flexible;

  /// What it's for: Flexi asks it as a step; FD and Fixed DPS on the review
  /// (optional). A chip or a typed word.
  String? purpose;

  /// The deposit (FD) or the target (Fixed DPS, Flexi DPS).
  int? amount;

  /// The tenure in days (a month is 30).
  int? days;

  /// The duration picked on the step, before Continue.
  int? draftDays;

  /// The monthly instalment (Fixed DPS: worked out; Flexi: adjustable).
  int? monthly;
  int? draftMonthly;

  /// Flexi: take the amount every month (then a debit day), or deposit any
  /// amount any time. Fixed DPS always debits.
  bool? autoDebit;

  /// DPS: the day of the month the instalment is taken.
  int? debitDay;

  // Review rows.
  Payout payout = Payout.nonCumulative;
  Renewal renewal = Renewal.none;

  /// The transaction account's nominees; they apply to this deposit unless
  /// one is picked for it on the review. Empty when none are on the account:
  /// the review says so, and opening still goes ahead.
  final List<Nominee> _accountNominees;

  /// A nominee picked on the review, for this savings only.
  Nominee? _own;
  bool get ownNominee => _own != null;

  List<Nominee> get nominees => _own == null ? _accountNominees : [_own!];
  Nominee? get nominee => nominees.firstOrNull;

  void setNominee(Nominee n) => _set(() => _own = n);

  /// A step reopened by tapping its pinned card.
  String? editing;

  bool opened = false;
  String? accountNo;
  DateTime? openedAt;

  void _set(VoidCallback f) {
    f();
    notifyListeners();
  }

  bool get isFlexi => product == SavingsProduct.flexi;
  bool get isFd => product == SavingsProduct.fd;
  bool get isDps => product == SavingsProduct.dps;

  /// Whole months of the tenure (DPS instalments).
  int? get months => days == null ? null : days! ~/ 30;

  String get step {
    if (opened) return SavingsSteps.done;
    if (editing != null) return editing!;
    final p = product;
    if (p == null) {
      if (!helping) return SavingsSteps.hub;
      if (moneyNow == null) return SavingsSteps.help1;
      if (moneyNow == false && flexible == null) return SavingsSteps.help2;
      return SavingsSteps.suggestion;
    }
    if (p == SavingsProduct.flexi && purpose == null) return SavingsSteps.goal;
    if (amount == null) return SavingsSteps.amount;
    if (days == null) return SavingsSteps.term;
    if (p == SavingsProduct.flexi && autoDebit == null) return SavingsSteps.autoDebit;
    if (p.monthly && monthly == null) return SavingsSteps.monthly;
    if (debits && debitDay == null) return SavingsSteps.day;
    return SavingsSteps.review;
  }

  // ── Product ──

  void pick(SavingsProduct p) => _set(() {
    if (p != product) {
      purpose = null;
      amount = null;
      days = null;
      draftDays = null;
      monthly = null;
      draftMonthly = null;
      debitDay = null;
      autoDebit = null;
      payout = Payout.nonCumulative;
      renewal = Renewal.none;
    }
    product = p;
    editing = null;
  });

  /// Back to the first screen (the pinned product card).
  void editProduct() => _set(() {
    product = null;
    helping = false;
    editing = null;
  });

  void startHelp() => _set(() {
    helping = true;
    moneyNow = null;
    flexible = null;
  });

  void answerMoneyNow(bool v) => _set(() {
    moneyNow = v;
    flexible = null;
  });

  void answerFlexible(bool v) => _set(() => flexible = v);

  /// Reopens a "Not sure?" question.
  void editHelp({required bool first}) => _set(() {
    if (first) moneyNow = null;
    flexible = null;
  });

  SavingsProduct get suggested => moneyNow == true
      ? SavingsProduct.fd
      : flexible == true
      ? SavingsProduct.flexi
      : SavingsProduct.dps;

  // ── Purpose ──

  /// Flexi's step, or the review's optional row (empty clears it there).
  void setPurpose(String g) => _set(() {
    final v = g.trim();
    purpose = v.isEmpty && !isFlexi ? null : v;
    editing = null;
  });

  void editGoal() => _set(() => editing = SavingsSteps.goal);

  // ── Amount ──

  /// Why [v] can't be used: 'min', 'balance', or null.
  String? amountIssue(int v) {
    final p = product!;
    if (v > 0 && v < p.min) return 'min';
    // The FD leaves the account today; a DPS target doesn't.
    if (p == SavingsProduct.fd && v > balance) return 'balance';
    return null;
  }

  void setAmount(int v) => _set(() {
    amount = v;
    if (p.monthly && days != null) _resetMonthly();
    editing = null;
  });

  SavingsProduct get p => product!;

  void editAmount() => _set(() => editing = SavingsSteps.amount);

  // ── Duration ──

  void chooseTerm(int d) => _set(() => draftDays = d);

  /// Every duration the − / + stepper walks through: FD's tenures, or each
  /// month from the product's shortest to its longest.
  List<int> get termOptions => isFd ? fdTenures : [for (var d = p.minDays; d <= p.maxDays; d += 30) d];

  /// − (dir < 0) or + (dir > 0): the next duration on offer. With nothing
  /// picked yet it starts from the first band.
  void stepTerm(int dir) => _set(() {
    final o = termOptions;
    final cur = draftDays;
    if (cur == null) {
      draftDays = termBands(p).first.from;
    } else if (dir > 0) {
      draftDays = o.firstWhere((d) => d > cur, orElse: () => o.last);
    } else {
      draftDays = o.lastWhere((d) => d < cur, orElse: () => o.first);
    }
  });

  bool get canStepDown => draftDays == null || draftDays! > termOptions.first;
  bool get canStepUp => draftDays == null || draftDays! < termOptions.last;

  /// Typed months: false (and nothing changes) when it isn't on offer.
  bool setMonths(int m) {
    if (!termOptions.contains(m * 30)) return false;
    chooseTerm(m * 30);
    return true;
  }

  /// The months that can be typed, e.g. 1–36 for FD, 6–120 for Fixed DPS.
  ({int min, int max}) get monthRange {
    final months = [
      for (final d in termOptions)
        if (d % 30 == 0) d ~/ 30,
    ];
    return (min: months.first, max: months.last);
  }

  void confirmTerm() => _set(() {
    days = draftDays;
    // Cumulative needs a tenure over 12 months.
    if (isFd && !cumulativeAllowed) payout = Payout.nonCumulative;
    if (p.monthly) _resetMonthly();
    editing = null;
  });

  void editTerm() => _set(() {
    draftDays = days;
    editing = SavingsSteps.term;
  });

  // ── Monthly amount ──

  /// The monthly amount that reaches the target, after tax, by the chosen date.
  int get suggestedMonthly => monthlyFor(p, amount!, days!, from: today);

  void _resetMonthly() {
    monthly = null;
    draftMonthly = suggestedMonthly;
  }

  /// The least a month can be: the calculator's ৳5,000 total, in ৳10 steps.
  int get minMonthly => ((p.min / months!) / 10).ceil() * 10;

  /// Flexi: a typed amount instead of the worked-out one.
  void setDraftMonthly(int v) => _set(() => draftMonthly = v);

  /// Why a typed Flexi amount can't be used: 'min', 'balance', or null.
  String? monthlyIssue(int v) {
    if (v < minMonthly) return 'min';
    if (v > balance) return 'balance';
    return null;
  }

  /// What [draftMonthly] adds up to at maturity, paid every month.
  Projection get draftPlan => project(p, draftMonthly ?? suggestedMonthly, days!, from: today);

  bool get reachesGoal => draftPlan.net >= amount!;

  /// The first instalment or deposit leaves today, so it can't be more than
  /// the balance.
  bool get monthlyTooHigh => (draftMonthly ?? suggestedMonthly) > balance;

  /// Whether a debit day is asked: Fixed DPS always; Flexi with auto debit.
  bool get debits => isDps || (isFlexi && autoDebit == true);

  // ── Flexi: auto debit ──

  void setAutoDebit(bool on) => _set(() {
    autoDebit = on;
    if (!on) debitDay = null;
    editing = null;
  });

  void editAutoDebit() => _set(() => editing = SavingsSteps.autoDebit);

  void confirmMonthly() => _set(() {
    monthly = draftMonthly ?? suggestedMonthly;
    editing = null;
  });

  void editMonthly() => _set(() {
    draftMonthly = monthly;
    editing = SavingsSteps.monthly;
  });

  // ── Debit day ──

  void setDebitDay(int d) => _set(() {
    debitDay = d.clamp(1, maxDebitDay);
    editing = null;
  });

  void editDebitDay() => _set(() => editing = SavingsSteps.day);

  // ── Review rows ──

  bool get cumulativeAllowed => (days ?? 0) > cumulativeAfterDays;

  void setPayout(Payout v) => _set(() => payout = v);

  void setRenewal(Renewal v) => _set(() => renewal = v);

  /// "Fixed DPS · 2101234567890" once opened; the product before.
  String get title => accountNo == null ? p.name : '${p.name} · $accountNo';

  // ── Projections ──

  /// What goes in each time: the deposit (FD) or the monthly amount.
  int get _instalment => p.monthly ? monthly! : amount!;

  /// The estimate while picking a duration, for FD.
  Projection? get projection {
    final d = draftDays;
    if (product == null || amount == null || d == null || !isFd) return null;
    return project(p, amount!, d, payout: payout, from: today);
  }

  /// The confirmed plan.
  Projection get plan => project(p, _instalment, days!, payout: payout, from: today);

  /// What leaves the account today: the deposit, or the first instalment.
  int get payToday => _instalment;

  void markOpened() => _set(() {
    opened = true;
    openedAt = DateTime.now();
    accountNo = newSchemeNumber(_random);
  });
}

/// A 13-digit scheme number ("2101234567890").
String newSchemeNumber(Random r) => List.generate(13, (i) => i == 0 ? '2' : '${r.nextInt(10)}').join();
