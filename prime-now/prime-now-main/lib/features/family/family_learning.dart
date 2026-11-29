import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';

import '../onboarding/onboarding_ui.dart';
import '../transfer/flow_ui.dart';
import '../upcoming/when_rows.dart' show pickWhenDate;
import 'family_data.dart';
import 'family_parts.dart';
import 'family_ui.dart';

/// Learning: the system lesson library, which the parent assigns from and
/// can attach rewards to. Lessons are never locked for the child.

const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Fri 31 Oct".
String dueLabel(DateTime d) => '${_wd[d.weekday - 1]} ${d.day} ${_mo[d.month - 1]}';

/// The coloured art: soft circles, an icon tile, the level chip.
class LessonArt extends StatelessWidget {
  const LessonArt({super.key, required this.lesson, this.height = 90, this.chip = true});
  final LibLesson lesson;
  final double height;
  final bool chip;

  @override
  Widget build(BuildContext context) {
    final big = height > 120;
    return ClipRRect(
      borderRadius: BorderRadius.circular(big ? 20 : 19),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [lesson.color, Color.lerp(lesson.color, const Color(0xFF6B4E9A), .55)!],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -height * .25,
              top: -height * .3,
              child: Container(
                width: height * 1.1,
                height: height * 1.1,
                decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .18)),
              ),
            ),
            Positioned(
              left: -height * .15,
              bottom: -height * .35,
              child: Container(
                width: height * .6,
                height: height * .6,
                decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black.withValues(alpha: .12)),
              ),
            ),
            Center(
              child: Container(
                width: height * (big ? .46 : .5),
                height: height * (big ? .46 : .5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .92),
                  borderRadius: BorderRadius.circular(height * .14),
                  boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 4))],
                ),
                child: Center(
                  child: PNIcon(lesson.glyph, size: height * .22, color: const Color(0xFF2A1D3A)),
                ),
              ),
            ),
            if (chip)
              Positioned(
                left: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: const Color(0xCC1E1530), borderRadius: BorderRadius.circular(9)),
                  child: Text(
                    big ? '${levelLabel(lesson.level)} · ${lesson.minutes} min' : levelLabel(lesson.level),
                    style: PNTypography.caption2.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A library card: the art, the name, "5 min · Needs vs wants…". No child chips.
class LibraryCard extends StatelessWidget {
  const LibraryCard({super.key, required this.lesson, required this.onTap, this.width = 176});
  final LibLesson lesson;
  final VoidCallback onTap;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: lesson.name,
      child: SizedBox(
        width: width,
        child: FamGlass(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The level is in the text below: a chip on the art would hit the icon.
              LessonArt(lesson: lesson, chip: false),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lesson.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${levelLabel(lesson.level)} · ${lesson.minutes} min',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PNTypography.caption2.copyWith(
                        color: c.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 11.5,
                      ),
                    ),
                    Text(
                      lesson.sub,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Who already has [lesson] (on it or finished).
bool hasLesson(FamilyState f, String kid, String lesson) => f.lessonOf(kid, lesson) != null;

/// The lesson sheet: the art, what they'll learn, and Assign in the footer.
/// When every child already has it, Assign is disabled with a note.
Future<void> openLessonSheet(BuildContext context, FamilyHost host, LibLesson lesson, {String? forKid}) =>
    showFamSheet<void>(
      context,
      builder: (ctx) {
        final c = ctx.pn.colors;
        final f = host.family;
        final all = f.kids.isNotEmpty && f.kids.every((k) => hasLesson(f, k.id, lesson.id));
        return FamSheet(
          footer: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (all) ...[
                const NoteLine('Everyone already has this lesson.', glyph: PNGlyph.check),
                const SizedBox(height: 10),
              ],
              FooterPair(
                primary: 'Assign to children',
                onPrimary: all
                    ? null
                    : () {
                        Navigator.of(ctx).pop();
                        openAssignLesson(context, host, lesson, forKid: forKid);
                      },
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LessonArt(lesson: lesson, height: 150),
              const SizedBox(height: 14),
              Text(
                lesson.name,
                textAlign: TextAlign.center,
                style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 20),
              ),
              const SizedBox(height: 4),
              Text(
                lesson.sub,
                textAlign: TextAlign.center,
                style: PNTypography.caption1.copyWith(color: c.textSecondary),
              ),
              const ObLabel('What they’ll learn'),
              for (final l in lesson.learn)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      PNIcon(PNGlyph.check, size: 16, color: c.textPrimary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(l, style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 14)),
                      ),
                    ],
                  ),
                ),
              if (lesson.age != null) ...[
                const SizedBox(height: 10),
                NoteLine('Best for age ${lesson.age} and up.', glyph: PNGlyph.alertCircle),
              ],
            ],
          ),
        );
      },
    );

