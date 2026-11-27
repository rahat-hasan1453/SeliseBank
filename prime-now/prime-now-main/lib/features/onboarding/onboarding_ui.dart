import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../transfer/flow_ui.dart';
import '../transfer/transfer_keypad.dart' show TransferKeypad;
import 'onboarding_data.dart';
import '../../brand/brand_config.dart';

/// Building blocks shared by onboarding's pages. The rules they carry:
/// an expected answer with an exception is a filled button docked at the
/// bottom with the alternative as plain text under it ([ObDock]); answers
/// that are equally valid facts are one list with a radio dot on each row
/// ([ChoiceList]); information to read is icon + text, never boxed
/// ([InfoLines]); "get ready" pages share staggered glass cards ([ReadyCards]).

/// The current step's segment.
const obCurrent = Color(0xFF8FB4FF);

/// How long a tapped choice stays lit before the next question.
const obSettle = Duration(milliseconds: 170);

/// The page frame: the hero glow behind, safe area, then [child].
class ObPage extends StatelessWidget {
  const ObPage({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.pn.colors.canvas,
    resizeToAvoidBottomInset: true,
    body: Stack(
      children: [
        const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground()),
        SafeArea(bottom: false, child: child),
      ],
    ),
  );
}

/// The primary action: the design system's violet CTA (the gradient with
/// its moving sheen), full width.
class ObPrimaryButton extends StatelessWidget {
  const ObPrimaryButton({super.key, required this.label, required this.onTap, this.icon});
  final String label;
  final PNGlyph? icon;

  /// Null: shown at reduced strength and does nothing.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) =>
      PNButton(label: label, onPressed: onTap, icon: icon, size: PNButtonSize.lg, expand: true);
}

/// The expected answer as a filled button at the bottom, the exception as
/// plain text under it.
class ObDock extends StatelessWidget {
  const ObDock({super.key, this.primary, this.onPrimary, this.secondary, this.onSecondary});
  final String? primary;
  final VoidCallback? onPrimary;
  final String? secondary;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (primary != null) ObPrimaryButton(label: primary!, onTap: onPrimary),
        if (secondary != null) PNTextButton(label: secondary!, onTap: onSecondary),
      ],
    ),
  );
}

/// The docked field with its button, and a hint (or what's wrong) under it.
class ObField extends StatefulWidget {
  const ObField({
    super.key,
    required this.hint,
    required this.initial,
    required this.valid,
    required this.onSubmit,
    this.button = 'Continue',
    this.keyboard = TextInputType.text,
    this.formatters = const [],
    this.note,
    this.capitalization = TextCapitalization.none,
    this.onChanged,
    this.autofocus = true,
    this.label,
    this.obscure = false,
  });
  final String hint;

  /// Typed characters show as dots (a card PIN).
  final bool obscure;

  /// A small label inside the field, before what's typed ("Name on card").
  final String? label;
  final String initial;
  final bool Function(String) valid;
  final ValueChanged<String> onSubmit;
  final String button;
  final TextInputType keyboard;
  final List<TextInputFormatter> formatters;

  /// Under the field: a hint for what's typed so far, or null.
  final String? Function(String)? note;
  final TextCapitalization capitalization;
  final ValueChanged<String>? onChanged;

  /// False where the page above needs to be seen first (the card preview).
  final bool autofocus;

  @override
  State<ObField> createState() => ObFieldState();
}

class ObFieldState extends State<ObField> {
  late final text = TextEditingController(text: widget.initial);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    text.addListener(() {
      widget.onChanged?.call(text.text);
      setState(() {});
    });
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Fill it from outside (a tapped suggestion).
  void fill(String v) {
    text.value = TextEditingValue(text: v, selection: TextSelection.collapsed(offset: v.length));
  }

  bool get _ok => widget.valid(text.text);

