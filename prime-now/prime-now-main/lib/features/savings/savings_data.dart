import 'package:flutter/foundation.dart';

import 'savings_flow.dart';
import 'savings_products.dart';
import '../business/business_mode.dart' show inBusiness;
import '../dashboard/data/latest_release.dart' show inLatest;

/// Where a savings stands. Running, due (a DPS instalment within
/// [dueSoonDays]) and overdue show under Running.
enum HoldingStatus {
  running,
  due,
  overdue,
  matured,
  closed;

  bool get needsAction => this == due || this == overdue;
  bool get isRunning => this == running || this == due || this == overdue;
}

/// A DPS instalment counts as due this many days ahead.
const dueSoonDays = 3;

/// A Fixed Deposit, Fixed DPS or Flexi DPS the customer holds. Mocked until
/// the Savings API lands.
class SavingsHolding {
  SavingsHolding({
    required this.id,
    required this.product,
    this.purpose,
    required this.rate,
    required this.saved,
    required this.opened,
    required this.maturity,
    int? days,
    this.payout = Payout.nonCumulative,
    this.renewal = Renewal.none,
    this.autoDebit = true,
    this.monthly,
    this.paid = 0,
    this.total = 0,
    this.nextDue,
    this.debitFrom = '4135', // Smart Savers, the demo's main account
    this.target,
    this.interestSoFar = 0,
    this.closed = false,
    this.closedOn,
    this.nominee,
    this.debitDay,
  }) : days = days ?? ((maturity.year - opened.year) * 12 + maturity.month - opened.month) * 30;

  /// Its 13-digit scheme number.
  final String id;
  final SavingsProduct product;

  /// What it's for (Eid, Travel…), when the customer said.
  final String? purpose;

  /// Yearly %.
  final double rate;

  /// What's in: the FD's principal, or the instalments paid.
  double saved;
  final DateTime opened;
  final DateTime maturity;

  /// The tenure, in days (a month is 30).
  final int days;

  /// FD: Non-Cumulative or Cumulative interest (changeable while running).
  Payout payout;

  /// FD: what happens at maturity (changeable while running).
  Renewal renewal;

  /// Flexi: the monthly amount is taken automatically (else the customer
  /// deposits any amount, any time). Fixed DPS always debits.
  final bool autoDebit;

  /// DPS: the instalment (Flexi: the monthly amount, or the first deposit
  /// without auto debit).
  final int? monthly;

  /// DPS: instalments paid of [total].
  int paid;
  final int total;

  /// DPS: when the next instalment is taken.
  DateTime? nextDue;

  /// The account instalments come from (last 4).
  final String debitFrom;

  /// Flexi: the goal amount.
  final int? target;

  /// Interest earned so far.
  final double interestSoFar;
  bool closed;

  /// When it was closed early (null: it ran to maturity).
  DateTime? closedOn;
  final Nominee? nominee;

  /// DPS with auto debit: the day of the month instalments are taken (null:
  /// the opening day, as the demo holdings are).
  final int? debitDay;

  /// When instalment [i] went in: the first on the opening day, the rest on
  /// the debit day of each following month.
  DateTime instalmentOn(int i) =>
      i == 0 || debitDay == null ? addMonths(opened, i) : DateTime(opened.year, opened.month + i, debitDay!);

  bool get isFd => product == SavingsProduct.fd;
  bool get isFlexi => product == SavingsProduct.flexi;

  /// "Fixed DPS · 2101234567890".
  String get title => '${product.name} · $id';

  /// Whole months of the tenure.
  int get months => days ~/ 30;

  HoldingStatus statusOn(DateTime today) {
    if (closed) return HoldingStatus.closed;
    if (!_day(maturity).isAfter(_day(today))) return HoldingStatus.matured;
    final due = nextDue;
    if (due != null && !isFlexi) {
      final days = daysUntil(today, due);
      if (days < 0) return HoldingStatus.overdue;
      if (days <= dueSoonDays) return HoldingStatus.due;
    }
    return HoldingStatus.running;
  }

