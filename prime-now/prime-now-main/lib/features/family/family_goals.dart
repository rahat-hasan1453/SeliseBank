import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton;
import '../onboarding/onboarding_ui.dart';
import '../savings/savings_open_screen.dart' show MonthDayGrid;
import '../transfer/flow_ui.dart';
import '../upcoming/when_rows.dart' show pickWhenDate;
import 'family_data.dart';
import 'family_parts.dart';
import 'family_task_sheet.dart' show SheetTop;
import 'family_ui.dart';

/// Goals: a child's savings goals, which the parent approves and pays into.
/// A reached goal's money is free to spend straight away.

const _mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Mar 2027".
String monthYear(DateTime d) => '${_mo[d.month - 1]} ${d.year}';

/// "12th".
String ordinalDay(int d) =>
    '$d${(d % 100 >= 11 && d % 100 <= 13) ? 'th' : const ['th', 'st', 'nd', 'rd'].elementAtOrNull(d % 10) ?? 'th'}';

/// The next [day] of a month after [today].
DateTime nextOn(DateTime today, int day) {
  final t = DateTime(today.year, today.month, day);
  return t.isAfter(today) ? t : DateTime(today.year, today.month + 1, day);
}

/// "Raiha", "Zarin and Arshia".
String kidNames(FamilyState f, List<String> ks) {
  final n = [for (final k in ks) whoName(f, k)];
  return n.length <= 1 ? n.join() : '${n.sublist(0, n.length - 1).join(', ')} and ${n.last}';
}

/// "Shakir’s", "Zarin and Arshia’s".
String kidsPossessive(FamilyState f, List<String> ks) => '${kidNames(f, ks)}’s';

/// A running goal whose automatic payment failed (balance too low).
bool goalMissed(FamGoal g) => g.state == GoalState.active && g.missed != null;

/// When a missed payment is tried again (the next day): "tomorrow" or "25 Oct".
String missedRetry(FamGoal g, DateTime today) {
  final m = g.missed!;
  final retry = DateTime(m.year, m.month, m.day + 1);
  return retry == DateTime(today.year, today.month, today.day + 1) ? 'tomorrow' : dayMonth(retry);
}

/// "24 Oct", or nothing when the day isn't known.
String endedOn(FamGoal g) => g.ended == null ? '' : dayMonth(g.ended!);

/// No goals right now for [k] (null: all children). Mentions History when
/// there are past goals.
Widget goalsEmpty(FamilyState f, [Kid? k]) {
  final past = f.goalsFor(kid: k?.id, past: true).isNotEmpty;
  return EmptyCard(
    glyph: PNGlyph.target,
    title: 'No goals right now',
    line:
        'When ${k == null ? 'your children save' : '${k.name} saves'} for something, it shows here.'
        '${past ? ' Past goals are in History.' : ''}',
  );
}

// ── The ring and the card ──

/// The goal's ring: the child's colour (white for a shared goal), % saved,
/// the goal's icon in the middle. Asking: an empty ring.
class GoalRing extends StatelessWidget {
  const GoalRing({super.key, required this.goal, required this.family, this.size = 56, this.stroke = 5});
  final FamGoal goal;
  final FamilyState family;
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final color = goal.shared ? Colors.white : whoColor(family, goal.kids.first);
    final reached = goal.state == GoalState.reached || goal.state == GoalState.spent;
    return ScoreRing(
      value: goal.state == GoalState.asking ? 0 : goal.progress,
      color: color,
      size: size,
      stroke: stroke,
      child: Container(
        width: size - stroke * 2 - 8,
        height: size - stroke * 2 - 8,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF241A3C)),
        child: Center(
          child: PNIcon(reached ? PNGlyph.trophy : goal.kind.glyph, size: size * .32, color: Colors.white),
        ),
      ),
    );
  }
}

/// Mini avatars + "Shakir", or stacked + "2 children".
class GoalWhose extends StatelessWidget {
  const GoalWhose({super.key, required this.goal, required this.family});
  final FamGoal goal;
  final FamilyState family;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final ks = [for (final k in goal.kids) ?family.kid(k)];
    return Row(
      children: [
        KidStack(ks, size: 16),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            ks.length == 1 ? ks.first.name : '${ks.length} children',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
          ),
        ),
      ],
    );
  }
}

/// A goal card: the ring, the name, whose, and "৳4,745 of ৳6,500". Waiting
/// for you: a dashed lilac border and "To review · wants to start" with the
/// dot. A missed automatic payment: an alert line (not to review).
class GoalCard2 extends StatelessWidget {
  const GoalCard2({super.key, required this.goal, required this.family, required this.onTap, this.width});
  final FamGoal goal;
  final FamilyState family;
  final VoidCallback onTap;

  /// Null: fills its column.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final waiting = family.waitingGoal(goal);
    final reached = goal.state == GoalState.reached;
    final missed = goalMissed(goal);
    final missedText = missed ? 'Payment missed · trying again ${missedRetry(goal, family.today)}' : '';
    final line = goal.state == GoalState.asking
        ? Row(
            children: [
              const ReviewDot(),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  'To review · wants to start',
                  style: PNTypography.caption2.copyWith(
                    color: c.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          )
        : missed
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: PNIcon(PNGlyph.alertCircle, size: 12, color: c.textPrimary),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(missedText, style: PNTypography.caption2.copyWith(color: c.textPrimary, fontSize: 11.5)),
              ),
            ],
          )
        : reached
        ? Row(
            children: [
              if (waiting) ...[const ReviewDot(), const SizedBox(width: 7)],
              PNIcon(PNGlyph.trophy, size: 12, color: c.textPrimary),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  'Reached',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.caption2.copyWith(
                    color: c.textPrimary,
                    fontWeight: waiting ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          )
        : Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: tk(goal.saved),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text: '  of ${tk(goal.target)}',
                  style: TextStyle(color: c.textSecondary),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PNTypography.caption2.copyWith(color: c.textPrimary, fontSize: 11.5),
          );
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GoalRing(goal: goal, family: family),
        const SizedBox(height: 10),
        Text(
          goal.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14.5),
        ),
        const SizedBox(height: 4),
        GoalWhose(goal: goal, family: family),
        const SizedBox(height: 6),
        line,
      ],
    );
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel:
          '${goal.name}, '
          '${goal.state == GoalState.asking ? 'to review, wants to start' : '${tk(goal.saved)} of ${tk(goal.target)}'}'
          '${missed ? ', $missedText' : ''}',
      child: SizedBox(
        width: width,
        child: waiting
            ? CustomPaint(
                painter: DashedRRect(PNPalette.lilac.withValues(alpha: .85)),
                child: Padding(padding: const EdgeInsets.all(14), child: body),
              )
            : FamGlass(child: body),
      ),
    );
  }
}

