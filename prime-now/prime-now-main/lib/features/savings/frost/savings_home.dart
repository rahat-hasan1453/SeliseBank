import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import '../savings_data.dart';
import '../savings_products.dart';
import 'savings_calc.dart';
import 'savings_copy.dart';
import 'savings_detail.dart';
import 'savings_open.dart';
import 'savings_widgets.dart';

/// The home of Fixed Deposit or DPS. With no plans of that kind it offers to
/// open one; with plans it lists them (running first, then matured and closed).
class FrostSavingsHome extends StatefulWidget {
  const FrostSavingsHome({super.key, required this.product, this.book});

  final SavingsProduct product;

  /// Tests pass their own book; the app uses [savingsBook].
  final SavingsBook? book;

  static Future<void> open(BuildContext context, SavingsProduct product) =>
      svPush<void>(context, FrostSavingsHome(product: product));

  @override
  State<FrostSavingsHome> createState() => _FrostSavingsHomeState();
}

class _FrostSavingsHomeState extends State<FrostSavingsHome> {
  bool _done = false;

  SavingsBook get _book => widget.book ?? savingsBook;
  bool get _fd => widget.product == SavingsProduct.fd;

  List<SavingsHolding> _mine() => [
    for (final h in _book.ordered)
      if (h.product == widget.product) h,
  ];

  void _openNew() => svPush<void>(context, FrostSavingsOpenPage(product: widget.product, book: widget.book));

