import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton;
import '../onboarding/onboarding_ui.dart' show ObLabel, ObPage;
import '../transfer/done_step.dart' show SuccessPage, successDetail;
import '../transfer/transfer_data.dart' show group4;
import '../transfer/transfer_flow.dart' show receiptDateTime;
import '../settings/security_screen.dart' show showMpinCheck;
import '../transfer/flow_ui.dart' show FlowWarning, flowAmber;
import 'family_data.dart';
import 'family_parts.dart' show EmptyCard;
import 'family_ui.dart';
import '../../brand/brand_config.dart';

/// A task's sheet: who's where, the week, the checklist and what can still
/// change. Review and Ask to redo swap the content inside this same sheet;
/// only the mPIN sheet ever opens on top.
Future<void> openTaskSheet(
  BuildContext context,
  FamilyHost host,
  FamilyTask task, {
  String? only,
  String? reviewKid,
  ValueChanged<FamilyTask>? onEdit,
}) => showFamSheet<void>(
  context,
  builder: (_) => TaskSheet(host: host, task: task, only: only, reviewKid: reviewKid, onEdit: onEdit),
);

enum _View { task, review, redo }

class TaskSheet extends StatefulWidget {
  const TaskSheet({super.key, required this.host, required this.task, this.only, this.reviewKid, this.onEdit});
  final FamilyHost host;
  final FamilyTask task;

  /// Opened from a child's profile: their row first, the others folded away,
  /// and no Stop / Edit / Cancel (those live on the Family-level task).
  final String? only;

  /// Open straight on this child's review.
  final String? reviewKid;
  final ValueChanged<FamilyTask>? onEdit;

  @override
  State<TaskSheet> createState() => _TaskSheetState();
}

class _TaskSheetState extends State<TaskSheet> {
  FamilyState get _f => widget.host.family;
  FamilyTask get _t => widget.task;
  late _View _view = widget.reviewKid == null ? _View.task : _View.review;
  late String? _kid = widget.reviewKid;
  bool _alsoOpen = false;
  bool _back = false;
  final _note = TextEditingController();
  bool _paying = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _go(_View v, {String? kid, bool back = false}) {
    HapticFeedback.selectionClick();
    setState(() {
      _back = back;
      _view = v;
      if (kid != null) _kid = kid;
    });
  }

  void _toast(String m) => showPNToast(context, m);

  // ── Pay ──

  Future<void> _approve() async {
    if (_paying) return;
    final k = _f.kid(_kid!)!;
    final t = _t;
    if (t.starsOnly) {
      _f.approve(t, k.id);
      _paid(t, k);
      return;
    }
    _paying = true;
    try {
      final balance = widget.host.account.balance;
      if (_f.lowBalance || balance < t.amount) {
        final shown = _f.lowBalance ? 60.0 : balance;
        _f.setDemo(low: false);
        HapticFeedback.heavyImpact();
        final add = await showPNAlert(
          context,
          icon: PNGlyph.alertCircle,
          iconColor: flowAmber,
          title: 'Not enough to pay ${tk(t.amount)}',
          message: 'Your balance is ${tk(shown)}. Add money, then approve. It stays waiting for you.',
          confirmLabel: 'Add Money',
          cancelLabel: 'Later',
          stacked: true,
        );
        if (add == true && mounted) {
          Navigator.of(context).pop();
          widget.host.onAddMoney();
        }
        return;
      }
      final ok = await showMpinCheck(
        context,
        scrimAlpha: .5,
        line: 'Pay ${tk(t.amount)} to ${k.name}',
        glyph: PNGlyph.send,
        color: PNPalette.neon,
      );
      if (ok != true || !mounted) return;
      _f.approve(t, k.id);
      widget.host.account.debit(t.amount.toDouble());
      _paid(t, k);
    } finally {
      _paying = false;
    }
  }

