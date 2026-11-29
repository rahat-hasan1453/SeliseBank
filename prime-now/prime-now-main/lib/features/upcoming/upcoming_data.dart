import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../bills/bill_data.dart' show BillConfig;
import '../business/business_mode.dart' show businessData, inBusiness;
import '../../brand/brand_config.dart';

/// Upcoming Payments: transfers and bill payments scheduled to pay
/// automatically, once or on repeat, and what happened to the ones that
/// already ran. Mocked in memory behind [UpcomingBook] until it has an API.
///
/// The model is kept simple on purpose: everything pays automatically on its
/// date (no reminders); a run is tried at its time and once more at 6:00 PM,
/// and ends Paid or Failed (nothing taken); a schedule is cancelled (once) or
/// stopped (repeating), never paused or skipped.

enum PayKind {
  transfer('Transfer', 'Transfers'),
  bill('Bill Payment', 'Bills');

  const PayKind(this.label, this.plural);
  final String label;
  final String plural;
}

enum RepeatUnit { day, week, month }

/// "Every 3 weeks": [every] (1–12) of [unit].
@immutable
class Repeat {
  const Repeat(this.every, this.unit);
  final int every;
  final RepeatUnit unit;

  static const weekly = Repeat(1, RepeatUnit.week);
  static const monthly = Repeat(1, RepeatUnit.month);

  /// Every week / Every month: the two choices before Custom.
  bool get isPlain => every == 1 && unit != RepeatUnit.day;

  /// "Every week", "Every 3 weeks", "Every day".
  String get label => every == 1 ? 'Every ${unit.name}' : 'Every $every ${unit.name}s';

  /// On the cards: "Weekly", "Monthly", "Every 3 weeks".
  String get short => every == 1 ? const ['Daily', 'Weekly', 'Monthly'][unit.index] : label;

  @override
  bool operator ==(Object other) => other is Repeat && other.every == every && other.unit == unit;

  @override
  int get hashCode => Object.hash(every, unit);
}

/// The date after [d] in a series that started on [start]. Months keep the
/// start's day, or the last day of shorter months (the 31st → 30 Nov).
DateTime nextRunAfter(DateTime d, DateTime start, Repeat r) => switch (r.unit) {
  RepeatUnit.day => DateTime(d.year, d.month, d.day + r.every),
  RepeatUnit.week => DateTime(d.year, d.month, d.day + 7 * r.every),
  RepeatUnit.month => _monthDay(d.year, d.month + r.every, start.day),
};

DateTime _monthDay(int year, int month, int day) {
  final last = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day > last ? last : day);
}

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

/// Every date a series runs on between [from] and [to] (inclusive).
List<DateTime> runsOf({
  required DateTime start,
  Repeat? repeat,
  DateTime? end,
  required DateTime from,
  required DateTime to,
}) {
  final out = <DateTime>[];
  var d = dayOf(start);
  for (var i = 0; i < 800 && !d.isAfter(to) && (end == null || !d.isAfter(end)); i++) {
    if (!d.isBefore(from)) out.add(d);
    if (repeat == null) break;
    d = nextRunAfter(d, start, repeat);
  }
  return out;
}

/// A transfer or bill set to pay automatically.
@immutable
class ScheduledPayment {
  const ScheduledPayment({
    required this.id,
    required this.kind,
    required this.name,
    required this.sub,
    required this.amount,
    required this.start,
    required this.hour,
    required this.minute,
    this.repeat,
    this.end,
    this.note,
    this.speed,
    this.charge = 0,
    this.initials,
    this.color,
    this.glyph = PNGlyph.fileText,
    this.account,
    this.bank,
    this.billerId,
    this.billerValues = const {},
    this.seed = false,
    this.stopped,
  });

  final String id;
  final PayKind kind;

  /// Who or what it pays: "Sophia Rahman", "DESCO Prepaid".
  final String name;

  /// Where it goes: "City Bank · A/C ••5678", "Meter 31231222".
  final String sub;
  final int amount;

  /// The first date (or the next one, after an edit moved the series).
  final DateTime start;
  final int hour;
  final int minute;

  /// Null: once.
  final Repeat? repeat;

  /// The last day it may run on; null: until it's stopped.
  final DateTime? end;
  final String? note;

  /// Other banks and credit cards: "Instant · NPSB", "Next working day · BEFTN".
  final String? speed;

  /// Per payment (NPSB ৳10); 0 is free.
  final int charge;