  void _go() {
    if (_ok) widget.onSubmit(text.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final note = widget.note?.call(text.text);
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 6, 10, keyboard ? 8 : MediaQuery.paddingOf(context).bottom + 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PNNativeGlass(
            height: 56,
            child: Row(
              children: [
                const SizedBox(width: 18),
                if (widget.label != null) ...[
                  Text(widget.label!, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: TextField(
                    key: const ValueKey('ob-field'),
                    controller: text,
                    focusNode: _focus,
                    keyboardType: widget.keyboard,
                    textCapitalization: widget.capitalization,
                    textInputAction: TextInputAction.done,
                    autocorrect: false,
                    enableSuggestions: false,
                    obscureText: widget.obscure,
                    style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17),
                    decoration: InputDecoration.collapsed(
                      hintText: widget.hint,
                      hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 15),
                    ),
                    inputFormatters: widget.formatters,
                    onSubmitted: (_) => _go(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PNButton(label: widget.button, onPressed: _ok ? _go : null, size: PNButtonSize.sm),
                ),
              ],
            ),
          ),
          if (note != null && note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                note,
                textAlign: TextAlign.center,
                style: PNTypography.caption2.copyWith(color: c.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}

/// Six dots over the keypad in a docked glass panel: a line under the dots
/// for what went wrong, or else how many digits are in, and [below] for a
/// text button. [bare]:
/// without the panel, for a sheet that is already glass.
class MpinPad extends StatelessWidget {
  const MpinPad({
    super.key,
    required this.length,
    this.digits = 6,
    required this.onKey,
    this.message,
    this.bad = false,
    this.shakes = 0,
    this.below,
    this.bare = false,
  });
  final bool bare;
  final int length;

  /// How many dots: 6 for an mPIN, 4 for a card PIN.
  final int digits;
  final ValueChanged<String> onKey;
  final String? message;
  final bool bad;
  final int shakes;
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final pad = Column(
      key: key,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 6),
        TweenAnimationBuilder<double>(
          key: ValueKey(('shake', shakes)),
          tween: Tween(begin: shakes == 0 ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 350),
          builder: (_, t, child) {
            // Two quick swings either way, settling at rest.
            final x = t >= 1 ? 0.0 : 8 * (1 - t) * (((t * 8).floor().isEven) ? -1 : 1);
            return Transform.translate(offset: Offset(x, 0), child: child);
          },
          child: Semantics(
            label: '$length of $digits digits entered',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < digits; i++)
                  AnimatedContainer(
                    duration: PNMotion.fast,
                    margin: const EdgeInsets.symmetric(horizontal: 7),
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < length ? c.textPrimary : Colors.transparent,
                      border: Border.all(color: c.textPrimary.withValues(alpha: .6), width: 1.5),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SizedBox(
          height: 30,
          child: Center(
            child: Text(
              message ?? '$length of $digits digits',
              textAlign: TextAlign.center,
              style: PNTypography.caption2.copyWith(color: bad ? c.danger : c.textSecondary),
            ),
          ),
        ),
        TransferKeypad(onKey: onKey, bottomLeft: ''),
        ?below,
      ],
      );
    return bare ? pad : FlowPanel(child: pad);
  }
}

/// The Face ID offer's question and two lines: the same after sign-up and
/// after logging in on a new phone or updating the login.
List<Widget> faceIdOffer({String title = 'Log in with Face ID?'}) => [
  FlowQuestion(
    key: ValueKey(('faceid', title)),
    title: title,
    subtitle: 'Faster than your mPIN, and only your face opens it. You can change this in Settings.',
  ),
  const SizedBox(height: 16),
  const InfoLines([
    (PNGlyph.scanFace, 'Opens the app in a glance'),
    (PNGlyph.lock, 'Your mPIN still works as a backup'),
  ]),
];

/// Digits only, at most [max].
class DigitsFormatter extends TextInputFormatter {
  const DigitsFormatter(this.max);
  final int max;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > max) d = d.substring(0, max);
    return TextEditingValue(text: d, selection: TextSelection.collapsed(offset: d.length));
  }
}

/// "DD MM YYYY" as it's typed.
class DobFormatter extends TextInputFormatter {
  const DobFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > 8) d = d.substring(0, 8);
    final out = d.length > 4
        ? '${d.substring(0, 2)} ${d.substring(2, 4)} ${d.substring(4)}'
        : d.length > 2
        ? '${d.substring(0, 2)} ${d.substring(2)}'
        : d;
    return TextEditingValue(text: out, selection: TextSelection.collapsed(offset: out.length));
  }
}