  /// Paid (or rewarded): the sheet gives way to the app's success page, as
  /// every other payment does.
  void _paid(FamilyTask t, Kid k) {
    final nav = Navigator.of(context);
    final ref = 'FR${26286000 + math.Random().nextInt(999)}';
    final account = widget.host.account;
    nav.pop();
    nav.push(
      CupertinoPageRoute<void>(
        builder: (ctx) => ObPage(
          child: SuccessPage(
            key: ValueKey(ref),
            title: t.starsOnly ? 'Stars given' : 'Reward paid',
            amount: t.amount,
            amountText: t.starsOnly ? '${t.stars}★' : null,
            status: t.starsOnly ? 'On ${k.possessive} score now' : 'In ${k.possessive} account now',
            fromName: widget.host.profile.name,
            fromAccount: account.accountNo,
            toAvatar: KidAvatar(k, size: 40),
            toTitle: k.name,
            toDetail: 'Prime First Account · ${group4('29012230${k.account}')}',
            details: [
              successDetail('For', t.name),
              if (!t.starsOnly && t.stars > 0) successDetail('Stars', '+${t.stars}★'),
              if (!t.starsOnly) successDetail('Transaction ID', ref, copy: true),
              successDetail('Date & time', receiptDateTime(DateTime.now())),
            ],
            share: !t.starsOnly,
            onDone: () => Navigator.of(ctx).maybePop(),
            shareName: '${Brand.app} reward $ref',
            shareText: '${Brand.app} reward to ${k.name} · Transaction ID $ref',
          ),
        ),
      ),
    );
  }

  void _sendBack() {
    final k = _f.kid(_kid!)!;
    _f.askRedo(_t, k.id, _note.text);
    _note.clear();
    _go(_View.task, back: true);
    _toast('Sent back to ${k.name}');
  }

  // ── Stop / Cancel / Edit ──

  Future<void> _stop() async {
    final yes = await showPNAlert(
      context,
      title: 'Stop repeating this task?',
      message: 'No new rounds after today. Anything to review stays.',
      confirmLabel: 'Stop repeating',
      cancelLabel: 'Keep it',
      destructive: true,
      stacked: true,
    );
    if (yes != true || !mounted) return;
    _f.stop(_t);
    Navigator.of(context).pop();
    _toast('It won’t repeat after today');
  }

  Future<void> _cancel() async {
    final names = [for (final k in _f.kidsOn(_t)) _f.kid(k)!.name];
    final yes = await showPNAlert(
      context,
      title: 'Cancel this task?',
      message: '${_list(names)} won’t see it any more. Nothing was paid.',
      confirmLabel: 'Cancel task',
      cancelLabel: 'Keep it',
      destructive: true,
      stacked: true,
    );
    if (yes != true || !mounted) return;
    _f.remove(_t);
    Navigator.of(context).pop();
    _toast('Task cancelled');
  }

  void _edit() {
    Navigator.of(context).pop();
    widget.onEdit?.call(_t);
  }

  // ── Building ──

  String _status(String k) {
    final t = _t;
    return switch (t.who[k]!) {
      KidStatus.review => 'Finished ${t.finished[k] ?? 'today'} · to review',
      KidStatus.overdue => 'Overdue',
      KidStatus.redo => t.notes[k] == null ? 'Redo asked' : 'Redo asked · “${t.notes[k]}”',
      KidStatus.todo => 'To do',
      KidStatus.paid =>
        t.auto.contains(k)
            ? (t.starsOnly ? 'Rewarded automatically' : 'Paid automatically')
            : (t.starsOnly ? 'Rewarded' : 'Paid'),
    };
  }

