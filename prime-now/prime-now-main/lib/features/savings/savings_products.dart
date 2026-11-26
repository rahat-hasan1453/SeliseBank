import 'dart:math' as math;

/// The three savings products a customer can open. Rates and formulas follow
/// Prime Bank's FD / DPS maturity calculator (demo-fd-dps.vercel.app): a
/// 30-day month and a 360-day year, rates looked up from slabs. Tenures are in
/// days throughout (a month is 30 days). Mocked until the Savings API.
enum SavingsProduct {
  fd(
    name: 'Fixed Deposit',
    title: 'Fixed Deposit (FD)',
    plain: 'Put in a lump sum once and earn the highest rate.',
    tiles: [90, 180, 360, 720, 1080],
    minDays: 15,
    maxDays: 1080,
    min: 1000,
    minLabel: 'minimum',
    question: 'How much do you want to deposit?',
    hint: 'Minimum ৳1,000. It’s taken from your account today.',
    amountLabel: 'Deposit',
    quick: [50000, 100000, 200000],
  ),
  dps(
    name: 'Fixed DPS',
    title: 'Fixed DPS',
    plain: 'Save the same amount every month. Steady, disciplined growth.',
    tiles: [360, 720, 1080, 1800],
    minDays: 180,
    maxDays: 3600,
    min: 5000,
    minLabel: 'min target',
    question: 'How much do you want to save?',
    hint: 'Minimum ৳5,000. This is what you’ll have at maturity.',
    amountLabel: 'Target',
    quick: [30000, 50000, 100000],
  ),
  flexi(
    name: 'Flexi DPS',
    title: 'Flexi DPS',
    plain: 'Tell us your target and we work out the monthly amount.',
    tiles: [180, 360, 720, 1080, 1800],
    minDays: 90,
    maxDays: 3600,
    min: 5000,
    minLabel: 'min target',
    question: 'How much do you need?',
    hint: 'Minimum ৳5,000. You can change it later.',
    amountLabel: 'Target',
    quick: [50000, 100000, 300000],
  );

  const SavingsProduct({
    required this.name,
    required this.title,
    required this.plain,
    required this.tiles,
    required this.minDays,
    required this.maxDays,
    required this.min,
    required this.minLabel,
    required this.question,
    required this.hint,
    required this.amountLabel,
    required this.quick,
  });

  final String name;

  /// The first screen's card header ("Fixed Deposit (FD)").
  final String title;

  /// What it is, in one plain sentence.
  final String plain;

  /// The durations offered as tiles (days), shortest first; "Other" offers
  /// the rest ([fdTenures] for FD, any month for DPS).
  final List<int> tiles;
  final int minDays;
  final int maxDays;

  /// Minimum deposit (FD) or target (Fixed DPS, Flexi DPS).
  final int min;
  final String minLabel;

  /// "How much…?" and its subtitle; the pinned card's label.
  final String question;
  final String hint;
  final String amountLabel;
  final List<int> quick;

  bool get monthly => this != fd;

  /// How money goes in, for the first screen's chips: once, monthly, and
  /// whether it can come out any time.
  bool get once => this == fd;
  bool get withdrawAnytime => this == flexi;

  /// The lowest and highest yearly rate the slabs offer.
  double get lowRate => _rates(this).reduce(math.min);
  double get highRate => _rates(this).reduce(math.max);
}

List<double> _rates(SavingsProduct p) => switch (p) {
  SavingsProduct.fd => [for (final s in _fdSlabs) s.rate],
  SavingsProduct.dps => [for (final s in _dpsSlabs) ...s.rates],
  SavingsProduct.flexi => [for (final s in _flexiSlabs) s.rate],
};

// ── Rate slabs (the calculator's tables) ──

/// FD: a rate for each offered tenure, from ৳1,000.
const _fdSlabs = <({int days, double rate})>[
  (days: 15, rate: 3),
  (days: 30, rate: 3),
  (days: 45, rate: 3),
  (days: 60, rate: 7.25),
  (days: 75, rate: 9.25),
  (days: 90, rate: 9.25),
  (days: 120, rate: 9.5),
  (days: 150, rate: 9),
  (days: 180, rate: 9),
  (days: 210, rate: 10),
  (days: 240, rate: 10),
  (days: 270, rate: 10),
  (days: 300, rate: 10),
  (days: 330, rate: 10),
  (days: 360, rate: 10),
  (days: 390, rate: 8),
  (days: 420, rate: 8),
  (days: 450, rate: 8),
  (days: 480, rate: 8),
  (days: 510, rate: 8),
  (days: 540, rate: 8),
  (days: 570, rate: 8),
  (days: 600, rate: 8),
  (days: 630, rate: 10.75),
  (days: 660, rate: 10.75),
  (days: 690, rate: 10.75),
  (days: 720, rate: 10.75),
  (days: 750, rate: 10.75),
  (days: 780, rate: 10.75),
  (days: 810, rate: 10.75),
  (days: 840, rate: 10.75),
  (days: 870, rate: 10.75),
  (days: 900, rate: 10.75),
  (days: 930, rate: 11),
  (days: 960, rate: 11),
  (days: 990, rate: 11),
  (days: 1020, rate: 11),
  (days: 1050, rate: 11),
  (days: 1080, rate: 11),
];

