import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../../design_system/design_system.dart';

/// Transaction categories. Each keeps one colour on both sides, so "Transfer"
/// is the same pink whether it is money received (In) or sent (Out).
enum FlowCategory {
  addMoney('Add Money', PNAccent.green),
  transfer('Transfer', null),
  circle('Split NOW', PNAccent.orange),
  loan('Loan', PNAccent.teal),
  bills('Bills', PNAccent.violet),
  topUp('Top Up', PNAccent.blue);

  const FlowCategory(this.label, this._accent);
  final String label;
  final PNAccent? _accent;

  static const _transfer = (Color(0xFFF856AA), PNPalette.pinkDeep);

  Color get color => _accent?.a ?? _transfer.$1;
  Color get deep => _accent?.b ?? _transfer.$2;
}

/// One side's amount for a category.
typedef FlowPart = ({FlowCategory category, double amount});

/// Money in and out for one period, split by category. Each transaction is
/// placed by direction (credit = In, debit = Out). Moves between the user's
/// own accounts and savings deposits (FD/DPS) are excluded.
@immutable
class MoneyFlow {
  const MoneyFlow({required this.period, required this.inflow, required this.outflow});

  /// "Last 3 months".
  final String period;

  final List<FlowPart> inflow;
  final List<FlowPart> outflow;

  double get totalIn => _sum(inflow);
  double get totalOut => _sum(outflow);
  double get net => totalIn - totalOut;
  bool get isEmpty => totalIn <= 0 && totalOut <= 0;

  /// Largest first.
  List<FlowPart> get rankedIn => _rank(inflow);
  List<FlowPart> get rankedOut => _rank(outflow);

  /// Categories that appear on either side, in enum order (for a shared legend).
  List<FlowCategory> get categories =>
      FlowCategory.values.where((c) => [...inflow, ...outflow].any((p) => p.category == c && p.amount > 0)).toList();

  static double _sum(List<FlowPart> parts) => parts.fold(0, (s, p) => s + p.amount);
  static List<FlowPart> _rank(List<FlowPart> parts) =>
      parts.where((p) => p.amount > 0).toList()..sort((a, b) => b.amount.compareTo(a.amount));
}

/// Sample data: last 3 months.
const mockFlow3Months = MoneyFlow(
  period: 'Last 3 months',
  inflow: [
    (category: FlowCategory.addMoney, amount: 45000),
    (category: FlowCategory.transfer, amount: 28400),
    (category: FlowCategory.loan, amount: 25000),
    (category: FlowCategory.circle, amount: 8000),
  ],
  outflow: [
    (category: FlowCategory.bills, amount: 11550),
    (category: FlowCategory.transfer, amount: 9600),
    (category: FlowCategory.circle, amount: 4200),
    (category: FlowCategory.topUp, amount: 3420),
    (category: FlowCategory.loan, amount: 3300),
  ],
);

/// No transactions in the period yet.
const mockFlowEmpty = MoneyFlow(period: 'Last 3 months', inflow: [], outflow: []);
