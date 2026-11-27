import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../onboarding/onboarding_ui.dart';
import '../services/services_ui.dart' show PickQuestion;
import '../transfer/flow_ui.dart';
import '../transfer/transfer_keypad.dart';
import 'circle_data.dart';
import 'circle_sheets.dart';
import 'circle_ui.dart';
import '../../brand/brand_config.dart';

/// New Request, one question at a time: what kind, who will pay, how it's
/// split (two or more), the amount, what it's for, then the summary.
/// Answers pin above with a pencil. [kind]: started from "Make your first
/// request", at "Who will pay?".
Future<void> openNewRequest(BuildContext context, CircleBook book, {CircleKind? kind}) => Navigator.of(context).push(
  CupertinoPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => ObPage(child: NewRequestPage(book: book, kind: kind)),
  ),
);

enum _Step { kind, who, split, amount, why, review }

class NewRequestPage extends StatefulWidget {
  const NewRequestPage({super.key, required this.book, this.kind});
  final CircleBook book;
  final CircleKind? kind;

  @override
  State<NewRequestPage> createState() => _NewRequestPageState();
}

class _NewRequestPageState extends State<NewRequestPage> {
  CircleBook get _book => widget.book;

  late CircleKind? _kind = widget.kind;

  /// Ticked on "Who will pay?", and who was confirmed.
  final List<String> _sel = [];
  List<String> _who = [];

  /// Two or more: split equally (true) or entered for each (false).
  bool? _equal;
  int _total = 0;
  final Map<String, int> _each = {};
  bool _amountDone = false;

  /// Enter Manually: whose amount the keypad is typing. Starts on the first
  /// person still at ৳0.
  String? _active;
  String get _typing {
    if (_active != null && _who.contains(_active)) return _active!;
    return _who.firstWhere((id) => (_each[id] ?? 0) == 0, orElse: () => _who.first);
  }

  void _key(String k) {
    HapticFeedback.selectionClick();
    final id = _typing;
    setState(() {
      _active = id;
      var d = (_each[id] ?? 0) == 0 ? '' : '${_each[id]}';
      if (k == '⌫') {
        if (d.isNotEmpty) d = d.substring(0, d.length - 1);
      } else if (d.length < 7) {
        d = (d + k).replaceFirst(RegExp(r'^0+'), '');
      }
      _each[id] = int.tryParse(d) ?? 0;
    });
  }
  String? _why;

  late _Step _step = _next();

  /// The pin that just landed (fades in and settles).
  _Step? _landed;

  _Step _next() {
    if (_kind == null) return _Step.kind;
    if (_who.isEmpty) return _Step.who;
    if (_who.length > 1 && _equal == null) return _Step.split;
    if (!_amountDone) return _Step.amount;
    if (_why == null) return _Step.why;
    return _Step.review;
  }

  void _answer(_Step landed, VoidCallback change) => setState(() {
    change();
    _landed = landed;
    _step = _next();
  });

  void _edit(_Step s) => setState(() {
    _landed = null;
    _step = s;
    if (s == _Step.who) {
      _sel
        ..clear()
        ..addAll(_who);
    }
    if (s == _Step.amount) _amountDone = false;
  });

  int get _sum => _equal == false ? _who.fold(0, (s, id) => s + (_each[id] ?? 0)) : _total;

  List<(String, int)> get _shares {
    if (_equal == false) return [for (final id in _who) (id, _each[id] ?? 0)];
    final split = equalSplit(_total, _who.length);
    return [for (final (i, id) in _who.indexed) (id, split[i])];
  }

  String _first(String id) => _book.person(id).firstName;

  /// "৳1,500 each", or "৳334 or ৳333 each" when it doesn't divide evenly.
  String _eachLine(int total) {
    final split = equalSplit(total, _who.length);
    return split.first == split.last
        ? '${circleTaka(split.first)} each'
        : '${circleTaka(split.first)} or ${circleTaka(split.last)} each';
  }

