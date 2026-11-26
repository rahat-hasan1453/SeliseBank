import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../transfer/flow_ui.dart';
import '../transfer/transfer_keypad.dart' show SlideToSend;
import 'feedback_data.dart';
import 'submission_screen.dart';

/// Opens Feedback & Support over Home: the hub, or (with [start]) straight
/// at that kind's first question. [category] (and for a complaint [sub])
/// answer the first questions already: the widget's after-a-flow card.
Future<void> openFeedback(
  BuildContext context, {
  required FeedbackBook book,
  SubmissionKind? start,
  String? category,
  String? sub,
}) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    transitionDuration: PNMotion.sheetIn,
    reverseTransitionDuration: PNMotion.base,
    pageBuilder: (_, a, _) => SlideTransition(
      position: Tween(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
      child: FeedbackScreen(book: book, start: start, category: category, sub: sub),
    ),
  ),
);

/// A submission's detail, pushed sideways (from the hub or the widget).
Future<void> openSubmission(BuildContext context, Submission s) =>
    Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => SubmissionScreen(submission: s)));

/// Copies [id] and says so.
void copyId(BuildContext context, String id) {
  Clipboard.setData(ClipboardData(text: id));
  HapticFeedback.selectionClick();
  showPNToast(context, 'Copied');
}

/// Mock photo library for "Choose from photos" (one of each outcome).
const mockPhotos = <Attachment>[
  (name: 'IMG_2041.HEIC', mb: 2.4),
  (name: 'IMG_1988.PNG', mb: 7.8),
  (name: 'Receipt.pdf', mb: .3),
];

/// The latest screenshot, offered first.
const latestScreenshot = (name: 'Screenshot.png', mb: 1.2);

/// Feedback & Support. The hub (Share feedback, Raise a complaint, and your
/// submissions by kind), then one question at a time in the app's flow
/// style. Feedback: category, describe, an optional image, review, Slide to
/// submit. A complaint adds the sub-category and the reason after the
/// category. Answers pin as glass cards; tap one to change it. Submit only:
/// there's no thread, and the detail is read only.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key, required this.book, this.start, this.category, this.sub});

  final FeedbackBook book;
  final SubmissionKind? start;
  final String? category;
  final String? sub;

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

enum _Step { hub, category, sub, reason, describe, attach, review, done }

class _FeedbackScreenState extends State<FeedbackScreen> {
  late SubmissionKind? _kind = widget.start;
  late String? _category = widget.category;
  late String? _sub = widget.sub;
  String? _reason;
  String? _text;
  bool _attachDecided = false;
  Attachment? _attachment;
  Submission? _sent;
  String? _error;
  String? _attachError;
  var _tab = SubmissionKind.complaint;
  final _field = TextEditingController();

  FeedbackBook get _book => widget.book;
  bool get _complaint => _kind == SubmissionKind.complaint;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  _Step get _step {
    if (_sent != null) return _Step.done;
    if (_kind == null) return _Step.hub;
    if (_category == null) return _Step.category;
    if (_complaint && _sub == null) return _Step.sub;
    if (_complaint && _reason == null) return _Step.reason;
    if (_text == null) return _Step.describe;
    if (!_attachDecided) return _Step.attach;
    return _Step.review;
  }

  void _set(VoidCallback f) => setState(f);

  void _pick(SubmissionKind k) => _set(() {
    _kind = k;
    _category = null;
    _sub = null;
    _reason = null;
    _text = null;
    _attachDecided = false;
    _attachment = null;
    _attachError = null;
    _field.clear();
    _error = null;
  });

  void _describe() {
    final v = _field.text.trim();
    if (v.length < describeMin) return _set(() => _error = 'Add a few words so we can help');
    _set(() {
      _text = v;
      _error = null;
    });
  }

  void _attach(Attachment a) {
    final e = attachmentError(a);
    _set(() {
      _attachError = e;
      if (e == null) {
        _attachment = a;
        _attachDecided = true;
      }
    });
  }

