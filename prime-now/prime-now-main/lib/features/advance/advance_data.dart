import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// NOW Advance: a cash advance backed by one of the customer's fixed deposits
/// (FDs). Everything the backend will eventually supply (the limit, what's
/// available, which FDs and periods can be used and why not, the schedule,
/// late fees, the amount held, statuses) is read through [AdvanceBook]; the
/// screens never work any of it out themselves. [MockAdvanceBook] applies the
/// rules locally until there is a server.

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "8 Nov".
String advanceDay(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// "8 Nov 2026".
String advanceDate(DateTime d) => '${advanceDay(d)} ${d.year}';

/// "13th", "1st", "22nd".
String ordinal(int n) {
  final suffix = n % 100 >= 11 && n % 100 <= 13
      ? 'th'
      : switch (n % 10) {
          1 => 'st',
          2 => 'nd',
          3 => 'rd',
          _ => 'th',
        };
  return '$n$suffix';
}

/// The same day [months] later (or earlier), kept inside the month: 31 Jan + 1 is 28 Feb.
DateTime addMonths(DateTime d, int months) {
  final first = DateTime(d.year, d.month + months);
  final last = DateTime(first.year, first.month + 1, 0).day;
  return DateTime(first.year, first.month, math.min(d.day, last));
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// A fixed deposit that can back an advance.
class FixedDeposit {
  const FixedDeposit({required this.number, required this.balance, required this.maturity});

  /// The last four digits, as shown ("0528").
  final String number;
  final int balance;
  final DateTime maturity;

  String get label => 'FD ••$number';
}

/// Why a fixed deposit can't back a new advance.
enum FdBlock {
  backing('Backing an advance'),
  maturesTooSoon('Matures too soon');

  const FdBlock(this.reason);
  final String reason;
}

enum InstalmentStatus { paid, overdue, dueNext, upcoming }

/// One monthly payment of an advance.
class Instalment {
  Instalment({required this.n, required this.due, required this.amount, this.paid = 0, this.fee = 0});

  /// 1-based.
  final int n;
  final DateTime due;

  /// The instalment itself, without any late fee.
  final int amount;

  /// Collected so far, by auto-debit or by hand.
  int paid;

  /// The late fee added when it was missed (once), else 0.
  int fee;

  InstalmentStatus status = InstalmentStatus.upcoming;

  /// Still to pay: what's left of the instalment, plus its late fee.
  int get owed => math.max(0, amount + fee - paid);

  /// What's left of the instalment itself.
  int get unpaid => math.max(0, amount - paid);

  bool get isPaid => status == InstalmentStatus.paid;
  bool get isOverdue => status == InstalmentStatus.overdue;
}

/// One advance and its schedule.
class Advance {
  Advance({
    required this.id,
    required this.amount,
    required this.takenOn,
    required this.fd,
    required this.total,
    required this.payments,
    this.closedOn,
  });

  final int id;

  /// The principal: what the customer received.
  final int amount;
  final DateTime takenOn;
  final FixedDeposit fd;

  /// The amount plus interest, before any late fee.
  final int total;
  final List<Instalment> payments;

  /// When it was repaid in full.
  DateTime? closedOn;

  int get months => payments.length;
  int get interest => total - amount;
  int get fees => payments.fold(0, (s, p) => s + p.fee);
  int get paid => payments.fold(0, (s, p) => s + p.paid);
  int get left => payments.fold(0, (s, p) => s + p.owed);
  bool get closed => payments.every((p) => p.isPaid);

  List<Instalment> get open => [
    for (final p in payments)
      if (!p.isPaid) p,
  ];
  List<Instalment> get overdue => [
    for (final p in payments)
      if (p.isOverdue) p,
  ];
  bool get isOverdue => payments.any((p) => p.isOverdue);
  int get overdueSum => overdue.fold(0, (s, p) => s + p.owed);

  /// The next payment auto-debit will collect, or null when none is left.
  Instalment? get next => payments.where((p) => p.status == InstalmentStatus.dueNext).firstOrNull;

  /// What the next auto-debit takes: that payment and anything overdue.
  int get nextDebit => (next?.owed ?? 0) + overdueSum;

  /// Held against the fixed deposit. Until the backend supplies the real
  /// figure: what is left to repay.
  int get held => left;

  /// The day of the month payments are auto-debited.
  int get debitDay => takenOn.day;
}

/// A way of repaying an advance over 1, 2 or 3 monthly payments.
class AdvancePlan {
  const AdvancePlan({
    required this.months,
    required this.instalment,
    required this.lastInstalment,
    required this.total,
    required this.ends,
    this.blocked,
  });

  final int months;

  /// Each payment but the last.
  final int instalment;

  /// The last payment, which takes any remainder.
  final int lastInstalment;
  final int total;

  /// The last payment's date.
  final DateTime ends;

  /// Why this period can't be chosen, or null.
  final String? blocked;

  bool get available => blocked == null;
  bool get even => instalment == lastInstalment;
  String get name => months == 1 ? '1 month' : '$months months';
}

enum PayKind { next, oldest, overdue, overdueAndNext, all }

/// One answer to "What do you want to pay?".
class PayOption {
  PayOption({required this.kind, required this.title, required this.cover, this.note});

  PayKind kind;
  String title;

  /// Under the breakdown ("Due 5 Nov. Skips that auto-debit.").
  String? note;

  /// The payments it settles in full. Customers never pay part of one.
  final List<Instalment> cover;

  int get amount => cover.fold(0, (s, p) => s + p.owed);
  int get fees => cover.fold(0, (s, p) => s + p.fee);

  /// How the amount is made up. One payment splits into the instalment (or
  /// its unpaid part) and its late fee, and has no lines when it is neither
  /// late nor part-paid; several payments get a line each.
  List<(String, int)> get lines {
    if (cover.length == 1) {
      final p = cover.single;
      if (p.fee == 0 && p.paid == 0) return const [];
      return [
        ('Payment ${p.n}${p.paid > 0 ? ', the unpaid part' : ''}', p.unpaid),
        if (p.fee > 0) ('Late fee (${AdvanceBook.feeLabel})', p.fee),
      ];
    }
    return [
      for (final p in cover)
        (
          p.isOverdue
              ? 'Payment ${p.n} · ${p.paid > 0 ? 'unpaid part, ' : ''}incl. ${advanceTaka(p.fee)} late fee'
              : 'Payment ${p.n} · due ${advanceDay(p.due)}',
          p.owed,
        ),
    ];
  }

  /// On the receipt: "Payments 2 and 3, with late fees".
  String get covers =>
      (kind == PayKind.all ? 'Everything left' : paymentNames(cover)) + (fees > 0 ? ', with late fees' : '');

  /// On the pinned "Paying" card.
  String get summary => kind == PayKind.all
      ? 'Closes the advance'
      : fees > 0
      ? 'Includes ${advanceTaka(fees)} in late fees'
      : note ?? paymentNames(cover);
}

/// "Payment 2", "Payments 1, 2 and 3".
String paymentNames(List<Instalment> l) => l.length == 1
    ? 'Payment ${l.single.n}'
    : 'Payments ${l.take(l.length - 1).map((p) => p.n).join(', ')} and ${l.last.n}';

/// "৳18,000" (Indian grouping, no decimals).
String advanceTaka(num v) {
  final s = v.round().abs().toString();
  if (s.length <= 3) return '৳$s';
  final head = s.substring(0, s.length - 3);
  final b = StringBuffer();
  for (var i = 0; i < head.length; i++) {
    if (i > 0 && (head.length - i) % 2 == 0) b.write(',');
    b.write(head[i]);
  }
  return '৳$b,${s.substring(s.length - 3)}';
}

/// The customer's advances and fixed deposits, and everything that follows
/// from them. The backend will supply these values.
abstract class AdvanceBook extends ChangeNotifier {
  static const feeLabel = '3.9%';
  static const rateLabel = '1.5%';

  DateTime get today;

  /// The most that can be borrowed across active advances.
  int get limit;

  /// The principal of every active advance.
  int get taken;

  /// What can still be borrowed. Only repaying an advance in full frees any.
  int get available;

  List<FixedDeposit> get deposits;

  /// Not yet repaid, overdue ones first.
  List<Advance> get active;

  /// Repaid in full, most recent first.
  List<Advance> get repaid;

  /// Why [fd] can't back a new advance, or null when it can.
  FdBlock? blockOn(FixedDeposit fd);

  /// Whether any fixed deposit is free to back a new advance.
  bool get hasFreeDeposit;

  /// The most that can be borrowed against [fd] now.
  int maxFor(FixedDeposit fd);

  int interestOn(int amount);

  /// The fee each missed payment adds.
  int lateFeeOn(int amount);

  /// The 1, 2 and 3 month plans for [amount] against [fd].
  List<AdvancePlan> plansFor(FixedDeposit fd, int amount);

  /// When a new advance's first payment would be auto-debited.
  DateTime get firstDebit;

  /// Takes the advance: the money is in the account at once.
  Advance take(FixedDeposit fd, int amount, int months);

  /// The choices for "What do you want to pay?". Empty once repaid.
  List<PayOption> payOptions(Advance a);

  /// Settles the payments [option] covers.
  void pay(Advance a, PayOption option);
}

/// The rules, applied to sample data.
///
/// * Interest is a flat 1.5% of the amount whatever the period, and isn't
///   reduced for paying early.
/// * The total is split equally; the last payment takes the remainder.
/// * Payments are auto-debited monthly, on the day the advance was taken.
/// * A payment is overdue once its date has passed unpaid. Each missed
///   payment adds a fee of 3.9% of the whole advance, once.
/// * A period isn't offered if its last payment falls after the FD matures;
///   an FD that matures before a first payment can't be chosen, nor one
///   already backing an active advance.
class MockAdvanceBook extends AdvanceBook {
  MockAdvanceBook({DateTime? today, List<FixedDeposit>? deposits, List<Advance>? advances, this.limit = 50000})
    : today = _dateOnly(today ?? DateTime.now()),
      deposits = deposits ?? const [],
      _advances = advances ?? [] {
    _refresh();
  }

  /// The sample customer: ৳18,000 with payment 2 part-collected and overdue,
  /// ৳12,000 on track, and a repaid ৳5,000, across four fixed deposits. Dates
  /// are relative to [today] so the overdue advance stays overdue.
  factory MockAdvanceBook.sample({DateTime? today}) {
    final now = _dateOnly(today ?? DateTime.now());
    DateTime ago(int days) => now.subtract(Duration(days: days));
    final fds = [
      FixedDeposit(number: '0528', balance: 80000, maturity: addMonths(now, 1).add(const Duration(days: 7))),
      FixedDeposit(number: '0512', balance: 40000, maturity: addMonths(now, 27)),
      FixedDeposit(number: '0644', balance: 35000, maturity: addMonths(now, 2).add(const Duration(days: 7))),
      FixedDeposit(number: '0487', balance: 20000, maturity: addMonths(now, 27)),
    ];
    final repaidOn = addMonths(ago(11), -4);
    return MockAdvanceBook(
      today: now,
      deposits: fds,
      advances: [
        // Payment 1 paid; payment 2 part-collected five days ago, so overdue; payment 3 to come.
        schedule(
          id: 1,
          amount: 18000,
          months: 3,
          takenOn: addMonths(ago(5), -2),
          fd: fds[0],
          paid: [6090, 2000],
          missed: {2},
        ),
        schedule(id: 2, amount: 12000, months: 3, takenOn: addMonths(ago(8), -1), fd: fds[1], paid: [4060]),
        schedule(id: 3, amount: 5000, months: 1, takenOn: repaidOn, fd: fds[3], paid: [5075])
          ..closedOn = addMonths(repaidOn, 1),
      ],
    );
  }

  static const rate = .015;
  static const lateFee = .039;

  /// An advance with its schedule. [paid] is what was collected per payment,
  /// in order; [missed] are the payment numbers that carry a late fee.
  static Advance schedule({
    required int id,
    required int amount,
    required int months,
    required DateTime takenOn,
    required FixedDeposit fd,
    List<int> paid = const [],
    Set<int> missed = const {},
  }) {
    final total = (amount * (1 + rate)).round();
    final base = total ~/ months;
    return Advance(
      id: id,
      amount: amount,
      takenOn: _dateOnly(takenOn),
      fd: fd,
      total: total,
      payments: [
        for (var i = 0; i < months; i++)
          Instalment(
            n: i + 1,
            due: addMonths(_dateOnly(takenOn), i + 1),
            amount: i < months - 1 ? base : total - base * (months - 1),
            paid: i < paid.length ? paid[i] : 0,
            fee: missed.contains(i + 1) ? (amount * lateFee).round() : 0,
          ),
      ],
    );
  }

  @override
  final DateTime today;
  @override
  final int limit;
  @override
  final List<FixedDeposit> deposits;
  final List<Advance> _advances;

  /// Statuses follow from the dates and what has been collected.
  void _refresh() {
    for (final a in _advances) {
      var next = true;
      for (final p in a.payments) {
        if (p.owed <= 0) {
          p.status = InstalmentStatus.paid;
        } else if (p.due.isBefore(today)) {
          p.status = InstalmentStatus.overdue;
        } else {
          p.status = next ? InstalmentStatus.dueNext : InstalmentStatus.upcoming;
          next = false;
        }
      }
    }
  }

  @override
  List<Advance> get active {
    final open = _advances.where((a) => !a.closed).toList();
    // Stable: overdue first, otherwise as taken (newest first).
    return [...open.where((a) => a.isOverdue), ...open.where((a) => !a.isOverdue)];
  }

  @override
  List<Advance> get repaid =>
      _advances.where((a) => a.closed).toList()..sort((a, b) => (b.closedOn ?? today).compareTo(a.closedOn ?? today));

  @override
  int get taken => active.fold(0, (s, a) => s + a.amount);

  @override
  int get available => math.max(0, limit - taken);

  @override
  FdBlock? blockOn(FixedDeposit fd) => active.any((a) => a.fd.number == fd.number)
      ? FdBlock.backing
      : fd.maturity.isBefore(firstDebit)
      ? FdBlock.maturesTooSoon
      : null;

  @override
  bool get hasFreeDeposit => deposits.any((fd) => blockOn(fd) != FdBlock.backing);

  @override
  int maxFor(FixedDeposit fd) => math.min(available, fd.balance);

  @override
  int interestOn(int amount) => (amount * (1 + rate)).round() - amount;

  @override
  int lateFeeOn(int amount) => (amount * lateFee).round();

  @override
  DateTime get firstDebit => addMonths(today, 1);

  @override
  List<AdvancePlan> plansFor(FixedDeposit fd, int amount) {
    final total = amount + interestOn(amount);
    return [
      for (final m in const [1, 2, 3])
        () {
          final ends = addMonths(today, m);
          final base = total ~/ m;
          return AdvancePlan(
            months: m,
            instalment: base,
            lastInstalment: total - base * (m - 1),
            total: total,
            ends: ends,
            blocked: ends.isAfter(fd.maturity)
                ? 'Not available: ${fd.label} matures ${advanceDate(fd.maturity)}, before the last payment.'
                : null,
          );
        }(),
    ];
  }

  @override
  Advance take(FixedDeposit fd, int amount, int months) {
    assert(blockOn(fd) == null && amount > 0 && amount <= maxFor(fd));
    final id = _advances.fold(0, (m, a) => math.max(m, a.id)) + 1;
    final a = schedule(id: id, amount: amount, months: months, takenOn: today, fd: fd);
    _advances.insert(0, a);
    _refresh();
    notifyListeners();
    return a;
  }

  @override
  List<PayOption> payOptions(Advance a) {
    final open = a.open;
    if (open.isEmpty) return const [];
    final od = a.overdue;
    final next = a.next;
    final all = a.left;
    final o = <PayOption>[];
    if (od.isEmpty) {
      o.add(
        PayOption(
          kind: PayKind.next,
          title: 'Payment ${next!.n}',
          note: 'Due ${advanceDay(next.due)}. Skips that auto-debit.',
          cover: [next],
        ),
      );
    } else {
      // With several overdue, just the oldest can be paid.
      if (od.length > 1) o.add(PayOption(kind: PayKind.oldest, title: 'Payment ${od.first.n}', cover: [od.first]));
      o.add(
        PayOption(kind: PayKind.overdue, title: od.length > 1 ? 'Everything overdue' : 'The overdue amount', cover: od),
      );
      if (next != null && a.overdueSum + next.owed != all) {
        o.add(
          PayOption(
            kind: PayKind.overdueAndNext,
            title: 'Overdue and payment ${next.n}',
            note: 'Also clears ${advanceDay(next.due)}’s auto-debit',
            cover: [...od, next],
          ),
        );
      }
    }
    // Never two options for the same amount: the one that is everything says so.
    if (open.length > 1) {
      const note = 'Closes the advance and frees your fixed deposit';
      final same = o.where((x) => x.amount == all).firstOrNull;
      if (same != null) {
        same
          ..kind = PayKind.all
          ..title = 'Everything left'
          ..note = note;
      } else {
        o.add(PayOption(kind: PayKind.all, title: 'Everything left', note: note, cover: open));
      }
    }
    return o;
  }

  @override
  void pay(Advance a, PayOption option) {
    for (final p in option.cover) {
      p.paid = p.amount + p.fee;
    }
    _refresh();
    if (a.closed) a.closedOn ??= today;
    notifyListeners();
  }
}