/// Every FD tenure on offer (days), shortest first.
final fdTenures = [for (final s in _fdSlabs) s.days];

/// Fixed DPS: by tenure (days) and the total put in (instalment × months):
/// up to ৳50,000, ৳50,001–5,00,000, above ৳5,00,000.
const _dpsSlabs = <({int from, int to, List<double> rates})>[
  (from: 180, to: 540, rates: [5.5, 6, 7]),
  (from: 570, to: 1080, rates: [6, 6.5, 7.5]),
  (from: 1110, to: 1440, rates: [6.5, 7, 8]),
  (from: 1470, to: 1800, rates: [7, 7.5, 8]),
  (from: 1830, to: 3600, rates: [7.5, 8, 8.5]),
];

/// Flexi DPS: by the total put in, for 3 to 120 months.
const _flexiSlabs = <({double from, double rate})>[
  (from: 2000000, rate: 6),
  (from: 500000, rate: 5.5),
  (from: 50000, rate: 4.5),
  (from: 0, rate: 4),
];

/// FD's yearly rate (%) for [days] (the slab's own tenure).
double fdRate(int days) => (_fdSlabs.where((s) => s.days == days).firstOrNull ?? _fdSlabs.first).rate;

/// A range of tenures (days) sharing one row of the rate table: a duration
/// tile on the Open Savings step.
typedef TermBand = ({int from, int to});

/// The duration tiles, one per rate band of the calculator's table: FD's 9
/// (15–45 days … 31–36 months), Fixed DPS's 5 (6–18 … 61–120 months) and
/// Flexi's one (3–120 months; its rate goes by the amount, not the time).
List<TermBand> termBands(SavingsProduct p) => switch (p) {
  SavingsProduct.fd => _fdBands(),
  SavingsProduct.dps => [for (final s in _dpsSlabs) (from: s.from, to: s.to)],
  SavingsProduct.flexi => [(from: p.minDays, to: p.maxDays)],
};

/// FD's tenures grouped where the rate stays the same.
List<TermBand> _fdBands() {
  final out = <TermBand>[];
  for (var i = 0; i < _fdSlabs.length; i++) {
    final s = _fdSlabs[i];
    if (i > 0 && _fdSlabs[i - 1].rate == s.rate) {
      out[out.length - 1] = (from: out.last.from, to: s.days);
    } else {
      out.add((from: s.days, to: s.days));
    }
  }
  return out;
}

/// The band holding [days], if any.
TermBand? bandOf(SavingsProduct p, int days) => termBands(p).where((b) => b.from <= days && days <= b.to).firstOrNull;

/// "15–45 days", "60 days", "5–6 months", "4 months", "61–120 months".
String bandLabel(TermBand b) {
  if (b.to <= 90) return b.from == b.to ? '${b.from} days' : '${b.from}–${b.to} days';
  final (a, z) = (b.from ~/ 30, b.to ~/ 30);
  return a == z ? '$a months' : '$a–$z months';
}

/// Fixed DPS's yearly rate (%) for [days] and the total put in.
double dpsRate(int days, double principal) {
  final slab = _dpsSlabs.where((s) => s.from <= days && days <= s.to).firstOrNull ?? _dpsSlabs.first;
  final band = principal <= 50000 ? 0 : (principal <= 500000 ? 1 : 2);
  return slab.rates[band];
}

/// Flexi DPS's yearly rate (%) for a balance or total.
double flexiRateFor(double principal) => _flexiSlabs.firstWhere((s) => principal > s.from || s.from == 0).rate;

// ── Placeholders, not in the calculator ──

/// Fixed DPS: the fee for a missed monthly instalment (৳).
const dpsLateFee = 50;

