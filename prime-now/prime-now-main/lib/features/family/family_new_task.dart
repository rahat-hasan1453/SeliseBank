import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../onboarding/onboarding_ui.dart';
import '../transfer/flow_ui.dart';
import '../upcoming/upcoming_data.dart' show RepeatUnit;
import '../upcoming/when_rows.dart';
import 'family_data.dart';
import 'family_ui.dart';
import '../../brand/brand_config.dart';

/// New Task (or Edit Task): one stacking conversation, built like Card
/// Management's Block. What, who, money, stars, when, the checklist, then
/// "Ready to assign". No money moves until a child finishes.
Future<void> openNewTask(BuildContext context, FamilyHost host, {String? forKid, FamilyTask? edit}) =>
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ObPage(
          child: NewTaskFlow(host: host, forKid: forKid, edit: edit),
        ),
      ),
    );

enum _Step { what, name, who, money, stars, when, list, review }

class NewTaskFlow extends StatefulWidget {
  const NewTaskFlow({super.key, required this.host, this.forKid, this.edit});
  final FamilyHost host;

  /// Started from a child's profile: they're already chosen.
  final String? forKid;

  /// Edit: straight on "Ready to assign".
  final FamilyTask? edit;

  @override
  State<NewTaskFlow> createState() => _NewTaskFlowState();
}

class _NewTaskFlowState extends State<NewTaskFlow> {
  FamilyState get _f => widget.host.family;
  bool get _editing => widget.edit != null;

  /// The demo's today, so the sample tasks' dates line up and the year
  /// wheels include them.
  late final DateTime _today = DateUtils.dateOnly(_f.today);

  String? _name;
  TaskKind _kind = TaskKind.custom;
  bool _naming = false;
  late final Set<String> _kids = {if (widget.forKid != null) widget.forKid!, if (_f.kids.length == 1) _f.kids.first.id};

