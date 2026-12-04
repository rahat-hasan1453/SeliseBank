import 'dart:math' as math;

import '../../transfer/frost/frost_transfer_money.dart' show fmtTaka;
import '../savings_data.dart';
import '../savings_products.dart';

/// The numbers behind the frost FD / DPS screens. Rate and limits are the
/// design's placeholders (7.5% p.a.) until the bank confirms them.
abstract final class SvCalc {
  static const rate = 7.5;

  // FD limits.
  static const fdMin = 150000;
  static const fdMax = 2000000;
  static const fdQuick = [150000, 200000, 500000];

  // DPS limits.
  static const dpsMinGoal = 10000;
  static const dpsMaxGoal = 5000000;
  static const dpsQuick = [50000, 100000, 500000];

  // Tenure (months), both products.
  static const minMonths = 4;
  static const maxMonths = 120;
  static const monthQuick = [12, 24, 36, 60];

  /// FD interest over the whole term. [atEnd]: it grows every quarter and is
  /// paid with the deposit; otherwise it is paid out each quarter.
  static double fdInterest(num principal, int months, {required bool atEnd, double r = rate}) {
    if (!atEnd) return principal * r / 100 * months / 12;
    final q = months / 3;
    return principal * (math.pow(1 + r / 400, q) - 1);
  }

  /// What reaches the account at the end: deposit plus interest (at-the-end
  /// plans), or just the deposit when interest was paid along the way.
  static double fdMaturity(num principal, int months, {required bool atEnd, double r = rate}) =>
      principal + (atEnd ? fdInterest(principal, months, atEnd: true, r: r) : 0);

  /// Quarterly payout, per quarter.
  static double fdQuarterly(num principal, {double r = rate}) => principal * r / 400;

  /// The monthly instalment that reaches [goal] after [months].
  static int dpsInstalment(num goal, int months, {double r = rate}) {
    final f = months + r / 1200 * months * (months + 1) / 2;
    return (goal / f).ceil();
  }

  static double dpsInterest(num each, int months, {double r = rate}) => each * r / 1200 * months * (months + 1) / 2;

  static double dpsMaturity(num each, int months, {double r = rate}) => each * months + dpsInterest(each, months, r: r);

  /// Months of a holding.
  static int monthsOf(SavingsHolding h) => h.isFd ? math.max(1, (h.days / 30).round()) : h.total;

  /// What an FD / DPS pays at the end, from the plan's own rate.
  static double maturityOf(SavingsHolding h) {
    final m = monthsOf(h);
    if (h.isFd) return fdMaturity(h.saved, m, atEnd: h.payout == Payout.cumulative, r: h.rate);
    return dpsMaturity(h.monthly!, m, r: h.rate);
  }

  /// Interest over the whole term.
  static double totalInterestOf(SavingsHolding h) {
    final m = monthsOf(h);
    if (h.isFd) return fdInterest(h.saved, m, atEnd: h.payout == Payout.cumulative, r: h.rate);
    return dpsInterest(h.monthly!, m, r: h.rate);
  }

  /// Interest earned so far, time-based, between 0 and the total.
  static double earnedOf(SavingsHolding h, DateTime today) {
    final p = h.progressOn(today);
    return h.isFd ? totalInterestOf(h) * p : h.interestSoFar;
  }

  /// What the customer put in so far.
  static double depositedOf(SavingsHolding h) => h.isFd ? h.saved : h.monthly! * h.paid.toDouble();
}

/// "৳2,00,000".
String tk(num v) => '৳${fmtTaka(v.round())}';

/// "7.5%".
String pct(num v) => '${v.toStringAsFixed(v % 1 == 0 ? 0 : (v * 10 % 1 == 0 ? 1 : 2))}%';

/// "3 years 3 months", "11 months", "1 year".
String monthsLabel(int m) {
  final y = m ~/ 12, r = m % 12;
  final ys = y == 0 ? '' : (y == 1 ? '1 year' : '$y years');
  final ms = r == 0 ? '' : (r == 1 ? '1 month' : '$r months');
  return [ys, ms].where((s) => s.isNotEmpty).join(' ');
}

/// "FDR ••6733": the last four of a 13-digit plan number.
String planTail(SavingsHolding h) => '••${h.id.substring(h.id.length - 4)}';

/// A new plan number: 13 digits, prefixed by the product.
String newPlanId(SavingsProduct p, DateTime now) {
  final t = (now.millisecondsSinceEpoch % 1000000000).toString().padLeft(9, '0');
  return '${p == SavingsProduct.fd ? '21044' : '21055'}$t'.substring(0, 13);
}

/// "Fixed Deposit" or "DPS" for a holding.
String planName(SavingsHolding h) => h.isFd ? 'Fixed Deposit' : 'DPS';
