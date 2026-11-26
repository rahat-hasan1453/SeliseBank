import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import '../data/money_flow.dart';

/// Home widget height (same as the other half/full-row widgets).
const double _height = 184;

/// Widget title: "Money" + green "Flow".
const _t1 = 'Money';
const _t2 = ' Flow';

/// Transaction History widget "Money Flow": an In donut and an Out donut,
/// each split by category, with the net for the period.
class MoneyFlowWidget extends StatelessWidget {
  const MoneyFlowWidget({
    super.key,
    required this.flow,
    this.large = false,
    this.onOpen,
    this.onSeeAll,
    this.onDownload,
    this.onAddMoney,
  });

  final MoneyFlow flow;
  final bool large;

  /// Tap on the widget body: opens Transaction History.
  final VoidCallback? onOpen;
  final VoidCallback? onSeeAll;

  /// Large only: Download statement for the current period.
  final VoidCallback? onDownload;

  /// Empty state call to action.
  final VoidCallback? onAddMoney;

  @override
  Widget build(BuildContext context) {
    final Widget body = flow.isEmpty
        ? _Empty(this)
        : large
        ? _Large(flow)
        : _Medium(flow);
    return Semantics(
      label: _semantics,
      child: PNCard(
        height: _height,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            large ? _LargeHeader(widget: this) : _MediumHeader(flow),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }

  String get _semantics {
    if (flow.isEmpty) return 'Money Flow, ${flow.period}. No transactions yet.';
    String side(List<FlowPart> parts) =>
        parts.map((p) => '${p.category.label} ${pnTaka(p.amount, decimals: false)}').join(', ');
    return 'Money Flow, ${flow.period}. '
        'In ${pnTaka(flow.totalIn, decimals: false)}: ${side(flow.rankedIn)}. '
        'Out ${pnTaka(flow.totalOut, decimals: false)}: ${side(flow.rankedOut)}. '
        'Net ${pnTaka(flow.net, decimals: false)}.';
  }
}

// ---------------------------------------------------------------------------
// Headers

/// Large: title, period, Download statement and See all on one row.
class _LargeHeader extends StatelessWidget {
  const _LargeHeader({required this.widget});
  final MoneyFlowWidget widget;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return SizedBox(
      height: 32,
      child: Row(
        children: [
          const PNAccentTitle(_t1, _t2, large: true),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              widget.flow.period,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption2Medium.copyWith(color: c.textSecondary),
            ),
          ),
          _RoundAction(icon: PNGlyph.download, label: 'Download statement', onTap: widget.onDownload),
          const SizedBox(width: 4),
          PNPressable(
            onTap: widget.onSeeAll,
            scale: .95,
            semanticLabel: 'See all transactions',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                children: [
                  Text('See all', style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
                  PNIcon(PNGlyph.chevronRight, size: 14, color: c.textSecondary),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Medium: title with the period as a subtitle underneath (one line does not
/// fit on a 375pt phone).
class _MediumHeader extends StatelessWidget {
  const _MediumHeader(this.flow);
  final MoneyFlow flow;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PNAccentTitle(_t1, _t2, compact: true),
        Text(
          flow.period,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: PNTypography.caption2Medium.copyWith(color: c.textSecondary),
        ),
      ],
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.icon, required this.label, this.onTap});
  final PNGlyph icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .9,
      semanticLabel: label,
      child: Container(
        width: 32,
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c.tintFill, shape: BoxShape.circle),
        child: PNIcon(icon, size: 16, color: c.isDark ? Colors.white : c.link),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Body

/// "Net +৳74.3k" — green when positive, pink when negative.
class _Net extends StatelessWidget {
  const _Net(this.flow);
  final MoneyFlow flow;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final v = flow.net;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'Net  ',
            style: PNTypography.caption2Medium.copyWith(color: c.textSecondary),
          ),
          TextSpan(
            text: '${v >= 0 ? '+' : ''}${pnTakaShort(v)}',
            style: PNTypography.caption1Semi.copyWith(color: v >= 0 ? c.success : c.kvExpense, letterSpacing: 0),
          ),
        ],
      ),
      maxLines: 1,
    );
  }
}

/// One category per row: dot + name.
class _Legend extends StatelessWidget {
  const _Legend({required this.categories});
  final List<FlowCategory> categories;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final style = PNTypography.caption3.copyWith(color: c.textSecondary, fontWeight: FontWeight.w500);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final cat in categories)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 1.5),
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(color: cat.color, shape: BoxShape.circle),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(cat.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// "In" / "Out" sits in the hole; the total sits under its donut.
class _SideDonut extends StatelessWidget {
  const _SideDonut({required this.label, required this.parts, required this.total, required this.diameter});
  final String label;
  final List<FlowPart> parts;
  final double total;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final small = diameter < 80;
    final text = small ? PNTypography.caption1Semi : PNTypography.bodySemi;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        PNDonut(
          diameter: diameter,
          inner: .6,
          slices: [for (final p in parts) (value: p.amount, color: p.category.color, deep: p.category.deep)],
          semanticLabel: '$label ${pnTaka(total, decimals: false)}',
          center: Text(label, style: text.copyWith(color: c.textSecondary)),
        ),
        SizedBox(height: small ? 2 : 4),
        Text(pnTakaShort(total), style: text.copyWith(color: c.textPrimary, letterSpacing: 0)),
      ],
    );
  }
}

