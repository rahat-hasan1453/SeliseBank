import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../upcoming/upcoming_data.dart';
import 'business_mode.dart';

typedef OpenBusinessApp = void Function(PNApp app, [String? action]);

/// A business widget's title row: a glass tile with the glyph, then the name.
Widget _title(BuildContext context, PNGlyph g, String t, {Widget? trailing}) => Row(
  children: [
    Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(10)),
      child: PNIcon(g, size: 16, color: Colors.white, stroke: 2.2),
    ),
    const SizedBox(width: 8),
    Expanded(
      child: Text(
        t,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: PNTypography.bodySemi.copyWith(color: context.pn.colors.textPrimary),
      ),
    ),
    ?trailing,
  ],
);

/// Collections today: money in through Merchant QR (business only). A tap,
/// or "Show QR", opens the Merchant QR.
class CollectionsWidget extends StatelessWidget {
  const CollectionsWidget({super.key, required this.open});
  final OpenBusinessApp open;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: businessData,
    builder: (context, _) {
      final c = context.pn.colors;
      final d = businessData.collections;
      final empty = d.count == 0;
      // The card: what came in today. Only "Show QR" opens the QR (the
      // Dock's Merchant does too).
      return PNCard(
        onTap: () => open(PNApp.collections),
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _title(
              context,
              PNGlyph.qrCode,
              'Collections today',
              trailing: PNPressable(
                onTap: () => open(PNApp.myQr),
                semanticLabel: 'Show QR',
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                  child: Text('Show QR', style: PNTypography.buttonSm.copyWith(color: const Color(0xFF111111))),
                ),
              ),
            ),
            const Spacer(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        pnTaka(d.amount.toDouble(), decimals: false).replaceFirst(' ', ''),
                        style: PNTypography.amountL.copyWith(color: c.textPrimary),
                      ),
                      Text(
                        empty
                            ? 'Share your QR to get paid'
                            : '${d.count} payments · last ${d.minutesAgo} min ago',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PNTypography.caption1.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 40,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 3,
                    children: [
                      for (final h in d.bars)
                        Container(
                          width: 6,
                          height: 40 * h + 2,
                          decoration: BoxDecoration(
                            color: empty
                                ? Colors.white.withValues(alpha: .25)
                                : PNPalette.neonB.withValues(alpha: .9),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}

/// Due soon: what the business pays this week, and the next two (Upcoming).
class DueSoonWidget extends StatelessWidget {
  const DueSoonWidget({super.key, required this.open});
  final OpenBusinessApp open;

  static String _when(DateTime day, DateTime today) {
    final days = DateTime(day.year, day.month, day.day).difference(today).inDays;
    if (days == 0) return 'Today';
    if (days == 1) return 'Tomorrow';
    return const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][day.weekday - 1];
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: upcomingBook,
    builder: (context, _) {
      final c = context.pn.colors;
      final book = upcomingBook;
      final today = book.today;
      final due = book.due(period: UpcomingPeriod.week);
      final total = book.totalOf(due);
      return PNCard(
        onTap: () => open(PNApp.upcoming),
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _title(context, PNGlyph.calendar, 'Due soon'),
            const Spacer(),
            if (due.isEmpty) ...[
              Text('Nothing due', style: PNTypography.title.copyWith(color: c.textPrimary)),
              Text(
                'Schedule rent, salaries and suppliers',
                maxLines: 2,
                style: PNTypography.caption2.copyWith(color: c.textSecondary),
              ),
            ] else ...[
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  pnTaka(total.toDouble(), decimals: false).replaceFirst(' ', ''),
                  style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24),
                ),
              ),
              const SizedBox(height: 4),
              for (final (i, r) in due.take(2).indexed)
                Text(
                  '${r.payment.name} · ${_when(r.date, today)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.caption2.copyWith(
                    color: i == 0 ? c.textPrimary : c.textSecondary,
                    fontWeight: i == 0 ? FontWeight.w600 : null,
                  ),
                ),
            ],
          ],
        ),
      );
    },
  );
}

/// Transactions in business: this month in and out, or nothing yet.
class BusinessFlowWidget extends StatelessWidget {
  const BusinessFlowWidget({super.key, required this.open});
  final OpenBusinessApp open;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: businessData,
    builder: (context, _) {
      final c = context.pn.colors;
      final now = DateTime.now();
      final month = [
        for (final t in businessTransactions(now))
          if (!t.upcoming && t.at.year == now.year && t.at.month == now.month) t,
      ];
      double money(bool credit) => month.where((t) => t.credit == credit).fold<double>(0, (s, t) => s + t.amount);
      return PNCard(
        onTap: () => open(PNApp.transactions),
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _title(context, PNGlyph.exchange, 'Transactions'),
            const Spacer(),
            if (month.isEmpty) ...[
              Text('No money yet', style: PNTypography.title.copyWith(color: c.textPrimary)),
              Text(
                'Add money or collect by QR to start',
                maxLines: 2,
                style: PNTypography.caption2.copyWith(color: c.textSecondary),
              ),
            ] else ...[
              Text('This month', style: PNTypography.caption2.copyWith(color: c.textSecondary)),
              const SizedBox(height: 2),
              _line(context, 'In', money(true), c.moneyIn),
              _line(context, 'Out', money(false), Colors.white.withValues(alpha: .45)),
            ],
          ],
        ),
      );
    },
  );

  /// Amounts stay white over the glow; the dot says in or out.
  Widget _line(BuildContext context, String label, double v, Color dot) => Row(
    children: [
      Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: dot)),
      const SizedBox(width: 6),
      Text(label, style: PNTypography.caption1.copyWith(color: context.pn.colors.textSecondary)),
      const Spacer(),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            pnTaka(v, decimals: false).replaceFirst(' ', ''),
            style: PNTypography.bodySemi.copyWith(color: context.pn.colors.textPrimary),
          ),
        ),
      ),
    ],
  );
}
