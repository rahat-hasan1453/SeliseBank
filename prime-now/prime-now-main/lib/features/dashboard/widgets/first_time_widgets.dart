import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import '../data/home_data_state.dart';
import '../../../brand/brand_config.dart';

/// Rocket (Lucide geometry, 24×24) for Getting started.
const _rocket =
    '<path d="M4.5 16.5c-1.5 1.26-2 5-2 5s3.74-.5 5-2c.71-.84.7-2.13-.09-2.91a2.18 2.18 0 0 0-2.91-.09z"/>'
    '<path d="m12 15-3-3a22 22 0 0 1 2-3.95A12.88 12.88 0 0 1 22 2c0 2.72-.78 7.5-6 11a22.35 22.35 0 0 1-4 2z"/>'
    '<path d="M9 12H4s.55-3.03 2-4c1.62-1.08 5 0 5 0"/><path d="M12 15v5s3.03-.55 4-2c1.08-1.62 0-5 0-5"/>';

// ───────────────────────────── Getting started ─────────────────────────────

/// Done segments of the progress bar.
const checklistGreen = Color(0xFFA6E88A);

/// Getting started (Large): a rocket, "Get started · n of 3" and Hide; a
/// segmented bar, one segment per task; "✓ n done" for the finished ones
/// (tap to see them); then each task left as a big glass row (≥56pt, the
/// whole row is the button) with its title and full hint. The next task is
/// purple, the primary action. With everything done it says "You're all set"
/// for the rest of the visit, then leaves Home.
class GettingStartedWidget extends StatefulWidget {
  const GettingStartedWidget({super.key, required this.data, this.onTask, this.onHide});

  final HomeDataState data;
  final void Function(ChecklistTask task)? onTask;
  final VoidCallback? onHide;

  static const double rowMinHeight = 56;

  @override
  State<GettingStartedWidget> createState() => _GettingStartedWidgetState();
}