  /// A transfer's mark: initials on a pastel disc.
  final String? initials;
  final Color? color;

  /// A bill's mark.
  final PNGlyph glyph;

  /// To pay it again with the existing flows ("Pay it now"): a transfer's
  /// account and bank, a bill's biller and answers.
  final String? account;
  final String? bank;
  final String? billerId;
  final Map<String, String> billerValues;

  /// Demo data, shown to customers who have history (not to a new one).
  final bool seed;

  /// A repeating one stopped on this date (kept for Activities).
  final DateTime? stopped;

  bool get repeats => repeat != null;

  /// "10:00 AM".
  String get time => clockText(hour, minute);

  /// How many payments in all; 0 without an end date.
  int get total => end == null ? 0 : runsOf(start: start, repeat: repeat, end: end, from: start, to: end!).length;

  /// Which payment [d] is (1-based), counted from [start].
  int nth(DateTime d) => runsOf(start: start, repeat: repeat, end: end, from: start, to: d).length;

  /// Payments left from [d] (that one included) to the end date.
  int leftFrom(DateTime d) =>
      end == null ? 0 : runsOf(start: start, repeat: repeat, end: end, from: d, to: end!).length;

  List<DateTime> runs(DateTime from, DateTime to) => runsOf(start: start, repeat: repeat, end: end, from: from, to: to);

  /// The next run on or after [today], if any.
  DateTime? nextFrom(DateTime today) => runs(today, DateTime(today.year + 30)).firstOrNull;

  /// "Every month on the 25th", "Every 3 weeks on Mon", "Once".
  String get repeatsText {
    final r = repeat;
    if (r == null) return 'Once';
    return switch (r.unit) {
      RepeatUnit.day => r.label,
      RepeatUnit.week => '${r.label} on ${weekdayShort(start)}',
      RepeatUnit.month => '${r.label} on the ${ordinal(start.day)}',
    };
  }

  ScheduledPayment copyWith({
    int? amount,
    DateTime? start,
    int? hour,
    int? minute,
    Repeat? Function()? repeat,
    DateTime? Function()? end,
    String? Function()? note,
  }) => ScheduledPayment(
    id: id,
    kind: kind,
    name: name,
    sub: sub,
    amount: amount ?? this.amount,
    start: start ?? this.start,
    hour: hour ?? this.hour,
    minute: minute ?? this.minute,
    repeat: repeat == null ? this.repeat : repeat(),
    end: end == null ? this.end : end(),
    note: note == null ? this.note : note(),
    speed: speed,
    charge: charge,
    initials: initials,
    color: color,
    glyph: glyph,
    account: account,
    bank: bank,
    billerId: billerId,
    billerValues: billerValues,
    seed: seed,
    stopped: stopped,
  );
}

/// Paying this bill now would ask for the code: a card, or at or over the
/// threshold. Scheduling and editing ask the same.
bool billNeedsCode(ScheduledPayment p, int amount) =>
    p.kind == PayKind.bill && (p.billerId == 'card' || amount >= BillConfig.otpThreshold);

/// One date a schedule pays on (the list shows a repeating one once per date).
typedef PaymentRun = ({ScheduledPayment payment, DateTime date});

enum RunStatus {
  paid('Paid'),
  failed('Failed'),
  cancelled('Cancelled');

  const RunStatus(this.label);
  final String label;
}

/// What happened: one run, Paid or Failed, or a schedule the customer
/// cancelled or stopped.
@immutable
class Activity {
  const Activity({
    required this.payment,
    required this.date,
    required this.status,
    this.why,
    this.byYou = false,
    this.justNow = false,
  });

  final ScheduledPayment payment;
  final DateTime date;
  final RunStatus status;

  /// A failure's reason: "Not enough balance", "Titas didn’t respond".
  final String? why;

  /// A failed one the customer then paid with Pay it now.
  final bool byYou;

  /// Cancelled or stopped in this visit (the "Just now" group).
  final bool justNow;

  bool get balanceProblem => why?.contains('balance') ?? false;

  /// "16 Oct, 8:00 AM", "21 Oct · Titas didn’t respond", "You stopped this schedule".
  String get line => switch (status) {
    RunStatus.cancelled => payment.repeats ? 'You stopped this schedule' : 'You cancelled this payment',
    RunStatus.failed => '${dayMonth(date)} · $why',
    RunStatus.paid when byYou => '${dayMonth(date)} · you paid it',
    RunStatus.paid => '${dayMonth(date)}, ${payment.time}',
  };