  Future<void> _choosePhoto() async {
    final a = await showGlassSheet<Attachment>(
      context,
      builder: (ctx) {
        final c = ctx.pn.colors;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PNAccentTitle('Choose', ' a photo', large: true),
            const SizedBox(height: 12),
            for (final p in mockPhotos) ...[
              _OptionCard(
                glyph: PNGlyph.image,
                title: p.name,
                line: sizeLine(p.mb),
                onTap: () => Navigator.of(ctx).pop(p),
              ),
              const SizedBox(height: 8),
            ],
            Text('MOCK photo library', style: PNTypography.caption2.copyWith(color: c.textSecondary)),
            const SizedBox(height: 8),
          ],
        );
      },
    );
    if (a != null && mounted) _attach(a);
  }

  void _submit() {
    HapticFeedback.heavyImpact();
    final s = _book.submit(
      kind: _kind!,
      category: _category!,
      sub: _sub,
      reason: _reason,
      text: _text!,
      attachment: _attachment,
    );
    _set(() => _sent = s);
  }

  void _home() => _set(() {
    _tab = _sent?.kind ?? _tab;
    _sent = null;
    _kind = null;
  });

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Scaffold(
      backgroundColor: c.canvas,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
          SafeArea(
            bottom: false,
            child: ListenableBuilder(
              listenable: _book,
              builder: (context, _) {
                final step = _step;
                final panel = _panel(context, step);
                return Column(
                  children: [
                    FlowHeader(
                      title: 'Feedback',
                      accent: ' & Support',
                      onClose: () => Navigator.of(context).maybePop(),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        key: ValueKey('scroll-$step'),
                        padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
                        child: step == _Step.hub
                            ? _hub(context)
                            : step == _Step.done
                            ? _done(context)
                            : _conversation(context, step),
                      ),
                    ),
                    if (panel != null) FlowPanel(child: panel),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ── Hub ──

  Widget _hub(BuildContext context) {
    final c = context.pn.colors;
    final list = _book.of(_tab);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FlowQuestion(title: 'How can we help?'),
        const SizedBox(height: 16),
        for (final k in const [SubmissionKind.feedback, SubmissionKind.complaint]) ...[
          _HubRow(
            glyph: k == SubmissionKind.feedback ? PNGlyph.messageSquare : PNGlyph.alertCircle,
            title: k.action,
            line: k.line,
            onTap: () => _pick(k),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 14),
        Text('Your submissions', style: PNTypography.title.copyWith(color: c.textPrimary)),
        const SizedBox(height: 10),
        PNSegmented<SubmissionKind>(
          value: _tab,
          onChanged: (k) => _set(() => _tab = k),
          items: const [
            (value: SubmissionKind.complaint, label: 'Complaints', icon: null),
            (value: SubmissionKind.feedback, label: 'Feedback', icon: null),
          ],
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 36),
            child: Column(
              children: [
                PNIcon(PNGlyph.fileText, size: 28, color: c.textSecondary),
                const SizedBox(height: 10),
                Text(
                  _tab == SubmissionKind.complaint ? 'No complaints yet' : 'No feedback yet',
                  style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  'What you submit shows here.',
                  style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                ),
              ],
            ),
          )
        else
          for (final s in list) ...[
            SubmissionCard(submission: s, onTap: () => openSubmission(context, s)),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  // ── The conversation ──

  /// The answers so far. On the review only the kind: the review card
  /// lists the rest.
  List<Widget> _pinned(_Step step) {
    final k = _kind!;
    if (step == _Step.review) step = _Step.category;
    return [
      PinnedCard(
        key: const ValueKey('kind'),
        label: 'You’re sending',
        leading: GlyphAvatar(k == SubmissionKind.feedback ? PNGlyph.messageSquare : PNGlyph.alertCircle),
        value: k.action,
        onEdit: () => _set(() => _kind = null),
      ),
      if (_category != null && step.index > _Step.category.index)
        PinnedCard(
          key: const ValueKey('category'),
          label: 'Category',
          leading: const GlyphAvatar(PNGlyph.hash),
          value: _category!,
          onEdit: () => _set(() {
            _category = null;
            _sub = null;
            _reason = null;
          }),
        ),
      if (_sub != null && step.index > _Step.sub.index)
        PinnedCard(
          key: const ValueKey('sub'),
          label: 'Which one',
          leading: const GlyphAvatar(PNGlyph.layers),
          value: _sub!,
          onEdit: () => _set(() {
            _sub = null;
            _reason = null;
          }),
        ),
      if (_reason != null && step.index > _Step.reason.index)
        PinnedCard(
          key: const ValueKey('reason'),
          label: 'What went wrong',
          leading: const GlyphAvatar(PNGlyph.helpCircle),
          value: _reason!,
          onEdit: () => _set(() => _reason = null),
        ),
      if (_text != null && step.index > _Step.describe.index)
        PinnedCard(
          key: const ValueKey('text'),
          label: 'What you told us',
          leading: const GlyphAvatar(PNGlyph.edit),
          value: _text!,
          wrap: true,
          onEdit: () => _set(() {
            _field.text = _text!;
            _text = null;
          }),
        ),
      if (_attachDecided && step.index > _Step.attach.index && _attachment != null)
        PinnedCard(
          key: const ValueKey('attach'),
          label: 'Attached',
          leading: const GlyphAvatar(PNGlyph.image),
          value: _attachment!.name,
          detail: sizeLine(_attachment!.mb),
          onEdit: () => _set(() {
            _attachDecided = false;
            _attachment = null;
          }),
        ),
    ];
  }

  Widget _conversation(BuildContext context, _Step step) {
    final k = _kind!;
    final (q, sub) = switch (step) {
      _Step.category => ('What is it about?', null),
      _Step.sub => ('Which one?', null),
      _Step.reason => ('What went wrong?', 'Pick the closest reason.'),
      _Step.describe => (k.describeQuestion, 'One or two lines is enough.'),
      _Step.attach => ('Add a screenshot?', 'It helps us see what you saw. Optional.'),
      _ => ('Ready to submit', null),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final card in _pinned(step)) Padding(padding: const EdgeInsets.only(bottom: 8), child: card),
        const SizedBox(height: 14),
        FlowQuestion(key: ValueKey(step), title: q, subtitle: sub),
        const SizedBox(height: 16),
        switch (step) {
          _Step.category => _choices([for (final o in k.categories) (o, () => _set(() => _category = o))]),
          _Step.sub => _choices([for (final o in complaintTree[_category]!.keys) (o, () => _set(() => _sub = o))]),
          _Step.reason => _choices([
            for (final o in complaintTree[_category]![_sub]!) (o, () => _set(() => _reason = o)),
          ]),
          _Step.attach => _attachStep(context),
          _Step.review => _review(context),
          _ => const SizedBox(),
        },
      ],
    );
  }

  /// A choice list: one glass row per option.
  Widget _choices(List<(String, VoidCallback)> options) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (l, f) in options) ...[_ChoiceRow(label: l, onTap: f), const SizedBox(height: 8)],
    ],
  );

  Widget _attachStep(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _OptionCard(
        glyph: PNGlyph.image,
        title: 'Your latest screenshot',
        line: 'Taken 2 min ago · ${sizeLine(latestScreenshot.mb)}',
        trailing: 'Add',
        onTap: () => _attach(latestScreenshot),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FlowChip(label: 'Choose from photos', icon: PNGlyph.image, onTap: _choosePhoto),
          FlowChip(
            label: 'Skip',
            onTap: () => _set(() {
              _attachDecided = true;
              _attachError = null;
            }),
          ),
        ],
      ),
      if (_attachError != null) ...[const SizedBox(height: 10), FlowWarning(_attachError!)],
    ],
  );

  Widget _review(BuildContext context) {
    final c = context.pn.colors;
    final muted = PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13);
    Widget line(String k, String v, VoidCallback onEdit, {String? trailing}) => PNPressable(
      onTap: onEdit,
      scale: .98,
      semanticLabel: '$k: $v, Change',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(k, style: muted)),
                      if (trailing != null)
                        Text(trailing, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(v, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            PNIcon(PNGlyph.edit, size: 15, color: c.textSecondary),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FeedbackGlass(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              line(
                'Category',
                _sub == null ? _category! : '$_category · $_sub',
                () => _set(() {
                  _category = null;
                  _sub = null;
                  _reason = null;
                }),
              ),
              if (_reason != null) line('Reason', _reason!, () => _set(() => _reason = null)),
              line(
                'What you told us',
                _text!,
                () => _set(() {
                  _field.text = _text!;
                  _text = null;
                }),
                trailing: '${_text!.length} / $describeMax',
              ),
              line(
                'Attached',
                _attachment == null ? 'Nothing' : '${_attachment!.name} · ${sizeLine(_attachment!.mb)}',
                () => _set(() {
                  _attachDecided = false;
                  _attachment = null;
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'You’ll get a ${_kind!.label.toLowerCase()} ID to track it. You can’t edit it after submitting.',
          style: muted,
        ),
      ],
    );
  }

  Widget? _panel(BuildContext context, _Step step) {
    final c = context.pn.colors;
    switch (step) {
      case _Step.describe:
        final n = _field.text.length;
        return Column(
          key: const ValueKey('describe'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                PNIcon(PNGlyph.lock, size: 13, color: c.textSecondary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Never share your PIN, OTP or password.',
                    style: PNTypography.caption2.copyWith(color: c.textSecondary),
                  ),
                ),
                Text('$n / $describeMax', style: PNTypography.caption2.copyWith(color: c.textSecondary)),
              ],
            ),
            const SizedBox(height: 8),
            FeedbackField(
              controller: _field,
              hint: 'Type here',
              maxLength: describeMax,
              onSend: _describe,
              onChanged: (_) => _set(() => _error = null),
            ),
            if (_error != null) ...[const SizedBox(height: 8), FlowWarning(_error!)],
          ],
        );
      case _Step.review:
        return SlideToSend(key: const ValueKey('submit'), label: 'Slide to submit', onComplete: _submit);
      case _Step.done:
        return Column(
          key: const ValueKey('done'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PNButton(
              label: 'View submission',
              expand: true,
              onPressed: () {
                // Back from the detail lands on the hub, on its tab.
                final s = _sent!;
                _home();
                openSubmission(context, s);
              },
            ),
            const SizedBox(height: 8),
            PNButton.ghost(label: 'Done', expand: true, onPressed: _home),
          ],
        );
      default:
        return null;
    }
  }

  // ── Submitted ──

  Widget _done(BuildContext context) {
    final c = context.pn.colors;
    final s = _sent!;
    final complaint = s.kind == SubmissionKind.complaint;
    return Column(
      children: [
        const SizedBox(height: 40),
        Container(
          width: 64,
          height: 64,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFB9E894)),
          child: const Center(child: PNIcon(PNGlyph.check, size: 32, color: PNPalette.ink, stroke: 3)),
        ),
        const SizedBox(height: 16),
        Text(
          complaint ? 'Complaint received' : 'Thanks, we got it',
          style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 24),
        ),
        const SizedBox(height: 8),
        IdLine(label: '${s.kind.label} ID', id: s.id, center: true),
      ],
    );
  }
}