class _GettingStartedWidgetState extends State<GettingStartedWidget> {
  bool _showDone = false;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final data = widget.data;
    final tasks = data.tasks;
    final doneTasks = [
      for (final t in tasks)
        if (t.done(data)) t,
    ];
    final left = [
      for (final t in tasks)
        if (!t.done(data)) t,
    ];
    final total = tasks.length;
    if (left.isEmpty) {
      data.markCelebrated();
      return PNCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const PNGlassIcon(size: 56, child: PNGlyphMark(svgBody: _rocket, size: 28)),
            const SizedBox(height: 14),
            Text('You’re all set', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
            const SizedBox(height: 4),
            Text(
              'Your ${Brand.app} account is ready to use.',
              style: PNTypography.caption1.copyWith(color: c.textSecondary),
            ),
          ],
        ),
      );
    }
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const PNGlassIcon(size: 36, child: PNGlyphMark(svgBody: _rocket, size: 18)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Get started · ${doneTasks.length} of $total',
                  style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 16),
                ),
              ),
              PNPressable(
                onTap: widget.onHide,
                scale: .95,
                semanticLabel: 'Hide Get started',
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: Text('Hide', style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _Segments(done: doneTasks.length, total: total),
          const SizedBox(height: 10),
          Expanded(
            // Every task left fits a Large tile; it scrolls rather than clip
            // if hints wrap (large text sizes).
            child: SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (doneTasks.isNotEmpty)
                    _DoneLine(tasks: doneTasks, open: _showDone, onTap: () => setState(() => _showDone = !_showDone)),
                  for (var i = 0; i < left.length; i++) ...[
                    if (i > 0) const SizedBox(height: 6),
                    TaskRow(
                      task: left[i],
                      next: i == 0,
                      onTap: widget.onTask == null || left[i].action == ChecklistAction.none
                          ? null
                          : () => widget.onTask!(left[i]),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One segment per task, the done ones green.
class _Segments extends StatelessWidget {
  const _Segments({required this.done, required this.total});
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$done of $total done',
    child: Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(
            child: AnimatedContainer(
              key: ValueKey('segment-$i'),
              duration: PNMotion.base,
              height: 5,
              decoration: BoxDecoration(
                color: i < done ? checklistGreen : Colors.white.withValues(alpha: .15),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// "✓ n done", muted; tapping lists the finished tasks.
class _DoneLine extends StatelessWidget {
  const _DoneLine({required this.tasks, required this.open, required this.onTap});
  final List<ChecklistTask> tasks;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final muted = PNTypography.caption1Semi.copyWith(color: c.textSecondary);
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '${tasks.length} done${open ? ', showing' : ''}',
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 24,
              child: Row(
                children: [
                  const PNIcon(PNGlyph.check, size: 14, color: checklistGreen, stroke: 2.6),
                  const SizedBox(width: 6),
                  Text('${tasks.length} done', style: muted),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: open ? .5 : 0,
                    duration: PNMotion.fast,
                    child: PNIcon(PNGlyph.chevronDown, size: 14, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            AnimatedSize(
              duration: PNMotion.base,
              curve: PNMotion.press,
              alignment: Alignment.topLeft,
              child: open
                  ? Padding(
                      padding: const EdgeInsets.only(left: 20, top: 2),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final t in tasks)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                t.title,
                                style: PNTypography.caption1.copyWith(
                                  color: c.textSecondary,
                                  decoration: TextDecoration.lineThrough,
                                  decorationColor: c.textSecondary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

/// A task left to do: a glass row at least 56pt tall, the whole row the
/// button. [next] (the first one) is purple glass, the primary action.
class TaskRow extends StatefulWidget {
  const TaskRow({super.key, required this.task, this.next = false, this.onTap});
  final ChecklistTask task;
  final bool next;
  final VoidCallback? onTap;

  @override
  State<TaskRow> createState() => _TaskRowState();
}

class _TaskRowState extends State<TaskRow> {
  bool _down = false;

  void _press(bool v) {
    if (widget.onTap != null && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final t = widget.task;
    final fill = widget.next
        ? context.pn.colors.accent.withValues(alpha: _down ? .5 : .35)
        : Colors.white.withValues(alpha: _down ? .12 : .06);
    final border = Colors.white.withValues(alpha: widget.next ? .35 : .14);
    return Semantics(
      button: widget.onTap != null,
      label: '${t.title}. ${t.subtitle}${widget.next ? '. Next step' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        child: AnimatedScale(
          scale: _down ? .98 : 1,
          duration: PNMotion.fast,
          child: AnimatedContainer(
            duration: PNMotion.fast,
            constraints: const BoxConstraints(minHeight: GettingStartedWidget.rowMinHeight),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withValues(alpha: .55), width: 1.6),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        t.title,
                        style: PNTypography.body.copyWith(
                          color: c.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        t.subtitle,
                        style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11, height: 1.3),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (widget.onTap != null) PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────────── Loans, not yet ─────────────────────────────

/// The Loans folder before NOW Advance and WeGrow unlock: a bank glyph,
/// "Instant loans", when they unlock, and "See how".
class LoansLockedWidget extends StatelessWidget {
  const LoansLockedWidget({super.key, this.onSeeHow, this.note = 'Unlocks after $loanUnlockMonths months of activity'});

  /// Null: no "See how".
  final VoidCallback? onSeeHow;
  final String note;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PNGlassIcon(size: 40, child: PNIcon(PNGlyph.bank, size: 20, color: c.isDark ? Colors.white : c.textPrimary)),
          const Spacer(),
          Text('Instant loans', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
          const SizedBox(height: 2),
          Text(note, style: PNTypography.caption2.copyWith(color: c.textSecondary, height: 1.3)),
          if (onSeeHow != null) ...[const SizedBox(height: 10), GhostPill(label: 'See how', onTap: onSeeHow)],
        ],
      ),
    );
  }
}

/// A quiet outlined pill (no fill).
class GhostPill extends StatelessWidget {
  const GhostPill({super.key, required this.label, this.onTap, this.icon});
  final String label;
  final VoidCallback? onTap;
  final PNGlyph? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final fg = c.isDark ? Colors.white : c.textPrimary;
    return PNPressable(
      onTap: onTap,
      scale: .95,
      semanticLabel: label,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: fg.withValues(alpha: .4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[PNIcon(icon!, size: 13, color: fg, stroke: 2.4), const SizedBox(width: 4)],
            Text(label, style: PNTypography.buttonSm.copyWith(color: fg)),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Money Flow, early ─────────────────────────────

/// Faint placeholder bars where Money Flow's chart will be.
class GhostBars extends StatelessWidget {
  const GhostBars({super.key});

  static const _heights = [.45, .7, .35, .85, .55, .65];

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 0; i < _heights.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: FractionallySizedBox(
              heightFactor: _heights[i],
              alignment: Alignment.bottomCenter,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// Money Flow with nothing to chart yet: ghost bars, a line, and (before any
/// money) "+ Add money". After the first deposit the line names it instead.
class MoneyFlowEarly extends StatelessWidget {
  const MoneyFlowEarly({super.key, required this.firstDeposit, this.onAddMoney, this.wide = false});

  /// Null before any money has come in.
  final double? firstDeposit;
  final VoidCallback? onAddMoney;

  /// Medium / Large: text beside the bars rather than under.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final text = firstDeposit == null
        ? 'Your money in and out will show here.'
        : 'Your first ${pnTaka(firstDeposit!, decimals: false).replaceFirst(' ', '')} is in. '
              'Spending shows here as you use it.';
    final words = Text(text, style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.3));
    final pill = firstDeposit == null && onAddMoney != null
        ? GhostPill(label: 'Add money', icon: PNGlyph.plus, onTap: onAddMoney)
        : null;
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: wide
          ? Row(
              children: [
                const Expanded(child: GhostBars()),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      words,
                      if (pill != null) ...[const SizedBox(height: 10), pill],
                    ],
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(child: GhostBars()),
                const SizedBox(height: 10),
                words,
                if (pill != null) ...[const SizedBox(height: 10), pill],
              ],
            ),
    );
  }
}