  String get key => '${payment.id}@${date.toIso8601String()}';

  Activity paidNow() =>
      Activity(payment: payment, date: date, status: RunStatus.paid, why: why, byYou: true, justNow: justNow);
}

/// The list's period.
enum UpcomingPeriod {
  week('Next 7 days', 'in the next 7 days'),
  month('This month', 'this month'),
  sixMonths('Next 6 months', 'in the next 6 months');

  const UpcomingPeriod(this.label, this.phrase);
  final String label;

  /// "To pay this month", "Nothing due in the next 7 days".
  final String phrase;

  DateTime endFrom(DateTime today) => switch (this) {
    week => DateTime(today.year, today.month, today.day + 7),
    month => DateTime(today.year, today.month + 1, 0),
    sixMonths => DateTime(today.year, today.month + 6, today.day),
  };
}

/// The push notices (out of scope as push; the demo shows them as a banner).
enum UpcomingNotice { dayBefore, failed, paid }

/// Scheduled payments and their history, in memory.
class UpcomingBook extends ChangeNotifier {
  UpcomingBook({DateTime Function()? now, this.seeds = seedSchedules}) : _now = now ?? DateTime.now {
    _seed();
  }

  /// The demo schedules (Business has its own).
  final List<ScheduledPayment> Function(DateTime Function(int y, int m, int d) d) seeds;

  final DateTime Function() _now;
  DateTime get now => _now();
  DateTime get today => dayOf(now);

  /// The account payments leave from.
  String from = '${Brand.app} ••9621';

  /// Show the demo schedules and history (customers with history; Home turns
  /// it off for a new customer, who sees only what they schedule). Home sets
  /// it as its data changes and rebuilds anyway, so it doesn't notify.
  bool showSeed = true;

  /// Demo only: "Nothing scheduled" (the first-time screen).
  bool get demoEmpty => _demoEmpty;
  bool _demoEmpty = false;
  set demoEmpty(bool v) {
    _demoEmpty = v;
    notifyListeners();
  }

  final _all = <ScheduledPayment>[];
  final _history = <Activity>[];

  /// The one just scheduled or edited: ringed in the list.
  String? fresh;

  /// Activities was opened since the last failure: the clock's dot is off.
  bool _seen = false;

  var _ids = 0;

  bool _visible(ScheduledPayment p) => !_demoEmpty && (showSeed || !p.seed);

  /// What's scheduled (not cancelled or stopped).
  List<ScheduledPayment> get schedules => [
    for (final p in _all)
      if (_visible(p) && p.stopped == null) p,
  ];

  ScheduledPayment? byId(String id) => _all.where((p) => p.id == id).firstOrNull;