// ── Assign ──

Future<void> openAssignLesson(BuildContext context, FamilyHost host, LibLesson lesson, {String? forKid}) =>
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ObPage(
          child: AssignLessonFlow(host: host, lesson: lesson, forKid: forKid),
        ),
      ),
    );

enum _AStep { who, reward, due, review }

class AssignLessonFlow extends StatefulWidget {
  const AssignLessonFlow({super.key, required this.host, required this.lesson, this.forKid});
  final FamilyHost host;
  final LibLesson lesson;
  final String? forKid;

  @override
  State<AssignLessonFlow> createState() => _AssignLessonFlowState();
}

class _AssignLessonFlowState extends State<AssignLessonFlow> {
  FamilyState get _f => widget.host.family;
  LibLesson get _l => widget.lesson;
  late final List<Kid> _free = [
    for (final k in _f.kids)
      if (!hasLesson(_f, k.id, _l.id)) k,
  ];
  late final Set<String> _kids = {
    if (widget.forKid != null && _free.any((k) => k.id == widget.forKid)) widget.forKid!,
    if (_free.length == 1) _free.first.id,
  };
  late bool _whoDone = _free.length == 1;
  int? _reward;
  DateTime? _due;
  bool _dueDone = false;
  bool _started = false;

  _AStep get _step {
    if (!_whoDone) return _AStep.who;
    if (_reward == null) return _AStep.reward;
    if (!_dueDone) return _AStep.due;
    return _AStep.review;
  }

  void _go(VoidCallback change) {
    HapticFeedback.selectionClick();
    setState(() {
      change();
      _started = true;
    });
  }

  List<Kid> get _chosen => [
    for (final k in _f.kids)
      if (_kids.contains(k.id)) k,
  ];

