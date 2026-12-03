/// Card insights, the numbers: one entry per card on Home, in the same order
/// as [FrostCardStore.cards] (demo data until the card system is wired in).
///
/// The ring splits one whole three ways. On the Credit card that whole is the
/// limit: outstanding + pending + available credit. On the Debit card there
/// is no limit, so the parts are what was spent this month, what is pending
/// and the available balance.
library;

/// A card payment that is authorised but not settled yet.
typedef FrostPending = ({String merchant, String when, double amount});

class FrostCardInsights {
  const FrostCardInsights({
    required this.credit,
    required this.used,
    required this.pending,
    required this.available,
    required this.months,
    required this.days,
    required this.dayLabels,
    this.limit,
    this.minDue,
    this.dueDate,
  });

  final bool credit;

  /// Credit: the total outstanding. Debit: spent this month.
  final double used;
  final List<FrostPending> pending;

  /// Credit: available credit. Debit: available balance.
  final double available;

  /// Credit only.
  final double? limit;
  final double? minDue;
  final String? dueDate;

  /// Card spending per month, Jul to Dec; the last month is "so far".
  final List<double> months;
  static const monthNames = ['Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  /// Spending so far in this billing cycle (Credit) or this month (Debit),
  /// running total by day, with each day's label.
  final List<double> days;
  final List<String> dayLabels;

  double get pendingTotal => pending.fold(0, (s, p) => s + p.amount);

  /// What the ring is a share of.
  double get whole => limit ?? used + pendingTotal + available;

  String get usedLabel => credit ? 'Total outstanding' : 'Spent this month';
  String get availableLabel => credit ? 'Available credit' : 'Available balance';
  String get periodLabel => credit ? 'This cycle' : 'This month';
}

List<String> _days(int from, String month, int count, {int monthEnd = 30, String next = 'Dec'}) => [
  for (var i = 0; i < count; i++) from + i <= monthEnd ? '${from + i} $month' : '${from + i - monthEnd} $next',
];

final frostCardInsights = [
  // Debit VISA 0989, on Smart Savers.
  FrostCardInsights(
    credit: false,
    used: 9860,
    pending: const [
      (merchant: 'Shwapno', when: 'Today, 1:12 PM', amount: 1840),
      (merchant: 'Pathao', when: 'Today, 9:05 AM', amount: 360),
    ],
    available: 970800,
    months: const [22400, 27800, 25100, 31600, 29300, 9860],
    days: const [2100, 4950, 7300, 9860],
    dayLabels: _days(1, 'Dec', 4),
  ),
  // Credit VISA 5678: billing cycle 19 Nov to 18 Dec.
  FrostCardInsights(
    credit: true,
    limit: 200000,
    used: 42350,
    pending: const [
      (merchant: 'Daraz', when: 'Today, 11:40 AM', amount: 4200),
      (merchant: 'Uber', when: 'Yesterday, 8:15 PM', amount: 2200),
      (merchant: 'Foodpanda', when: 'Yesterday, 2:30 PM', amount: 1250),
    ],
    available: 150000,
    minDue: 2118,
    dueDate: '18 Dec',
    months: const [31200, 44800, 37500, 58900, 48100, 14250],
    days: const [
      1200, 3400, 3400, 6900, 9800, 12100, 15600, 18200,
      22800, 25100, 28100, 30400, 33700, 36900, 39600, 42350,
    ],
    dayLabels: _days(19, 'Nov', 16),
  ),
];