/// A pinned answer's 38pt glyph.
Widget pinGlyph(PNGlyph g) => GlyphAvatar(g);

/// A choice: what it is, an optional line, and an optional tag ("On record").
typedef Choice<T> = ({T value, String title, String? line, String? tag});

Choice<String> choice(String v, {String? line, String? tag}) => (value: v, title: v, line: line, tag: tag);

/// Equally valid answers as one glass list with a radio dot on each row.
/// A tap fills the dot and commits. [current] shows filled (a recorded answer).
class ChoiceList<T> extends StatefulWidget {
  const ChoiceList({super.key, required this.items, required this.onPick, this.current});
  final List<Choice<T>> items;
  final T? current;
  final ValueChanged<T> onPick;

  @override
  State<ChoiceList<T>> createState() => _ChoiceListState<T>();
}

class _ChoiceListState<T> extends State<ChoiceList<T>> {
  T? _tapped;
  bool _busy = false;

  void _tap(T v) {
    if (_busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _tapped = v;
    });
    Future<void>.delayed(obSettle, () {
      if (!mounted) return;
      setState(() => _busy = false);
      widget.onPick(v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final on = _busy ? _tapped : widget.current;
    return SpringIn(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.white.withValues(alpha: c.isDark ? .11 : .5),
          border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (final (i, it) in widget.items.indexed) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
              PNPressable(
                onTap: () => _tap(it.value),
                scale: .99,
                semanticLabel: [it.title, ?it.line, ?it.tag, if (it.value == on) 'selected'].join(', '),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(it.title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                            if (it.line != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                it.line!,
                                style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (it.tag != null) ...[
                        const SizedBox(width: 8),
                        _Tag(it.tag!),
                      ],
                      const SizedBox(width: 12),
                      _Radio(on: it.value == on),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  const _Radio({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return AnimatedContainer(
      duration: PNMotion.fast,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: on ? c.accentWord : c.textPrimary.withValues(alpha: .45),
          width: on ? 7 : 2,
        ),
      ),
    );
  }
}

/// A small green outlined tag ("On record").
class _Tag extends StatelessWidget {
  const _Tag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final g = context.pn.colors.accentWord;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: g.withValues(alpha: .5)),
      ),
      child: Text(text, style: PNTypography.caption3Semi.copyWith(color: g, fontSize: 10.5)),
    );
  }
}

/// Information to read: a green glyph and a line, never boxed.
class InfoLines extends StatelessWidget {
  const InfoLines(this.items, {super.key});
  final List<(PNGlyph?, String)> items;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return SpringIn(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (g, t) in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: g == null
                          ? Center(
                              child: Container(
                                margin: const EdgeInsets.only(top: 6),
                                width: 5,
                                height: 5,
                                decoration: BoxDecoration(color: c.accentWord, shape: BoxShape.circle),
                              ),
                            )
                          : PNIcon(g, size: 16, color: c.accentWord),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(t, style: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 13.5)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One "get ready" card: a coloured glyph tile, a title and a short line.
typedef Ready = ({PNGlyph glyph, Color color, String title, String line});

/// Staggered glass cards (alternating left and right inset), shared by the
/// account-opening intro, NID prep and face-check prep. [numbered] shows
/// each card's place faintly on the right.
class ReadyCards extends StatelessWidget {
  const ReadyCards(this.items, {super.key, this.numbered = false});
  final List<Ready> items;
  final bool numbered;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return SpringIn(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, r) in items.indexed)
            Padding(
              padding: EdgeInsets.only(bottom: 8, left: i.isOdd ? 18 : 0, right: i.isOdd ? 0 : 14),
              child: PNGlass(
                radius: BorderRadius.circular(22),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(13),
                        color: r.color.withValues(alpha: .3),
                        border: Border.all(color: r.color.withValues(alpha: .7)),
                      ),
                      child: Center(child: PNIcon(r.glyph, size: 19, color: c.textPrimary)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                          Text(r.line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
                        ],
                      ),
                    ),
                    if (numbered)
                      Text(
                        '${i + 1}',
                        style: PNTypography.greeting.copyWith(
                          fontSize: 26,
                          color: c.textPrimary.withValues(alpha: .16),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Six slim segments (done green, current blue) and "Step n of 6 · name".
class StepBar extends StatelessWidget {
  const StepBar({super.key, required this.current, required this.done, this.label = true, this.width, this.titles});
  final int? current;
  final Set<int> done;
  final bool label;
  final double? width;

  /// The steps' names; account opening's six by default.
  final List<String>? titles;

  List<String> get _titles => titles ?? [for (final s in openingSteps) s.title];

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final bar = SizedBox(
      width: width,
      child: Row(
        children: [
          for (var k = 0; k < _titles.length; k++) ...[
            if (k > 0) const SizedBox(width: 5),
            Expanded(
              child: AnimatedContainer(
                duration: PNMotion.base,
                height: 5,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: done.contains(k)
                      ? c.accentWord
                      : k == current
                      ? obCurrent
                      : c.textPrimary.withValues(alpha: .18),
                ),
              ),
            ),
          ],
        ],
      ),
    );
    return Semantics(
      label: current == null
          ? '${done.length} of ${_titles.length} steps complete'
          : 'Step ${current! + 1} of ${_titles.length}, ${_titles[current!]}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 2),
          bar,
          if (label && current != null) ...[
            const SizedBox(height: 6),
            Text(
              'Step ${current! + 1} of ${_titles.length} · ${_titles[current!]}',
              style: PNTypography.caption2.copyWith(color: c.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

/// Label left, value right, in a quiet block: what was read or decided.
class ReadOut extends StatelessWidget {
  const ReadOut(this.rows, {super.key});
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return SpringIn(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Colors.white.withValues(alpha: c.isDark ? .06 : .45),
          border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .1 : .6)),
        ),
        child: Column(
          children: [
            for (final (i, (k, v)) in rows.indexed) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(k, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        v,
                        textAlign: TextAlign.right,
                        style: PNTypography.caption1Semi.copyWith(
                          color: c.textPrimary,
                          fontSize: 13,
                          letterSpacing: 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The green ✓ disc of a finished moment.
class ObCheck extends StatelessWidget {
  const ObCheck({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 64,
    height: 64,
    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFB9E894)),
    child: const Center(child: PNIcon(PNGlyph.check, size: 32, color: PNPalette.ink, stroke: 3)),
  );
}

/// A big two-line title, the second line green ("Welcome to / Prime NOW"),
/// or green then [rest] in white ("Regular / account holder").
class ObBigTitle extends StatelessWidget {
  const ObBigTitle(this.first, this.accent, {super.key, this.rest});
  final String first;
  final String accent;
  final String? rest;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$first\n'),
          TextSpan(
            text: accent,
            style: TextStyle(color: c.accentWord),
          ),
          if (rest != null) TextSpan(text: rest),
        ],
      ),
      textAlign: TextAlign.center,
      style: PNTypography.greeting.copyWith(color: c.textPrimary, fontSize: 32, height: 1.15),
    );
  }
}

/// A moment that stands on its own (you're in, account ready, card on its
/// way): a mark, the big title, a line, anything else, and the docked button.
class ObMoment extends StatelessWidget {
  const ObMoment({
    super.key,
    required this.top,
    required this.title,
    required this.accent,
    this.rest,
    required this.text,
    this.extra,
    this.button,
    this.onButton,
    this.secondary,
    this.onSecondary,
    this.topGap = 110,
    this.gap = 24,
    this.dock,
  });
  final Widget top;
  final String title;
  final String accent;

  /// After [accent], in white.
  final String? rest;
  final String text;
  final Widget? extra;
  /// The dock's primary action; give [button] and [onButton], or a [dock].
  final String? button;
  final VoidCallback? onButton;
  final String? secondary;
  final VoidCallback? onSecondary;
  final double topGap;

  /// Between [top] and the title.
  final double gap;

  /// In place of the [button] / [secondary] dock (the remembered-phone
  /// greeting: log in, Scan & pay, Use mPIN instead).
  final Widget? dock;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(26, topGap, 26, 16),
            child: SpringIn(
              child: Column(
                children: [
                  top,
                  SizedBox(height: gap),
                  ObBigTitle(title, accent, rest: rest),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      style: PNTypography.body.copyWith(color: c.textSecondary, height: 1.5),
                    ),
                  ),
                  if (extra != null) ...[const SizedBox(height: 18), extra!],
                ],
              ),
            ),
          ),
        ),
        dock ?? ObDock(primary: button, onPrimary: onButton, secondary: secondary, onSecondary: onSecondary),
      ],
    );
  }
}

/// The Prime NOW logo; press and hold (~0.6s) restarts the demo.
class ObLogo extends StatelessWidget {
  const ObLogo({super.key, required this.width, this.onHold});

