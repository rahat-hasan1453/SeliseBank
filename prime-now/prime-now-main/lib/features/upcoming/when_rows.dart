import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../onboarding/onboarding_ui.dart' show ChoiceList;
import '../transfer/flow_ui.dart' show popIfCurrent;
import 'upcoming_data.dart';

/// When a payment goes: the four answers every way of scheduling asks (the
/// flow's "When should it go?", Schedule on a success screen, Edit).
@immutable
class WhenDraft {
  const WhenDraft({required this.date, required this.hour, required this.minute, this.repeat, this.end});

  /// Tomorrow at 10:00 AM, just once. A repeat is never assumed.
  factory WhenDraft.defaults(DateTime today) =>
      WhenDraft(date: DateTime(today.year, today.month, today.day + 1), hour: 10, minute: 0);

  factory WhenDraft.of(ScheduledPayment p, DateTime next) =>
      WhenDraft(date: next, hour: p.hour, minute: p.minute, repeat: p.repeat, end: p.end);

  final DateTime date;
  final int hour;
  final int minute;
  final Repeat? repeat;
  final DateTime? end;

  WhenDraft copyWith({DateTime? date, int? hour, int? minute, Repeat? Function()? repeat, DateTime? Function()? end}) =>
      WhenDraft(
        date: date ?? this.date,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        repeat: repeat == null ? this.repeat : repeat(),
        end: end == null ? this.end : end(),
      );

  String get time => clockText(hour, minute);

  /// "Just once", "Every month", "Every 3 weeks".
  String get repeatText => repeat?.label ?? 'Just once';

  /// "Until I stop it", "25 Aug 2031".
  String get endText => end == null ? 'Until I stop it' : dayMonthYear(end!);

  /// The When card: "Tomorrow · 10:00 AM".
  String firstLine(DateTime today) => '${relativeDay(date, today)} · $time';

  /// Under it: "Every month · until I stop it", or "Just once".
  String get detail => repeat == null ? 'Just once' : '${repeat!.label} · ${endText.toLowerCase()}';

  /// A time today that has already gone can't be scheduled.
  bool inPast(DateTime now) => dayOf(date) == dayOf(now) && hour * 60 + minute <= now.hour * 60 + now.minute;

  @override
  bool operator ==(Object other) =>
      other is WhenDraft &&
      other.date == date &&
      other.hour == hour &&
      other.minute == minute &&
      other.repeat == repeat &&
      other.end == end;

  @override
  int get hashCode => Object.hash(date, hour, minute, repeat, end);
}

/// A row in a grouped glass list: a glyph tile, label, value, chevron.
typedef WhenRow = ({String id, PNGlyph glyph, String label, String value, VoidCallback onTap});

/// Rows in one grouped glass list (r20, hairlines between).
class GroupedRows extends StatelessWidget {
  const GroupedRows({super.key, required this.rows, this.lines = const {}});
  final List<WhenRow> rows;

  /// A line under a row's label, by row id (rows that lead somewhere, with no value).
  final Map<String, String> lines;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white.withValues(alpha: c.isDark ? .09 : .5),
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .18 : .7)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, r) in rows.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .08)),
            PNPressable(
              key: ValueKey('row-${r.id}'),
              onTap: r.onTap,
              scale: .99,
              semanticLabel: [r.label, if (r.value.isNotEmpty) r.value, ?lines[r.id]].join(', '),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    PNGlassIcon(size: 32, child: PNGlyphMark(svgBody: r.glyph.body, size: 16)),
                    const SizedBox(width: 12),
                    if (lines[r.id] case final line?)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(r.label, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                            Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
                          ],
                        ),
                      )
                    else
                      Text(r.label, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                    const SizedBox(width: 12),
                    if (lines[r.id] == null)
                      Expanded(
                        child: Text(
                          r.value,
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13.5),
                        ),
                      ),
                    const SizedBox(width: 6),
                    PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Date, Time, Repeats and (when it repeats) Ends. Each row stacks its
/// picker on whatever is showing; an answer comes back through [onChanged].
/// [before] are rows that come first (Edit's Amount and Note); [editing]
/// names the date "Next payment". [task] swaps payment words for a task's.
class WhenRows extends StatelessWidget {
  const WhenRows({
    super.key,
    required this.draft,
    required this.today,
    required this.onChanged,
    this.before = const [],
    this.editing = false,
    this.inSheet = true,
    this.daily = false,
    this.task = false,
  });