  Future<void> _connect() async {
    final before = {for (final p in _book.people) p.id};
    final p = await connectSomeone(context, _book);
    if (p == null || !mounted) return;
    setState(() {
      if (!_sel.contains(p.id)) _sel.add(p.id);
    });
    showPNToast(
      context,
      before.contains(p.id)
          ? 'Already connected with ${p.firstName}, and ticked'
          : 'Connected with ${p.firstName} and ticked',
    );
  }

  void _send() {
    final kind = _kind!;
    final shares = _shares;
    _book.send(kind: kind, shares: shares, why: _why ?? '');
    final now = _book.now;
    Navigator.of(context).pushReplacement(
      CupertinoPageRoute<void>(
        builder: (_) => ObPage(
          child: CircleMoment(
            title: 'Request',
            accent: ' sent',
            text: shares.length > 1 ? 'Everyone can see it now.' : '${_first(shares.single.$1)} can see it now.',
            rows: [
              ('Total Request Amount', circleTaka(_sum)),
              (
                kind == CircleKind.spend ? 'Collecting From' : 'Requesting From',
                '${shares.length} ${shares.length > 1 ? 'People' : 'Person'}',
              ),
              for (final (id, a) in shares) (_book.person(id).name, circleTaka(a)),
              ('Credit Account', _book.ownAccount),
              ('Request Type', kind.title),
              ('Reason', _why!.isEmpty ? kind.short : _why!),
              ('Date & Time', circleStamp(now)),
            ],
            sub: {for (var i = 0; i < shares.length; i++) i + 2},
            share: 'Share',
          ),
        ),
      ),
    );
  }

  // ── Pins ──

  List<Widget> _pins() {
    Widget pin(_Step s, PNGlyph g, String label, String value, {String? detail}) => _SoftLanding(
      key: ValueKey(s),
      landed: _landed == s,
      child: PinnedCard(
        label: label,
        leading: pinGlyph(g),
        value: value,
        detail: detail,
        onEdit: () => _edit(s),
      ),
    );
    final step = _step;
    return pinsThen([
      if (_kind != null && step != _Step.kind) pin(_Step.kind, _kind!.glyph, 'Request', _kind!.title),
      if (_who.isNotEmpty && step != _Step.who)
        pin(_Step.who, PNGlyph.users, 'Who will pay', _who.map(_first).join(', ')),
      if (_equal != null && step != _Step.split)
        pin(
          _Step.split,
          _equal! ? PNGlyph.arrowUp : PNGlyph.edit,
          'Split',
          _equal! ? 'Split Equally' : 'Enter Manually',
        ),
      if (_amountDone && step != _Step.amount)
        pin(
          _Step.amount,
          PNGlyph.hash,
          'Total',
          circleTaka(_sum),
          detail: _who.length < 2
              ? null
              : _equal!
              ? _eachLine(_total)
              : _shares.map((s) => '${_first(s.$1)} ${circleTaka(s.$2)}').join(' · '),
        ),
      if (_why != null && step != _Step.why)
        pin(_Step.why, PNGlyph.edit, 'Remarks', _why!.isEmpty ? 'No remarks' : _why!),
    ]);
  }

  // ── Steps ──