/// "Complaint ID CM… ⧉": the ID, and a copy glyph that copies it.
class IdLine extends StatelessWidget {
  const IdLine({super.key, required this.id, this.label, this.center = false, this.style});
  final String id;
  final String? label;
  final bool center;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Row(
      mainAxisSize: center ? MainAxisSize.min : MainAxisSize.max,
      children: [
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                if (label != null)
                  TextSpan(
                    text: '$label ',
                    style: TextStyle(color: c.textSecondary),
                  ),
                TextSpan(text: id),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style ?? PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 14),
          ),
        ),
        PNPressable(
          onTap: () => copyId(context, id),
          scale: .9,
          semanticLabel: 'Copy $id',
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: PNIcon(PNGlyph.copy, size: 15, color: c.textSecondary),
          ),
        ),
      ],
    );
  }
}

/// The clear glass of Feedback's cards.
class FeedbackGlass extends StatelessWidget {
  const FeedbackGlass({super.key, required this.child, this.padding = const EdgeInsets.all(14)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white.withValues(alpha: dark ? .11 : .55),
        border: Border.all(color: Colors.white.withValues(alpha: dark ? .22 : .7)),
      ),
      child: child,
    );
  }
}

class _GlyphCell extends StatelessWidget {
  const _GlyphCell(this.glyph);
  final PNGlyph glyph;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), color: c.textPrimary.withValues(alpha: .1)),
      child: Center(child: PNIcon(glyph, size: 19, color: c.textPrimary)),
    );
  }
}