  final WhenDraft draft;
  final DateTime today;
  final ValueChanged<WhenDraft> onChanged;
  final List<WhenRow> before;
  final bool editing;

  /// The rows sit on a sheet (true) or in a flow's panel. Either way every
  /// picker brings its own scrim: a sheet on a sheet darkens again.
  final bool inSheet;

  /// Offer "Every day" as a plain choice (Family's tasks); payments don't.
  final bool daily;

  /// Family's tasks: "Due" / "First day" instead of payment words.
  final bool task;

  String get _dateLabel => task
      ? (draft.repeat != null ? 'Starts' : 'Due')
      : editing && draft.repeat != null
      ? 'Next payment'
      : draft.repeat != null
      ? 'Starts'
      : 'Date';

  String get _dateTitle => task
      ? (draft.repeat != null ? 'First day' : 'Due by')
      : draft.repeat != null
      ? 'Starts on'
      : 'Pay on';

  Future<void> _date(BuildContext context) async {
    final d = await pickWhenDate(
      context,
      initial: draft.date,
      today: today,
      title: _dateTitle,
      subtitle: 'Today or any day after.',
    );
    if (d == null) return;
    // An end that's no longer after the first day is dropped.
    onChanged(draft.copyWith(date: d, end: draft.end != null && !draft.end!.isAfter(d) ? () => null : null));
  }

  Future<void> _time(BuildContext context) async {
    final t = await pickWhenTime(context, hour: draft.hour, minute: draft.minute, task: task);
    if (t == null) return;
    onChanged(draft.copyWith(hour: t.$1, minute: t.$2));
  }

  Future<void> _repeat(BuildContext context) async {
    final r = await pickRepeat(context, draft: draft, today: today, daily: daily);
    if (r == null) return;
    final once = r.$1 == null;
    onChanged(draft.copyWith(repeat: () => r.$1, end: once ? () => null : null));
  }

  Future<void> _end(BuildContext context) async {
    final e = await pickEnd(context, draft: draft, today: today, task: task);
    if (e == null) return;
    onChanged(draft.copyWith(end: () => e.$1));
  }

  @override
  Widget build(BuildContext context) => GroupedRows(
    rows: [
      ...before,
      (
        id: 'date',
        glyph: PNGlyph.calendar,
        label: _dateLabel,
        value: fullDate(draft.date),
        onTap: () => _date(context),
      ),
      (id: 'time', glyph: PNGlyph.clock, label: 'Time', value: draft.time, onTap: () => _time(context)),
      (id: 'repeat', glyph: PNGlyph.repeat, label: 'Repeats', value: draft.repeatText, onTap: () => _repeat(context)),
      if (draft.repeat != null)
        (id: 'end', glyph: PNGlyph.calendarBlank, label: 'Ends', value: draft.endText, onTap: () => _end(context)),
    ],
  );
}

// ───────────────────────────── Pickers ─────────────────────────────

/// A stacked sheet: its parent stays underneath and it darkens again, so
/// each sheet on a sheet brings its own scrim.
Future<T?> showStackedSheet<T>(BuildContext context, WidgetBuilder builder, {bool tall = false, bool scrim = true}) =>
    showGlassSheet<T>(context, builder: builder, scrim: scrim, tall: tall);

/// The title and a line under it, as every Upcoming sheet starts.
class SheetHead extends StatelessWidget {
  const SheetHead(this.title, {super.key, this.subtitle, this.onHold});
  final String title;
  final String? subtitle;

  /// Demo only: hold the title.
  final VoidCallback? onHold;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final head = Text(title, style: PNTypography.titleL.copyWith(color: c.textPrimary));
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (onHold == null) head else GestureDetector(onLongPress: onHold, child: head),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!, style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.4)),
          ],
        ],
      ),
    );
  }
}