  Future<void> _assign() async {
    final r = _reward ?? 0;
    if (r > 0) {
      final ok = await confirmMpin(context, line: 'Promise ${tk(r)} for ${_l.name}');
      if (!ok || !mounted) return;
    }
    for (final k in _chosen) {
      _f.lessons.add(
        KidLesson(
          kid: k.id,
          lesson: _l.id,
          state: r > 0 ? LessonState.promised : LessonState.none,
          amount: r,
          due: _dueText,
        ),
      );
    }
    _f.changed();
    if (!mounted) return;
    Navigator.of(context).pop();
    famSuccess(
      context,
      widget.host,
      title: 'Lesson assigned',
      amount: r,
      amountText: r == 0 ? 'No reward' : null,
      status: '${_names()} can start it now',
      toAvatar: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: _l.color),
        child: Center(child: PNIcon(_l.glyph, size: 18, color: const Color(0xFF2A1D3A))),
      ),
      toTitle: _l.name,
      toDetail: '${levelLabel(_l.level)} · ${_l.minutes} min',
      share: false,
      details: [
        famDetail('Lesson', _l.name),
        famDetail('For', _names()),
        famDetail('Reward', r == 0 ? 'No reward' : '${tk(r)} each, when they finish'),
        famDetail('Due', _dueText ?? 'No due date'),
      ],
    );
  }

  String? get _dueText => _due == null ? null : dueLabel(_due!);

  String _names() {
    final n = [for (final k in _chosen) k.name];
    return n.length <= 1 ? n.join() : '${n.sublist(0, n.length - 1).join(', ')} and ${n.last}';
  }

  Future<void> _pickDue() async {
    final d = await pickWhenDate(
      context,
      initial: _due ?? _f.today.add(const Duration(days: 7)),
      today: _f.today,
      title: 'Finish by',
      subtitle: 'The reward is paid if they finish by then.',
      scrim: true,
    );
    if (d == null || !mounted) return;
    _go(() {
      _due = d;
      _dueDone = true;
    });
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

  List<Widget> _pins() {
    final step = _step;
    Widget land(Object key, Widget pin) => KeyedSubtree(key: ValueKey(key), child: pin);
    return pinsThen([
      land(
        'lesson',
        PinnedCard(
          label: 'Lesson',
          leading: Center(
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), color: _l.color),
              child: Center(child: PNIcon(_l.glyph, size: 15, color: const Color(0xFF2A1D3A))),
            ),
          ),
          value: _l.name,
          detail: '${levelLabel(_l.level)} · ${_l.minutes} min',
          onEdit: null,
          locked: true,
        ),
      ),
      if (_whoDone && step != _AStep.who && _f.kids.length > 1)
        land(
          'who',
          PinnedCard(
            label: 'For',
            leading: Center(child: KidStack(_chosen, size: 22)),
            value: _names(),
            onEdit: () => setState(() => _whoDone = false),
          ),
        ),
      if (_reward != null && step != _AStep.reward)
        land(
          'reward',
          PinnedCard(
            label: 'Reward',
            leading: pinGlyph(PNGlyph.gift),
            value: _reward == 0 ? 'No reward' : tk(_reward!),
            detail: _reward == 0 ? null : 'Each, when they finish',
            onEdit: () => setState(() => _reward = null),
          ),
        ),
      if (_dueDone && step != _AStep.due)
        land(
          'due',
          PinnedCard(
            label: 'By when',
            leading: pinGlyph(PNGlyph.calendar),
            value: _dueText ?? 'No due date',
            onEdit: () => setState(() => _dueDone = false),
          ),
        ),
    ]);
  }

  (String, String?) get _question => switch (_step) {
    _AStep.who => ('Who should take it?', 'Pick one or more.'),
    _AStep.reward => ('Reward?', 'Paid automatically when they finish.'),
    _AStep.due => ('By when?', null),
    _AStep.review => ('Ready to assign', 'Tap any answer to change it.'),
  };

  List<Widget> _body() {
    final c = context.pn.colors;
    final step = _step;
    final (title, sub) = _question;
    return [
      FlowQuestion(key: ValueKey(('q', step)), title: title, subtitle: sub),
      const SizedBox(height: 14),
      switch (step) {
        _AStep.who => FamGlass(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, k) in _f.kids.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
                _whoRow(k),
              ],
            ],
          ),
        ),
        _AStep.due => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PNPressable(
              onTap: _pickDue,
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
              items: const [(value: true, title: 'No due date', line: null, tag: null)],
              onPick: (_) => _go(() {
                _due = null;
                _dueDone = true;
              }),
            ),
            const SizedBox(height: 10),
            const NoteLine('Only the reward has a deadline. They can always keep learning.'),
          ],
        ),
        _AStep.review => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final k in _chosen)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    KidAvatar(k, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: k.name,
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(
                              text: (_reward ?? 0) == 0
                                  ? ' takes it, no reward'
                                  : ' gets ${tk(_reward!)} when they finish${_dueText == null ? '' : ' by $_dueText'}',
                            ),
                          ],
                        ),
                        style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 14.5),
                      ),
                    ),
                  ],
                ),
              ),
            if ((_reward ?? 0) > 0)
              InfoLines([
                (
                  PNGlyph.lock,
                  'Assigning asks for your mPIN, so the ${tk(_reward!)} can be paid automatically later. '
                      'Up to ${tk(_reward! * _chosen.length)} in all.',
                ),
              ]),
          ],
        ),
        _AStep.reward => const SizedBox.shrink(),
      },
    ];
  }

  Widget _whoRow(Kid k) {
    final c = context.pn.colors;
    final had = _f.lessonOf(k.id, _l.id);
    final locked = had != null;
    final lockLine = had?.state == LessonState.finished ? 'Finished it' : 'Already on it';
    final young = _l.age != null && k.age < _l.age!;
    final on = _kids.contains(k.id);
    return PNPressable(
      onTap: locked
          ? null
          : () => setState(() {
              _started = true;
              if (!_kids.remove(k.id)) _kids.add(k.id);
            }),
      scale: .99,
      semanticLabel:
          '${k.name}${locked
              ? ', ${lockLine.toLowerCase()}'
              : on
              ? ', chosen'
              : ''}',
      child: Opacity(
        opacity: locked ? .6 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              KidAvatar(k, size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(k.name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15.5)),
                    if (locked)
                      Text(lockLine, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5))
                    else if (young)
                      Row(
                        children: [
                          PNIcon(PNGlyph.alertCircle, size: 12, color: c.textSecondary),
                          const SizedBox(width: 4),
                          Text(
                            'A bit advanced for age ${k.age}',
                            style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              if (locked)
                PNIcon(PNGlyph.lock, size: 18, color: c.textSecondary)
              else
                AnimatedContainer(
                  duration: PNMotion.fast,
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on ? c.accentWord : Colors.transparent,
                    border: Border.all(color: on ? c.accentWord : c.textSecondary, width: 1.6),
                  ),
                  child: on ? const PNIcon(PNGlyph.check, size: 14, color: Color(0xFF1E1530)) : null,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget? _dock() => switch (_step) {
    _AStep.who => ObDock(primary: 'Continue', onPrimary: _kids.isEmpty ? null : () => _go(() => _whoDone = true)),
    _AStep.reward => FlowPanel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AmountEntry(
            key: const ValueKey('lesson-reward'),
            balance: 0,
            quick: const [('৳50', 50), ('৳100', 100), ('৳200', 200)],
            line: (_) => (text: 'For each child, when they finish', warn: false),
            onContinue: (v) => _go(() => _reward = v),
          ),
          PNTextButton(label: 'No reward', onTap: () => _go(() => _reward = 0)),
        ],
      ),
    ),
    _AStep.due => null,
    _AStep.review => ObDock(primary: 'Assign lesson', onPrimary: _assign),
  };

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FlowHeader(title: 'Assign', accent: ' Lesson', onClose: _close),
      Expanded(
        child: ObConversation(stepKey: _step, dock: _dock(), children: [..._pins(), ..._body()]),
      ),
    ],
  );
}

