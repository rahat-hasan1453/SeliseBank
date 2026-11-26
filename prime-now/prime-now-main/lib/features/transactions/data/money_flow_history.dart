import 'package:flutter/painting.dart';

import '../../dashboard/data/latest_release.dart' show inLatest, latestTotals;

/// Money in and out for one calendar month.
typedef FlowMonth = ({String label, double inflow, double outflow});

/// One "Out by category" slice, with the change against the previous period.
typedef OutSlice = ({String label, Color color, double amount, int change});

/// The Money Flow widget's period setting.
enum FlowPeriod {
  month('This month', 1),
  three('3 months', 3),
  six('6 months', 6);

  const FlowPeriod(this.label, this.months);
  final String label;
  final int months;
}

const flowIn = Color(0xFF7BE05A);
const flowOut = Color(0xFF8B6CFF);

/// Last six months, oldest first. Mocked until the transactions API lands.
const mockFlowMonths = <FlowMonth>[
  (label: 'May', inflow: 82000, outflow: 38400),
  (label: 'Jun', inflow: 91000, outflow: 35200),
  (label: 'Jul', inflow: 88500, outflow: 41000),
  (label: 'Aug', inflow: 97200, outflow: 34100),
  (label: 'Sep', inflow: 99500, outflow: 36030),
  (label: 'Oct', inflow: 106400, outflow: 32070),
];

/// October's spending by category (sums to October's Out).
const mockOutSlices = <OutSlice>[
  (label: 'Bills', color: Color(0xFF8B6CFF), amount: 11550, change: -8),
  (label: 'Transfer', color: Color(0xFFF856AA), amount: 9600, change: 3),
  (label: 'Split NOW', color: Color(0xFFFFA24C), amount: 4200, change: -12),
  (label: 'Top Up', color: Color(0xFF4CC9F0), amount: 3420, change: 5),
  (label: 'Other', color: Color(0xFF8A8FA8), amount: 3300, change: 0),
];

/// Totals for [period], ending with the latest month.
({double inflow, double outflow, double net, String label}) flowTotals(FlowPeriod period) {
  // Latest release: the real transactions, so the widget matches Statement.
  if (inLatest) {
    final t = latestTotals(DateTime.now(), period.months);
    return (inflow: t.inflow, outflow: t.outflow, net: t.inflow - t.outflow, label: period.label);
  }
  final months = mockFlowMonths.sublist(mockFlowMonths.length - period.months);
  final i = months.fold<double>(0, (s, m) => s + m.inflow);
  final o = months.fold<double>(0, (s, m) => s + m.outflow);
  final label = period == FlowPeriod.month ? months.last.label : '${months.first.label}–${months.last.label}';
  return (inflow: i, outflow: o, net: i - o, label: label);
}

/// Spending change, latest month against the one before, in whole percent.
int spendChangeVsLastMonth() {
  final n = mockFlowMonths.length;
  final now = mockFlowMonths[n - 1].outflow, prev = mockFlowMonths[n - 2].outflow;
  return ((now - prev) / prev * 100).round();
}