class _Medium extends StatelessWidget {
  const _Medium(this.flow);
  final MoneyFlow flow;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Spacer(),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _SideDonut(label: 'In', parts: flow.rankedIn, total: flow.totalIn, diameter: 70),
          _SideDonut(label: 'Out', parts: flow.rankedOut, total: flow.totalOut, diameter: 70),
        ],
      ),
      const Spacer(),
      Center(child: _Net(flow)),
    ],
  );
}

class _Large extends StatelessWidget {
  const _Large(this.flow);
  final MoneyFlow flow;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _SideDonut(label: 'In', parts: flow.rankedIn, total: flow.totalIn, diameter: 96),
      const SizedBox(width: 10),
      _SideDonut(label: 'Out', parts: flow.rankedOut, total: flow.totalOut, diameter: 96),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _Net(flow),
            const SizedBox(height: 4),
            _Legend(categories: flow.categories),
          ],
        ),
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Empty

class _Empty extends StatelessWidget {
  const _Empty(this.w);
  final MoneyFlowWidget w;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final text = Text(
      'Your money in and out will appear here.',
      maxLines: 3,
      style: PNTypography.caption2.copyWith(color: c.textSecondary),
    );
    if (!w.large) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Spacer(),
          const PNDonut(diameter: 56, slices: []),
          const Spacer(),
          text,
        ],
      );
    }
    return Row(
      children: [
        const PNDonut(diameter: 96, slices: []),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              text,
              const SizedBox(height: 12),
              PNButton(label: 'Add Money', size: PNButtonSize.sm, onPressed: w.onAddMoney),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Small

/// Small size: the Transactions app icon with a Net badge.
class MoneyFlowIcon extends StatelessWidget {
  const MoneyFlowIcon({super.key, required this.flow, this.onTap});

  final MoneyFlow flow;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final v = flow.net;
    final positive = v >= 0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        PNAppIcon(PNApp.transactions, label: 'Transactions', onTap: onTap),
        if (!flow.isEmpty)
          Positioned(
            top: -6,
            right: 0,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: positive ? (c.isDark ? PNPalette.neon : PNPalette.greenWordLight) : c.kvExpense,
                  borderRadius: BorderRadius.circular(PNRadius.full),
                  border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .35 : .9), width: 1.5),
                ),
                child: Text(
                  '${positive ? '+' : ''}${pnTakaShort(v)}',
                  style: PNTypography.caption3Semi.copyWith(color: positive && c.isDark ? PNPalette.ink : Colors.white),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
