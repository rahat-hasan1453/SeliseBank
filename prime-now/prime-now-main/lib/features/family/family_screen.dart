import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton;
import '../onboarding/onboarding_ui.dart' show ChoiceList, InfoLines, ObLabel, ObPage, ObPrimaryButton;
import '../settings/settings_screen.dart' show SettingsGroup;
import '../transfer/flow_ui.dart' show FlowHeader, popIfCurrent;
import 'family_borrow.dart';
import 'family_add_child.dart';
import 'family_data.dart';
import 'family_goals.dart';
import 'family_learning.dart';
import 'family_parts.dart';
import 'family_new_task.dart';
import 'family_settings.dart';
import 'family_task_sheet.dart';
import 'family_ui.dart';
import '../../brand/brand_config.dart';

/// Family: the parent's side of Prime NOW Kids. No children yet: what it
/// is. One child: straight on their profile. Several: their cards, then the
/// most urgent tasks, goals, borrowing and lessons.
/// Rises from the bottom, as every app opened from Home does; pages inside
/// Family (a child's profile, their settings) slide in from the side.
Future<void> openFamily(BuildContext context, FamilyHost host) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    settings: const RouteSettings(name: familyRoute),
    transitionDuration: PNMotion.sheetIn,
    reverseTransitionDuration: PNMotion.base,
    pageBuilder: (_, a, _) => SlideTransition(
      position: Tween(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
      child: ObPage(child: FamilyPage(host: host)),
    ),
  ),
);

const familyRoute = '/family';

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => ObPage(child: page)));

/// "+ Add new": a task, a goal or a lesson (for [forKid] when given).
Future<void> showAddNew(BuildContext context, FamilyHost host, {String? forKid}) async {
  final v = await showFamSheet<String>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Add new', style: PNTypography.titleL.copyWith(color: ctx.pn.colors.textPrimary)),
        const SizedBox(height: 14),
        ChoiceList<String>(
          items: const [
            (value: 'task', title: 'A task', line: 'Something to do, with a reward', tag: null),
            (value: 'goal', title: 'A goal', line: 'Something to save for', tag: null),
            (value: 'lesson', title: 'A lesson', line: 'From the lesson library', tag: null),
          ],
          onPick: (v) => popIfCurrent(ctx, v),
        ),
        const SizedBox(height: 8),
      ],
    ),
  );
  if (v == null || !context.mounted) return;
  switch (v) {
    case 'task':
      await openNewTask(context, host, forKid: forKid);
    case 'goal':
      await openNewGoal(context, host, forKid: forKid);
    default:
      openLessonsPage(context, host, forKid: forKid);
  }
}

Widget _addDock(BuildContext context, VoidCallback onTap) => Padding(
  padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
  child: ObPrimaryButton(label: 'Add new', icon: PNGlyph.plus, onTap: onTap),
);

class FamilyPage extends StatefulWidget {
  const FamilyPage({super.key, required this.host});
  final FamilyHost host;

  @override
  State<FamilyPage> createState() => _FamilyPageState();
}

class _FamilyPageState extends State<FamilyPage> {
  FamilyHost get _h => widget.host;
  FamilyState get _f => _h.family;

  /// All Tasks, opened in place: ✕ becomes ‹.
  bool _all = false;

  /// All Tasks' child filter (null: everyone).
  String? _allKid;

  /// The demo's round, to notice it starting over.
  late int _round = _f.round;

  @override
  void initState() {
    super.initState();
    _f.addListener(_check);
  }

  @override
  void dispose() {
    _f.removeListener(_check);
    super.dispose();
  }

  /// The demo changed. Started over: back to Family's first page (a child's
  /// profile or sheet may be gone). "Account not open yet": back to Home's
  /// lock, once (Family opens again next time).
  void _check() {
    if (!mounted) return;
    if (_f.round != _round) {
      _round = _f.round;
      _all = false;
      _allKid = null;
      Navigator.of(context).popUntil((r) => r.settings.name == familyRoute || r.isFirst);
    }
    if (_f.accountOpen) return;
    Navigator.of(context).popUntil((r) => r.settings.name == familyRoute || r.isFirst);
    // Popped at once: maybePop would wait, see the lock sheet on top and
    // leave Family under it.
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
    _f.accountOpen = true;
    _h.onLocked?.call();
  }

  void _openTask(FamilyTask t) => openTaskSheet(context, _h, t, onEdit: (t) => openNewTask(context, _h, edit: t));