class _HubRow extends StatelessWidget {
  const _HubRow({required this.glyph, required this.title, required this.line, required this.onTap});
  final PNGlyph glyph;
  final String title;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '$title. $line',
      child: FeedbackGlass(
        child: Row(
          children: [
            _GlyphCell(glyph),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                  Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12)),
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

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: label,
      child: FeedbackGlass(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: Text(label, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
            ),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.glyph, required this.title, required this.line, required this.onTap, this.trailing});
  final PNGlyph glyph;
  final String title;
  final String line;
  final VoidCallback onTap;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '$title, $line',
      child: FeedbackGlass(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            _GlyphCell(glyph),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                  ),
                  Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12)),
                ],
              ),
            ),
            if (trailing != null)
              Text(trailing!, style: PNTypography.caption1Semi.copyWith(color: c.accentWord))
            else
              PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// The bank's status string, as is ("Submitted"), on neutral glass.
class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: c.textPrimary.withValues(alpha: .12)),
      child: Text(
        status,
        style: PNTypography.caption3.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// A submission in the hub: ID (copy) and status, the category, one line of
/// what was said, the kind and the date.
class SubmissionCard extends StatelessWidget {
  const SubmissionCard({super.key, required this.submission, required this.onTap});
  final Submission submission;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final s = submission;
    final muted = PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12);
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '${s.category}, ${s.status}, ${s.kind.label} ${s.id}',
      child: FeedbackGlass(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: IdLine(id: s.id, style: muted),
                ),
                StatusPill(s.status),
              ],
            ),
            Text(
              s.category,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
            ),
            const SizedBox(height: 2),
            Text(
              s.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: Text(s.kind.label, style: muted)),
                Text(submittedLine(s.created), style: muted),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The smart bottom field: multi-line, up to [maxLength], and send.
class FeedbackField extends StatelessWidget {
  const FeedbackField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onSend,
    this.onChanged,
    this.maxLength,
    this.autofocus = false,
  });
  final bool autofocus;
  final TextEditingController controller;
  final String hint;
  final VoidCallback onSend;
  final ValueChanged<String>? onChanged;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(23),
              color: Colors.white.withValues(alpha: c.isDark ? .1 : .6),
              border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .2 : .7)),
            ),
            child: TextField(
              controller: controller,
              autofocus: autofocus,
              minLines: 1,
              maxLines: 5,
              inputFormatters: [if (maxLength != null) LengthLimitingTextInputFormatter(maxLength)],
              textCapitalization: TextCapitalization.sentences,
              onChanged: onChanged,
              style: PNTypography.body.copyWith(color: c.textPrimary),
              decoration: InputDecoration.collapsed(
                hintText: hint,
                hintStyle: PNTypography.body.copyWith(color: c.textSecondary),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        PNPressable(
          onTap: onSend,
          scale: .9,
          semanticLabel: 'Send',
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: c.primaryGradient),
            child: Center(child: PNIcon(PNGlyph.arrowUp, size: 20, color: c.primaryInk, stroke: 2.4)),
          ),
        ),
      ],
    );
  }
}