// ── The child's lessons ──

/// The card line for a child's lesson.
String lessonLine(KidLesson l) => switch (l.state) {
  LessonState.asked => 'To review · asks for ${tk(l.amount)}',
  LessonState.promised => 'Learning · ${tk(l.amount)} when finished',
  LessonState.none => 'Learning · no reward',
  LessonState.lapsed => 'Due date passed · still learning · ${tk(l.amount)} not paid',
  LessonState.late => 'To review · finished ${l.lateDays} ${l.lateDays == 1 ? 'day' : 'days'} late',
  LessonState.unpaid => 'To review · ${tk(l.amount)} not paid yet',
  LessonState.finished => l.amount > 0 ? 'Finished · ${tk(l.amount)} paid' : 'Finished',
};

PNGlyph _lessonGlyph(KidLesson l) => switch (l.state) {
  LessonState.lapsed => PNGlyph.alertCircle,
  LessonState.finished => PNGlyph.check,
  _ => PNGlyph.clock,
};

/// A child's lesson card, laid out like the task and loan cards: the art,
/// name and progress, the reward on the right, then a status line.
class KidLessonCard extends StatelessWidget {
  const KidLessonCard({super.key, required this.lesson, required this.onTap});
  final KidLesson lesson;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final l = lesson.lib;
    final waiting = lesson.waiting;
    return PNPressable(
      onTap: onTap,
      scale: .985,
      semanticLabel: '${l.name}, ${lesson.done} of ${lesson.of} parts, ${lessonLine(lesson)}',
      child: FamGlass(
        border: waiting ? PNPalette.lilac.withValues(alpha: .8) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(width: 48, child: LessonArt(lesson: l, height: 48, chip: false)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l.name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                      Text(
                        '${lesson.done} of ${lesson.of} parts',
                        style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                // A lapsed reward isn't coming: its amount is in the status line only.
                if (lesson.amount > 0 && lesson.state != LessonState.lapsed)
                  Text(tk(lesson.amount), style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
            ),
            Row(
              children: [
                if (waiting) const ReviewDot() else PNIcon(_lessonGlyph(lesson), size: 14, color: c.textPrimary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    lessonLine(lesson),
                    style: PNTypography.caption1.copyWith(
                      color: c.textPrimary,
                      fontWeight: waiting ? FontWeight.w700 : FontWeight.w500,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> openKidLesson(BuildContext context, FamilyHost host, KidLesson l) => showFamSheet<void>(
  context,
  builder: (_) => _KidLessonSheet(host: host, l: l),
);

class _KidLessonSheet extends StatefulWidget {
  const _KidLessonSheet({required this.host, required this.l});
  final FamilyHost host;
  final KidLesson l;

  @override
  State<_KidLessonSheet> createState() => _KidLessonSheetState();
}

class _KidLessonSheetState extends State<_KidLessonSheet> {
  FamilyState get _f => widget.host.family;
  KidLesson get _l => widget.l;
  Kid get _k => _f.kid(_l.kid) ?? sampleKids.firstWhere((k) => k.id == _l.kid);

  /// The reward to approve: never below ৳50 (no "Approve ৳0").
  late int _amount = _l.amount < 50 ? 50 : _l.amount;

  Future<void> _approve() async {
    final ok = await confirmMpin(context, line: 'Promise ${tk(_amount)} for ${_l.lib.name}');
    if (!ok || !mounted) return;
    _l
      ..state = LessonState.promised
      ..amount = _amount;
    _f.changed();
    Navigator.of(context).pop();
    showPNToast(context, '${tk(_amount)} promised to ${_k.name}');
  }

  void _noReward() {
    final late = _l.state == LessonState.late;
    _l
      ..state = late ? LessonState.finished : LessonState.none
      ..amount = 0
      ..finished = late ? _f.today : _l.finished;
    _f.changed();
    Navigator.of(context).pop();
    showPNToast(context, late ? 'Marked as finished, no reward' : 'No reward for this lesson');
  }

  void _cancel() {
    _l
      ..state = LessonState.none
      ..amount = 0;
    _f.changed();
    Navigator.of(context).pop();
    showPNToast(context, 'Reward cancelled');
  }

  /// Pays the reward now: a late finish (Pay anyway), or one that couldn't be
  /// paid when they finished (Pay now; it keeps its finish date).
  Future<void> _pay() async {
    final ok = await payFromParent(context, widget.host, _l.amount, line: 'Pay ${tk(_l.amount)} to ${_k.name}');
    if (!ok || !mounted) return;
    final amount = _l.amount;
    final unpaid = _l.state == LessonState.unpaid;
    _l
      ..state = LessonState.finished
      ..finished = unpaid ? (_l.finished ?? _f.today) : _f.today;
    widget.host.account.debit(amount.toDouble());
    _f.changed();
    famSuccess(
      context,
      widget.host,
      title: 'Reward paid',
      amount: amount,
      status: 'In ${_k.possessive} account now',
      to: _k,
      details: [famDetail('For', _l.lib.name), famDetail('Transaction ID', famRef(), copy: true)],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final lib = _l.lib;
    final footer = switch (_l.state) {
      LessonState.asked => FooterPair(
        secondary: 'No reward',
        onSecondary: _noReward,
        primary: 'Approve ${tk(_amount)}',
        onPrimary: _approve,
      ),
      LessonState.promised => FooterPair(secondary: 'Cancel the reward', danger: true, onSecondary: _cancel),
      LessonState.late => FooterPair(
        secondary: 'No reward',
        onSecondary: _noReward,
        primary: 'Pay ${tk(_l.amount)} anyway',
        onPrimary: _pay,
      ),
      LessonState.unpaid => FooterPair(primary: 'Pay ${tk(_l.amount)} now', onPrimary: _pay),
      _ => null,
    };
    return FamSheet(
      footer: footer,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(width: 56, child: LessonArt(lesson: lib, height: 52, chip: false)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(lib.name, style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 19)),
                    Text(
                      '${_k.name} · ${levelLabel(lib.level)} · ${lib.minutes} min',
                      style: PNTypography.caption1.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FamGlass(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Progress',
                        style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                      ),
                    ),
                    Text(
                      '${_l.done} of ${_l.of} parts',
                      style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FamBar(value: _l.done / _l.of, color: famRing),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ...switch (_l.state) {
            LessonState.asked => [
              FamGlass(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Reward', style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                          Text(
                            '${_k.name} asked for ${tk(_l.amount)}, change it if you like',
                            style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AmountStepper(
                      label: 'Reward',
                      value: _amount,
                      step: 50,
                      min: 50,
                      onChanged: (v) => setState(() => _amount = v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              NoteLine(
                'Approving asks for your mPIN. The reward is paid automatically the moment ${_k.name} finishes. '
                '${_k.name} can keep learning either way.',
                glyph: PNGlyph.lock,
              ),
            ],
            LessonState.promised => [
              NoteLine(
                '${tk(_l.amount)} is paid automatically when ${_k.name} finishes'
                '${_l.due == null ? '' : ' by ${_l.due}'}.',
                glyph: PNGlyph.gift,
              ),
            ],
            LessonState.lapsed => [
              NoteLine(
                'The due date (${_l.due}) passed, so the ${tk(_l.amount)} won’t be paid automatically. '
                '${_k.name} can still finish; if they do, you’ll be asked.',
                glyph: PNGlyph.clock,
              ),
            ],
            LessonState.late => [
              NoteLine(
                '${_k.name} finished ${_l.lateDays} ${_l.lateDays == 1 ? 'day' : 'days'} after the due date (${_l.due}). '
                'The ${tk(_l.amount)} was promised; pay it anyway, or not.',
                glyph: PNGlyph.clock,
              ),
            ],
            LessonState.unpaid => [
              FlowWarning(
                '${_k.name} finished${_l.finished == null ? '' : ' on ${dayMonth(_l.finished!)}'}. '
                'We tried to pay the ${tk(_l.amount)} you promised, but your balance was too low.',
              ),
            ],
            LessonState.none => [NoteLine('No reward for this one. ${_k.name} is learning anyway.')],
            LessonState.finished => [
              FamGlass(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    KvRow('Finished', _l.finished == null ? '—' : dayMonth(_l.finished!)),
                    KvRow('Reward', _l.amount > 0 ? tk(_l.amount) : 'No reward'),
                    KvRow('Level', levelLabel(lib.level)),
                  ],
                ),
              ),
            ],
          },
        ],
      ),
    );
  }
}

/// A child's finished lessons, newest first; each opens on top.
Future<void> openLessonHistory(BuildContext context, FamilyHost host, String kid) {
  final f = host.family;
  final k = f.kid(kid)!;
  final past = f.lessonsOf(kid, past: true)
    ..sort((a, b) => (b.finished ?? DateTime(0)).compareTo(a.finished ?? DateTime(0)));
  return openHistorySheet(
    context,
    title: '${k.possessive} lesson history',
    empty: (
      glyph: PNGlyph.bookOpen,
      title: 'No finished lessons yet',
      line: 'Lessons ${k.name} finishes show up here.',
    ),
    rows: [
      for (final l in past)
        (
          leading: SizedBox(width: 40, child: LessonArt(lesson: l.lib, height: 40, chip: false)),
          title: l.lib.name,
          line: l.finished == null ? 'Finished' : 'Finished ${dayMonth(l.finished!)}',
          amount: l.amount > 0 ? tk(l.amount) : '',
          onTap: () => openKidLesson(context, host, l),
        ),
    ],
  );
}

/// A child's Learning tab with no lessons on the go.
Widget learningEmpty(FamilyState f, Kid k) => EmptyCard(
  glyph: PNGlyph.bookOpen,
  title: 'No lessons right now',
  line:
      'When ${k.name} starts a lesson, it shows here.'
      '${f.lessonsOf(k.id, past: true).isNotEmpty ? ' Finished ones are in History.' : ''}',
);

/// The Lessons page: the library, with level filters. [forKid] (from a
/// child's profile) is chosen already when a lesson is assigned.
class LessonsPage extends StatefulWidget {
  const LessonsPage({super.key, required this.host, this.forKid});
  final FamilyHost host;
  final String? forKid;

  @override
  State<LessonsPage> createState() => _LessonsPageState();
}

class _LessonsPageState extends State<LessonsPage> {
  LessonLevel? _level;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final list = [
      for (final l in lessonLibrary)
        if (_level == null || l.level == _level) l,
    ];
    Widget chip(String label, LessonLevel? lv) {
      final on = _level == lv;
      return PNPressable(
        onTap: () => setState(() => _level = lv),
        semanticLabel: '$label${on ? ', selected' : ''}',
        child: AnimatedContainer(
          duration: PNMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            color: on ? Colors.white : Colors.white.withValues(alpha: .08),
            border: Border.all(color: Colors.white.withValues(alpha: on ? 1 : .16)),
          ),
          child: Text(label, style: PNTypography.caption1Semi.copyWith(color: on ? PNPalette.ink : c.textPrimary)),
        ),
      );
    }

    return Column(
      children: [
        FlowHeader(title: 'Lessons', accent: '', onClose: null, onBack: () => Navigator.of(context).maybePop()),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(PNSpace.edge, 0, PNSpace.edge, MediaQuery.paddingOf(context).bottom + 24),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                child: Row(
                  children: [
                    chip('All', null),
                    for (final lv in LessonLevel.values) ...[const SizedBox(width: 8), chip(levelLabel(lv), lv)],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              for (var r = 0; r < (list.length / 2).ceil(); r++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = r * 2; i < r * 2 + 2; i++) ...[
                          if (i > r * 2) const SizedBox(width: 10),
                          Expanded(
                            child: i < list.length
                                ? LibraryCard(
                                    lesson: list[i],
                                    width: null,
                                    onTap: () => openLessonSheet(context, widget.host, list[i], forKid: widget.forKid),
                                  )
                                : const SizedBox(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The landing's Lessons "See all", or Add new → A lesson from a child's
/// profile ([forKid]).
void openLessonsPage(BuildContext context, FamilyHost host, {String? forKid}) => Navigator.of(context).push(
  CupertinoPageRoute<void>(
    builder: (_) => ObPage(
      child: LessonsPage(host: host, forKid: forKid),
    ),
  ),
);