/// How FD interest works. Non-Cumulative: simple interest, paid at maturity.
/// Cumulative: added every 3 months so it earns interest too (over 12 months).
enum Payout {
  nonCumulative('Non-Cumulative', 'Simple interest on your deposit, paid with it at maturity'),
  cumulative('Cumulative', 'Interest is added to your deposit every 3 months, so it earns interest too');

  const Payout(this.label, this.line);
  final String label;
  final String line;
}

/// What happens to an FD at maturity, chosen when opening.
enum Renewal {
  none('Do not renew', 'Principal and interest go to your account at maturity.'),
  principal('Renew principal only', 'The principal opens again for the same term; the interest goes to your account.'),
  withInterest('Renew principal with interest', 'Principal and interest open again together for the same term.');

  const Renewal(this.label, this.line);
  final String label;
  final String line;
}

// ── Closing early (placeholders: not in the calculator) ──

/// FD closed early: no interest under 3 months held; otherwise the rate for
/// the longest tenure held, less this many percentage points.
const fdEarlyCut = 1.0;
const fdEarlyMinDays = 90;

/// Fixed DPS closed early: the instalments earn this savings rate (%).
const dpsEarlyRate = 2.0;

/// FD: the yearly rate (%) paid when closed after [held] days.
double fdEarlyRate(int held) {
  if (held < fdEarlyMinDays) return 0;
  final t = fdTenures.lastWhere((d) => d <= held, orElse: () => fdTenures.first);
  return math.max(0, fdRate(t) - fdEarlyCut);
}

/// What an FD of [principal] pays if closed after [held] days, before tax.
double fdCloseValue(double principal, int held) => principal + _interest(principal, fdEarlyRate(held) / 100, held);

/// What a Fixed DPS pays if closed today, before tax: each instalment with
/// [dpsEarlyRate] simple interest from the day it went in.
double dpsCloseValue({required int each, required List<DateTime> paidOn, required DateTime today}) {
  var v = 0.0;
  for (final d in paidOn) {
    final held = math.max(0, today.difference(d).inDays);
    v += each + _interest(each.toDouble(), dpsEarlyRate / 100, held);
  }
  return v;
}

/// Cumulative FD needs a tenure over 12 months.
const cumulativeAfterDays = 360;

/// Tax on interest: 15% without a tax return on file, 10% with one.
const taxNoReturn = .15;
const taxWithReturn = .10;

/// The calculator's tax withheld while a Cumulative FD compounds (added back
/// at maturity) and while a Fixed DPS compounds.
const _fdCompoundTax = .10;
const _dpsCompoundTax = .15;

/// Whether the customer has a tax return on their profile (mock until the
/// profile API). Core banking deducts tax on interest when a deposit closes,
/// at the rate the profile has then, so the app shows figures before tax and
/// only uses this to remind people to upload.
bool taxReturnOnFile = false;

/// A projection at maturity. Headline figures are before tax: tax on interest
/// is deducted at closing, at 10% or 15% depending on the profile then.
class Projection {
  const Projection({
    required this.product,
    required this.days,
    required this.rate,
    required this.deposit,
    required this.gross,
    required this.maturity,
    required this.points,
    this.monthly,
  });

  final SavingsProduct product;

  /// The tenure, in days.
  final int days;
  int get months => days ~/ 30;

  /// Yearly %.
  final double rate;

  /// Everything put in.
  final double deposit;

  /// Interest before tax.
  final double gross;
  final DateTime maturity;

  /// The value month by month, for the growth chart.
  final List<GrowthPoint> points;

  /// DPS instalment.
  final int? monthly;

  /// What it pays at maturity before tax on interest.
  double get beforeTax => deposit + gross;

  /// Tax on interest at [rate], and what's left after it.
  double taxAt(double rate) => gross * rate;
  double afterTax(double rate) => beforeTax - taxAt(rate);

  /// After 15% tax: the cautious figure, for working out a target.
  double get tax => taxAt(taxNoReturn);
  double get net => afterTax(taxNoReturn);

  /// What a tax return would save.
  double get taxReturnSaving => gross * (taxNoReturn - taxWithReturn);
}

/// One point of the growth chart: what's been put in and the interest so far,
/// before tax.
typedef GrowthPoint = ({int month, double deposit, double interest});

DateTime addMonths(DateTime d, int m) => DateTime(d.year, d.month + m, d.day);

/// The maturity date: whole months on the calendar, otherwise days.
DateTime maturityFor(DateTime open, int days) {
  final d = DateTime(open.year, open.month, open.day);
  return days % 30 == 0 ? addMonths(d, days ~/ 30) : d.add(Duration(days: days));
}