  /// The mark's width; its glow spills outside.
  final double width;
  /// Null: the logo is just the logo (the small one on the mPIN step).
  final VoidCallback? onHold;

  @override
  Widget build(BuildContext context) {
    // The Home logo artwork (111 × 79, glow included) holds a 75 × 43 mark at
    // (18, 15); the box is the mark, [width] wide, and the glow spills out.
    final k = width / 75;
    final mark = SizedBox(
      width: width,
      height: 43 * k,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -18 * k,
            top: -15 * k,
            width: 111 * k,
            height: 79 * k,
            child: IgnorePointer(child: Padding(padding: EdgeInsets.fromLTRB(18 * k, 18 * k, 0, 0), child: Align(alignment: Alignment.topLeft, child: PNLogoMark(width: width)))),
          ),
        ],
      ),
    );
    final hold = onHold;
    if (hold == null) return Semantics(label: '${Brand.app}', child: mark);
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
          () => LongPressGestureRecognizer(duration: const Duration(milliseconds: 600)),
          (r) => r.onLongPress = () {
            HapticFeedback.mediumImpact();
            hold();
          },
        ),
      },
      child: Semantics(label: '${Brand.app}', hint: 'Press and hold to restart the demo', child: mark),
    );
  }
}

/// A scrolling conversation over a docked control. When [stepKey] changes the
/// view glides to the newest question, and keeps it in view while the
/// keyboard rises, until the customer scrolls.
class ObConversation extends StatefulWidget {
  const ObConversation({super.key, required this.stepKey, required this.children, this.dock, this.top});
  final Object stepKey;
  final List<Widget> children;
  final Widget? dock;