/// Day · month · year wheels and Done. A date before today, or (for an end)
/// not after [after], keeps the sheet open with a red hint. [task] words
/// that hint for a task's first day.
Future<DateTime?> pickWhenDate(
  BuildContext context, {
  required DateTime initial,
  required DateTime today,
  required String title,
  required String subtitle,
  DateTime? after,
  bool scrim = true,
  bool task = false,
}) => showStackedSheet<DateTime>(
  context,
  (_) => _DateSheet(initial: initial, today: today, title: title, subtitle: subtitle, after: after, task: task),
  scrim: scrim,
);

class _DateSheet extends StatefulWidget {
  const _DateSheet({
    required this.initial,
    required this.today,
    required this.title,
    required this.subtitle,
    this.after,
    this.task = false,
  });
  final DateTime initial;
  final DateTime today;
  final String title;
  final String subtitle;
  final DateTime? after;
  final bool task;

  @override
  State<_DateSheet> createState() => _DateSheetState();
}

class _DateSheetState extends State<_DateSheet> {
  late int _day = widget.initial.day;
  late int _month = widget.initial.month;
  late int _year = widget.initial.year;
  String? _hint;

  late final _years = [for (var y = widget.today.year; y <= widget.today.year + 6; y++) y];

  /// The day picked, or the month's last when it's shorter (31 → 30 Nov).
  DateTime get _value {
    final last = DateTime(_year, _month + 1, 0).day;
    return DateTime(_year, _month, _day > last ? last : _day);
  }

  void _done() {
    final d = _value;
    if (d.isBefore(widget.today)) {
      setState(() => _hint = 'Pick today or a later date.');
      return;
    }
    if (widget.after != null && !d.isAfter(widget.after!)) {
      setState(() => _hint = widget.task ? 'Pick a date after the first day.' : 'Pick a date after the first payment.');
      return;
    }
    HapticFeedback.selectionClick();
    popIfCurrent(context, d);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHead(widget.title, subtitle: widget.subtitle),
        _Wheels(
          columns: [
            (
              flex: 2,
              items: [for (var d = 1; d <= 31; d++) '$d'],
              initial: _day - 1,
              onChanged: (i) => setState(() {
                _day = i + 1;
                _hint = null;
              }),
            ),
            (
              flex: 4,
              items: monthNamesLong,
              initial: _month - 1,
              onChanged: (i) => setState(() {
                _month = i + 1;
                _hint = null;
              }),
            ),
            (
              flex: 3,
              items: [for (final y in _years) '$y'],
              initial: _years.indexOf(_year).clamp(0, _years.length - 1),
              onChanged: (i) => setState(() {
                _year = _years[i];
                _hint = null;
              }),
            ),
          ],
        ),
        AnimatedSize(
          duration: PNMotion.fast,
          child: _hint == null
              ? const SizedBox(height: 12)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
                  child: Text(_hint!, style: PNTypography.caption1Semi.copyWith(color: c.dangerText)),
                ),
        ),
        PNButton(label: 'Done', expand: true, onPressed: _done),
      ],
    );
  }
}

/// Hour · minute (in 5s) · AM/PM wheels and Done. Returns (hour 0–23, minute).
Future<(int, int)?> pickWhenTime(
  BuildContext context, {
  required int hour,
  required int minute,
  bool scrim = true,
  bool task = false,
}) => showStackedSheet<(int, int)>(
  context,
  (_) => _TimeSheet(hour: hour, minute: minute, task: task),
  scrim: scrim,
);

class _TimeSheet extends StatefulWidget {
  const _TimeSheet({required this.hour, required this.minute, this.task = false});
  final int hour;
  final int minute;
  final bool task;

  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

class _TimeSheetState extends State<_TimeSheet> {
  late int _h12 = widget.hour % 12 == 0 ? 12 : widget.hour % 12;
  late int _m = (widget.minute / 5).round().clamp(0, 11);
  late bool _pm = widget.hour >= 12;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SheetHead(
        'What time?',
        subtitle: widget.task ? 'It’s due by this time on each day.' : 'It goes at this time on each payment day.',
      ),
      _Wheels(
        columns: [
          (flex: 3, items: [for (var h = 1; h <= 12; h++) '$h'], initial: _h12 - 1, onChanged: (i) => _h12 = i + 1),
          (
            flex: 3,
            items: [for (var m = 0; m < 60; m += 5) m.toString().padLeft(2, '0')],
            initial: _m,
            onChanged: (i) => _m = i,
          ),
          (flex: 3, items: const ['AM', 'PM'], initial: _pm ? 1 : 0, onChanged: (i) => _pm = i == 1),
        ],
      ),
      const SizedBox(height: 12),
      PNButton(
        label: 'Done',
        expand: true,
        onPressed: () {
          HapticFeedback.selectionClick();
          popIfCurrent(context, ((_h12 % 12) + (_pm ? 12 : 0), _m * 5));
        },
      ),
    ],
  );
}