  /// Payments in [period] from today, by date. Just what's coming.
  List<PaymentRun> due({PayKind? kind, UpcomingPeriod period = UpcomingPeriod.month}) {
    final t = today;
    final to = period.endFrom(t);
    final out = <PaymentRun>[
      for (final p in schedules)
        if (kind == null || p.kind == kind)
          for (final d in p.runs(t, to)) (payment: p, date: d),
    ];
    out.sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      if (byDate != 0) return byDate;
      return (a.payment.hour * 60 + a.payment.minute).compareTo(b.payment.hour * 60 + b.payment.minute);
    });
    return out;
  }

  /// The Home widget: this month, every type, whatever the module's filters.
  List<PaymentRun> get thisMonth => due();

  int totalOf(List<PaymentRun> runs) => runs.fold(0, (a, r) => a + r.payment.amount);

  /// What already ran, newest first; this visit's cancellations on top.
  List<Activity> history({PayKind? kind}) {
    final out = [
      for (final a in _history)
        if (_visible(a.payment) && (kind == null || a.payment.kind == kind)) a,
    ];
    out.sort((a, b) {
      if (a.justNow != b.justNow) return a.justNow ? -1 : 1;
      return b.date.compareTo(a.date);
    });
    return out;
  }

  bool get failedUnseen => !_seen && history().any((a) => a.status == RunStatus.failed && !a.byYou);

  /// Activities was opened: the clock's dot clears.
  void markSeen() {
    if (_seen) return;
    _seen = true;
    notifyListeners();
  }

  /// Whether a bill is scheduled (Getting started's bill row).
  bool get hasBill => schedules.any((p) => p.kind == PayKind.bill);

  String newId() => 'new-${_ids++}';

  void add(ScheduledPayment p) {
    _all.add(p);
    fresh = p.id;
    notifyListeners();
  }

  void update(ScheduledPayment p) {
    final i = _all.indexWhere((x) => x.id == p.id);
    if (i < 0) return;
    _all[i] = p;
    fresh = p.id;
    notifyListeners();
  }

  /// Cancel a one-off, or stop a repeating one: it leaves the list, and
  /// Activities says so. Payments already made aren't affected.
  void cancel(String id) {
    final p = byId(id);
    if (p == null) return;
    _all.remove(p);
    _history.add(Activity(payment: p, date: now, status: RunStatus.cancelled, justNow: true));
    if (fresh == id) fresh = null;
    notifyListeners();
  }

  /// A failed run paid with Pay it now.
  void paidByYou(Activity a) {
    final i = _history.indexWhere((x) => x.key == a.key);
    if (i < 0) return;
    _history[i] = _history[i].paidNow();
    notifyListeners();
  }

  /// Demo: back to the seeded data.
  void startOver() {
    _all.clear();
    _history.clear();
    _seen = false;
    _demoEmpty = false;
    fresh = null;
    _seed();
    notifyListeners();
  }

  void _seed() {
    final t = today;
    // The seeds are dated around 22 Oct 2026 and move with today.
    final shift = t.difference(DateTime(2026, 10, 22)).inDays;
    DateTime d(int y, int m, int day) => DateTime(y, m, day + shift);
    final seeds = this.seeds(d);
    _all.addAll(seeds);
    // What already ran: Aug 1 to yesterday, with two failures and a stopped one.
    final taken = <String, (RunStatus, String?)>{
      'titas@${d(2026, 10, 21).toIso8601String()}': (RunStatus.failed, 'Titas didn’t respond'),
      'arshad@${d(2026, 10, 5).toIso8601String()}': (RunStatus.failed, 'Not enough balance'),
    };
    for (final p in seeds) {
      final before = p.stopped ?? DateTime(t.year, t.month, t.day - 1);
      for (final run in runsOf(start: p.start, repeat: p.repeat, end: p.end, from: d(2026, 8, 1), to: before)) {
        if (p.stopped != null && !run.isBefore(p.stopped!)) continue;
        final k = taken['${p.id}@${run.toIso8601String()}'];
        _history.add(Activity(payment: p, date: run, status: k?.$1 ?? RunStatus.paid, why: k?.$2));
      }
      if (p.stopped != null) _history.add(Activity(payment: p, date: p.stopped!, status: RunStatus.cancelled));
    }
  }
}

/// The app's scheduled payments (mock, in memory). Tests swap it for one
/// with a fixed clock.
UpcomingBook personalUpcomingBook = UpcomingBook();

/// The scheduled payments of the mode the app is in.
UpcomingBook get upcomingBook => inBusiness ? businessData.upcoming : personalUpcomingBook;

set upcomingBook(UpcomingBook b) => personalUpcomingBook = b;