  /// How far along: time to maturity (FD), instalments (Fixed DPS) or the
  /// goal (Flexi).
  double progressOn(DateTime today) {
    if (isFlexi) return (saved / target!).clamp(0, 1);
    if (!isFd) return total == 0 ? 0 : (paid / total).clamp(0, 1);
    final all = maturity.difference(opened).inDays;
    return all <= 0 ? 1 : (_day(today).difference(opened).inDays / all).clamp(0, 1);
  }

  /// What it's worth at maturity, before tax on interest (core banking takes
  /// that at closing; the backend's figure later).
  double get atEnd => plan.beforeTax;

  /// The plan to maturity: what goes in, the interest, and tax on it.
  Projection get plan => isFd
      ? project(product, saved.round(), days, payout: payout, from: opened)
      : project(product, monthly!, days, from: opened);

  /// Closing early today: [amount] of an FD's principal (the rest keeps
  /// saving), or everything for a DPS. The interest it has earned (an
  /// estimate, see [closeValueOn]), tax on that interest at the rate the
  /// tax return on file sets, and what reaches the account.
  CloseQuote closeQuote(DateTime today, {double? amount}) {
    final w = isFd ? (amount ?? saved).clamp(0, saved).toDouble() : saved;
    final held = _day(today).difference(opened).inDays;
    final interest = isFd
        ? fdCloseValue(w, held) - w
        : isFlexi
        ? interestSoFar
        : closeValueOn(today) - saved;
    final taxRate = taxReturnOnFile ? taxWithReturn : taxNoReturn;
    final tax = (interest * taxRate * 100).round() / 100;
    return (
      withdraw: w,
      interest: interest,
      rate: isFd ? fdEarlyRate(held) : (isFlexi ? rate : dpsEarlyRate),
      taxRate: taxRate,
      tax: tax,
      receive: w + interest - tax,
      remaining: saved - w,
    );
  }

  /// Days until maturity (0 once there).
  int daysLeftOn(DateTime today) => daysUntil(today, maturity).clamp(0, 1 << 30);

  /// What closing today pays, before tax (an estimate: early-closure rules
  /// are placeholders until the Savings API). FD: a lower rate for the time
  /// held; Fixed DPS: the instalments at a savings rate; Flexi: everything
  /// in plus the interest so far, no charge.
  double closeValueOn(DateTime today) {
    if (isFd) return fdCloseValue(saved, _day(today).difference(opened).inDays);
    if (isFlexi) return saved + interestSoFar;
    return dpsCloseValue(each: monthly!, paidOn: [for (var i = 0; i < paid; i++) instalmentOn(i)], today: _day(today));
  }

  /// Payments in (DPS), newest first. An FD pays its interest at maturity.
  List<({DateTime date, double amount})> historyOn(DateTime today) {
    if (isFd) return const [];
    final each = isFlexi ? saved / (paid == 0 ? 1 : paid) : monthly!.toDouble();
    return [for (var i = 0; i < paid; i++) (date: instalmentOn(i), amount: each)].reversed.toList();
  }
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Whole days from [today] to [d] (negative once past).
int daysUntil(DateTime today, DateTime d) => _day(d).difference(_day(today)).inDays;

/// What closing early pays (see [SavingsHolding.closeQuote]).
typedef CloseQuote = ({
  double withdraw,
  double interest,
  double rate,
  double taxRate,
  double tax,
  double receive,
  double remaining,
});

/// The customer's savings: the mock store until the Savings API. Paying,
/// renewing and opening update it; the dev switch empties or refills it.
class SavingsBook extends ChangeNotifier {
  SavingsBook({this.fixedToday, bool demo = true}) {
    if (demo) holdings.addAll(mockHoldings(today));
  }

  /// A fixed date (tests, screenshots); otherwise now.
  final DateTime? fixedToday;
  DateTime get today => fixedToday ?? DateTime.now();

