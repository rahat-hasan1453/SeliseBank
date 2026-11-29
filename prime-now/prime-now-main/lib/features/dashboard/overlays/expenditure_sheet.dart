import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import '../data/latest_release.dart';
import 'widget_sheets.dart' show showGlassSheet;

/// Latest release's Expenditure: "My Expenditure", what went out and came
/// in over this month, the last 3 or the last 12 months. The figures come
/// from the same transactions Statement shows.
Future<void> showMyExpenditure(BuildContext context, {DateTime? now}) =>
    showGlassSheet(context, builder: (_) => MyExpenditure(now: now ?? DateTime.now()));

class MyExpenditure extends StatefulWidget {
  const MyExpenditure({super.key, required this.now});
  final DateTime now;

  /// The chips, and how many calendar months each covers.
  static const periods = [('This month', 1), ('Last 3 months', 3), ('Last 12 months', 12)];

  @override
  State<MyExpenditure> createState() => _MyExpenditureState();
}

class _MyExpenditureState extends State<MyExpenditure> {
  int _picked = 0;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final t = latestTotals(widget.now, MyExpenditure.periods[_picked].$2);
    // White figures; the pink (Exp.) and blue (Inc.) only on the dots.
    Widget figure(String label, double v, Color dot) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            Text(label, style: PNTypography.caption1.copyWith(color: c.textPrimary)),
          ],
        ),
        const SizedBox(height: 2),
        Text(pnTaka(v).replaceFirst(' ', ''), style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
      ],
    );
    return Padding(
      // The sheet already clears the home indicator: just the figures' room.
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'My Expenditure',
                  style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 18),
                ),
              ),
              PNIconButton(
                icon: PNGlyph.close,
                glass: true,
                size: 36,
                semanticLabel: 'Close',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (i, (label, _)) in MyExpenditure.periods.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _Period(label: label, on: i == _picked, onTap: () => setState(() => _picked = i)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: figure('Exp.', t.outflow, c.kvExpense)),
              Expanded(child: figure('Inc.', t.inflow, c.kvIncome)),
            ],
          ),
        ],
      ),
    );
  }
}

/// A period chip: the picked one in the skin's CTA colour, the others glass.
class _Period extends StatelessWidget {
  const _Period({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .96,
      semanticLabel: [label, if (on) 'selected'].join(', '),
      child: AnimatedContainer(
        duration: PNMotion.fast,
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          gradient: on ? c.primaryGradient : null,
          color: on ? null : Colors.white.withValues(alpha: c.isDark ? .1 : .5),
          border: on ? null : Border.all(color: Colors.white.withValues(alpha: c.isDark ? .18 : .7)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, maxLines: 1, style: PNTypography.caption2Medium.copyWith(color: Colors.white)),
        ),
      ),
    );
  }
}