/// Every kind of schedule, so each case shows without the demo: once (a
/// transfer tomorrow, a bill this week, one later this month, one already
/// paid), weekly, every 3 weeks, monthly, monthly for 5 years (60), a last
/// payment (6 of 6), a first payment, a credit card by BEFTN, a stopped one.
List<ScheduledPayment> seedSchedules(DateTime Function(int y, int m, int d) d) => [
  ScheduledPayment(
    id: 'rina',
    kind: PayKind.transfer,
    name: 'Rina Akter',
    sub: 'bKash · 018•• •••502',
    initials: 'RA',
    color: const Color(0xFFC9F0B5),
    amount: 1500,
    repeat: Repeat.weekly,
    start: d(2026, 10, 2),
    hour: 8,
    minute: 0,
    note: 'Weekly wages',
    account: '01812000502',
    bank: 'bKash',
    seed: true,
  ),
  ScheduledPayment(
    id: 'sophia',
    kind: PayKind.transfer,
    name: 'Sophia Rahman',
    sub: 'City Bank · A/C ••5678',
    initials: 'SR',
    color: const Color(0xFFF6B8CB),
    amount: 4400,
    repeat: Repeat.monthly,
    start: d(2026, 9, 25),
    end: d(2031, 8, 25),
    hour: 10,
    minute: 30,
    speed: 'Instant · NPSB',
    charge: 10,
    account: '1101005678',
    bank: 'City Bank',
    seed: true,
  ),
  ScheduledPayment(
    id: 'nabil',
    kind: PayKind.transfer,
    name: 'Nabil Hasan',
    sub: '${Brand.bank} · A/C ••7781',
    initials: 'NH',
    color: const Color(0xFFE2D2FF),
    amount: 3000,
    repeat: Repeat.monthly,
    start: d(2026, 5, 24),
    end: d(2026, 10, 24),
    hour: 9,
    minute: 0,
    note: 'Paying back',
    account: '2101447781',
    bank: '${Brand.bank}',
    seed: true,
  ),
  ScheduledPayment(
    id: 'arshad',
    kind: PayKind.transfer,
    name: 'Arshad',
    sub: 'bKash · 017•• •••167',
    initials: 'A',
    color: const Color(0xFFFFD59A),
    amount: 5000,
    repeat: const Repeat(3, RepeatUnit.week),
    start: d(2026, 9, 14),
    hour: 11,
    minute: 0,
    note: 'Pocket money',
    account: '01711000167',
    bank: 'bKash',
    seed: true,
  ),
  ScheduledPayment(
    id: 'nadia',
    kind: PayKind.transfer,
    name: 'Nadia Islam',
    sub: 'BRAC Bank · A/C ••3310',
    initials: 'NI',
    color: const Color(0xFFB9E4FF),
    amount: 12000,
    start: d(2026, 10, 27),
    hour: 10,
    minute: 0,
    speed: 'Instant · NPSB',
    charge: 10,
    note: 'Tuition fee',
    account: '1501203310',
    bank: 'BRAC Bank',
    seed: true,
  ),
  ScheduledPayment(
    id: 'tanvir',
    kind: PayKind.transfer,
    name: 'Tanvir Ahmed',
    sub: 'Nagad · 018•• •••307',
    initials: 'TA',
    color: const Color(0xFFFFE08A),
    amount: 2000,
    start: d(2026, 10, 23),
    hour: 18,
    minute: 0,
    note: 'Birthday gift',
    account: '01815563307',
    bank: 'Nagad',
    seed: true,
  ),
  ScheduledPayment(
    id: 'wasa',
    kind: PayKind.bill,
    name: 'Dhaka WASA',
    sub: 'Account 10234471',
    glyph: PNGlyph.droplet,
    amount: 780,
    start: d(2026, 10, 26),
    hour: 9,
    minute: 30,
    billerId: 'wasa',
    billerValues: const {'account': '10234471'},
    seed: true,
  ),
  ScheduledPayment(
    id: 'mitu',
    kind: PayKind.transfer,
    name: 'Mitu Akter',
    sub: 'BRAC Bank · A/C ••2231',
    initials: 'MA',
    color: const Color(0xFFFFB3C7),
    amount: 3500,
    start: d(2026, 10, 31),
    hour: 11,
    minute: 0,
    speed: 'Instant · NPSB',
    charge: 10,
    note: 'Rent share',
    account: '15010099882231',
    bank: 'BRAC Bank',
    seed: true,
  ),
  // Once, and already paid: it shows in Activities only.
  ScheduledPayment(
    id: 'shapla',
    kind: PayKind.transfer,
    name: 'Shapla Begum',
    sub: 'BRAC Bank · A/C ••4410',
    initials: 'SB',
    color: const Color(0xFFFFC9B0),
    amount: 2200,
    start: d(2026, 10, 12),
    hour: 10,
    minute: 0,
    note: 'Wedding gift',
    account: '15010099004410',
    bank: 'BRAC Bank',
    seed: true,
  ),
  ScheduledPayment(
    id: 'desco',
    kind: PayKind.bill,
    name: 'DESCO Prepaid',
    sub: 'Meter 31231222',
    glyph: PNGlyph.zap,
    amount: 1350,
    repeat: Repeat.monthly,
    start: d(2026, 8, 28),
    hour: 9,
    minute: 0,
    billerId: 'desco_pre',
    billerValues: const {'meter': '31231222'},
    seed: true,
  ),
  ScheduledPayment(
    id: 'link3',
    kind: PayKind.bill,
    name: 'Link3 Internet',
    sub: 'Customer ID 448120',
    glyph: PNGlyph.wifi,
    amount: 1200,
    repeat: Repeat.monthly,
    start: d(2026, 6, 30),
    hour: 9,
    minute: 0,
    billerId: 'link3',
    billerValues: const {'customer': '448120'},
    seed: true,
  ),
  ScheduledPayment(
    id: 'ammu',
    kind: PayKind.transfer,
    name: 'Ammu',
    sub: '${Brand.bank} · A/C ••4402',
    initials: 'AM',
    color: const Color(0xFFFFC9B0),
    amount: 10000,
    repeat: Repeat.monthly,
    start: d(2026, 10, 30),
    hour: 9,
    minute: 0,
    note: 'Monthly allowance',
    account: '2101004402',
    bank: '${Brand.bank}',
    seed: true,
  ),
  ScheduledPayment(
    id: 'karim',
    kind: PayKind.transfer,
    name: 'Karim Uddin',
    sub: '${Brand.bank} · A/C ••0120',
    initials: 'KU',
    color: const Color(0xFFB9E4FF),
    amount: 18000,
    repeat: Repeat.monthly,
    start: d(2026, 10, 1),
    hour: 8,
    minute: 0,
    note: 'House rent',
    account: '2101000120',
    bank: '${Brand.bank}',
    seed: true,
  ),
  ScheduledPayment(
    id: 'citycc',
    kind: PayKind.bill,
    name: 'City Bank Credit Card',
    sub: 'Card ••0251',
    glyph: PNGlyph.card,
    amount: 5000,
    start: d(2026, 11, 12),
    hour: 10,
    minute: 30,
    speed: 'Next working day · BEFTN',
    billerId: 'card',
    billerValues: const {
      'card': 'new',
      'cardNumber': '4111220033440251',
      'holder': 'MARIAH KHATUN',
      'bank': 'City Bank',
    },
    seed: true,
  ),
  ScheduledPayment(
    id: 'titas',
    kind: PayKind.bill,
    name: 'Titas Gas',
    sub: 'Customer 2201-4471',
    glyph: PNGlyph.flame,
    amount: 900,
    repeat: Repeat.monthly,
    start: d(2026, 8, 21),
    hour: 9,
    minute: 0,
    billerId: 'titas',
    billerValues: const {'customer': '22014471'},
    seed: true,
  ),
  ScheduledPayment(
    id: 'gym',
    kind: PayKind.transfer,
    name: 'FitZone Gym',
    sub: 'City Bank · A/C ••9012',
    initials: 'FG',
    color: const Color(0xFFD8D8E8),
    amount: 2500,
    repeat: Repeat.monthly,
    start: d(2026, 6, 10),
    hour: 9,
    minute: 0,
    account: '1101009012',
    bank: 'City Bank',
    seed: true,
    stopped: d(2026, 10, 10),
  ),
];

