import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../dashboard/data/home_controller.dart' show TileSize;
import '../dashboard/data/home_data_state.dart' show FlowDataState, HomeDataState;
import '../business/business_mode.dart' show inBusiness;
import 'wealth_data.dart';
import 'wealth_screen.dart' show ModuleTile, WealthRing, donutSlices, emptySlices, wealthViolet;

TextStyle _st(TextStyle s, Color c) => s.copyWith(color: c);

/// Wealth Management on Home, S / M / L: the page's Your month card (the
/// ring of spending against earnings, the verdict). Business Overview keeps
/// the paid-out donut. The whole widget is one tap target: it opens the page.
class WealthWidget extends StatelessWidget {
  const WealthWidget({super.key, required this.size, required this.open, this.data, this.now});

  final TileSize size;
  final void Function(PNApp app, [String? action]) open;
  final HomeDataState? data;
  final DateTime? now;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: wealthHidden,
    builder: (context, hidden, _) {
      final flow = data?.flow ?? FlowDataState.normal;
      final book = WealthBook(
        now: now,
        empty: flow == FlowDataState.empty,
        firstDeposit: flow == FlowDataState.firstDeposit ? data!.firstDeposit : null,
      );
      final m = book.monthOf(book.thisMonth);
      final empty = book.empty;
      return PNCard(
        padding: size == TileSize.s ? const EdgeInsets.all(14) : const EdgeInsets.fromLTRB(16, 14, 14, 14),
        onTap: () => open(PNApp.expenditure),
        child: switch ((size, m.ledger)) {
          (TileSize.s || TileSize.icon, final l?) => empty ? _emptyRing(context) : _figuresSmall(context, m, l, hidden),
          (TileSize.m, final l?) => empty ? _emptyMedium(context) : _month(context, m, l, hidden),
          (TileSize.l, final l?) =>
            empty ? _emptyMedium(context, large: true) : _month(context, m, l, hidden, book: book),
          (TileSize.s || TileSize.icon, null) => _small(context, m, empty, hidden),
          (TileSize.m, null) => empty ? _emptyMedium(context) : _medium(context, m, hidden),
          (TileSize.l, null) => empty ? _emptyMedium(context, large: true) : _large(context, m, hidden),
        },
      );
    },
  );

  Widget _title(bool business) =>
      PNAccentTitle(business ? 'Business' : 'Wealth', business ? ' Overview' : ' Management', compact: true);

  String _spentIn(WealthMonth m) => '${m.business ? 'Paid out' : 'Spent'} in ${monthShort(m.month)}';

  /// "NOVEMBER SO FAR": the month the figures are for.
  Widget _monthLabel(BuildContext context, WealthMonth m, {bool short = false}) => Text(
    '${short ? monthShort(m.month) : monthLong(m.month)}${m.current ? ' so far' : ''}'.toUpperCase(),
    maxLines: 1,
    style: PNTypography.caption2Medium.copyWith(color: context.pn.colors.textSecondary, letterSpacing: 1.1),
  );

  /// A dot, its name, the amount under it.
  Widget _figure(BuildContext context, String k, double v, Color col, bool hidden, TextStyle style) {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: col, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text(k, style: _st(PNTypography.caption1, c.textSecondary)),
          ],
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(wTaka(v, hidden: hidden), style: _st(style, c.textPrimary)),
        ),
      ],
    );
  }

  /// S: the month, then Income, Expenses and Saved, one under another.
  Widget _figuresSmall(BuildContext context, WealthMonth m, WealthLedger l, bool hidden) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _monthLabel(context, m, short: true),
      const Spacer(),
      _figure(context, 'Income', l.inTotal, wealthGreen, hidden, PNTypography.bodySemi),
      const SizedBox(height: 6),
      _figure(context, 'Expenses', l.out, wealthViolet, hidden, PNTypography.bodySemi),
      const SizedBox(height: 6),
      _figure(context, 'Saved', l.saved, context.pn.colors.textPrimary, hidden, PNTypography.bodySemi),
    ],
  );

  /// Before any money moves: the grey ring, ৳0.
  Widget _emptyRing(BuildContext context, {double size = 120}) => Center(
    child: FittedBox(
      child: WealthRing(
        value: 0,
        size: size,
        stroke: 11,
        semanticLabel: 'Nothing spent yet',
        child: Text('৳0', style: _st(PNTypography.amountL, context.pn.colors.textPrimary)),
      ),
    ),
  );

  /// M: the title and the month, Income and Expenses big, Saved under
  /// them, as on the page. L adds the months as bars.
  Widget _month(BuildContext context, WealthMonth m, WealthLedger l, bool hidden, {WealthBook? book}) {
    final c = context.pn.colors;
    final big = PNTypography.amountL.copyWith(fontSize: 22);
    final top = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _title(false),
            const Spacer(),
            _monthLabel(context, m),
          ],
        ),
        const Spacer(),
        Row(
          children: [
            Expanded(child: _figure(context, 'Income', l.inTotal, wealthGreen, hidden, big)),
            const SizedBox(width: 12),
            Expanded(child: _figure(context, 'Expenses', l.out, wealthViolet, hidden, big)),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: c.textPrimary, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Text('Saved ', style: _st(PNTypography.caption1, c.textSecondary)),
            Text(wTaka(l.saved, hidden: hidden), style: _st(PNTypography.caption1Semi, c.textPrimary)),
          ],
        ),
      ],
    );
    if (book == null || book.months.length < 2) return top;
    // L: the last four months as bars, the current one bright.
    final months = book.months.length > 4 ? book.months.sublist(book.months.length - 4) : book.months;
    final rows = [
      for (final mo in months)
        if (book.monthOf(mo).ledger case final x?) (m: mo, inn: x.inTotal, out: x.out, saved: x.saved),
    ];
    final most = rows.fold<double>(1, (s, r) => math.max(s, math.max(r.inn, r.out)));
    Widget bar(double v, Color col, bool on) => Container(
      width: 10,
      height: 4 + 60 * v / most,
      decoration: BoxDecoration(
        color: on ? col : col.withValues(alpha: .32),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: top),
        const SizedBox(height: 12),
        Container(height: 1, color: c.divider),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final r in rows)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      bar(r.inn, wealthGreen, r.m == m.month),
                      const SizedBox(width: 3),
                      bar(r.out, wealthViolet, r.m == m.month),
                      const SizedBox(width: 3),
                      bar(r.saved, c.textPrimary, r.m == m.month),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    monthShort(r.m),
                    style: _st(
                      r.m == m.month ? PNTypography.caption2Medium : PNTypography.caption2,
                      r.m == m.month ? c.textPrimary : c.textSecondary,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }

  // ── Business Overview: what was paid out ──

  Widget _small(BuildContext context, WealthMonth m, bool empty, bool hidden) {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.topLeft,
            child: FittedBox(
              child: PNDonut(
                diameter: 76,
                inner: .6,
                slices: empty ? emptySlices : donutSlices(m.slices),
                semanticLabel: empty ? 'Nothing spent yet' : 'Spending by kind',
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          empty ? (inBusiness ? 'Nothing paid out yet' : 'Nothing spent yet') : _spentIn(m),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _st(PNTypography.caption2, c.textSecondary),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(wTaka(empty ? 0 : m.spent, hidden: hidden), style: _st(PNTypography.titleL, c.textPrimary)),
        ),
      ],
    );
  }

  Widget _medium(BuildContext context, WealthMonth m, bool hidden) {
    final c = context.pn.colors;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _title(m.business),
              const Spacer(),
              Text(_spentIn(m), style: _st(PNTypography.caption1, c.textSecondary)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(wTaka(m.spent, hidden: hidden), style: _st(PNTypography.amountL, c.textPrimary)),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: FittedBox(
            child: PNDonut(
              diameter: 112,
              inner: .6,
              slices: donutSlices(m.slices),
              semanticLabel: 'Spending by kind',
            ),
          ),
        ),
      ],
    );
  }

  Widget _large(BuildContext context, WealthMonth m, bool hidden) {
    final c = context.pn.colors;
    final rows = m.activity.take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(m.business),
        const SizedBox(height: 10),
        Row(
          children: [
            PNDonut(diameter: 100, inner: .6, slices: donutSlices(m.slices), semanticLabel: 'Spending by kind'),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_spentIn(m), style: _st(PNTypography.caption1, c.textSecondary)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(wTaka(m.spent, hidden: hidden), style: _st(PNTypography.amountL, c.textPrimary)),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(height: 1, color: c.divider),
        for (final a in rows)
          Expanded(
            child: Row(
              children: [
                ModuleTile(a.app, size: 30, dot: a.color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.name, style: _st(PNTypography.caption1Semi, c.textPrimary)),
                      Text(
                        hidden ? a.status.replaceAll(RegExp(r'৳[\d,]+'), '৳••••') : a.status,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _st(PNTypography.caption2, c.textSecondary),
                      ),
                    ],
                  ),
                ),
                Text(wTaka(a.amount, hidden: hidden), style: _st(PNTypography.bodySemi, c.textPrimary)),
              ],
            ),
          ),
      ],
    );
  }

  /// Before any money moves: "Your money, explained" and Add Money.
  Widget _emptyMedium(BuildContext context, {bool large = false}) {
    final c = context.pn.colors;
    final body = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!large) ...[_title(inBusiness), const Spacer()],
              Text('Your money, explained', style: _st(PNTypography.bodySemi, c.textPrimary)),
              Text('Starts with your first payment', style: _st(PNTypography.caption2, c.textSecondary)),
              const SizedBox(height: 10),
              PNButton(label: 'Add Money', size: PNButtonSize.sm, onPressed: () => open(PNApp.addmoney)),
            ],
          ),
        ),
        Flexible(child: _emptyRing(context, size: 100)),
      ],
    );
    if (!large) return body;
    Widget note(PNApp app, String t, String s) => Expanded(
      child: Row(
        children: [
          ModuleTile(app, size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(t, style: _st(PNTypography.caption1Semi, c.textPrimary)),
                Text(
                  s,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _st(PNTypography.caption2, c.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(inBusiness),
        const SizedBox(height: 10),
        SizedBox(height: 120, child: body),
        const SizedBox(height: 8),
        Container(height: 1, color: c.divider),
        note(PNApp.transactions, 'Where your money went', 'Bills, transfers, Top Up and more'),
        note(PNApp.savings, 'How your month is going', 'Spent, saved and anything overdue'),
        note(PNApp.upcoming, 'Coming up', 'Payments due in the next 30 days'),
      ],
    );
  }
}