  void _openPlan(SavingsHolding h) => svPush<void>(context, FrostSavingsDetailPage(id: h.id, book: widget.book));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _book,
      builder: (context, _) {
        final all = _mine();
        final running = [for (final h in all) if (_book.status(h).isRunning) h];
        final ended = [for (final h in all) if (!_book.status(h).isRunning) h];
        final list = _done ? ended : running;
        return FrostFlowShell(
          title: _fd ? SvCopy.fdTitle : SvCopy.dpsTitle,
          onLeading: () => Navigator.of(context).pop(),
          trailing: FrostHeaderButton(
            icon: HugeIcons.strokeRoundedInformationCircle,
            label: SvCopy.ratesTitle,
            onTap: () => showSvRates(context, widget.product),
          ),
          cta: FrostCta(
            label: all.isEmpty
                ? (_fd ? SvCopy.fdOpen : SvCopy.dpsOpen)
                : (_fd ? SvCopy.fdOpenAnother : SvCopy.dpsOpenAnother),
            onTap: _openNew,
          ),
          child: all.isEmpty ? _empty() : _list(all, running, list),
        );
      },
    );
  }

  Widget _empty() {
    final color = svColor(widget.product);
    final perks = _fd ? SvCopy.fdPerks : SvCopy.dpsPerks;
    return ListView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: RadialGradient(center: const Alignment(0.9, -1), radius: 1.2, colors: [color.withValues(alpha: 0.28), Colors.transparent]),
          ),
          child: FrostCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SvBadge('${pct(SvCalc.rate)} p.a.', color),
                const SizedBox(height: 18),
                Text(
                  _fd ? SvCopy.fdEmptyHead : SvCopy.dpsEmptyHead,
                  style: PNFrost.style(28, FontWeight.w700, height: 1.12),
                ),
                const SizedBox(height: 10),
                Text(
                  _fd ? SvCopy.fdEmptySub : SvCopy.dpsEmptySub,
                  style: PNFrost.style(14.5, FontWeight.w400, color: PNFrost.textSoft, height: 1.4),
                ),
                const SizedBox(height: 18),
                Text(
                  _fd
                      ? 'From ${tk(SvCalc.fdMin)} · ${SvCalc.minMonths} to ${SvCalc.maxMonths} months'
                      : 'Any goal from ${tk(SvCalc.dpsMinGoal)} · ${SvCalc.minMonths} to ${SvCalc.maxMonths} months',
                  style: PNFrost.style(12.5, FontWeight.w600, color: color),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),
        for (final (t, s) in perks) ...[
          FrostOption(
            title: t,
            sub: s,
            leading: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.16), shape: BoxShape.circle),
              child: Icon(Icons.check_rounded, size: 18, color: color),
            ),
            trailing: const SizedBox.shrink(),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _list(List<SavingsHolding> all, List<SavingsHolding> running, List<SavingsHolding> list) {
    final today = _book.today;
    final saved = running.fold<double>(0, (s, h) => s + (h.isFd ? h.saved : SvCalc.depositedOf(h)));
    final interest = running.fold<double>(0, (s, h) => s + SvCalc.totalInterestOf(h));
    final next = running.isEmpty ? null : (List.of(running)..sort((a, b) => a.maturity.compareTo(b.maturity))).first;
    final due = [for (final h in running) if (!_fd && _book.status(h).needsAction) h];
    final color = svColor(widget.product);
    return ListView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      children: [
        if (running.isNotEmpty)
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              gradient: RadialGradient(center: const Alignment(1, -1), radius: 1.3, colors: [color.withValues(alpha: 0.22), Colors.transparent]),
            ),
            child: FrostCard(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_fd ? SvCopy.totalDeposited : SvCopy.totalSaved, style: PNFrost.style(12.5, FontWeight.w500, color: PNFrost.textMuted)),
                  const SizedBox(height: 2),
                  Text(tk(saved), style: PNFrost.style(34, FontWeight.w700)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(child: _mini(SvCopy.expectedInterest, tk(interest))),
                      Expanded(child: _mini(SvCopy.nextMaturity, next == null ? '-' : shortDate(next.maturity))),
                    ],
                  ),
                ],
              ),
            ),
          ),
        for (final h in due) ...[
          const SizedBox(height: 12),
          FrostCard(
            tint: _book.status(h) == HoldingStatus.overdue ? svBad : svWarn,
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${tk(h.monthly!)} due ${shortDate(h.nextDue!)}', style: PNFrost.style(14, FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(planTail(h), style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textSoft)),
                    ],
                  ),
                ),
                PNPressable(
                  onTap: () => showPayInstalmentSheet(context, h, _book),
                  semanticLabel: '${SvCopy.payNow} ${planTail(h)}',
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: PNFrost.text, borderRadius: BorderRadius.circular(18)),
                    child: Text(SvCopy.payNow, style: PNFrost.style(13, FontWeight.w700, color: const Color(0xFF0B1230))),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        _seg(running.length, all.length - running.length),
        const SizedBox(height: 14),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Center(
              child: Text(
                _done ? SvCopy.noneFinished : SvCopy.noneRunning,
                style: PNFrost.style(14, FontWeight.w400, color: PNFrost.textMuted),
              ),
            ),
          ),
        for (final h in list) ...[
          SvPlanCard(h: h, today: today, onTap: () => _openPlan(h)),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _mini(String l, String v) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(l, style: PNFrost.style(11.5, FontWeight.w500, color: PNFrost.textMuted)),
      const SizedBox(height: 2),
      Text(v, style: PNFrost.style(16, FontWeight.w700)),
    ],
  );

  Widget _seg(int a, int b) => Container(
    height: 44,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: const Color(0x12FFFFFF),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0x1FFFFFFF)),
    ),
    child: Row(
      children: [
        for (final (i, label, n) in [(0, SvCopy.running, a), (1, SvCopy.finished, b)])
          Expanded(
            child: PNPressable(
              onTap: () => setState(() => _done = i == 1),
              semanticLabel: label,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _done == (i == 1) ? PNFrost.text : Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  '$label · $n',
                  style: PNFrost.style(13, FontWeight.w600, color: _done == (i == 1) ? const Color(0xFF0B1230) : PNFrost.textSoft),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// "Rates and limits" sheet, opened from the home's info button and the nav.
Future<void> showSvRates(BuildContext context, SavingsProduct product) {
  final fd = product == SavingsProduct.fd;
  return showSvSheet<void>(
    context,
    builder: (_) => SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(SvCopy.ratesTitle, style: PNFrost.style(20, FontWeight.w700)),
          const SizedBox(height: 4),
          Text(SvCopy.ratesSub, style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft, height: 1.4)),
          const SizedBox(height: 16),
          SvKv([
            ('Interest rate', '${pct(SvCalc.rate)} p.a.'),
            if (fd) ('Deposit', '${tk(SvCalc.fdMin)} to ${tk(SvCalc.fdMax)}') else ('Goal', '${tk(SvCalc.dpsMinGoal)} to ${tk(SvCalc.dpsMaxGoal)}'),
            ('Duration', '${SvCalc.minMonths} to ${SvCalc.maxMonths} months'),
            if (fd) ('Interest paid', 'Every quarter, or at the end') else ('Instalment', 'Monthly, same amount'),
            if (!fd) ('Late fee', tk(dpsLateFee)),
          ]),
        ],
      ),
    ),
  );
}