  /// "Who's doing it?" is skipped only with one child; from a child's
  /// profile it's asked, with that child already chosen.
  late bool _whoDone = _f.kids.length == 1;
  int? _amount;
  int? _stars;
  late WhenDraft _when = WhenDraft.defaults(_today);
  bool _whenDone = false;
  List<String> _suggested = [];
  final Set<String> _ticked = {};
  bool _listDone = false;
  final _item = TextEditingController();
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final e = widget.edit;
    if (e == null) return;
    _name = e.name;
    _kind = e.kind;
    _kids
      ..clear()
      ..addAll(_f.kidsOn(e));
    _whoDone = true;
    _amount = e.amount;
    _stars = e.stars;
    _when = WhenDraft(date: e.due ?? _today, hour: e.hour, minute: e.minute, repeat: e.repeat, end: e.ends);
    _whenDone = true;
    _suggested = List.of(e.list);
    _ticked.addAll(e.list);
    _listDone = true;
  }

  @override
  void dispose() {
    _item.dispose();
    super.dispose();
  }

  _Step get _step {
    if (_name == null) return _naming ? _Step.name : _Step.what;
    if (!_whoDone) return _Step.who;
    if (_amount == null) return _Step.money;
    if (_stars == null) return _Step.stars;
    if (!_whenDone) return _Step.when;
    if (!_listDone) return _Step.list;
    return _Step.review;
  }

  void _go(VoidCallback change) {
    HapticFeedback.selectionClick();
    setState(() {
      change();
      _started = true;
    });
  }

  void _preset(TaskPreset p) => _go(() {
    _name = p.name;
    _kind = p.kind;
    _suggested = List.of(p.list);
    _ticked
      ..clear()
      ..addAll(p.list);
  });

  List<String> get _list => [
    for (final i in _suggested)
      if (_ticked.contains(i)) i,
  ];

  // ── Review ──

  String _names(Iterable<String> ids) {
    final n = [
      for (final k in _f.kids)
        if (ids.contains(k.id)) k.name,
    ];
    return n.length <= 1 ? n.join() : '${n.sublist(0, n.length - 1).join(', ')} and ${n.last}';
  }

  /// "Up to ৳700 a week from your account.", "৳60 in all…", "No money moves."
  String get _cap {
    final a = _amount ?? 0;
    if (a == 0) return 'No money moves.';
    final n = _kids.length;
    final r = _when.repeat;
    if (r == null) return '${tk(a * n)} in all from your account, once it’s done.';
    return switch (r.unit) {
      RepeatUnit.day => 'Up to ${tk(a * n * (7 / r.every).ceil())} a week from your account.',
      RepeatUnit.week => 'Up to ${tk(a * n)} ${r.every == 1 ? 'a week' : 'every ${r.every} weeks'} from your account.',
      RepeatUnit.month =>
        'Up to ${tk(a * n)} ${r.every == 1 ? 'a month' : 'every ${r.every} months'} from your account.',
    };
  }

  String get _whenPin {
    final r = _when.repeat;
    if (r == null) return 'Once · ${shortDay(_when.date)}';
    final today =
        DateUtils.isSameDay(_when.date, _today) || DateUtils.isSameDay(_when.date, _today.add(const Duration(days: 1)));
    final from = !today
        ? shortDay(_when.date)
        : DateUtils.isSameDay(_when.date, _today)
        ? 'today'
        : 'tomorrow';
    return '${r.label} from $from';
  }

  void _assign() {
    final e = widget.edit;
    final who = <String, KidStatus>{for (final k in _kids) k: e?.who[k] ?? KidStatus.todo};
    final t = FamilyTask(
      id: e?.id ?? 'task-${DateTime.now().microsecondsSinceEpoch}',
      name: _name!,
      kind: _kind,
      amount: _amount ?? 0,
      stars: _stars ?? 0,
      repeat: _when.repeat,
      due: _when.date,
      ends: _when.end,
      list: _list,
      who: who,
      // Editing keeps where each child is: their finishes, automatic
      // rewards, failed payments, redo notes and the week so far.
      finished: e == null ? null : Map.of(e.finished),
      auto: e == null ? null : Set.of(e.auto),
      failed: e == null ? null : Set.of(e.failed),
      notes: e == null ? null : Map.of(e.notes),
      week: e == null ? null : Map.of(e.week),
      weekDone: e?.weekDone,
      weekOf: e?.weekOf,
      photos: e?.photos ?? true,
      hour: _when.hour,
      minute: _when.minute,
    );
    _f.save(t);
    if (_editing) {
      Navigator.of(context).pop();
      showPNToast(context, 'Saved');
      return;
    }
    Navigator.of(context).pushReplacement(
      CupertinoPageRoute<void>(
        builder: (ctx) => ObPage(
          child: ObMoment(
            top: const ObCheck(),
            title: 'Task',
            accent: 'assigned',
            text: '${_names(_kids)} will see $_name in their ${Brand.app} Kids app.',
            button: 'Done',
            onButton: () => Navigator.of(ctx).pop(),
          ),
        ),
      ),
    );
  }

  Future<void> _close() async {
    if (_started) {
      final leave = await showPNAlert(
        context,
        title: _editing ? 'Stop editing?' : 'Stop now?',
        message: _editing ? 'Your changes won’t be kept.' : 'Nothing has changed yet. Your answers won’t be kept.',
        cancelLabel: 'Stay',
        confirmLabel: 'Leave',
        destructive: true,
      );
      if (leave != true || !mounted) return;
    }
    if (mounted) Navigator.of(context).maybePop();
  }

  // ── Building ──

  List<Widget> _pins() {
    final step = _step;
    Widget land(Object key, Widget pin) => KeyedSubtree(key: ValueKey(key), child: pin);
    return pinsThen([
      if (_name != null && step != _Step.what && step != _Step.name)
        land(
          'task',
          PinnedCard(
            label: 'Task',
            leading: pinGlyph(_kind.glyph),
            value: _name!,
            onEdit: () => setState(() {
              _naming = _kind == TaskKind.custom;
              _name = null;
            }),
          ),
        ),
      if (_whoDone && step != _Step.who && _f.kids.length > 1)
        land(
          'who',
          PinnedCard(
            label: 'For',
            leading: Center(
              child: KidStack([
                for (final k in _f.kids)
                  if (_kids.contains(k.id)) k,
              ], size: 22),
            ),
            value: [
              for (final k in _f.kids)
                if (_kids.contains(k.id)) k.name,
            ].join(', '),
            onEdit: () => setState(() => _whoDone = false),
          ),
        ),
      if (_amount != null && step != _Step.money)
        land(
          'money',
          PinnedCard(
            label: 'Money',
            leading: pinGlyph(PNGlyph.bank),
            value: _amount == 0 ? 'No money, just stars' : tk(_amount!),
            detail: _amount == 0 ? null : 'For each child, each time it’s done',
            onEdit: () => setState(() {
              _amount = null;
              _stars = null;
            }),
          ),
        ),
      if (_stars != null && step != _Step.stars)
        land(
          'stars',
          PinnedCard(
            label: 'Stars',
            leading: pinGlyph(PNGlyph.star),
            value: _stars == 0 ? 'No stars' : '$_stars★',
            onEdit: () => setState(() => _stars = null),
          ),
        ),
      if (_whenDone && step != _Step.when)
        land(
          'when',
          PinnedCard(
            label: 'When',
            leading: pinGlyph(_when.repeat == null ? PNGlyph.calendar : PNGlyph.repeat),
            value: _whenPin,
            detail: _when.repeat == null
                ? null
                : (_when.end == null ? 'Until you stop it' : 'Until ${shortDay(_when.end!)}'),
            onEdit: () => setState(() => _whenDone = false),
          ),
        ),
      if (_listDone && step != _Step.list)
        land(
          'list',
          PinnedCard(
            label: 'Checklist',
            leading: pinGlyph(PNGlyph.check),
            value: _list.isEmpty ? 'No checklist' : '${_list.length} ${_list.length == 1 ? 'item' : 'items'}',
            detail: _list.isEmpty ? null : _list.take(2).join(' · '),
            onEdit: () => setState(() => _listDone = false),
          ),
        ),
    ]);
  }

  Widget _tile(TaskPreset p) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: () => _preset(p),
      scale: .96,
      semanticLabel: p.name,
      child: FamGlass(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
        child: Column(
          children: [
            KindTile(p.kind, size: 36),
            const SizedBox(height: 8),
            Text(
              p.name,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 12.5, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }

  Widget _who() {
    final c = context.pn.colors;
    return FamGlass(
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(k.name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15.5)),
                          Text(
                            _f.settingsOf(k).approveTasks ? 'You check, then pay' : 'Paid as soon as done',
                            style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
                          ),
                        ],
                      ),
                    ),
                    AnimatedContainer(
                      duration: PNMotion.fast,
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _kids.contains(k.id) ? c.accentWord : Colors.transparent,
                        border: Border.all(color: _kids.contains(k.id) ? c.accentWord : c.textSecondary, width: 1.6),
                      ),
                      child: _kids.contains(k.id)
                          ? const PNIcon(PNGlyph.check, size: 14, color: Color(0xFF1E1530))
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _checklist() {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_suggested.isNotEmpty)
          FamGlass(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, item) in _suggested.indexed) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
                  PNPressable(
                    onTap: () => setState(() {
                      if (!_ticked.remove(item)) _ticked.add(item);
                    }),
                    scale: .99,
                    semanticLabel: '$item${_ticked.contains(item) ? ', on the list' : ''}',
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      child: Row(
                        children: [
                          PNIcon(
                            _ticked.contains(item) ? PNGlyph.checkCircle : PNGlyph.plus,
                            size: 18,
                            color: _ticked.contains(item) ? famGreen : c.textSecondary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(item, style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 14.5)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 10),
        FamGlass(
          padding: const EdgeInsets.only(left: 14, right: 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('list-item'),
                  controller: _item,
                  textCapitalization: TextCapitalization.sentences,
                  style: PNTypography.body.copyWith(color: c.textPrimary),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _addItem(),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: 'Add an item, e.g. Be safe',
                    hintStyle: PNTypography.body.copyWith(color: c.textSecondary),
                  ),
                ),
              ),
              PNPressable(
                onTap: _item.text.trim().isEmpty ? null : _addItem,
                semanticLabel: 'Add',
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Text(
                    'Add',
                    style: PNTypography.bodySemi.copyWith(
                      color: _item.text.trim().isEmpty ? c.textSecondary : c.accentWord,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _addItem() {
    final v = _item.text.trim();
    if (v.isEmpty) return;
    setState(() {
      _started = true;
      if (!_suggested.contains(v)) _suggested.add(v);
      _ticked.add(v);
      _item.clear();
    });
  }

  Widget _review() {
    final c = context.pn.colors;
    final r = _rewardWords;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final k in _f.kids)
          if (_kids.contains(k.id))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  KidAvatar(k, size: 20),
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
                            text:
                                ' gets $r · '
                                '${_f.settingsOf(k).approveTasks ? 'you check first, then pay' : 'paid straight away'}',
                          ),
                        ],
                      ),
                      style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 14.5),
                    ),
                  ),
                ],
              ),
            ),
        const SizedBox(height: 6),
        InfoLines([(PNGlyph.info, _cap)]),
      ],
    );
  }

  /// "৳50 + 10★ every time", "10★ once".
  String get _rewardWords => '${rewardText(_amount ?? 0, _stars ?? 0)} ${_when.repeat == null ? 'once' : 'every time'}';

  (String, String?) get _question => switch (_step) {
    _Step.what => ('What should they do?', null),
    _Step.name => ('What’s the task called?', 'Short and clear, like “Practise the piano”.'),
    _Step.who => ('Who’s doing it?', 'Pick one or more.'),
    _Step.money => ('How much will they earn?', 'Taka from your account, each time it’s done.'),
    _Step.stars => (_amount == 0 ? 'How many stars?' : 'Add stars too?', 'Stars add up on their performance score.'),
    _Step.when => ('When?', 'A repeating task is one task, done again each round.'),
    _Step.list => ('What should they tick off?', 'They tick each one before they tap done.'),
    _Step.review => ('Ready to assign', 'Tap any answer to change it.'),
  };

  List<Widget> _body() {
    final step = _step;
    final (title, sub) = _question;
    return [
      FlowQuestion(key: ValueKey(('q', step)), title: title, subtitle: sub),
      const SizedBox(height: 14),
      switch (step) {
        _Step.what => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ObLabel('Popular with parents'),
            LayoutBuilder(
              builder: (context, box) {
                final w = (box.maxWidth - 16) / 3;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final p in taskPresets) SizedBox(width: w, child: _tile(p))],
                );
              },
            ),
            const SizedBox(height: 10),
            ChoiceList<bool>(
              key: const ValueKey('else'),
              items: const [(value: true, title: 'Something else', line: 'Name it yourself', tag: null)],
              onPick: (_) => _go(() {
                _naming = true;
                _kind = TaskKind.custom;
                _suggested = [];
                _ticked.clear();
              }),
            ),
          ],
        ),
        _Step.who => _who(),
        _Step.money => const SizedBox.shrink(),
        _Step.stars => ChoiceList<int>(
          key: ValueKey(('stars', _amount == 0)),
          items: [
            if (_amount != 0) (value: 0, title: 'No stars', line: 'Just the money', tag: null),
            (value: 5, title: '5★', line: 'For a small task', tag: null),
            (value: 10, title: '10★', line: 'For a usual task', tag: null),
            (value: 25, title: '25★', line: 'For a big task', tag: null),
          ],
          onPick: (v) => _go(() => _stars = v),
        ),
        _Step.when => WhenRows(
          draft: _when,
          today: _today,
          inSheet: false,
          daily: true,
          task: true,
          onChanged: (d) => setState(() {
            _started = true;
            _when = d;
          }),
        ),
        _Step.list => _checklist(),
        _Step.review => _review(),
        _Step.name => const SizedBox.shrink(),
      },
    ];
  }

  Widget? _dock() => switch (_step) {
    _Step.what || _Step.stars => null,
    _Step.name => ObField(
      key: const ValueKey('task-name'),
      hint: 'e.g. Practise the piano',
      initial: '',
      capitalization: TextCapitalization.sentences,
      formatters: [LengthLimitingTextInputFormatter(40)],
      valid: (v) => v.trim().length >= 3,
      onSubmit: (v) => _go(() {
        _name = v.trim();
        _naming = false;
      }),
    ),
    _Step.who => ObDock(primary: 'Continue', onPrimary: _kids.isEmpty ? null : () => _go(() => _whoDone = true)),
    _Step.money => FlowPanel(
      child: Column(
        key: const ValueKey('money'),
        mainAxisSize: MainAxisSize.min,
        children: [
          AmountEntry(
            balance: 0,
            initial: (_amount ?? 0) > 0 ? _amount : null,
            quick: const [('৳20', 20), ('৳50', 50), ('৳100', 100)],
            line: (_) => (text: 'For each child, each time it’s done', warn: false),
            onContinue: (v) => _go(() => _amount = v),
          ),
          PNTextButton(label: 'No money, just stars', onTap: () => _go(() => _amount = 0)),
        ],
      ),
    ),
    _Step.when => ObDock(primary: 'Continue', onPrimary: () => _go(() => _whenDone = true)),
    _Step.list => ObDock(
      primary: 'Continue',
      onPrimary: () => _go(() => _listDone = true),
      secondary: 'Skip',
      onSecondary: () => _go(() {
        _ticked.clear();
        _listDone = true;
      }),
    ),
    _Step.review => ObDock(primary: _editing ? 'Save changes' : 'Assign task', onPrimary: _assign),
  };

  @override
  Widget build(BuildContext context) {
    final step = _step;
    return Column(
      children: [
        FlowHeader(title: _editing ? 'Edit' : 'New', accent: ' Task', onClose: _close),
        Expanded(
          child: ObConversation(stepKey: step, dock: _dock(), children: [..._pins(), ..._body()]),
        ),
      ],
    );
  }
}