double _r2(double v) => (v * 100).round() / 100;

/// Interest on [amount] at yearly [rate] (a fraction) for [days], to the paisa.
double _interest(double amount, double rate, int days) => _r2(amount * rate * days / 360);

/// FD Non-Cumulative: simple interest over the tenure.
double _fdSimple(double p, double rate, int days) => p * rate * days / (360 * 100);

/// FD Cumulative: interest added each 90-day period (the first from the open
/// day to the end of its third month), with 10% tax held back and returned at
/// maturity.
({double total, List<double> byPeriodEnd, List<int> periodDays}) _fdCumulative(
  double p,
  double rate,
  int months,
  DateTime open,
) {
  final periods = <int>[];
  final first = 30 - open.day + 1 + 2 * 30;
  var sum = first;
  periods.add(first);
  while (sum + 90 <= months * 30) {
    periods.add(90);
    sum += 90;
  }
  if (months * 30 - sum > 0) periods.add(months * 30 - sum);
  var v = p, held = 0.0;
  final totals = <double>[];
  for (final w in periods) {
    final b = v * rate * w / (100 * 360);
    final tax = double.parse((b * _fdCompoundTax).toStringAsFixed(2));
    v += double.parse(b.toStringAsFixed(2)) - tax;
    held += tax;
    totals.add(_r2(v + held));
  }
  return (total: _r2(v + held), byPeriodEnd: totals, periodDays: periods);
}

/// Fixed DPS: the value after [n] instalments of [each] at yearly [rate] (%),
/// day by day: the first month from the open day, later instalments on the
/// 5th, 15% tax held back each month and returned at maturity. Returns the
/// value before tax and the tax held back.
({double value, double tax}) _dpsValue(double each, double rate, int n, DateTime open) {
  final a = rate / 100;
  final first = 30 - open.day + 1;
  const late = 30 - 5;
  var bal = 0.0, interest = 0.0, tax = 0.0, held = 0.0;
  for (var m = 1; m <= n + 1; m++) {
    if (m == 1) {
      bal = each;
      interest = _interest(bal, a, first);
    } else if (m <= n) {
      final start = bal + interest - tax;
      final before = _interest(start, a, 5);
      final after = _interest(start + each, a, late);
      bal = _r2(start + each);
      interest = _r2(before + after);
    } else {
      bal = _r2(bal + interest - tax);
      interest = _interest(bal, a, 30 - first);
    }
    tax = _r2(interest * _dpsCompoundTax);
    held += tax;
  }
  return (value: _r2(bal + interest - tax + held), tax: held);
}

/// Flexi DPS: each instalment goes in, then the month's interest at the slab
/// for the balance so far (balance × rate / 1200). Returns the value after
/// each month and the last rate used.
({List<double> values, double rate}) _flexiValues(double each, int n) {
  var bal = 0.0, rate = flexiRateFor(each);
  final values = <double>[];
  for (var m = 1; m <= n; m++) {
    bal += each;
    rate = flexiRateFor(bal);
    bal += bal * rate / 1200;
    values.add(bal);
  }
  return (values: values, rate: rate);
}

/// The estimate shown before opening. [amount] is the deposit (FD) or the
/// monthly instalment (Fixed DPS, Flexi DPS); [days] the tenure.
Projection project(SavingsProduct p, int amount, int days, {Payout payout = Payout.nonCumulative, DateTime? from}) {
  final open = from ?? DateTime.now();
  final maturity = maturityFor(open, days);
  final months = days ~/ 30;
  switch (p) {
    case SavingsProduct.fd:
      final rate = fdRate(days);
      final principal = amount.toDouble();
      if (payout == Payout.cumulative && days > cumulativeAfterDays) {
        final c = _fdCumulative(principal, rate, months, open);
        // The value steps up at each period's end.
        final points = <GrowthPoint>[(month: 0, deposit: principal, interest: 0)];
        var elapsed = 0, k = 0;
        var value = principal;
        for (var m = 1; m <= months; m++) {
          while (k < c.periodDays.length && elapsed + c.periodDays[k] <= m * 30) {
            elapsed += c.periodDays[k];
            value = c.byPeriodEnd[k];
            k++;
          }
          points.add((month: m, deposit: principal, interest: m == months ? c.total - principal : value - principal));
        }
        return Projection(
          product: p,
          days: days,
          rate: rate,
          deposit: principal,
          gross: c.total - principal,
          maturity: maturity,
          points: points,
        );
      }
      final total = principal + _fdSimple(principal, rate, days);
      return Projection(
        product: p,
        days: days,
        rate: rate,
        deposit: principal,
        gross: total - principal,
        maturity: maturity,
        points: [
          for (var m = 0; m <= math.max(months, 1); m++)
            (
              month: m,
              deposit: principal,
              interest: m == 0 ? 0 : _fdSimple(principal, rate, m >= months ? days : m * 30),
            ),
        ],
      );
    case SavingsProduct.dps:
      final each = amount.toDouble();
      final rate = dpsRate(days, each * months);
      return Projection(
        product: p,
        days: days,
        rate: rate,
        deposit: each * months,
        gross: _dpsValue(each, rate, months, open).value - each * months,
        maturity: maturity,
        monthly: amount,
        points: [
          (month: 0, deposit: 0, interest: 0),
          for (var m = 1; m <= months; m++)
            (month: m, deposit: each * m, interest: _dpsValue(each, rate, m, open).value - each * m),
        ],
      );
    case SavingsProduct.flexi:
      final each = amount.toDouble();
      final f = _flexiValues(each, months);
      return Projection(
        product: p,
        days: days,
        rate: f.rate,
        deposit: each * months,
        gross: f.values.last - each * months,
        maturity: maturity,
        monthly: amount,
        points: [
          (month: 0, deposit: 0, interest: 0),
          for (var m = 1; m <= months; m++) (month: m, deposit: each * m, interest: f.values[m - 1] - each * m),
        ],
      );
  }
}