/// A 2-column grid of goal cards that fill their columns.
class GoalGrid extends StatelessWidget {
  const GoalGrid({super.key, required this.goals, required this.family, required this.onTap});
  final List<FamGoal> goals;
  final FamilyState family;
  final ValueChanged<FamGoal> onTap;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var r = 0; r < (goals.length / 2).ceil(); r++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = r * 2; i < r * 2 + 2; i++) ...[
                  if (i > r * 2) const SizedBox(width: 10),
                  Expanded(
                    child: i < goals.length
                        ? GoalCard2(goal: goals[i], family: family, onTap: () => onTap(goals[i]))
                        : const SizedBox(),
                  ),
                ],
              ],
            ),
          ),
        ),
    ],
  );
}

// ── Shares ──

/// "✓ Adds up to ৳2,500", "৳100 more than the goal", "৳300 short".
class AddsUpLine extends StatelessWidget {
  const AddsUpLine({super.key, required this.planned, required this.target});
  final int planned;
  final int target;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final ok = planned == target;
    final text = ok
        ? 'Adds up to ${tk(target)}'
        : planned > target
        ? '${tk(planned - target)} more than the goal'
        : '${tk(target - planned)} short';
    return Row(
      key: const ValueKey('adds-up'),
      children: [
        PNIcon(ok ? PNGlyph.check : PNGlyph.alertCircle, size: 14, color: ok ? c.textPrimary : flowAmber),
        const SizedBox(width: 6),
        Text(text, style: PNTypography.caption1.copyWith(color: ok ? c.textPrimary : flowAmber, fontSize: 12.5)),
      ],
    );
  }
}

/// Who pays in: one row per person with a stepper, the adds-up line, then
/// "ADD FROM FAMILY" chips. An added sibling's row has a Remove link under
/// the name (no ✕, so the steppers stay aligned).
class ShareEditor extends StatelessWidget {
  const ShareEditor({
    super.key,
    required this.family,
    required this.shares,
    required this.target,
    required this.owners,
    required this.onChanged,
  });
  final FamilyState family;
  final List<GoalShare> shares;
  final int target;