  Widget _addChild() =>
      GlassCircleButton(icon: PNGlyph.userPlus, label: 'Add a child', size: 44, onTap: () => openAddChild(context, _h));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _f,
    builder: (context, _) {
      final kids = _f.kids;
      // One child who hasn't signed in yet: Family stays on its page (their card says where they are).
      if (kids.length == 1 && !_f.invites.containsKey(kids.first.id)) {
        return KidProfile(host: _h, kid: kids.first, root: true, trailing: _addChild());
      }
      final page = _all && kids.isNotEmpty
          ? KeyedSubtree(key: const ValueKey('all'), child: _allTasks())
          : KeyedSubtree(key: const ValueKey('landing'), child: _landingPage(kids));
      return AnimatedSwitcher(
        duration: PNMotion.base,
        switchInCurve: PNMotion.press,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, a) {
          // All Tasks comes in from the right and leaves the same way.
          final all = child.key == const ValueKey('all');
          return FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(begin: Offset(all ? .25 : -.08, 0), end: Offset.zero).animate(a),
              child: child,
            ),
          );
        },
        child: page,
      );
    },
  );

  Widget _landingPage(List<Kid> kids) => Column(
    children: [
      FlowHeader(
        title: 'Family',
        accent: '',
        onClose: () => Navigator.of(context).maybePop(),
        trailing: _addChild(),
        onTitleHold: () => showFamilyDemo(context, _f),
      ),
      Expanded(child: kids.isEmpty ? _empty() : _landing()),
      if (kids.isEmpty)
        Padding(
          padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
          child: ObPrimaryButton(
            label: 'Add your first child',
            icon: PNGlyph.userPlus,
            onTap: () => openAddChild(context, _h),
          ),
        )
      else
        _addDock(context, () => showAddNew(context, _h)),
    ],
  );

  // ── No children yet ──

  Widget _empty() {
    final c = context.pn.colors;
    Widget row(PNGlyph g, Color tint, String title, String line) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FamGlass(
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: tint.withValues(alpha: .22)),
              child: PNIcon(g, size: 19, color: tint),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                  Text(line, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(PNSpace.edge, 4, PNSpace.edge, 16),
      children: [
        const Center(child: KidsAppPeek()),
        const SizedBox(height: 8),
        Text(
          '${Brand.app} Kids',
          textAlign: TextAlign.center,
          style: PNTypography.caption1Semi.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Their own app.\n'),
              TextSpan(
                text: 'Your',
                style: TextStyle(color: c.accentWord),
              ),
              const TextSpan(text: ' rules.'),
            ],
          ),
          textAlign: TextAlign.center,
          style: PNTypography.greeting.copyWith(color: c.textPrimary, fontSize: 30, height: 1.15),
        ),
        const SizedBox(height: 10),
        Text(
          'Your children get ${Brand.app} Kids. You set tasks, help them save and decide what they can spend, all '
          'from here.',
          textAlign: TextAlign.center,
          style: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 14.5),
        ),
        const ObLabel('What you can do'),
        row(PNGlyph.check, famGreen, 'Tasks that pay', 'Make your bed, ৳20. You check it, they get paid.'),
        row(PNGlyph.target, const Color(0xFFF5C26B), 'Goals they save for', 'A bicycle, a camp. Watch them get there.'),
        row(
          PNGlyph.shield,
          const Color(0xFFB9A7FF),
          'You set the limits',
          'Their card, how much, and what needs your OK.',
        ),
        const SizedBox(height: 6),
        const InfoLines([
          (PNGlyph.lock, 'Their money sits in their own Prime First Account. You stay in charge until they’re 18.'),
        ]),
      ],
    );
  }

  // ── Several children ──

  Widget _kidCard(Kid k) {
    final c = context.pn.colors;
    final waiting = _f.waitingFor(k.id);
    final invite = _f.invites[k.id];
    return PNPressable(
      onTap: () => invite != null ? showInviteSheet(context, _h, k) : _push(context, KidProfile(host: _h, kid: k)),
      scale: .97,
      semanticLabel: '${k.name}, ${k.age} years, ${waiting > 0 ? '$waiting to review' : 'all caught up'}',
      child: SizedBox(
        width: 128,
        child: FamGlass(
          tint: k.color,
          border: k.color.withValues(alpha: .45),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          child: Column(
            children: [
              ScoreRing(value: k.score / 10, color: Colors.white, size: 62, child: KidAvatar(k, size: 46)),
              const SizedBox(height: 8),
              Text(k.name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
              Text('${k.age} years', style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
              const SizedBox(height: 8),
              // Shrinks rather than overflow (large text, long counts).
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 104),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: switch (invite?.stage) {
                    // Their side of onboarding, as you see it.
                    InviteStage.sent => const FamPill('Not signed in', glyph: PNGlyph.send),
                    InviteStage.asking => const FamPill('Wants to sign in', review: true),
                    InviteStage.settingUp => const FamPill('Setting up', glyph: PNGlyph.clock),
                    null =>
                      waiting > 0
                          ? FamPill('$waiting to review', review: true)
                          : const FamPill('All caught up', glyph: PNGlyph.check),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _landing() {
    final tasks = _f.visibleTasks;
    final goals = _f.goalsFor();
    final loans = _f.loansFor();
    return ListView(
      padding: const EdgeInsets.fromLTRB(PNSpace.edge, 4, PNSpace.edge, 16),
      children: [
        SideRow(children: [for (final k in _f.kids) _kidCard(k)]),
        FamSection(
          title: 'Tasks',
          count: '${tasks.length}',
          onSeeAll: () => setState(() {
            _all = true;
            _allKid = null;
          }),
        ),
        if (tasks.isEmpty)
          EmptyCard(
            glyph: PNGlyph.checkCircle,
            title: 'No tasks right now',
            line:
                'Tasks you give your children show up here.'
                '${_f.hasTaskHistory(null) ? ' Done ones are in History.' : ''}',
          ),
        for (final t in tasks.take(3))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TaskCard(task: t, family: _f, onTap: () => _openTask(t)),
          ),
        FamSection(
          title: 'Goals',
          count: '${goals.length}',
          onSeeAll: () => _push(context, GoalsPage(host: _h)),
        ),
        if (goals.isEmpty)
          goalsEmpty(_f)
        else
          SideRow(
            children: [
              for (final g in goals)
                GoalCard2(goal: g, family: _f, width: 158, onTap: () => openGoalSheet(context, _h, g)),
            ],
          ),
        FamSection(title: 'Borrow Cash', count: '${loans.length}', onSeeAll: () => openBorrowPage(context, _h)),
        if (loans.isEmpty) borrowEmpty(_f),
        for (final l in loans)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LoanCard(loan: l, family: _f, onTap: () => openLoanSheet(context, _h, l)),
          ),
        FamSection(title: 'Learning', count: '${lessonLibrary.length}', onSeeAll: () => openLessonsPage(context, _h)),
        SideRow(
          children: [
            for (final l in lessonLibrary) LibraryCard(lesson: l, onTap: () => openLessonSheet(context, _h, l)),
          ],
        ),
      ],
    );
  }

  // ── All Tasks (in place) ──

  Widget _allTasks() {
    final kid = _f.kid(_allKid ?? '')?.id;
    final tasks = kid == null ? _f.visibleTasks : _f.tasksOf(kid);
    // Filtered: each task by that child's own status.
    KidStatus top(FamilyTask t) => t.topStatus(kid == null ? _f.kidsOn(t) : [kid]);
    final groups = <(String, bool Function(FamilyTask))>[
      ('To review', (t) => top(t) == KidStatus.review),
      ('Overdue', (t) => top(t) == KidStatus.overdue),
      ('To do', (t) => const {KidStatus.todo, KidStatus.redo}.contains(top(t))),
      ('All paid', (t) => top(t) == KidStatus.paid),
    ];
    final name = kid == null ? null : _f.kid(kid)!.name;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _all = false);
      },
      child: Column(
        children: [
          FlowHeader(
            title: 'All',
            accent: ' Tasks',
            onClose: null,
            onBack: () => setState(() => _all = false),
            trailing: GlassCircleButton(
              icon: PNGlyph.clock,
              label: name == null ? 'Task history' : '$name’s task history',
              size: 44,
              // Follows the filter.
              onTap: () => openTaskHistory(context, _f, only: kid),
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(PNSpace.edge, 0, PNSpace.edge, MediaQuery.paddingOf(context).bottom + 24),
              children: [
                KidFilter(kids: _f.kids, value: kid, onChanged: (k) => setState(() => _allKid = k)),
                if (tasks.isEmpty) ...[
                  const SizedBox(height: 16),
                  EmptyCard(
                    glyph: PNGlyph.checkCircle,
                    title: 'No tasks right now',
                    line:
                        'Tasks you give ${name ?? 'your children'} show up here.'
                        '${_f.hasTaskHistory(kid) ? ' Done ones are in History.' : ''}',
                  ),
                ],
                for (final (label, test) in groups)
                  if (tasks.where(test).toList() case final ts when ts.isNotEmpty) ...[
                    ObLabel(label),
                    for (final t in ts)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: TaskCard(task: t, family: _f, only: kid, onTap: () => _openTask(t)),
                      ),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The empty state's drawing: a tilted peek at a child's Prime NOW Kids app.
/// Self-contained, so the real kids-app art can replace it.
class KidsAppPeek extends StatelessWidget {
  const KidsAppPeek({super.key});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2A1D3A);
    Widget task(PNGlyph g, String name, String reward) => Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: .75), borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          PNIcon(g, size: 12, color: ink),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              name,
              style: PNTypography.caption2.copyWith(color: ink, fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            reward,
            style: PNTypography.caption2.copyWith(color: const Color(0xFF2E9E5B), fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
    return Transform.rotate(
      angle: -.08,
      child: Container(
        width: 170,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFE3A3), Color(0xFFFFB8C9)],
          ),
          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 24, offset: Offset(0, 12))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Hi Shakir!', style: PNTypography.caption1Semi.copyWith(color: ink)),
            const SizedBox(height: 6),
            Text('৳1,240', style: PNTypography.amountL.copyWith(color: ink, fontSize: 22)),
            const SizedBox(height: 8),
            task(PNGlyph.bed, 'Make your bed', '+৳20'),
            task(PNGlyph.bookOpen, 'Do homework', '+10★'),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .75),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'New bicycle',
                    style: PNTypography.caption2.copyWith(color: ink, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 5),
                  const FamBar(value: .7, color: Color(0xFF6FD39A)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── A child's profile ──

enum KidTab { overview, tasks, goals, borrow, learning, activity }

const _tabs = [
  (value: KidTab.overview, label: 'Overview'),
  (value: KidTab.tasks, label: 'Tasks'),
  (value: KidTab.goals, label: 'Goals'),
  (value: KidTab.borrow, label: 'Borrow Cash'),
  (value: KidTab.learning, label: 'Learning'),
  (value: KidTab.activity, label: 'Activity'),
];

class KidProfile extends StatefulWidget {
  const KidProfile({super.key, required this.host, required this.kid, this.root = false, this.trailing});
  final FamilyHost host;
  final Kid kid;

  /// The only child: Family opens here, with ✕ (not ‹) and person+.
  final bool root;
  final Widget? trailing;

  @override
  State<KidProfile> createState() => _KidProfileState();
}

class _KidProfileState extends State<KidProfile> {
  FamilyHost get _h => widget.host;
  FamilyState get _f => _h.family;
  Kid get _k => widget.kid;
  KidTab _tab = KidTab.overview;

  /// The only child's profile is Family's first page: its task sheets are
  /// the whole task, with Edit, Cancel and Stop. Otherwise just this child.
  void _openTask(FamilyTask t) => widget.root
      ? openTaskSheet(context, _h, t, onEdit: (t) => openNewTask(context, _h, edit: t))
      : openTaskSheet(context, _h, t, only: _k.id);

  void _setTab(KidTab t) => setState(() => _tab = t);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _f,
    builder: (context, _) {
      final c = context.pn.colors;
      // The demo just hid this child: Family is taking you back.
      if (_f.kid(_k.id) == null) return const SizedBox.shrink();
      return Column(
        children: [
          FlowHeader(
            title: 'Family',
            accent: '',
            onClose: widget.root ? () => Navigator.of(context).maybePop() : null,
            onBack: widget.root ? null : () => Navigator.of(context).maybePop(),
            trailing: widget.trailing,
            onTitleHold: () => showFamilyDemo(context, _f),
          ),
          Expanded(
            child: ListView(
              key: const ValueKey('kid-page'),
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(PNSpace.edge, 4, PNSpace.edge, 16),
                  child: Row(
                    children: [
                      KidAvatar(_k, size: 58),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_k.name, style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 26)),
                            Text(
                              '${_k.age} years · Prime First Account',
                              style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                PNScrollTabTrack<KidTab>(
                  key: const ValueKey('kid-tabs'),
                  items: _tabs,
                  value: _tab,
                  onChanged: _setTab,
                  padding: const EdgeInsets.symmetric(horizontal: PNSpace.edge),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: PNSpace.edge),
                  // A quick crossfade between tabs, top-aligned (heights differ).
                  child: AnimatedSwitcher(
                    duration: PNMotion.fast,
                    switchInCurve: Curves.easeOut,
                    layoutBuilder: (current, previous) =>
                        Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
                    child: Column(
                      key: ValueKey(_tab),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _content(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_tab == KidTab.overview || _tab == KidTab.tasks)
            _addDock(context, () => showAddNew(context, _h, forKid: _k.id)),
        ],
      );
    },
  );

  List<Widget> _content() => switch (_tab) {
    KidTab.overview => _overview(),
    KidTab.tasks => _tasks(),
    KidTab.goals => _goals(),
    KidTab.borrow => _borrow(),
    KidTab.learning => _learning(),
    KidTab.activity => _activity(),
  };

  List<Widget> _overview() {
    final c = context.pn.colors;
    final level = levelOf(_k.score);
    // The same "active" tasks as the Tasks tab (a paid one-off is history).
    final tasks = [
      for (final t in _f.tasksOf(_k.id))
        if (t.who[_k.id] != KidStatus.paid || t.repeating) t,
    ];
    final waiting = _f.tasksWaiting(_k.id);
    final goals = _f.goalsFor(kid: _k.id);
    final loans = _f.loansFor(kid: _k.id);
    final lessons = _f.lessonsOf(_k.id);
    return [
      const SizedBox(height: 16),
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: PNPressable(
                onTap: () => showScoreSheet(context, _k),
                scale: .98,
                semanticLabel: 'Performance score ${_k.score}, ${level.name}, what this means',
                // The score is neutral white: colour only ever means a child.
                child: FamGlass(
                  child: Row(
                    children: [
                      ScoreRing(
                        value: _k.score / 10,
                        color: Colors.white,
                        size: 50,
                        child: Text(
                          _k.score.toStringAsFixed(1),
                          style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Performance score',
                              style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11),
                            ),
                            Text(
                              level.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                            ),
                            Text(
                              'What this means ›',
                              style: PNTypography.caption2.copyWith(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PNPressable(
                onTap: () => showKidAccount(context, _h, _k, onActivity: () => _setTab(KidTab.activity)),
                scale: .98,
                semanticLabel: '${_k.possessive} balance, hidden, account ending ${_k.account}',
                child: FamGlass(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '${_k.possessive} balance',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11),
                            ),
                            Text('৳ ••••', style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 16)),
                            Text(
                              'A/C ••${_k.account}',
                              style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      PNPressable(
        onTap: () => _push(context, KidSettingsPage(host: _h, kid: _k)),
        scale: .99,
        semanticLabel: '${_k.possessive} Settings',
        // Managing them, not about them: a slim outlined row with no glass
        // fill, so it stands apart from the score and balance cards.
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PNRadius.lg),
            border: Border.all(color: Colors.white.withValues(alpha: .22)),
          ),
          child: Row(
            children: [
              PNIcon(PNGlyph.gear, size: 18, color: c.textPrimary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${_k.possessive} Settings',
                  style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                ),
              ),
              PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
            ],
          ),
        ),
      ),
      if (tasks.isNotEmpty) ...[
        FamSection(title: 'Tasks', count: '${tasks.length}', onSeeAll: () => _setTab(KidTab.tasks)),
        _doneLine(waiting),
        for (final t in tasks.take(2))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TaskCard(task: t, family: _f, only: _k.id, onTap: () => _openTask(t)),
          ),
      ],
      if (goals.isNotEmpty) ...[
        FamSection(title: 'Goals', count: '${goals.length}', onSeeAll: () => _setTab(KidTab.goals)),
        SideRow(
          children: [
            for (final g in goals)
              GoalCard2(goal: g, family: _f, width: 158, onTap: () => openGoalSheet(context, _h, g)),
          ],
        ),
      ],
      if (loans.isNotEmpty) ...[
        FamSection(title: 'Borrow Cash', count: '${loans.length}', onSeeAll: () => _setTab(KidTab.borrow)),
        for (final l in loans.take(2))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: LoanCard(loan: l, family: _f, onTap: () => openLoanSheet(context, _h, l)),
          ),
      ],
      if (lessons.isNotEmpty) ...[
        FamSection(title: 'Learning', count: '${lessons.length}', onSeeAll: () => _setTab(KidTab.learning)),
        for (final l in lessons.take(2))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: KidLessonCard(lesson: l, onTap: () => openKidLesson(context, _h, l)),
          ),
      ],
    ];
  }

  /// "✓ 8 of 12 done this week ………… 1 to review".
  Widget _doneLine(int waiting) {
    final c = context.pn.colors;
    final week = _f.weekTally(_k.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          const PNIcon(PNGlyph.check, size: 15, color: famGreen),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${week.done} of ${week.of}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const TextSpan(text: ' done this week'),
                ],
              ),
              style: PNTypography.caption1.copyWith(color: c.textPrimary, fontSize: 13),
            ),
          ),
          if (waiting > 0) FamPill('$waiting to review', review: true),
        ],
      ),
    );
  }

  List<Widget> _tasks() {
    final c = context.pn.colors;
    final tasks = _f.tasksOf(_k.id);
    final active = tasks.where((t) => t.who[_k.id] != KidStatus.paid || t.repeating).toList();
    return [
      FamSection(
        title: 'Active',
        count: '${active.length}',
        trailing: PNPressable(
          onTap: () => openTaskHistory(context, _f, only: _k.id),
          semanticLabel: '${_k.possessive} task history',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 0, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PNIcon(PNGlyph.clock, size: 15, color: c.textPrimary),
                const SizedBox(width: 6),
                Text('History', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
              ],
            ),
          ),
        ),
      ),
      if (active.isEmpty)
        EmptyCard(
          glyph: PNGlyph.checkCircle,
          title: 'No tasks right now',
          line:
              'Tasks you give ${_k.name} show up here.${_f.hasTaskHistory(_k.id) ? ' Done ones are in History.' : ''}',
        ),
      for (final t in active)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TaskCard(task: t, family: _f, only: _k.id, onTap: () => _openTask(t)),
        ),
    ];
  }

  List<Widget> _goals() {
    final goals = _f.goalsFor(kid: _k.id);
    return [
      ActiveHeader(
        label: 'Active',
        count: goals.length,
        onHistory: () => openGoalHistory(context, _h, kid: _k.id),
      ),
      if (goals.isEmpty)
        goalsEmpty(_f, _k)
      else
        GoalGrid(goals: goals, family: _f, onTap: (g) => openGoalSheet(context, _h, g)),
    ];
  }

  List<Widget> _borrow() {
    final loans = _f.loansFor(kid: _k.id);
    return [
      LimitSummary(family: _f, kid: _k, onHow: () => showScoreSheet(context, _k)),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
      ),
      ActiveHeader(
        label: 'Active',
        count: loans.length,
        onHistory: () => openLoanHistory(context, _h, kid: _k.id),
      ),
      if (loans.isEmpty) borrowEmpty(_f, _k),
      for (final l in loans)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: LoanCard(loan: l, family: _f, onTap: () => openLoanSheet(context, _h, l)),
        ),
    ];
  }

  List<Widget> _learning() {
    final lessons = _f.lessonsOf(_k.id);
    return [
      ActiveHeader(label: 'Active', count: lessons.length, onHistory: () => openLessonHistory(context, _h, _k.id)),
      if (lessons.isEmpty) learningEmpty(_f, _k),
      for (final l in lessons)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: KidLessonCard(lesson: l, onTap: () => openKidLesson(context, _h, l)),
        ),
    ];
  }

  List<Widget> _activity() {
    final c = context.pn.colors;
    return [
      const SizedBox(height: 16),
      FamGlass(
        tint: _k.color,
        border: _k.color.withValues(alpha: .4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            KidAvatar(_k, size: 24),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'Money in and out of '),
                    TextSpan(
                      text: '${_k.possessive} account',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                style: PNTypography.caption1.copyWith(color: c.textPrimary, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
      for (final d in activityOf(_k.id)) ...[
        ObLabel(d.day),
        SettingsGroupless(
          rows: [
            for (final r in d.rows)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: Row(
                  children: [
                    PNGlassIcon(size: 36, child: PNIcon(r.glyph, size: 17, color: c.textPrimary)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14.5)),
                          Text(r.line, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12)),
                        ],
                      ),
                    ),
                    // In: green. Out: plain white. Never red (that's for errors).
                    Text(
                      '${r.incoming ? '+' : '−'}${tk(r.amount)}',
                      style: PNTypography.bodySemi.copyWith(
                        color: r.incoming ? famGreen : c.textPrimary,
                        fontSize: 14.5,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ];
  }
}

/// Rows in one glass card with hairlines between (no label above).
class SettingsGroupless extends StatelessWidget {
  const SettingsGroupless({super.key, required this.rows});
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => FamGlass(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, r) in rows.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
          r,
        ],
      ],
    ),
  );
}

// ── Sheets ──

/// "Performance score": how it's earned and what it unlocks.
Future<void> showScoreSheet(BuildContext context, Kid k) => showFamSheet<void>(
  context,
  tall: true,
  builder: (ctx) {
    final c = ctx.pn.colors;
    final mine = levelOf(k.score);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetTop('Performance score'),
          const SizedBox(height: 16),
          Center(
            child: ScoreRing(
              value: k.score / 10,
              color: Colors.white,
              size: 112,
              stroke: 8,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    k.score.toStringAsFixed(1),
                    style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 30),
                  ),
                  Text(mine.name, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${k.possessive} score this month, out of 10',
            textAlign: TextAlign.center,
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
          ObLabel('How ${k.name} earns it'),
          const InfoLines([
            (PNGlyph.checkCircle, 'Doing tasks on time'),
            (PNGlyph.bank, 'Saving some of what they get'),
            (PNGlyph.target, 'Keeping goals on track'),
            (PNGlyph.bookOpen, 'Finishing lessons'),
          ]),
          const ObLabel('What it unlocks'),
          SettingsGroupless(
            rows: [
              for (final l in scoreLevels)
                Container(
                  color: l == mine ? Colors.white.withValues(alpha: .1) : null,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 40,
                        child: Text(l.range, style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    l.name,
                                    style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14.5),
                                  ),
                                ),
                                if (l == mine) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      k.name,
                                      style: PNTypography.caption2.copyWith(
                                        color: const Color(0xFF1E1530),
                                        fontWeight: FontWeight.w700,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              l.unlocks,
                              style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          ObLabel('When ${k.name} reaches 10'),
          const InfoLines([
            (PNGlyph.award, 'A “Top score” badge in their app for that month'),
            (PNGlyph.gift, 'You get a nudge to send a bonus, if you’d like'),
            (PNGlyph.repeat, 'The score starts again each month'),
          ]),
          const SizedBox(height: 14),
          const InfoLines([
            (
              PNGlyph.info,
              'A missed day on a repeating task lowers the score a little. Doing it the next day starts it '
                  'climbing again.',
            ),
            (PNGlyph.shield, 'You can still approve or refuse any request, whatever the score.'),
          ]),
          const SizedBox(height: 12),
        ],
      ),
    );
  },
);

/// The child's account, like My Account: balance (hidden), A/C no., Send
/// money, and "See money in and out" (the Activity tab). No activity list.
Future<void> showKidAccount(BuildContext context, FamilyHost h, Kid k, {required VoidCallback onActivity}) =>
    showFamSheet<void>(
      context,
      builder: (_) => _KidAccount(host: h, kid: k, onActivity: onActivity),
    );

class _KidAccount extends StatefulWidget {
  const _KidAccount({required this.host, required this.kid, required this.onActivity});
  final FamilyHost host;
  final Kid kid;
  final VoidCallback onActivity;

  @override
  State<_KidAccount> createState() => _KidAccountState();
}

class _KidAccountState extends State<_KidAccount> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final k = widget.kid;
    Widget box(PNGlyph g, String label, String value, VoidCallback onTap) => Expanded(
      child: PNPressable(
        onTap: onTap,
        scale: .97,
        semanticLabel: '$label, $value',
        child: FamGlass(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PNIcon(g, size: 18, color: c.textPrimary),
              const SizedBox(height: 10),
              Text(label, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11)),
              Text(value, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14.5)),
            ],
          ),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetTop('Prime First Account'),
        const SizedBox(height: 18),
        Text('${k.possessive} balance', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        Row(
          children: [
            Text(
              _shown ? tk(k.balance) : '৳ ••••',
              style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 30),
            ),
            const SizedBox(width: 10),
            PNPressable(
              onTap: () => setState(() => _shown = !_shown),
              semanticLabel: _shown ? 'Hide balance' : 'Show balance',
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: PNIcon(_shown ? PNGlyph.eyeOff : PNGlyph.eye, size: 20, color: c.textSecondary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            box(PNGlyph.copy, 'A/C no.', '•••• ${k.account}', () {
              Clipboard.setData(ClipboardData(text: '29012230${k.account}'));
              showPNToast(context, 'Account number copied');
            }),
            const SizedBox(width: 10),
            box(PNGlyph.send, 'Send money', 'To ${k.name}', () {
              Navigator.of(context).pop();
              widget.host.onSendMoney(k);
            }),
          ],
        ),
        const SizedBox(height: 10),
        Center(
          child: PNTextButton(
            label: 'See money in and out',
            onTap: () {
              Navigator.of(context).pop();
              widget.onActivity();
            },
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

// ── Demo ──

/// Press and hold the Family title: how many children, and what goes wrong next.
Future<void> showFamilyDemo(BuildContext context, FamilyState f) => showFamSheet<void>(
  context,
  tall: true,
  builder: (ctx) => ListenableBuilder(
    listenable: f,
    builder: (ctx, _) {
      final c = ctx.pn.colors;
      Widget toggle(String label, String line, bool value, ValueChanged<bool> on) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                  Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            CupertinoSwitch(value: value, activeTrackColor: c.accentWord, onChanged: on),
          ],
        ),
      );
      return ListView(
        padding: EdgeInsets.zero,
        children: [
          Row(
            children: [
              Text('Demo', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0x80F5A524)),
                ),
                child: Text(
                  'Demo only',
                  style: PNTypography.caption3Semi.copyWith(color: const Color(0xFFF5C26B), fontSize: 10),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Picking one starts the demo over, even the one already picked.',
            style: PNTypography.caption2.copyWith(color: c.textSecondary),
          ),
          const ObLabel('Children'),
          ChoiceList<FamilyMode>(
            items: const [
              (value: FamilyMode.none, title: 'None yet', line: 'What Family is', tag: null),
              (value: FamilyMode.one, title: 'One child', line: 'Family opens on their profile', tag: null),
              (value: FamilyMode.four, title: 'Four children', line: null, tag: null),
            ],
            current: f.mode,
            onPick: f.setMode,
          ),
          if (f.invites.isNotEmpty) ...[
            const ObLabel('Their side (the kids app)'),
            SettingsGroup(
              rows: [
                for (final e in f.invites.entries) ...[
                  toggle(
                    '${f.kid(e.key)?.name ?? 'They'} signs in',
                    'You get the request to approve',
                    e.value.stage != InviteStage.sent,
                    (v) => f.setInvite(e.key, v ? InviteStage.asking : InviteStage.sent),
                  ),
                  if (e.value.stage == InviteStage.settingUp)
                    toggle(
                      '${f.kid(e.key)?.name ?? 'They'} finishes setting up',
                      'Playful check and avatar done: a child like the others',
                      false,
                      (v) {
                        if (v) f.setInvite(e.key, null);
                      },
                    ),
                ],
              ],
            ),
          ],
          const ObLabel('Make it happen'),
          SettingsGroup(
            rows: [
              toggle(
                'Opening a child’s account fails',
                'Once: the backend finds the details already used',
                f.createFails,
                (v) {
                  f.createFails = v;
                  f.changed();
                },
              ),
              toggle('A child’s document can’t be read', 'Once: the next scan asks to try again', f.docUnreadable, (v) {
                f.docUnreadable = v;
                f.changed();
              }),
              toggle('An old 16-digit birth certificate', 'Once: the next certificate scanned', f.docOld, (v) {
                f.docOld = v;
                f.changed();
              }),
              toggle(
                'Certificate not in the birth register',
                'Once: the government record doesn’t find it',
                f.docNotFound,
                (v) {
                  f.docNotFound = v;
                  f.changed();
                },
              ),
              toggle('The child is 18 or over', 'Once: the next document read', f.docTooOld, (v) {
                f.docTooOld = v;
                f.changed();
              }),
              toggle('Account not open yet', 'Once: Family closes and Home shows it locked', !f.accountOpen, (v) {
                Navigator.of(ctx).pop();
                f.setDemo(account: !v);
              }),
              toggle(
                'Your balance is too low',
                'Next time you approve a payment',
                f.lowBalance,
                (v) => f.setDemo(low: v),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Also in the demo: any 6-digit mPIN works except 000000.',
            style: PNTypography.caption2.copyWith(color: c.textSecondary),
          ),
        ],
      );
    },
  ),
);