/// The smallest monthly amount (rounded up to ৳10) whose total after 15% tax
/// on interest reaches [target] in [days] (Fixed DPS and Flexi DPS).
int monthlyFor(SavingsProduct p, int target, int days, {DateTime? from}) {
  final open = from ?? DateTime.now();
  final months = days ~/ 30;
  // What [m] a month comes to after 15% tax, without the chart points.
  double net(int m) {
    final each = m.toDouble(), put = each * months;
    final value = p == SavingsProduct.dps
        ? _dpsValue(each, dpsRate(days, put), months, open).value
        : _flexiValues(each, months).values.last;
    return value - (value - put) * taxNoReturn;
  }

  // In ৳10 steps: never more than the target spread evenly, rounded up.
  var lo = 1, hi = (target / months / 10).ceil();
  while (lo < hi) {
    final mid = (lo + hi) ~/ 2;
    if (net(mid * 10) >= target) {
      hi = mid;
    } else {
      lo = mid + 1;
    }
  }
  return lo * 10;
}

/// "15 days", "3 months", "1 year", "2 years", "18 months".
String termLabel(int days) {
  if (days < 120 && days % 30 != 0 || days < 30) return '$days days';
  final months = days ~/ 30;
  return months % 12 == 0 ? (months == 12 ? '1 year' : '${months ~/ 12} years') : '$months months';
}

/// "12 Oct 2027".
String shortDate(DateTime d) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]} ${d.year}';
}

/// What a plan is for: Flexi DPS asks it as a step; FD and Fixed DPS offer
/// it, optionally, on the review. Also Flexi's PFM category.
const savingsGoals = ['Eid', 'Travel', 'Gadget', 'Education', 'Home', 'Wedding'];

/// Debit days offered as chips; "Other…" picks any day from 1 to 28.
const debitDays = [1, 5, 10, 15, 25];
const maxDebitDay = 28;

/// Who receives the deposit if the customer dies.
typedef Nominee = ({String name, String relation, int share});

/// The nominees on the customer's transaction account (mock until the
/// profile API). They apply to every deposit automatically; they're managed
/// from Profile › Nominees, not in Open Savings.
const accountNominees = <Nominee>[
  (name: 'Rahima Begum', relation: 'Mother', share: 100),
  (name: 'Abdul Karim', relation: 'Father', share: 100),
  (name: 'Nusrat Jahan', relation: 'Spouse', share: 100),
];

/// "Rahima Begum (Mother)", or "Rahima Begum and 2 more".
String nomineeSummary(List<Nominee> list) {
  if (list.isEmpty) return '';
  final n = list.first;
  return list.length == 1 ? '${n.name} (${n.relation})' : '${n.name} and ${list.length - 1} more';
}

/// "1st", "2nd", "3rd", "25th".
String ordinal(int d) =>
    '$d${(d % 100 >= 11 && d % 100 <= 13) ? 'th' : switch (d % 10) {
            1 => 'st',
            2 => 'nd',
            3 => 'rd',
            _ => 'th',
          }}';

/// "Oct 2027".
String monthYear(DateTime d) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${m[d.month - 1]} ${d.year}';
}