  Widget _body() => switch (_step) {
    _Step.kind => PickQuestion<CircleKind>(
      key: const ValueKey(_Step.kind),
      title: 'What kind of request?',
      items: [for (final k in CircleKind.values) (value: k, title: k.title, line: k.line, tag: null)],
      onPick: (k) => _answer(_Step.kind, () => _kind = k),
    ),
    _Step.who => Column(
      key: const ValueKey(_Step.who),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FlowQuestion(title: 'Who will pay?', subtitle: 'Pick one or more of your people.'),
        const SizedBox(height: 14),
        SpringIn(child: _WhoList(book: _book, selected: _sel, onToggle: _toggle, onConnect: _connect)),
      ],
    ),
    _Step.split => Column(
      key: const ValueKey(_Step.split),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FlowQuestion(title: 'How should it be split?', subtitle: 'Between ${_who.length} people.'),
        const SizedBox(height: 14),
        const InfoLines([
          (PNGlyph.arrowUp, 'Split Equally: you enter the total; everyone pays the same.'),
          (PNGlyph.edit, 'Enter Manually: you enter what each person pays; the total adds itself up.'),
        ]),
      ],
    ),
    _Step.amount when _equal == false => Column(
      key: const ValueKey('each'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FlowQuestion(title: 'How much for each person?', subtitle: 'Tap a person, then type their share.'),
        const SizedBox(height: 14),
        SpringIn(
          child: _EachList(
            book: _book,
            who: _who,
            each: _each,
            active: _typing,
            onPick: (id) => setState(() => _active = id),
          ),
        ),
      ],
    ),
    _Step.amount => FlowQuestion(
      key: const ValueKey(_Step.amount),
      title: _who.length > 1 ? 'How much in total?' : 'How much from ${_first(_who.single)}?',
      subtitle: _who.length > 1 ? 'We’ll split it equally.' : null,
    ),
    _Step.why => const FlowQuestion(
      key: ValueKey(_Step.why),
      title: 'What’s it for?',
      subtitle: 'They’ll see this with the request.',
    ),
    _Step.review => Column(
      key: const ValueKey(_Step.review),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FlowQuestion(title: 'Request summary'),
        const SizedBox(height: 14),
        ReadOut([
          ('Total', circleTaka(_sum)),
          for (final (id, a) in _shares) (_book.person(id).name, circleTaka(a)),
          ('Into', _book.ownAccount),
        ]),
        const SizedBox(height: 14),
        InfoLines([(PNGlyph.info, _kind!.summaryNote)]),
      ],
    ),
  };

  void _toggle(String id) {
    HapticFeedback.selectionClick();
    setState(() => _sel.contains(id) ? _sel.remove(id) : _sel.add(id));
  }

  Widget? _dock() {
    final c = context.pn.colors;
    switch (_step) {
      case _Step.kind:
        return null;
      case _Step.who:
        return ObDock(
          primary: _sel.isEmpty ? 'Continue' : 'Continue with ${_sel.length}',
          onPrimary: _sel.isEmpty
              ? null
              : () => _answer(_Step.who, () {
                  _who = List.of(_sel);
                  if (_who.length < 2) _equal = null;
                  _amountDone = false;
                }),
        );
      case _Step.split:
        return ObDock(
          primary: 'Split Equally',
          onPrimary: () => _answer(_Step.split, () => _equal = true),
          secondary: 'Enter Manually',
          onSecondary: () => _answer(_Step.split, () => _equal = false),
        );
      case _Step.amount when _equal == false:
        final typing = _book.person(_typing);
        final ready = _who.every((id) => (_each[id] ?? 0) > 0);
        return FlowPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Only who the keypad types for, and the total: never another name.
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 2, 6, 10),
                child: Row(
                  children: [
                    CircleFace(typing, size: 22),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Typing for ${typing.firstName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
                      ),
                    ),
                    Text('Total ', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                    Text(circleTaka(_sum), style: PNTypography.title.copyWith(color: c.textPrimary)),
                  ],
                ),
              ),
              TransferKeypad(onKey: _key),
              const SizedBox(height: 10),
              PNButton(
                label: 'Continue',
                expand: true,
                onPressed: ready ? () => _answer(_Step.amount, () => _amountDone = true) : null,
              ),
            ],
          ),
        );
      case _Step.amount:
        return FlowPanel(
          child: AmountEntry(
            key: ValueKey(('amount', _who.length)),
            balance: 0,
            quick: const [],
            initial: _total > 0 ? _total : null,
            line: (v) => (text: _who.length > 1 && v > 0 ? _eachLine(v) : ' ', warn: false),
            onContinue: (v) => _answer(_Step.amount, () {
              _total = v;
              _amountDone = true;
            }),
          ),
        );
      case _Step.why:
        return Padding(
          padding: EdgeInsets.fromLTRB(
            PNSpace.edge,
            8,
            PNSpace.edge,
            MediaQuery.viewInsetsOf(context).bottom > 0 ? 12 : MediaQuery.paddingOf(context).bottom + 12,
          ),
          child: NotePanel(
            suggestions: _kind!.suggestions,
            skip: false,
            hint: 'e.g. ${_kind!.suggestions.first}',
            done: 'Continue',
            onDone: (v) => _answer(_Step.why, () => _why = v.trim()),
          ),
        );
      case _Step.review:
        return ObDock(primary: 'Send Request to Members', onPrimary: _send);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FlowHeader(title: 'New', accent: ' Request', onClose: () => Navigator.of(context).maybePop()),
      Expanded(
        child: ObConversation(
          stepKey: _step,
          dock: _dock(),
          children: [..._pins(), _body()],
        ),
      ),
    ],
  );
}