typedef _Wheel = ({int flex, List<String> items, int initial, ValueChanged<int> onChanged});

/// Side-by-side wheels over one shared selection band.
class _Wheels extends StatelessWidget {
  const _Wheels({required this.columns});
  final List<_Wheel> columns;

  static const _item = 36.0;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      height: _item * 5,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.black.withValues(alpha: c.isDark ? .18 : .05),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            height: _item,
            margin: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: Colors.white.withValues(alpha: c.isDark ? .1 : .6),
            ),
          ),
          Row(
            children: [
              for (final w in columns)
                Expanded(
                  flex: w.flex,
                  child: CupertinoPicker(
                    itemExtent: _item,
                    scrollController: FixedExtentScrollController(initialItem: w.initial),
                    selectionOverlay: const SizedBox.shrink(),
                    onSelectedItemChanged: w.onChanged,
                    children: [
                      for (final t in w.items)
                        Center(
                          child: Text(t, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 17)),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// How often? Just once, Every week, Every month, or Custom (which stacks
/// "Repeat every"). A tap commits. Returns (repeat or null for once).
Future<(Repeat?,)?> pickRepeat(
  BuildContext context, {
  required WhenDraft draft,
  required DateTime today,
  bool scrim = true,
  bool daily = false,
}) => showStackedSheet<(Repeat?,)>(
  context,
  (ctx) => _RepeatSheet(draft: draft, daily: daily),
  scrim: scrim,
);

class _RepeatSheet extends StatelessWidget {
  const _RepeatSheet({required this.draft, this.daily = false});
  final WhenDraft draft;
  final bool daily;

  @override
  Widget build(BuildContext context) {
    final d = draft.date;
    final r = draft.repeat;
    final custom = r != null && !r.isPlain && !(daily && r == const Repeat(1, RepeatUnit.day));
    final current = r == null
        ? 'once'
        : custom
        ? 'custom'
        : r.unit.name;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHead('How often?'),
        ChoiceList<String>(
          current: current,
          items: [
            (value: 'once', title: 'Just once', line: null, tag: null),
            if (daily) (value: 'day', title: 'Every day', line: null, tag: null),
            (value: 'week', title: 'Every week', line: 'On ${weekdayLong(d)}s', tag: null),
            (
              value: 'month',
              title: 'Every month',
              line: 'On the ${ordinal(d.day)}${d.day > 28 ? ', or the last day of shorter months' : ''}',
              tag: null,
            ),
            (value: 'custom', title: 'Custom', line: custom ? r.label : 'For example, every 2 weeks', tag: null),
          ],
          onPick: (v) async {
            switch (v) {
              case 'once':
                popIfCurrent(context, (null as Repeat?,));
              case 'day':
                popIfCurrent(context, (const Repeat(1, RepeatUnit.day) as Repeat?,));
              case 'week':
                popIfCurrent(context, (Repeat.weekly as Repeat?,));
              case 'month':
                popIfCurrent(context, (Repeat.monthly as Repeat?,));
              default:
                final picked = await showStackedSheet<Repeat>(
                  context,
                  (_) => _CustomSheet(start: d, initial: custom ? r : const Repeat(2, RepeatUnit.week)),
                );
                // Done closes both sheets.
                if (picked != null && context.mounted) popIfCurrent(context, (picked as Repeat?,));
            }
          },
        ),
      ],
    );
  }
}

const _weekdaysLong = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
String weekdayLong(DateTime d) => _weekdaysLong[d.weekday - 1];

/// "Repeat every": − n + (1–12), Days / Weeks / Months, and the dates it gives.
class _CustomSheet extends StatefulWidget {
  const _CustomSheet({required this.start, required this.initial});
  final DateTime start;
  final Repeat initial;

  @override
  State<_CustomSheet> createState() => _CustomSheetState();
}

class _CustomSheetState extends State<_CustomSheet> {
  late int _n = widget.initial.every;
  late RepeatUnit _unit = widget.initial.unit;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final r = Repeat(_n, _unit);
    final s = widget.start;
    final next = runsOf(start: s, repeat: r, from: s, to: DateTime(s.year + 3)).take(3);
    String unit(String one) => _n == 1 ? one : '${one}s';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHead('Repeat every', subtitle: 'Pick a number and how long.'),
        Row(
          children: [
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                color: Colors.black.withValues(alpha: .18),
                border: Border.all(color: Colors.white.withValues(alpha: .12)),
              ),
              child: Row(
                children: [
                  _StepButton(glyph: PNGlyph.minus, label: 'Fewer', onTap: _n > 1 ? () => setState(() => _n--) : null),
                  SizedBox(
                    width: 28,
                    child: Text(
                      '$_n',
                      textAlign: TextAlign.center,
                      style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 17),
                    ),
                  ),
                  _StepButton(glyph: PNGlyph.plus, label: 'More', onTap: _n < 12 ? () => setState(() => _n++) : null),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PNTabTrack<RepeatUnit>(
                value: _unit,
                onChanged: (u) => setState(() => _unit = u),
                items: [
                  (value: RepeatUnit.day, label: unit('Day'), count: null),
                  (value: RepeatUnit.week, label: unit('Week'), count: null),
                  (value: RepeatUnit.month, label: unit('Month'), count: null),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PNIcon(PNGlyph.calendar, size: 15, color: c.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: r.label,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    TextSpan(text: ': ${next.map((d) => '${weekdayShort(d)} ${dayMonth(d)}').join(', ')}…'),
                  ],
                ),
                style: PNTypography.caption1.copyWith(color: c.textPrimary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        PNButton(
          label: 'Done',
          expand: true,
          onPressed: () {
            HapticFeedback.selectionClick();
            popIfCurrent(context, r);
          },
        ),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.glyph, required this.label, required this.onTap});
  final PNGlyph glyph;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap == null
        ? null
        : () {
            HapticFeedback.selectionClick();
            onTap!();
          },
    scale: .9,
    semanticLabel: label,
    child: SizedBox(
      width: 36,
      height: 36,
      child: Center(
        child: PNIcon(glyph, size: 16, color: context.pn.colors.textPrimary.withValues(alpha: onTap == null ? .35 : 1)),
      ),
    ),
  );
}

/// When should it stop? Until I stop it, or On a date (which stacks the date
/// wheels; Done closes both). Returns (end or null). [task]: a task's words.
Future<(DateTime?,)?> pickEnd(
  BuildContext context, {
  required WhenDraft draft,
  required DateTime today,
  bool scrim = true,
  bool task = false,
}) => showStackedSheet<(DateTime?,)>(
  context,
  (_) => _EndSheet(draft: draft, today: today, task: task),
  scrim: scrim,
);

class _EndSheet extends StatelessWidget {
  const _EndSheet({required this.draft, required this.today, this.task = false});
  final WhenDraft draft;
  final DateTime today;
  final bool task;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SheetHead('When should it stop?'),
      ChoiceList<String>(
        current: draft.end == null ? 'never' : 'date',
        items: [
          (
            value: 'never',
            title: 'Until I stop it',
            line: task ? 'You can stop it any time from the task' : 'You can stop it any time from Upcoming Payments',
            tag: null,
          ),
          (
            value: 'date',
            title: 'On a date',
            line: draft.end == null ? 'Pick the last day' : dayMonthYear(draft.end!),
            tag: null,
          ),
        ],
        onPick: (v) async {
          if (v == 'never') {
            popIfCurrent(context, (null as DateTime?,));
            return;
          }
          final s = draft.date;
          final d = await pickWhenDate(
            context,
            initial: draft.end ?? DateTime(s.year + 1, s.month, s.day),
            today: today,
            title: 'Ends on',
            subtitle: task
                ? 'The last day is on or before this date.'
                : 'The last payment goes on or before this date.',
            after: s,
            task: task,
          );
          if (d != null && context.mounted) popIfCurrent(context, (d as DateTime?,));
        },
      ),
    ],
  );
}