  /// Whose goal it is (they can't be removed).
  final List<String> owners;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final others = [
      for (final k in family.kids)
        if (!shares.any((s) => s.who == k.id)) k,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FamGlass(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, s) in shares.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  child: Row(
                    children: [
                      whoAvatar(family, s.who, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              whoName(family, s.who),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                            ),
                            if (!s.you && !owners.contains(s.who))
                              PNPressable(
                                onTap: () {
                                  shares.remove(s);
                                  onChanged();
                                },
                                semanticLabel: 'Remove ${whoName(family, s.who)}',
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    'Remove',
                                    style: PNTypography.caption1Semi.copyWith(
                                      color: c.textSecondary,
                                      decoration: TextDecoration.underline,
                                      decorationColor: c.textSecondary,
                                    ),
                                  ),
                                ),
                              )
                            else
                              Text(
                                s.you ? 'Your account' : 'Their account',
                                style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AmountStepper(
                        label: '${whoName(family, s.who)} share',
                        value: s.share,
                        onChanged: (v) {
                          s.share = v;
                          onChanged();
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        AddsUpLine(planned: shares.fold(0, (t, s) => t + s.share), target: target),
        if (others.isNotEmpty) ...[
          const ObLabel('Add from family'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in others)
                PNPressable(
                  onTap: () {
                    shares.add(GoalShare(k.id, 0));
                    onChanged();
                  },
                  semanticLabel: 'Add ${k.name}',
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: chipDecoration(),
                    child: Text('+ ${k.name}', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Even shares that add up to [target] (rounded to ৳100; the first takes the rest).
void splitEvenly(List<GoalShare> shares, int target) {
  if (shares.isEmpty) return;
  final each = (target / shares.length / 100).floor() * 100;
  for (final s in shares) {
    s.share = each;
  }
  shares.first.share += target - each * shares.length;
}

// ── Automatic payments ──

/// "On · ৳300 on the 12th of each month", or "Off · you add money yourself".
String autoLine(AutoPay a) =>
    a.on ? 'On · ${tk(a.amount)} on the ${ordinalDay(a.day)} of each month' : 'Off · you add money yourself';

/// "2 payments · first on 12 Nov · your share done by Jan 2027".
String autoSummary(AutoPay a, int left, DateTime today) {
  if (left <= 0) return 'Your share is paid.';
  final n = (left / math.max(a.amount, 1)).ceil();
  final first = nextOn(today, a.day);
  final last = DateTime(first.year, first.month + n - 1, a.day);
  return '$n ${n == 1 ? 'payment' : 'payments'} · first on ${dayMonth(first)} · your share done by ${monthYear(last)}';
}

/// The monthly amount, never more than the share [left] (when there is one).
int clampAuto(int amount, int left) => left > 0 ? math.min(amount, left) : amount;

/// "Pay my share automatically": one settings-style row; the subtitle is the status.
class AutoPayRow extends StatelessWidget {
  const AutoPayRow({super.key, required this.auto, required this.onTap});
  final AutoPay auto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .99,
      semanticLabel: 'Pay my share automatically, ${autoLine(auto)}',
      child: FamGlass(
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: c.textPrimary.withValues(alpha: .1),
              ),
              child: PNIcon(PNGlyph.repeat, size: 17, color: c.textPrimary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pay my share automatically',
                    style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                  ),
                  Text(
                    autoLine(auto),
                    key: const ValueKey('auto-line'),
                    style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// The amount and the day, with the live summary (the sheet and the new-goal step).
class AutoSetup extends StatelessWidget {
  const AutoSetup({super.key, required this.auto, required this.left, required this.today, required this.onChanged});
  final AutoPay auto;
  final int left;
  final DateTime today;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FamGlass(
          child: Row(
            children: [
              Expanded(
                child: Text('Each month', style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
              ),
              AmountStepper(
                label: 'Each month',
                value: auto.amount,
                min: math.min(100, math.max(left, 0)),
                max: left,
                onChanged: (v) {
                  auto.amount = v;
                  onChanged();
                },
              ),
            ],
          ),
        ),
        const ObLabel('On day'),
        MonthDayGrid(
          selected: auto.day,
          onPick: (d) {
            HapticFeedback.selectionClick();
            auto.day = d;
            onChanged();
          },
        ),
        const SizedBox(height: 4),
        Text(
          autoSummary(auto, left, today),
          key: const ValueKey('auto-summary'),
          style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
        ),
      ],
    );
  }
}

/// Its own stacked sheet over the goal. Off → "Turn on · ৳300 a month"; on →
/// Turn off | Save changes, the same in every context. On a running goal
/// Turn on and Save ask for the mPIN; Turn off doesn't. While approving or
/// creating ([draft]), the buttons only set the choice: they write into
/// [auto] (the draft's copy) and [left] is the draft's share.
Future<void> openAutoPaySheet(
  BuildContext context,
  FamilyHost host,
  FamGoal goal, {
  bool draft = false,
  AutoPay? auto,
  int? left,
  VoidCallback? onChanged,
}) => showFamSheet<void>(
  context,
  builder: (_) => _AutoPaySheet(
    host: host,
    goal: goal,
    draft: draft,
    auto: auto ?? goal.auto,
    left: left ?? goal.mine?.left ?? 0,
    onChanged: onChanged,
  ),
);

class _AutoPaySheet extends StatefulWidget {
  const _AutoPaySheet({
    required this.host,
    required this.goal,
    required this.draft,
    required this.auto,
    required this.left,
    this.onChanged,
  });
  final FamilyHost host;
  final FamGoal goal;
  final bool draft;
  final AutoPay auto;
  final int left;
  final VoidCallback? onChanged;

  @override
  State<_AutoPaySheet> createState() => _AutoPaySheetState();
}

class _AutoPaySheetState extends State<_AutoPaySheet> {
  late final AutoPay _edit = widget.auto.copy()..amount = clampAuto(widget.auto.amount, _left);
  int get _left => widget.left;

  Future<void> _apply({required bool on}) async {
    final g = widget.goal;
    if (on && !widget.draft) {
      final ok = await confirmMpin(context, line: 'Pay ${tk(_edit.amount)} into ${g.name} each month');
      if (!ok || !mounted) return;
    }
    widget.auto
      ..on = on
      ..amount = _edit.amount
      ..day = _edit.day;
    // Off: nothing is retried, so a missed payment is no longer pending.
    if (!on && !widget.draft) g.missed = null;
    widget.host.family.changed();
    widget.onChanged?.call();
    if (!mounted) return;
    Navigator.of(context).pop();
    if (!widget.draft) showPNToast(context, on ? 'Automatic payments on' : 'Automatic payments off');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final on = widget.auto.on;
    return FamSheet(
      footer: on
          ? FooterPair(
              secondary: 'Turn off',
              danger: true,
              onSecondary: () => _apply(on: false),
              primary: 'Save changes',
              onPrimary: () => _apply(on: true),
            )
          : FooterPair(primary: 'Turn on · ${tk(_edit.amount)} a month', onPrimary: () => _apply(on: true)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Pay my share automatically', style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 19)),
          Text(widget.goal.name, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
          const SizedBox(height: 10),
          NoteLine(
            'A set amount moves from your account into the goal every month, until your ${tk(_left)} is paid. '
            'Change or stop it any time.',
          ),
          const SizedBox(height: 14),
          AutoSetup(auto: _edit, left: _left, today: widget.host.family.today, onChanged: () => setState(() {})),
        ],
      ),
    );
  }
}

// ── The goal sheet ──

/// The goal's sheet: what it shows depends on where the goal is.
Future<void> openGoalSheet(BuildContext context, FamilyHost host, FamGoal goal) => showFamSheet<void>(
  context,
  builder: (_) => GoalSheet(host: host, goal: goal),
);

enum _GView { detail, decline, add, stop }

class GoalSheet extends StatefulWidget {
  const GoalSheet({super.key, required this.host, required this.goal});
  final FamilyHost host;
  final FamGoal goal;

  @override
  State<GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends State<GoalSheet> {
  FamilyHost get _h => widget.host;
  FamilyState get _f => _h.family;
  FamGoal get _g => widget.goal;
  _GView _view = _GView.detail;
  bool _back = false;
  final _note = TextEditingController();
  int _add = 0;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _go(_GView v, {bool back = false}) => setState(() {
    _back = back;
    _view = v;
  });

  void _refresh() => setState(() {});

  // While asking, the editor works on a copy of the child's plan; only
  // Approve commits it. Closing or declining leaves their plan as it was.
  late final List<GoalShare> _shares = [for (final s in _g.shares) GoalShare(s.who, s.share, paid: s.paid)];
  late final AutoPay _auto = _g.auto.copy();

  /// The goal's amount: the child's ask until you change it.
  late int _target = _g.target;

  int get _myShare => _shares.where((s) => s.you).firstOrNull?.share ?? 0;

  /// After any share change: the monthly amount stays within your share.
  void _sharesChanged() => setState(() => _auto.amount = clampAuto(_auto.amount, _myShare));

  bool get _edited =>
      _shares.length != _g.shares.length ||
      _shares.indexed.any((e) => e.$2.who != _g.shares[e.$1].who || e.$2.share != _g.shares[e.$1].share);

  bool get _addsUp => _shares.fold(0, (t, s) => t + s.share) == _target;

  Future<void> _approve() async {
    final auto = _auto.on && _myShare > 0;
    if (auto) {
      final ok = await confirmMpin(context, line: 'Start ${_g.name} with automatic payments');
      if (!ok || !mounted) return;
    }
    _g
      ..target = _target
      ..shares.clear()
      ..shares.addAll(_shares)
      ..auto = (_auto..on = auto)
      ..state = GoalState.active;
    _f.changed();
    if (!mounted) return;
    goalStartedSuccess(context, _h, _g);
  }

  void _decline() {
    _g
      ..state = GoalState.declined
      ..note = _note.text.trim().isEmpty ? null : _note.text.trim()
      ..ended = _f.today;
    _f.changed();
    Navigator.of(context).pop();
    showPNToast(context, 'Goal declined');
  }

  /// Your missed automatic payment, paid now (no more than your share left).
  int get _missedAmount => math.min(_g.auto.amount, _g.mine?.left ?? 0);

  Future<void> _addMoney() => _pay(_add);

  Future<void> _payMissed() => _pay(_missedAmount, missed: true);

  Future<void> _pay(int amount, {bool missed = false}) async {
    final mine = _g.mine;
    if (mine == null || amount <= 0) return;
    final ok = await payFromParent(context, _h, amount, line: 'Add ${tk(amount)} to ${_g.name}');
    if (!ok || !mounted) return;
    mine.paid += amount;
    _h.account.debit(amount.toDouble());
    if (missed) _g.missed = null;
    if (_g.saved >= _g.target) {
      _g
        ..state = GoalState.reached
        ..missed = null;
    }
    _f.changed();
    famSuccess(
      context,
      _h,
      title: 'Added to the goal',
      amount: amount,
      status: 'In ${kidsPossessive(_f, _g.kids)} goal now',
      toAvatar: GoalRing(goal: _g, family: _f, size: 40, stroke: 3),
      toTitle: _g.name,
      toDetail: '${kidsPossessive(_f, _g.kids)} goal',
      details: [famDetail('Transaction ID', famRef(), copy: true)],
    );
  }

  void _stop() {
    // Your paid-in share comes back to your account (a negative debit: the
    // account has no credit yet).
    final back = _g.mine?.paid ?? 0;
    if (back > 0) _h.account.credit(back.toDouble());
    _g
      ..state = GoalState.stopped
      ..ended = _f.today
      ..missed = null
      ..auto.on = false;
    _f.changed();
    Navigator.of(context).pop();
    showPNToast(context, 'Goal stopped · money returned');
  }

  // "tomorrow", or "on 25 Oct".
  String _retryWords() {
    final r = missedRetry(_g, _f.today);
    return r == 'tomorrow' ? r : 'on $r';
  }

  // ── Building ──

  // The child's avatar, like the loan sheet's header; the ring below shows the art.
  Widget _head() {
    final c = context.pn.colors;
    final ks = [for (final k in _g.kids) ?_f.kid(k)];
    return Row(
      children: [
        if (ks.length == 1) KidAvatar(ks.first, size: 44) else KidStack(ks, size: 30),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_g.name, style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 19)),
              Text(kidNames(_f, _g.kids), style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _hero() {
    final c = context.pn.colors;
    final asking = _g.state == GoalState.asking;
    final pct = (_g.progress * 100).round();
    return FamGlass(
      child: Row(
        children: [
          GoalRing(goal: _g, family: _f, size: 92, stroke: 8),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(asking ? 'Target' : 'Saved so far', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                Text(
                  tk(asking ? _target : _g.saved),
                  style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 28),
                ),
                Text(
                  asking
                      ? (_g.by == null ? 'No set date' : 'By ${monthYear(_g.by!)}')
                      : 'of ${tk(_g.target)} · $pct%${_g.by == null ? '' : ' · by ${monthYear(_g.by!)}'}',
                  style: PNTypography.caption1.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _paidRows() {
    final c = context.pn.colors;
    return FamGlass(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, s) in _g.shares.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  whoAvatar(_f, s.who, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          whoName(_f, s.who),
                          style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                        ),
                        Text(
                          '${tk(s.paid)} paid of ${tk(s.share)}',
                          style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
                        ),
                        const SizedBox(height: 6),
                        FamBar(value: s.share == 0 ? 0 : s.paid / s.share, color: whoColor(_f, s.who)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(tk(s.left), style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                      Text('left', style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _askDetail() {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(),
        const SizedBox(height: 14),
        _hero(),
        if (_g.reason != null) ...[
          const SizedBox(height: 12),
          NoteLine('“${_g.reason}”', glyph: PNGlyph.speech, italic: true),
        ],
        const SizedBox(height: 18),
        // The amount itself can change too; their ask stays underneath.
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Target', style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 16)),
                  Text(
                    '${kidNames(_f, _g.kids)} asked for ${tk(_g.target)}',
                    style: PNTypography.caption1.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
            AmountStepper(label: 'Target', value: _target, min: 100, onChanged: (v) => setState(() => _target = v)),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: Text('Who pays in', style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 16)),
            ),
            PNPressable(
              onTap: () {
                splitEvenly(_shares, _target);
                _sharesChanged();
              },
              semanticLabel: 'Split evenly',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: chipDecoration(),
                child: Text('Split evenly', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        // Always the child's own plan; once you change it, their numbers show.
        Text(
          _edited
              ? '${kidsPossessive(_f, _g.kids)} plan was '
                    '${[for (final s in _g.shares) '${whoName(_f, s.who)} ${tk(s.share)}'].join(' · ')}. '
                    'Change any amount.'
              : '${kidsPossessive(_f, _g.kids)} plan. Change any amount.',
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 10),
        ShareEditor(family: _f, shares: _shares, target: _target, owners: _g.kids, onChanged: _sharesChanged),
        if (_myShare > 0) ...[
          const SizedBox(height: 14),
          AutoPayRow(
            auto: _auto,
            onTap: () =>
                openAutoPaySheet(context, _h, _g, draft: true, auto: _auto, left: _myShare, onChanged: _refresh),
          ),
        ],
      ],
    );
  }

  Widget _progressDetail() {
    final c = context.pn.colors;
    final reached = _g.state == GoalState.reached;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(),
        const SizedBox(height: 14),
        _hero(),
        if (reached) ...[
          const SizedBox(height: 12),
          NoteLine('${kidNames(_f, _g.kids)} reached the goal. The money is free to spend.', glyph: PNGlyph.trophy),
        ] else ...[
          if (goalMissed(_g)) ...[
            const SizedBox(height: 12),
            FlowWarning(
              'Your ${tk(_missedAmount)} on ${dayMonth(_g.missed!)} didn’t go through. Your balance was too low. '
              'We’ll try again ${_retryWords()}.',
            ),
          ],
          // Only while some of your share is still to pay.
          if ((_g.mine?.left ?? 0) > 0) ...[
            const SizedBox(height: 12),
            AutoPayRow(
              auto: _g.auto,
              onTap: () => openAutoPaySheet(context, _h, _g, onChanged: _refresh),
            ),
          ],
        ],
        const ObLabel('Who pays in'),
        _paidRows(),
        if (_g.state == GoalState.active && _g.mine != null && _g.mine!.left == 0) ...[
          const SizedBox(height: 10),
          Text('Your share is fully paid.', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        ],
      ],
    );
  }

  Widget _declineView() {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _subHead('Decline goal', () => _go(_GView.detail, back: true)),
        const SizedBox(height: 14),
        Text(
          '${kidNames(_f, _g.kids)} will see it in their app. Add a note if you like.',
          style: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 14),
        ),
        const SizedBox(height: 12),
        FamGlass(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: TextField(
            key: const ValueKey('decline-note'),
            controller: _note,
            minLines: 2,
            maxLines: 3,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            style: PNTypography.body.copyWith(color: c.textPrimary),
            decoration: InputDecoration(
              border: InputBorder.none,
              counterText: '',
              hintText: 'e.g. Let’s start smaller',
              hintStyle: PNTypography.body.copyWith(color: c.textSecondary),
            ),
          ),
        ),
      ],
    );
  }

  Widget _addView() {
    final c = context.pn.colors;
    final left = _g.mine?.left ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _subHead('Add to my share', () => _go(_GView.detail, back: true)),
        const SizedBox(height: 10),
        Text(
          'Goes into ${kidsPossessive(_f, _g.kids)} goal now. You have ${tk(left)} left on your share.',
          style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 8),
        AmountEntry(
          key: const ValueKey('add-amount'),
          balance: 0,
          quick: const [],
          line: (v) => v > left
              ? (text: 'Up to ${tk(left)} left on your share', warn: true)
              : (text: 'From your account', warn: false),
          onContinue: (v) {
            _add = v;
            _addMoney();
          },
        ),
      ],
    );
  }

  Widget _stopView() {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _subHead('Stop this goal?', () => _go(_GView.detail, back: true)),
        const SizedBox(height: 14),
        Text(
          'The ${tk(_g.saved)} already saved goes back to whoever paid it in. Your automatic payments stop.',
          style: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 14),
        ),
      ],
    );
  }

  Widget _subHead(String title, VoidCallback onBack) {
    final c = context.pn.colors;
    return Row(
      children: [
        GlassCircleButton(icon: PNGlyph.chevronLeft, label: 'Back', size: 38, onTap: onBack),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 18)),
              Text(_g.name, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            ],
          ),
        ),
      ],
    );
  }

  Widget? _footer() {
    final asking = _g.state == GoalState.asking;
    final reached = _g.state == GoalState.reached;
    return switch (_view) {
      _GView.detail when asking => FooterPair(
        secondary: 'Decline',
        danger: true,
        onSecondary: () => _go(_GView.decline),
        primary: 'Approve and start',
        onPrimary: _addsUp ? _approve : null,
      ),
      _GView.detail when reached => null,
      _GView.detail when goalMissed(_g) && _missedAmount > 0 => FooterPair(
        secondary: 'Stop goal',
        danger: true,
        onSecondary: () => _go(_GView.stop),
        primary: 'Pay ${tk(_missedAmount)} now',
        onPrimary: _payMissed,
      ),
      _GView.detail => FooterPair(
        secondary: 'Stop goal',
        danger: true,
        onSecondary: () => _go(_GView.stop),
        primary: 'Add to my share',
        onPrimary: (_g.mine?.left ?? 0) > 0 ? () => _go(_GView.add) : null,
      ),
      _GView.decline => FooterPair(primary: 'Decline goal', onPrimary: _decline),
      _GView.stop => FooterPair(
        secondary: 'Keep it',
        onSecondary: () => _go(_GView.detail, back: true),
        primary: 'Stop goal',
        onPrimary: _stop,
      ),
      _GView.add => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (_view) {
      _GView.detail => _g.state == GoalState.asking ? _askDetail() : _progressDetail(),
      _GView.decline => _declineView(),
      _GView.add => _addView(),
      _GView.stop => _stopView(),
    };
    return FamSheet(
      footer: _footer(),
      child: ViewSwap(view: _view, back: _back, child: body),
    );
  }
}

/// "Goal started": every detail of the plan.
void goalStartedSuccess(BuildContext context, FamilyHost host, FamGoal g) {
  final f = host.family;
  famSuccess(
    context,
    host,
    title: 'Goal started',
    amount: g.target,
    status: 'Saving starts now',
    toAvatar: GoalRing(goal: g, family: f, size: 40, stroke: 3),
    toTitle: g.name,
    toDetail: '${kidsPossessive(f, g.kids)} goal',
    share: false,
    details: [
      famDetail('Goal', g.name),
      famDetail('Whose goal', kidNames(f, g.kids)),
      famDetail('Target', tk(g.target)),
      famDetail('By', g.by == null ? 'No set date' : monthYear(g.by!)),
      for (final s in g.shares) famDetail(s.you ? 'Your share' : '${whoName(f, s.who)}’s share', tk(s.share)),
      if (g.mine != null)
        famDetail(
          'Your automatic payments',
          g.auto.on ? '${tk(g.auto.amount)} on the ${ordinalDay(g.auto.day)}' : 'Off',
        ),
    ],
  );
}

// ── History ──

/// A past goal's record: spent, stopped or declined.
Future<void> openGoalRecord(BuildContext context, FamilyHost host, FamGoal g) => showFamSheet<void>(
  context,
  builder: (ctx) {
    final c = ctx.pn.colors;
    final f = host.family;
    final declined = g.state == GoalState.declined;
    final on = g.ended == null ? '' : ' on ${endedOn(g)}';
    final line = switch (g.state) {
      GoalState.spent => 'Reached$on. ${kidNames(f, g.kids)} spent the ${tk(g.target)}.',
      GoalState.stopped => 'Stopped$on. The ${tk(g.saved)} saved went back to whoever paid it in.',
      _ => 'You declined$on${g.note == null ? '' : ': “${g.note}”'}',
    };
    // Hugs its content; scrolls only when taller than the screen.
    return Flexible(
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetTop(switch (g.state) {
              GoalState.spent => 'Reached',
              GoalState.stopped => 'Stopped',
              _ => 'Declined',
            }),
            const SizedBox(height: 14),
            Row(
              children: [
                GoalRing(goal: g, family: f, size: 56),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(g.name, style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 19)),
                      Text(
                        '${kidNames(f, g.kids)} · ${tk(g.target)} · '
                        '${g.by == null ? 'No end date' : 'by ${monthYear(g.by!)}'}',
                        style: PNTypography.caption1.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            NoteLine(line, glyph: declined ? PNGlyph.close : PNGlyph.info),
            if (declined && g.reason != null) ...[
              const SizedBox(height: 8),
              NoteLine('“${g.reason}”', glyph: PNGlyph.speech, italic: true),
            ],
            ObLabel(declined ? 'Their plan' : 'Who paid in'),
            FamGlass(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, s) in g.shares.indexed) ...[
                    if (i > 0) Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          whoAvatar(f, s.who, size: 36),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              whoName(f, s.who),
                              style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                            ),
                          ),
                          Text(
                            declined ? 'Would have paid in · ${tk(s.share)}' : '${tk(s.paid)} paid in',
                            style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  },
);

Future<void> openGoalHistory(BuildContext context, FamilyHost host, {String? kid}) {
  final f = host.family;
  // Newest first; an unknown end day goes last.
  final past = f.goalsFor(kid: kid, past: true)
    ..sort((a, b) => (b.ended ?? DateTime(0)).compareTo(a.ended ?? DateTime(0)));
  return openHistorySheet(
    context,
    title: kid == null ? 'Goal history' : '${f.kid(kid)!.possessive} goal history',
    empty: (
      glyph: PNGlyph.target,
      title: 'No past goals yet',
      line: 'Reached, stopped and declined goals show up here.',
    ),
    rows: [
      for (final g in past)
        (
          leading: GoalRing(goal: g, family: f, size: 40, stroke: 3),
          title: g.name,
          line:
              '${kidNames(f, g.kids)}${g.ended == null ? '' : ' · ${endedOn(g)}'} · ${switch (g.state) {
                GoalState.spent => 'Reached',
                GoalState.stopped => 'Stopped',
                _ => 'Declined',
              }}',
          amount: tk(g.target),
          onTap: () => openGoalRecord(context, host, g),
        ),
    ],
  );
}

// ── Goals page ──

/// Goals "See all": ‹ · Goals · 🕒, child filter chips, then Waiting for
/// you, Saving and Reached, each a 2-column grid.
class GoalsPage extends StatefulWidget {
  const GoalsPage({super.key, required this.host});
  final FamilyHost host;

  @override
  State<GoalsPage> createState() => _GoalsPageState();
}

class _GoalsPageState extends State<GoalsPage> {
  FamilyState get _f => widget.host.family;
  String? _kid;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _f,
    builder: (context, _) {
      final all = _f.goalsFor(kid: _kid);
      final groups = [
        (
          'To review',
          [
            for (final g in all)
              if (_f.waitingGoal(g)) g,
          ],
        ),
        (
          'Saving',
          [
            for (final g in all)
              if (g.state == GoalState.active) g,
          ],
        ),
        (
          'Reached',
          [
            for (final g in all)
              if (g.state == GoalState.reached && !_f.waitingGoal(g)) g,
          ],
        ),
      ];
      return Column(
        children: [
          FlowHeader(
            title: 'Goals',
            accent: '',
            onClose: null,
            onBack: () => Navigator.of(context).maybePop(),
            trailing: GlassCircleButton(
              icon: PNGlyph.clock,
              label: 'Goal history',
              size: 44,
              // Follows the chip: the family's history, or that child's.
              onTap: () => openGoalHistory(context, widget.host, kid: _kid),
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(PNSpace.edge, 0, PNSpace.edge, MediaQuery.paddingOf(context).bottom + 24),
              children: [
                KidFilter(kids: _f.kids, value: _kid, onChanged: (id) => setState(() => _kid = id)),
                if (all.isEmpty) ...[const SizedBox(height: 16), goalsEmpty(_f, _kid == null ? null : _f.kid(_kid!))],
                for (final (label, gs) in groups)
                  if (gs.isNotEmpty) ...[
                    ObLabel(label),
                    GoalGrid(goals: gs, family: _f, onTap: (g) => openGoalSheet(context, widget.host, g)),
                  ],
              ],
            ),
          ),
        ],
      );
    },
  );
}

// ── New goal ──

Future<void> openNewGoal(BuildContext context, FamilyHost host, {String? forKid}) => Navigator.of(context).push(
  CupertinoPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => ObPage(
      child: NewGoalFlow(host: host, forKid: forKid),
    ),
  ),
);

enum _NStep { what, name, who, amount, by, split, auto, review }

class NewGoalFlow extends StatefulWidget {
  const NewGoalFlow({super.key, required this.host, this.forKid});
  final FamilyHost host;
  final String? forKid;

  @override
  State<NewGoalFlow> createState() => _NewGoalFlowState();
}

class _NewGoalFlowState extends State<NewGoalFlow> {
  FamilyState get _f => widget.host.family;
  GoalKind? _kind;
  String? _name;
  bool _naming = false;
  late final Set<String> _kids = {if (widget.forKid != null) widget.forKid!, if (_f.kids.length == 1) _f.kids.first.id};
  late bool _whoDone = _f.kids.length == 1;
  int? _target;
  DateTime? _by;
  bool _byDone = false;
  final List<GoalShare> _shares = [];
  bool _splitDone = false;
  bool? _autoYes;
  final AutoPay _auto = AutoPay(on: false, amount: 300, day: 12);
  bool _autoDone = false;
  bool _started = false;

  _NStep get _step {
    if (_name == null) return _naming ? _NStep.name : _NStep.what;
    if (!_whoDone) return _NStep.who;
    if (_target == null) return _NStep.amount;
    if (!_byDone) return _NStep.by;
    if (!_splitDone) return _NStep.split;
    // No share of yours: nothing to pay automatically.
    if (!_autoDone && _myShare > 0) return _NStep.auto;
    return _NStep.review;
  }

  void _go(VoidCallback change) {
    HapticFeedback.selectionClick();
    setState(() {
      change();
      _started = true;
      // The split follows who and how much, until it's been set.
      if (!_splitDone && _target != null) {
        _shares
          ..clear()
          ..addAll([
            for (final k in _f.kids)
              if (_kids.contains(k.id)) GoalShare(k.id, 0),
          ])
          ..add(GoalShare('you', 0));
        splitEvenly(_shares, _target!);
      }
      _auto.amount = clampAuto(_auto.amount, _myShare);
    });
  }

  int get _myShare => _shares.where((s) => s.you).firstOrNull?.share ?? 0;

  FamGoal _build() => FamGoal(
    id: 'goal-${DateTime.now().microsecondsSinceEpoch}',
    name: _name!,
    kind: _kind ?? GoalKind.custom,
    kids: [
      for (final k in _f.kids)
        if (_kids.contains(k.id)) k.id,
    ],
    target: _target!,
    by: _by,
    shares: _shares,
    auto: _auto..on = _autoYes == true && _myShare > 0,
  );

  Future<void> _start() async {
    final g = _build();
    if (g.auto.on) {
      final ok = await confirmMpin(context, line: 'Start ${g.name} with automatic payments');
      if (!ok || !mounted) return;
    }
    _f.goals.insert(0, g);
    _f.changed();
    if (!mounted) return;
    Navigator.of(context).pop();
    goalStartedSuccess(context, widget.host, g);
  }

  Future<void> _close() async {
    if (_started) {
      final leave = await showPNAlert(
        context,
        title: 'Stop now?',
        message: 'Nothing has changed yet. Your answers won’t be kept.',
        cancelLabel: 'Stay',
        confirmLabel: 'Leave',
        destructive: true,
      );
      if (leave != true || !mounted) return;
    }
    if (mounted) Navigator.of(context).maybePop();
  }

  Future<void> _pickBy() async {
    final d = await pickWhenDate(
      context,
      initial: _by ?? DateTime(_f.today.year, _f.today.month + 3, 1),
      today: _f.today,
      title: 'Saving by',
      subtitle: 'Pick the day they want it by.',
      scrim: true,
    );
    if (d == null || !mounted) return;
    _go(() {
      _by = d;
      _byDone = true;
    });
  }

  List<Widget> _pins() {
    final step = _step;
    Widget land(Object key, Widget pin) => KeyedSubtree(key: ValueKey(key), child: pin);
    return pinsThen([
      if (_name != null && step != _NStep.what && step != _NStep.name)
        land(
          'what',
          PinnedCard(
            label: 'Saving for',
            leading: pinGlyph((_kind ?? GoalKind.custom).glyph),
            value: _name!,
            onEdit: () => setState(() {
              _naming = _kind == GoalKind.custom;
              _name = null;
            }),
          ),
        ),
      if (_whoDone && step != _NStep.who && _f.kids.length > 1)
        land(
          'who',
          PinnedCard(
            label: 'Whose goal',
            leading: Center(
              child: KidStack([
                for (final k in _f.kids)
                  if (_kids.contains(k.id)) k,
              ], size: 22),
            ),
            value: kidNames(_f, [
              for (final k in _f.kids)
                if (_kids.contains(k.id)) k.id,
            ]),
            onEdit: () => setState(() {
              _whoDone = false;
              _splitDone = false;
            }),
          ),
        ),
      if (_target != null && step != _NStep.amount)
        land(
          'amount',
          PinnedCard(
            label: 'Target',
            leading: pinGlyph(PNGlyph.target),
            value: tk(_target!),
            onEdit: () => setState(() {
              _target = null;
              _splitDone = false;
            }),
          ),
        ),
      if (_byDone && step != _NStep.by)
        land(
          'by',
          PinnedCard(
            label: 'By',
            leading: pinGlyph(PNGlyph.calendar),
            value: _by == null ? 'No set date' : monthYear(_by!),
            onEdit: () => setState(() => _byDone = false),
          ),
        ),
      if (_splitDone && step != _NStep.split)
        land(
          'split',
          PinnedCard(
            label: 'Who pays in',
            leading: pinGlyph(PNGlyph.users),
            value: [for (final s in _shares) '${whoName(_f, s.who)} ${tk(s.share)}'].join(' · '),
            onEdit: () => setState(() => _splitDone = false),
          ),
        ),
      if (_autoDone && step != _NStep.auto && _myShare > 0)
        land(
          'auto',
          PinnedCard(
            label: 'Your share',
            leading: pinGlyph(PNGlyph.repeat),
            value: _autoYes == true ? 'Automatically, ${tk(_auto.amount)} a month' : 'You’ll add it yourself',
            onEdit: () => setState(() => _autoDone = false),
          ),
        ),
    ]);
  }

  (String, String?) get _question => switch (_step) {
    _NStep.what => ('What are they saving for?', null),
    _NStep.name => ('What’s the goal called?', 'Short and clear, like “A new guitar”.'),
    _NStep.who => ('Who’s saving for it?', 'Pick one or more. It’s their goal.'),
    _NStep.amount => ('How much?', 'The whole goal, before anyone pays in.'),
    _NStep.by => ('By when?', 'Pick a date, or leave it open.'),
    _NStep.split => ('Who pays in?', 'Each person pays in from their own account.'),
    _NStep.auto => ('Pay your share automatically?', 'A set amount each month until your share is paid.'),
    _NStep.review => ('Ready to start', 'Tap any answer to change it.'),
  };

  Widget _tile(GoalKind k) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: () => _go(() {
        _kind = k;
        _name = k.name;
      }),
      scale: .96,
      semanticLabel: k.tile,
      child: FamGlass(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
        child: Column(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(11),
                color: Colors.white.withValues(alpha: .1),
                border: Border.all(color: Colors.white.withValues(alpha: .18)),
              ),
              child: PNIcon(k.glyph, size: 17, color: Colors.white),
            ),
            const SizedBox(height: 8),
            Text(
              k.tile,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 12.5, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _body() {
    final c = context.pn.colors;
    final step = _step;
    final (title, sub) = _question;
    return [
      FlowQuestion(key: ValueKey(('q', step)), title: title, subtitle: sub),
      const SizedBox(height: 14),
      switch (step) {
        _NStep.what => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final w = (box.maxWidth - 16) / 3;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final k in GoalKind.presets) SizedBox(width: w, child: _tile(k))],
                );
              },
            ),
            const SizedBox(height: 10),
            ChoiceList<bool>(
              items: const [(value: true, title: 'Something else', line: 'Name it yourself', tag: null)],
              onPick: (_) => _go(() {
                _naming = true;
                _kind = GoalKind.custom;
              }),
            ),
          ],
        ),
        _NStep.who => FamGlass(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, k) in _f.kids.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
                PNPressable(
                  onTap: () => setState(() {
                    _started = true;
                    if (!_kids.remove(k.id)) _kids.add(k.id);
                  }),
                  scale: .99,
                  semanticLabel: '${k.name}${_kids.contains(k.id) ? ', chosen' : ''}',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        KidAvatar(k, size: 38),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            k.name,
                            style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15.5),
                          ),
                        ),
                        _Tick(on: _kids.contains(k.id)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        _NStep.by => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PNPressable(
              onTap: _pickBy,
              semanticLabel: 'Pick a date',
              child: FamGlass(
                child: Row(
                  children: [
                    PNIcon(PNGlyph.calendar, size: 18, color: c.textPrimary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Pick a date',
                        style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                      ),
                    ),
                    PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            ChoiceList<bool>(
              items: const [(value: true, title: 'No set date', line: 'They save at their own pace', tag: null)],
              onPick: (_) => _go(() {
                _by = null;
                _byDone = true;
              }),
            ),
          ],
        ),
        _NStep.split => ShareEditor(
          family: _f,
          shares: _shares,
          target: _target!,
          owners: [for (final k in _kids) k],
          onChanged: () => setState(() {
            _started = true;
            _auto.amount = clampAuto(_auto.amount, _myShare);
          }),
        ),
        _NStep.auto => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ChoiceList<bool>(
              key: const ValueKey('auto-choice'),
              current: _autoYes,
              items: const [
                (value: true, title: 'Yes, every month', line: null, tag: null),
                (value: false, title: 'No, I’ll add it myself', line: null, tag: null),
              ],
              onPick: (v) => setState(() {
                _started = true;
                _autoYes = v;
                if (!v) _autoDone = true;
              }),
            ),
            if (_autoYes == true) ...[
              const SizedBox(height: 14),
              AutoSetup(auto: _auto, left: _myShare, today: _f.today, onChanged: () => setState(() {})),
            ],
          ],
        ),
        _NStep.review => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final s in _shares)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    whoAvatar(_f, s.who, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: whoName(_f, s.who),
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(text: ' pay${s.you ? '' : 's'} in ${tk(s.share)}'),
                          ],
                        ),
                        style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 14.5),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 4),
            InfoLines([
              (
                PNGlyph.info,
                'The money is set aside in ${kidsPossessive(_f, [for (final k in _kids) k])} account until the goal is '
                    'reached.${_autoYes == true && _myShare > 0 ? ' Your monthly payment starts on ${dayMonth(nextOn(_f.today, _auto.day))}.' : ''}',
              ),
            ]),
          ],
        ),
        _NStep.name || _NStep.amount => const SizedBox.shrink(),
      },
    ];
  }

  Widget? _dock() => switch (_step) {
    _NStep.what || _NStep.by => null,
    _NStep.name => ObField(
      key: const ValueKey('goal-name'),
      hint: 'e.g. A new guitar',
      initial: '',
      capitalization: TextCapitalization.sentences,
      formatters: [LengthLimitingTextInputFormatter(30)],
      valid: (v) => v.trim().length >= 2,
      onSubmit: (v) => _go(() {
        _name = v.trim();
        _naming = false;
      }),
    ),
    _NStep.who => ObDock(primary: 'Continue', onPrimary: _kids.isEmpty ? null : () => _go(() => _whoDone = true)),
    _NStep.amount => FlowPanel(
      child: AmountEntry(
        key: const ValueKey('goal-target'),
        balance: 0,
        quick: const [],
        line: (_) => (text: 'The whole goal', warn: false),
        onContinue: (v) => _go(() => _target = v),
      ),
    ),
    _NStep.split => ObDock(
      primary: 'Continue',
      onPrimary: _shares.fold(0, (t, s) => t + s.share) == _target ? () => _go(() => _splitDone = true) : null,
    ),
    _NStep.auto => _autoYes == true ? ObDock(primary: 'Continue', onPrimary: () => _go(() => _autoDone = true)) : null,
    _NStep.review => ObDock(primary: 'Start goal', onPrimary: _start),
  };

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FlowHeader(title: 'New', accent: ' Goal', onClose: _close),
      Expanded(
        child: ObConversation(stepKey: _step, dock: _dock(), children: [..._pins(), ..._body()]),
      ),
    ],
  );
}

class _Tick extends StatelessWidget {
  const _Tick({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return AnimatedContainer(
      duration: PNMotion.fast,
      width: 24,
      height: 24,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? c.accentWord : Colors.transparent,
        border: Border.all(color: on ? c.accentWord : c.textSecondary, width: 1.6),
      ),
      child: on ? const PNIcon(PNGlyph.check, size: 14, color: Color(0xFF1E1530)) : null,
    );
  }
}