  /// Above the scroll (the step bar).
  final Widget? top;

  @override
  State<ObConversation> createState() => _ObConversationState();
}

class _ObConversationState extends State<ObConversation> {
  final _scroll = ScrollController();
  bool _follow = true;

  @override
  void initState() {
    super.initState();
    _glide();
  }

  @override
  void didUpdateWidget(ObConversation old) {
    super.didUpdateWidget(old);
    if (old.stepKey != widget.stepKey) {
      _follow = true;
      _glide();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _glide() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_scroll.hasClients) return;
    _scroll.animateTo(_scroll.position.maxScrollExtent, duration: PNMotion.base, curve: Curves.easeOutCubic);
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (widget.top != null)
        Padding(padding: const EdgeInsets.fromLTRB(PNSpace.edge, 0, PNSpace.edge, 4), child: widget.top),
      Expanded(
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n is UserScrollNotification) _follow = false;
            return false;
          },
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (n) {
              if (_follow && n.metrics.extentAfter > 0) _glide();
              return false;
            },
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 20),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.children),
            ),
          ),
        ),
      ),
      ?widget.dock,
    ],
  );
}

/// Pinned answers, 6pt apart, then a gap before the question.
List<Widget> pinsThen(List<Widget> pins) => [
  for (final p in pins) Padding(padding: const EdgeInsets.only(bottom: 6), child: p),
  if (pins.isNotEmpty) const SizedBox(height: 8) else const SizedBox(height: 14),
];

/// Small tracked caps over a group ("SUGGESTIONS · TAP ONE").
class ObLabel extends StatelessWidget {
  const ObLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
    child: Text(
      text.toUpperCase(),
      style: PNTypography.caption2Medium.copyWith(color: context.pn.colors.textSecondary, letterSpacing: 1.2),
    ),
  );
}
