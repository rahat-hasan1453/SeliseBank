import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../transactions/data/money_flow_history.dart' show flowIn;
import 'savings_data.dart';
import 'savings_products.dart';

/// Due and overdue instalments.
const savingsAmber = Color(0xFFF5A524);

/// "৳1,50,000".
String savingsTaka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');

/// "8.00%".
String savingsRate(double r) => '${r.toStringAsFixed(2)}%';

/// "15 Mar".
String dayMonth(DateTime d) => shortDate(d).substring(0, shortDate(d).lastIndexOf(' '));

/// "in 2 days", "tomorrow", "today".
String inDays(int n) => switch (n) {
  0 => 'today',
  1 => 'tomorrow',
  _ => 'in $n days',
};

/// A holding's status line: what's happening (left) and what's next or
/// needs doing (right, amber when due), as on the row and in the widget.
({String left, String right, Color? leftColor, Color? rightColor}) holdingStatusLine(
  SavingsHolding h,
  DateTime today,
  BuildContext context,
) {
  final c = context.pn.colors;
  final s = h.statusOn(today);
  // Done: the money went to the account automatically; nothing to do.
  if (s == HoldingStatus.closed) {
    return (
      left: 'Closed ${shortDate(h.closedOn ?? h.maturity)}',
      right: 'Credited to ••${h.debitFrom}',
      leftColor: null,
      rightColor: null,
    );
  }
  if (s == HoldingStatus.matured) {
    return (
      left: 'Matured ${dayMonth(h.maturity)}',
      right: 'Credited to ••${h.debitFrom}',
      leftColor: c.accentWord,
      rightColor: null,
    );
  }
  if (h.isFd) {
    return (left: 'Matures ${shortDate(h.maturity)}', right: h.payout.label, leftColor: null, rightColor: null);
  }
  final next = h.nextDue;
  if (h.isFlexi) {
    return (
      left: '${(h.progressOn(today) * 100).round()}% of ${savingsTaka(h.target!)}',
      right: next == null ? 'Deposit any time' : 'Next ${savingsTaka(h.monthly!)} · ${dayMonth(next)}',
      leftColor: null,
      rightColor: null,
    );
  }
  if (next == null) return (left: '${h.paid} of ${h.total} paid', right: '', leftColor: null, rightColor: null);
  final left = '${h.paid} of ${h.total} paid';
  return switch (s) {
    HoldingStatus.overdue => (
      left: left,
      right: 'Overdue · ${savingsTaka(dpsLateFee)} late fee',
      leftColor: null,
      rightColor: context.pn.colors.amberText,
    ),
    HoldingStatus.due => (
      left: left,
      right: '${savingsTaka(h.monthly!)} due ${inDays(daysUntil(today, next))}',
      leftColor: null,
      rightColor: context.pn.colors.amberText,
    ),
    _ => (left: left, right: 'Next ${savingsTaka(h.monthly!)} · ${dayMonth(next)}', leftColor: null, rightColor: null),
  };
}

/// A savings in My Savings and the Savings widget: name and rate | amount,
/// a progress bar (time to maturity, instalments or the goal) and the status
/// line. Due is outlined amber. [compact] drops the card for
/// use inside a widget.
class HoldingRow extends StatelessWidget {
  const HoldingRow({super.key, required this.holding, required this.today, this.onTap, this.compact = false});

  final SavingsHolding holding;
  final DateTime today;
  final VoidCallback? onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final h = holding;
    final s = h.statusOn(today);
    final line = holdingStatusLine(h, today, context);
    final edge = switch (s) {
      HoldingStatus.due || HoldingStatus.overdue => savingsAmber,
      _ => null,
    };
    final muted = PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: compact ? 11 : 12);
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      h.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: (compact ? PNTypography.caption1Semi : PNTypography.bodySemi).copyWith(
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _RateTag(savingsRate(h.rate)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              savingsTaka(h.saved),
              style: (compact ? PNTypography.caption1Semi : PNTypography.bodySemi).copyWith(color: c.textPrimary),
            ),
          ],
        ),
        SizedBox(height: compact ? 6 : 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: h.progressOn(today),
            minHeight: compact ? 5 : 6,
            color: s == HoldingStatus.closed ? c.textSecondary : flowIn,
            backgroundColor: Colors.white.withValues(alpha: c.isDark ? .12 : .5),
          ),
        ),
        SizedBox(height: compact ? 5 : 8),
        Row(
          children: [
            Expanded(
              child: Text(
                line.left,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: muted.copyWith(color: line.leftColor),
              ),
            ),
            if (line.right.isNotEmpty) ...[
              const SizedBox(width: 8),
              Text(
                line.right,
                maxLines: 1,
                style: muted.copyWith(
                  color: line.rightColor,
                  fontWeight: line.rightColor == null ? null : FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ],
    );
    final label = '${h.title}, ${savingsRate(h.rate)}, ${savingsTaka(h.saved)}. ${line.left}. ${line.right}';
    if (compact) {
      return PNPressable(onTap: onTap, scale: .97, semanticLabel: label, child: body);
    }
    final dark = c.isDark;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: label,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: edge?.withValues(alpha: .8) ?? Colors.white.withValues(alpha: dark ? .2 : .6),
            width: edge == null ? 1 : 1.4,
          ),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? [Colors.white.withValues(alpha: .15), Colors.white.withValues(alpha: .08)]
                : [Colors.white.withValues(alpha: .75), Colors.white.withValues(alpha: .55)],
          ),
        ),
        child: body,
      ),
    );
  }
}

class _RateTag extends StatelessWidget {
  const _RateTag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        color: Colors.white.withValues(alpha: c.isDark ? .12 : .5),
      ),
      child: Text(
        text,
        style: PNTypography.caption3.copyWith(color: c.textSecondary, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// "My Savings" total: "Total saved", the amount (hidden until the eye, as
/// on Home) and the interest so far.
class SavingsTotal extends StatelessWidget {
  const SavingsTotal({
    super.key,
    required this.total,
    required this.interest,
    required this.shown,
    required this.onToggle,
    this.large = true,
  });

  final double total;
  final double interest;
  final bool shown;
  final VoidCallback onToggle;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('Total saved', style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
        const SizedBox(height: 2),
        Row(
          children: [
            Text(
              shown ? savingsTaka(total) : '৳ ••••',
              style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: large ? 32 : 22),
            ),
            const SizedBox(width: 6),
            PNPressable(
              onTap: onToggle,
              scale: .9,
              semanticLabel: shown ? 'Hide balance' : 'Show balance',
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: PNIcon(shown ? PNGlyph.eyeOff : PNGlyph.eye, size: large ? 20 : 18, color: c.textSecondary),
              ),
            ),
          ],
        ),
        Text(
          '+${savingsTaka(interest)} interest so far',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: PNTypography.caption1Semi.copyWith(color: c.accentWord),
        ),
      ],
    );
  }
}