// ── Words for dates and times ──

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const monthNamesShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const monthNamesLong = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String weekdayShort(DateTime d) => _weekdays[d.weekday - 1];

/// "25 Oct".
String dayMonth(DateTime d) => '${d.day} ${monthNamesShort[d.month - 1]}';

/// "25 Aug 2031".
String dayMonthYear(DateTime d) => '${dayMonth(d)} ${d.year}';

/// "Fri 23 Oct 2026".
String fullDate(DateTime d) => '${weekdayShort(d)} ${dayMonthYear(d)}';

/// "Today", "Tomorrow", else "Sat 24 Oct".
String relativeDay(DateTime d, DateTime today) {
  final n = dayOf(d).difference(today).inDays;
  if (n == 0) return 'Today';
  if (n == 1) return 'Tomorrow';
  return '${weekdayShort(d)} ${dayMonth(d)}';
}

/// "10:00 AM".
String clockText(int hour, int minute) =>
    '${hour % 12 == 0 ? 12 : hour % 12}:${minute.toString().padLeft(2, '0')} ${hour < 12 ? 'AM' : 'PM'}';

String ordinal(int n) {
  if (n % 100 >= 11 && n % 100 <= 13) return '${n}th';
  return '$n${switch (n % 10) {
    1 => 'st',
    2 => 'nd',
    3 => 'rd',
    _ => 'th',
  }}';
}

/// "৳4,400".
String taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');

/// The list's sections: Today, Tomorrow, Next 7 days, Later in October, then
/// one per month ("November 2026").
String sectionOf(DateTime d, DateTime today) {
  final n = dayOf(d).difference(today).inDays;
  if (n == 0) return 'Today';
  if (n == 1) return 'Tomorrow';
  if (n <= 7) return 'Next 7 days';
  if (d.year == today.year && d.month == today.month) return 'Later in ${monthNamesLong[d.month - 1]}';
  return '${monthNamesLong[d.month - 1]} ${d.year}';
}