  final holdings = <SavingsHolding>[];

  /// The dev switch: "Has savings" / "No savings".
  bool get hasDemo => holdings.isNotEmpty;
  set hasDemo(bool v) {
    holdings
      ..clear()
      ..addAll(v ? mockHoldings(today) : const []);
    notifyListeners();
  }

  SavingsHolding? byId(String id) => holdings.where((h) => h.id == id).firstOrNull;

  HoldingStatus status(SavingsHolding h) => h.statusOn(today);

  /// Anything not closed: Savings opens My Savings instead of the hub.
  bool get hasActive => holdings.any((h) => !h.closed);

  /// Action needed first (overdue, due, matured), then by maturity.
  List<SavingsHolding> get ordered {
    int rank(SavingsHolding h) => switch (status(h)) {
      HoldingStatus.overdue => 0,
      HoldingStatus.due => 1,
      HoldingStatus.matured => 2,
      HoldingStatus.running => 3,
      HoldingStatus.closed => 4,
    };
    return [...holdings]..sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : a.maturity.compareTo(b.maturity);
    });
  }

  List<SavingsHolding> get running => ordered.where((h) => status(h).isRunning).toList();

  /// Done: matured or closed. The money is credited to the account
  /// automatically, so there's nothing to renew or withdraw.
  List<SavingsHolding> get matured => ordered.where((h) => !status(h).isRunning).toList();

  /// Running and matured.
  List<SavingsHolding> get active => ordered.where((h) => !h.closed).toList();

  /// What's still saved: matured money is already in the account.
  double get totalSaved => running.fold(0, (s, h) => s + h.saved);
  double get interestSoFar => running.fold(0, (s, h) => s + h.interestSoFar);

  /// DPS instalments due soon or overdue.
  int get dueCount => active.where((h) {
    final s = status(h);
    return s == HoldingStatus.due || s == HoldingStatus.overdue;
  }).length;

  /// Pays into a DPS: one instalment (Fixed), or any amount (Flexi; a full
  /// instalment or more counts as this month's).
  void pay(SavingsHolding h, double amount) {
    h.saved += amount;
    if (!h.isFlexi || amount >= (h.monthly ?? 0)) {
      h.paid += 1;
      if (h.nextDue != null) h.nextDue = addMonths(h.nextDue!, 1);
    }
    notifyListeners();
  }

  /// Closes [h] early, or for an FD takes out [amount] (less than all of it
  /// leaves the rest saving). The money goes to the account.
  void closeEarly(SavingsHolding h, double amount) {
    if (h.isFd && amount < h.saved) {
      h.saved -= amount;
    } else {
      h.closed = true;
      h.closedOn = _day(today);
    }
    notifyListeners();
  }

  /// An FD's interest, changed while it runs: the plan is worked out again
  /// from the day it opened.
  void setPayout(SavingsHolding h, Payout v) {
    h.payout = v;
    notifyListeners();
  }

  /// An FD's auto-renew, changed while it runs.
  void setRenewal(SavingsHolding h, Renewal v) {
    h.renewal = v;
    notifyListeners();
  }

  void add(SavingsHolding h) {
    holdings.add(h);
    notifyListeners();
  }

  /// A holding changed in place.
  void changed() => notifyListeners();
}

/// The savings [f] just opened: the first deposit or instalment is in.
SavingsHolding holdingFromFlow(SavingsFlow f) {
  final p = f.product!;
  final opened = DateTime(f.today.year, f.today.month, f.today.day);
  final monthly = p.monthly ? f.monthly! : null;
  DateTime? next;
  if (monthly != null && f.debits) {
    final day = f.debitDay ?? opened.day;
    next = DateTime(opened.year, opened.month + 1, day);
  }
  final plan = f.plan;
  return SavingsHolding(
    id: f.accountNo ?? 'new',
    product: p,
    purpose: f.purpose,
    rate: plan.rate,
    saved: (monthly ?? f.amount!).toDouble(),
    opened: opened,
    maturity: plan.maturity,
    days: f.days,
    payout: f.payout,
    renewal: f.renewal,
    autoDebit: !f.isFlexi || f.autoDebit == true,
    monthly: monthly,
    paid: monthly == null ? 0 : 1,
    total: monthly == null ? 0 : f.months!,
    nextDue: next,
    target: p.monthly ? f.amount : null,
    nominee: f.nominee,
    debitDay: next == null ? null : f.debitDay ?? opened.day,
  );
}