/// Everyone you're connected with, with a tick box, then "Connect someone new".
class _WhoList extends StatelessWidget {
  const _WhoList({required this.book, required this.selected, required this.onToggle, required this.onConnect});
  final CircleBook book;
  final List<String> selected;
  final ValueChanged<String> onToggle;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final divider = Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1));
    Widget row({required Widget leading, required String title, required String line, Widget? trailing}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
    return CircleGlass(
      child: Column(
        children: [
          for (final p in book.people) ...[
            PNPressable(
              onTap: () => onToggle(p.id),
              scale: .99,
              semanticLabel: '${p.name}${selected.contains(p.id) ? ', ticked' : ''}',
              child: row(
                leading: CircleFace(p, size: 34),
                title: p.name,
                line: '${Brand.app} •• ${p.last4}',
                trailing: TickBox(on: selected.contains(p.id)),
              ),
            ),
            divider,
          ],
          PNPressable(
            onTap: onConnect,
            scale: .99,
            semanticLabel: 'Connect someone new',
            child: row(
              leading: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .14)),
                child: Center(child: PNIcon(PNGlyph.scan, size: 16, color: c.textPrimary)),
              ),
              title: 'Connect someone new',
              line: 'Scan their ${Brand.app} QR code',
            ),
          ),
        ],
      ),
    );
  }
}

/// "How much for each person?": a row per person. Tap one to type its share
/// on the keypad below; the one being typed is highlighted.
class _EachList extends StatelessWidget {
  const _EachList({
    required this.book,
    required this.who,
    required this.each,
    required this.active,
    required this.onPick,
  });
  final CircleBook book;
  final List<String> who;
  final Map<String, int> each;
  final String active;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return CircleGlass(
      child: Column(
        children: [
          for (final (i, id) in who.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
            _row(context, id, i),
          ],
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String id, int i) {
    final c = context.pn.colors;
    final p = book.person(id);
    final v = each[id] ?? 0;
    final on = id == active;
    final first = i == 0, last = i == who.length - 1;
    return PNPressable(
      onTap: () => onPick(id),
      scale: .99,
      semanticLabel: '${p.name}, ${v == 0 ? 'no amount yet' : circleTaka(v)}${on ? ', typing' : ''}',
      child: AnimatedContainer(
        duration: PNMotion.base,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: on ? c.textPrimary.withValues(alpha: .1) : Colors.transparent,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(first ? 20 : 0),
            bottom: Radius.circular(last ? 20 : 0),
          ),
        ),
        child: Row(
          children: [
            CircleFace(p, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: on ? c.textPrimary.withValues(alpha: .7) : c.textPrimary.withValues(alpha: .18),
                  width: on ? 1.5 : 1,
                ),
              ),
              child: Text(
                v == 0 ? 'Add amount' : circleTaka(v),
                style: v == 0
                    ? PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13.5)
                    : PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A new answer card fades in and settles from a touch larger. No coloured
/// block behind it (the shared LandingPin flashes a solid violet one).
class _SoftLanding extends StatelessWidget {
  const _SoftLanding({super.key, required this.landed, required this.child});
  final bool landed;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: landed ? 0 : 1, end: 1),
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeOutCubic,
    builder: (_, t, child) => Opacity(
      opacity: t,
      child: Transform.scale(scale: 1.02 - .02 * t, child: child),
    ),
    child: child,
  );
}