  Widget _kidRow(String k) {
    final c = context.pn.colors;
    final kid = _f.kid(k)!;
    final s = _t.who[k]!;
    return Padding(
      key: ValueKey('row-$k'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          KidAvatar(kid, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(kid.name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15.5)),
                Text(_status(k), style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5)),
              ],
            ),
          ),
          if (s == KidStatus.review)
            PNPressable(
              onTap: () => _go(_View.review, kid: k),
              semanticLabel: 'Review ${kid.name}',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: c.primaryGradient,
                  border: Border.all(color: Colors.white.withValues(alpha: .25)),
                ),
                child: Text('Review', style: PNTypography.caption1Semi.copyWith(color: c.primaryInk)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _rows(List<String> ks) => FamGlass(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (final (i, k) in ks.indexed) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
          _kidRow(k),
        ],
      ],
    ),
  );

  Widget _reward() {
    final c = context.pn.colors;
    final t = _t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            children: [
              if (t.amount > 0)
                TextSpan(
                  text: tk(t.amount),
                  style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 32),
                ),
              if (t.amount > 0 && t.stars > 0)
                TextSpan(
                  text: '  +  ',
                  style: PNTypography.bodySemi.copyWith(color: c.textSecondary, fontSize: 18),
                ),
              if (t.stars > 0)
                TextSpan(
                  text: '${t.stars}★',
                  style: PNTypography.amountL.copyWith(
                    color: const Color(0xFFF5C26B),
                    fontSize: t.amount > 0 ? 22 : 32,
                  ),
                ),
              if (t.repeating)
                TextSpan(
                  text: '  each time',
                  style: PNTypography.caption1.copyWith(color: c.textSecondary),
                ),
            ],
          ),
        ),
        if (t.repeating && t.amount > 0) ...[
          const SizedBox(height: 6),
          Text(
            'Paid every time it’s done, not just once',
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
        ],
      ],
    );
  }

  Widget _week(List<String> ks) {
    final c = context.pn.colors;
    const days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    Widget dot(DayMark m) {
      const done = Colors.white;
      // Before the task started: a faint slot, quieter than "still to come".
      if (m == DayMark.off) {
        return Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .1)),
          ),
        );
      }
      return Container(
        width: 22,
        height: 22,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: switch (m) {
            DayMark.done => done.withValues(alpha: .85),
            DayMark.review => PNPalette.lilac,
            _ => Colors.transparent,
          },
          border: switch (m) {
            DayMark.missed => Border.all(color: Colors.white.withValues(alpha: .75), width: 1.4),
            DayMark.future || DayMark.todo => Border.all(color: Colors.white.withValues(alpha: .3)),
            _ => null,
          },
        ),
        child: switch (m) {
          DayMark.done => const PNIcon(PNGlyph.check, size: 12, color: Color(0xFF1E1530)),
          DayMark.missed => Text('–', style: PNTypography.caption2.copyWith(color: Colors.white, height: 1)),
          _ => null,
        },
      );
    }

    Widget legend(Color fill, String label, {bool ring = false}) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ring ? null : fill,
            border: ring ? Border.all(color: fill, width: 1.3) : null,
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11)),
      ],
    );

    final beforeStart = ks.any((k) => weekFrom(_t.week[k] ?? '').contains(DayMark.off));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ObLabel('This week'),
        FamGlass(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final k in ks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      KidAvatar(_f.kid(k)!, size: 20),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 56,
                        child: Text(
                          _f.kid(k)!.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
                        ),
                      ),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            for (final (i, m) in weekFrom(_t.week[k] ?? '').indexed)
                              Semantics(
                                label: '${days[i]}: ${_markLabel[m]}',
                                child: Column(
                                  children: [
                                    dot(m),
                                    const SizedBox(height: 2),
                                    Text(
                                      days[i],
                                      style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 9.5),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  legend(Colors.white, 'Done'),
                  legend(PNPalette.lilac, 'To review'),
                  legend(Colors.white.withValues(alpha: .75), 'Missed · no reward', ring: true),
                  legend(Colors.white.withValues(alpha: .45), 'Still to come', ring: true),
                  if (beforeStart) legend(Colors.white.withValues(alpha: .18), 'Before it started'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _checklist({bool ticked = false}) {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in _t.list)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                PNIcon(PNGlyph.check, size: 16, color: ticked ? famGreen : c.textSecondary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(item, style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 14)),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _actions() {
    final c = context.pn.colors;
    final t = _t;
    // Stopped: nothing left to change; the line under the title says so.
    if (t.stopped) return const SizedBox.shrink();
    if (t.repeating) {
      return Column(
        children: [
          const SizedBox(height: 18),
          PNPressable(
            onTap: _stop,
            semanticLabel: 'Stop repeating',
            child: Container(
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                color: c.danger.withValues(alpha: .1),
                border: Border.all(color: c.danger.withValues(alpha: .7)),
              ),
              child: Text('Stop repeating', style: PNTypography.button.copyWith(color: c.danger)),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'No new rounds after today. Anything to review stays.',
            textAlign: TextAlign.center,
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
        ],
      );
    }
    if (t.complete) {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Row(
          children: [
            const PNIcon(PNGlyph.checkCircle, size: 18, color: famGreen),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Everyone’s done and paid. This task is complete.',
                style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 14),
              ),
            ),
          ],
        ),
      );
    }
    if (!t.untouched) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Row(
        children: [
          Expanded(
            child: PNButton(label: 'Edit', variant: PNButtonVariant.secondary, expand: true, onPressed: _edit),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: PNButton(label: 'Cancel task', variant: PNButtonVariant.secondary, expand: true, onPressed: _cancel),
          ),
        ],
      ),
    );
  }

  Widget _taskView() {
    final c = context.pn.colors;
    final t = _t;
    final all = _f.kidsOn(t);
    final mine = widget.only == null ? all : [widget.only!];
    final others = widget.only == null ? <String>[] : all.where((k) => k != widget.only).toList();
    return Column(
      key: const ValueKey('task'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            KindTile(t.kind, size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.name, style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 19)),
                  Text(whenLong(t), style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _reward(),
        const SizedBox(height: 16),
        _rows(mine),
        if (others.isNotEmpty) ...[
          PNPressable(
            onTap: () => setState(() => _alsoOpen = !_alsoOpen),
            semanticLabel: '${others.length} more on this task, ${_alsoOpen ? 'shown' : 'hidden'}',
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
              child: Row(
                children: [
                  KidStack([for (final k in others) _f.kid(k)!], size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${others.length} more on this task',
                      style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
                    ),
                  ),
                  PNIcon(_alsoOpen ? PNGlyph.chevronDown : PNGlyph.chevronRight, size: 16, color: c.textSecondary),
                ],
              ),
            ),
          ),
          if (_alsoOpen) _rows(others),
        ],
        if (t.daily && t.week.isNotEmpty) ...[const SizedBox(height: 8), _week(mine)],
        if (t.repeating && !t.daily && t.weekOf != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'This week: ${t.weekDone} of ${t.weekOf} done',
              style: PNTypography.caption1.copyWith(color: c.textSecondary),
            ),
          ),
        if (t.list.isNotEmpty) ...[const ObLabel('Checklist'), _checklist()],
        if (widget.only == null) _actions(),
      ],
    );
  }

  Widget _head(String title, String sub, VoidCallback onBack) {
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
              Text(sub, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reviewView() {
    final c = context.pn.colors;
    final t = _t;
    final k = _f.kid(_kid!)!;
    final failed = t.failed.contains(k.id);
    return Column(
      key: const ValueKey('review'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head('Review', t.name, () => _go(_View.task, back: true)),
        const SizedBox(height: 16),
        Row(
          children: [
            KidAvatar(k, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(k.name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 16)),
                  Text(
                    'Finished ${t.finished[k.id] ?? 'today'}',
                    style: PNTypography.caption1.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (failed) ...[
          const SizedBox(height: 12),
          FlowWarning('We tried to pay ${k.name} automatically, but your balance was too low.'),
        ],
        if (t.list.isNotEmpty) ...[ObLabel('${k.name} ticked'), _checklist(ticked: true)],
        if (t.photos) ...[
          ObLabel('Photos from ${k.name}'),
          Row(
            children: [
              for (final g in const [
                [Color(0xFFB9A7FF), Color(0xFF6C5BB8)],
                [Color(0xFF9EE6C4), Color(0xFF4F8F72)],
              ]) ...[
                Container(
                  width: 86,
                  height: 86,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: g),
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ],
        const SizedBox(height: 22),
        PNButton(
          label: t.starsOnly ? 'Approve · ${t.stars}★' : 'Approve and pay ${tk(t.amount)}',
          expand: true,
          onPressed: _approve,
        ),
        if (!t.starsOnly && t.stars > 0) ...[
          const SizedBox(height: 8),
          Text(
            'Plus ${t.stars}★ for ${k.name}',
            textAlign: TextAlign.center,
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
        ],
        if (!failed) ...[
          const SizedBox(height: 6),
          Center(
            child: PNTextButton(label: 'Ask ${k.name} to redo it', onTap: () => _go(_View.redo)),
          ),
        ],
      ],
    );
  }

  Widget _redoView() {
    final c = context.pn.colors;
    final k = _f.kid(_kid!)!;
    return Column(
      key: const ValueKey('redo'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head('Ask to redo', _t.name, () => _go(_View.review, back: true)),
        const SizedBox(height: 16),
        Text(
          'It goes back to ${k.possessive} list. Add a note if you like.',
          style: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 14),
        ),
        const SizedBox(height: 12),
        FamGlass(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: TextField(
            key: const ValueKey('redo-note'),
            controller: _note,
            maxLines: 3,
            minLines: 2,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            style: PNTypography.body.copyWith(color: c.textPrimary),
            decoration: InputDecoration(
              border: InputBorder.none,
              counterText: '',
              hintText: 'e.g. Socks are still in the basket',
              hintStyle: PNTypography.body.copyWith(color: c.textSecondary),
            ),
          ),
        ),
        const SizedBox(height: 18),
        PNButton(label: 'Send back to ${k.name}', expand: true, onPressed: _sendBack),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final child = switch (_view) {
      _View.task => _taskView(),
      _View.review => _reviewView(),
      _View.redo => _redoView(),
    };
    final dir = _back ? -1.0 : 1.0;
    // As tall as the content, up to the screen; then it scrolls.
    return Flexible(
      child: ListenableBuilder(
        listenable: _f,
        builder: (context, _) => SingleChildScrollView(
          child: AnimatedSwitcher(
            duration: PNMotion.base,
            transitionBuilder: (w, a) {
              final incoming = w.key == child.key;
              return FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(
                    begin: Offset(.12 * dir * (incoming ? 1 : -1), 0),
                    end: Offset.zero,
                  ).animate(CurvedAnimation(parent: a, curve: PNMotion.press)),
                  child: w,
                ),
              );
            },
            layoutBuilder: (current, previous) =>
                Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
            child: child,
          ),
        ),
      ),
    );
  }
}

const _markLabel = {
  DayMark.done: 'done',
  DayMark.review: 'to review',
  DayMark.missed: 'missed',
  DayMark.todo: 'to do',
  DayMark.future: 'still to come',
  DayMark.off: 'before it started',
};

String _list(List<String> names) =>
    names.length <= 1 ? names.join() : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';

/// A sheet's top: a chip naming it and a close button.
class SheetTop extends StatelessWidget {
  const SheetTop(this.chip, {super.key});
  final String chip;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: Colors.white.withValues(alpha: .1),
            border: Border.all(color: Colors.white.withValues(alpha: .18)),
          ),
          child: Text(chip, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
        ),
        const Spacer(),
        GlassCircleButton(icon: PNGlyph.close, label: 'Close', size: 36, onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}

/// Task history: one row per child per round, by day. From a child's
/// profile, only them.
Future<void> openTaskHistory(BuildContext context, FamilyState f, {String? only}) => showFamSheet<void>(
  context,
  tall: true,
  builder: (ctx) {
    final c = ctx.pn.colors;
    final kid = only == null ? null : f.kid(only);
    final kinds = {for (final t in f.tasks) t.name: t.kind, for (final p in taskPresets) p.name: p.kind};
    final days = [
      for (final d in f.history)
        if (d.rows.where((r) => (only == null || r.kid == only) && f.kid(r.kid) != null).toList() case final rows
            when rows.isNotEmpty)
          (day: d.day, rows: rows),
    ];
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTop(kid == null ? 'Task history' : '${kid.possessive} task history'),
          const SizedBox(height: 12),
          if (days.isEmpty)
            EmptyCard(
              glyph: PNGlyph.clock,
              title: 'No task history yet',
              line: kid == null
                  ? 'Finished, missed and redone tasks show up here.'
                  : 'Tasks ${kid.name} finishes, misses or redoes show up here.',
            )
          else
            Text(
              'Each time a child finishes a task, it’s recorded here with what they got.',
              style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
            ),
          for (final (day: day, rows: rows) in days) ...[
            ObLabel(day),
            FamGlass(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (final (i, r) in rows.indexed) ...[
                    if (i > 0) Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                      child: Row(
                        children: [
                          KindTile(kinds[r.task] ?? TaskKind.custom, size: 36),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.task,
                                  style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14.5),
                                ),
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(text: '${only == null ? '${f.kid(r.kid)!.name} · ' : ''}${r.time} · '),
                                      TextSpan(
                                        text: _outcome(r),
                                        style: TextStyle(
                                          color: const {'Missed', 'Redo asked'}.contains(r.outcome)
                                              ? c.textSecondary
                                              : c.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            rewardText(r.amount, r.stars),
                            style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
        ],
      ),
    );
  },
);

/// A history row's outcome; stars-only rounds are rewarded, not paid.
String _outcome(HistoryRow r) => switch (r.outcome) {
  'Missed' => 'Missed · no reward',
  'Paid' when r.amount == 0 && r.stars > 0 => 'Rewarded',
  'Paid automatically' when r.amount == 0 && r.stars > 0 => 'Rewarded automatically',
  _ => r.outcome,
};