/// The app's savings (mock, in memory).
final personalSavingsBook = SavingsBook();

/// The business's savings: none yet.
final businessSavingsBook = SavingsBook(demo: false);

/// The savings of the mode the app is in.
SavingsBook get savingsBook => inBusiness
    ? businessSavingsBook
    : inLatest
    ? latestSavingsBook
    : personalSavingsBook;

final _latestOpened = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day - 2);

/// Latest release's savings: one small FD that has earned ৳2 so far.
final latestSavingsBook = SavingsBook(demo: false)
  ..add(
    SavingsHolding(
      id: '2104417730215',
      product: SavingsProduct.fd,
      // A one-year FD at the bank's rate, opened two days ago: ৳2 so far.
      rate: fdRate(360),
      saved: 5000,
      opened: _latestOpened,
      maturity: DateTime(_latestOpened.year + 1, _latestOpened.month, _latestOpened.day),
      interestSoFar: 2,
    ),
  );

/// Five holdings around [today]: a Fixed DPS due in 2 days, a Cumulative FD,
/// a Flexi goal, a matured FD and a closed DPS. Rates from the slabs.
List<SavingsHolding> mockHoldings(DateTime today) {
  final t = _day(today);
  final dpsDue = t.add(const Duration(days: 2));
  final fdMatures = addMonths(t, 5);
  final flexiNext = t.add(const Duration(days: 26));
  final maturedOn = t.subtract(const Duration(days: 3));
  return [
    SavingsHolding(
      id: '2105503317846',
      product: SavingsProduct.dps,
      purpose: 'Home',
      rate: dpsRate(1080, 5000 * 36),
      saved: 40000,
      opened: addMonths(dpsDue, -8),
      maturity: addMonths(dpsDue, 28),
      monthly: 5000,
      paid: 8,
      total: 36,
      target: 190000,
      nextDue: dpsDue,
      interestSoFar: 1180,
      nominee: accountNominees[0],
    ),
    SavingsHolding(
      id: '2104410584302',
      product: SavingsProduct.fd,
      rate: fdRate(540),
      saved: 150000,
      opened: addMonths(fdMatures, -18),
      maturity: fdMatures,
      payout: Payout.cumulative,
      renewal: Renewal.principal,
      interestSoFar: 15400,
      nominee: accountNominees[0],
    ),
    SavingsHolding(
      id: '2106607712059',
      product: SavingsProduct.flexi,
      purpose: 'Eid',
      rate: flexiRateFor(18500),
      saved: 18500,
      opened: addMonths(flexiNext, -6),
      maturity: addMonths(flexiNext, 4),
      monthly: 3000,
      paid: 6,
      total: 10,
      nextDue: flexiNext,
      target: 30000,
      interestSoFar: 160,
    ),
    SavingsHolding(
      id: '2104414106733',
      product: SavingsProduct.fd,
      purpose: 'Education',
      rate: fdRate(720),
      saved: 38000,
      opened: addMonths(maturedOn, -24),
      maturity: maturedOn,
      interestSoFar: 8170,
      nominee: accountNominees[2],
    ),
    SavingsHolding(
      id: '2105502289410',
      product: SavingsProduct.dps,
      rate: dpsRate(360, 2000 * 12),
      saved: 24000,
      opened: addMonths(t, -21),
      maturity: addMonths(t, -9),
      monthly: 2000,
      paid: 12,
      total: 12,
      target: 24500,
      interestSoFar: 860,
      closed: true,
    ),
  ];
}
