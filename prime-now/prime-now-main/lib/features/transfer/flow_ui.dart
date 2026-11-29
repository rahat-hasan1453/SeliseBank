import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../design_system/design_system.dart';
import '../business/business_mode.dart' show inBusiness;
import '../business/business_ui.dart' show BusinessChip;
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton;
import 'transfer_data.dart' show group4, walletAsset, walletMarkScale;
import 'transfer_keypad.dart';

/// Building blocks shared by the conversational money flows (Transfer Money,
/// Pay Bill): the header, the docked glass panel, the question, pinned answer
/// cards, chips, the amount keypad and the note step.

/// The flow's accent title ("Transfer" + " Money") with ✕ at the top left
/// to leave. With [onBack] (moving between a stepped flow's numbered steps):
/// Back at the top left and ✕ at the top right. [trailing] takes the right
/// when there's no ✕ there ("?", a page's ⋯). [onTitleHold]: press and hold the title
/// (~0.6s) for a flow's hidden demo controls.
class FlowHeader extends StatelessWidget {
  const FlowHeader({
    super.key,
    required this.title,
    required this.accent,
    required this.onClose,
    this.onBack,
    this.trailing,
    this.onTitleHold,
    this.business = true,
  });
  final String title;
  final String accent;

  /// In business mode, "{business} · Business" under the title (the faint
  /// seal is the business look's, behind the header), so it's always clear
  /// which account this is. False for result and receipt pages.
  final bool business;

  /// Null: no ✕ (a moment with only its own way forward).
  final VoidCallback? onClose;
  final VoidCallback? onBack;
  final Widget? trailing;
  final VoidCallback? onTitleHold;

  @override
  Widget build(BuildContext context) {
    final titleText = PNAccentTitle(title, accent, large: true, onHero: true);
    final close = onClose == null
        ? null
        : GlassCircleButton(icon: PNGlyph.close, label: 'Close', size: 44, onTap: onClose);
    final back = onBack == null
        ? null
        : GlassCircleButton(icon: PNGlyph.chevronLeft, label: 'Back', size: 44, onTap: onBack);
    final (left, right) = back != null ? (back, close ?? trailing) : (close, trailing);
    final head = Padding(
      padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 8),
      child: SizedBox(
        height: 44,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (left != null) Align(alignment: Alignment.centerLeft, child: left),
            if (onTitleHold == null)
              titleText
            else
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onLongPress: () {
                  HapticFeedback.mediumImpact();
                  onTitleHold!();
                },
                child: titleText,
              ),
            if (right != null) Align(alignment: Alignment.centerRight, child: right),
          ],
        ),
      ),
    );
    if (!business || !inBusiness) return head;
    return Column(mainAxisSize: MainAxisSize.min, children: [head, const BusinessChip()]);
  }
}

/// The Liquid Glass input panel docked at the bottom (r30, 8pt margins).
class FlowPanel extends StatelessWidget {
  const FlowPanel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(8, 0, 8, keyboard ? 8 : bottom + 4),
      child: PNNativeGlass(
        radius: 30,
        child: AnimatedSize(
          duration: PNMotion.base,
          curve: PNMotion.press,
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            // Full width whatever the step's content; transitions stay
            // anchored to the bottom while the panel resizes.
            child: SizedBox(
              width: double.infinity,
              child: AnimatedSwitcher(
                duration: PNMotion.fast,
                layoutBuilder: (current, previous) =>
                    Stack(alignment: Alignment.bottomLeft, children: [...previous, ?current]),
                child: KeyedSubtree(key: child.key ?? ValueKey(child.runtimeType), child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "bKash contacts · Show all ×": a first page showing only part of what it
/// can (one kind of saved people, favorite billers); the chip shows everything.
class FlowFilterBar extends StatelessWidget {
  const FlowFilterBar({
    super.key,
    required this.title,
    required this.onClear,
    this.padding = const EdgeInsets.fromLTRB(PNSpace.edge, 0, PNSpace.edge, 4),
  });
  final String title;
  final VoidCallback onClear;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
          ),
          FlowChip(label: 'Show all', icon: PNGlyph.close, height: 32, onTap: onClear),
        ],
      ),
    );
  }
}

/// The current question in large type.
class FlowQuestion extends StatelessWidget {
  const FlowQuestion({super.key, required this.title, this.subtitle, this.below});
  final String title;
  final String? subtitle;

  /// In the subtitle's place when it needs more than text (a link).
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return SpringIn(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24, height: 1.2)),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(subtitle!, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
          ],
          if (below != null) ...[const SizedBox(height: 6), below!],
        ],
      ),
    );
  }
}

/// Pops [context]'s route only while it's the one on top. A second tap, a
/// late timer, or a Back already taken then does nothing, instead of popping
/// the screen behind it (and in the end the last one, leaving a black screen).
void popIfCurrent<T>(BuildContext context, [T? result]) {
  if (!context.mounted) return;
  final route = ModalRoute.of(context);
  if (route == null || !route.isCurrent) return;
  Navigator.of(context).pop<T>(result);
}

/// Rises in from below with a light spring (~0.35s).
class SpringIn extends StatelessWidget {
  const SpringIn({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 350),
    curve: const Cubic(.34, 1.36, .64, 1),
    builder: (_, t, child) => Opacity(
      opacity: t.clamp(0, 1),
      child: Transform.translate(offset: Offset(0, 18 * (1 - t)), child: child),
    ),
    child: child,
  );
}

/// A pinned answer: clear glass, r20, avatar or glyph, label, value, ✎.
/// [lines] stack under the value (answers that accumulate, like a biller's
/// account and month); [confirmed] is a green last line ("✓ CUSTOMER").
class PinnedCard extends StatelessWidget {
  const PinnedCard({
    super.key,
    required this.label,
    required this.leading,
    required this.value,
    required this.onEdit,
    this.detail,
    this.valueTag,
    this.lines = const [],
    this.confirmed,
    this.verified = false,
    this.locked = false,
    this.wrap = false,
  });

  final String label;
  final Widget leading;
  final String value;
  final String? detail;

  /// Small tracked caps after the value ("POSTPAID").
  final String? valueTag;
  final List<String> lines;
  final String? confirmed;
  final bool verified;

  /// Null: the answer can't be changed here (no pencil, not tappable).
  final VoidCallback? onEdit;

  /// With no [onEdit]: a lock where the pencil would be, saying it can't
  /// change (it comes from a record), at full strength.
  final bool locked;

  /// The whole value, over as many lines as it needs (an address).
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final small = PNTypography.caption2.copyWith(color: c.textSecondary);
    final spoken = [
      '$label: $value',
      ?detail,
      ...lines,
      ?confirmed,
      if (onEdit != null) 'Change' else if (locked) 'Can’t be changed',
    ].join(', ');
    final card = PNGlass(
      radius: BorderRadius.circular(20),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          SizedBox.square(dimension: 38, child: leading),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: PNTypography.caption2Medium.copyWith(color: c.textSecondary)),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: value),
                      if (valueTag != null)
                        TextSpan(
                          text: '  $valueTag',
                          style: PNTypography.caption3Semi.copyWith(color: c.textSecondary, letterSpacing: 1),
                        ),
                    ],
                  ),
                  maxLines: wrap ? null : 1,
                  overflow: wrap ? null : TextOverflow.ellipsis,
                  style: PNTypography.bodySemi.copyWith(color: verified ? c.accentWord : c.textPrimary),
                ),
                if (detail != null) Text(detail!, style: small),
                for (final l in lines) Text(l, maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
                if (confirmed != null)
                  Text(confirmed!, style: PNTypography.caption2Medium.copyWith(color: c.accentWord)),
              ],
            ),
          ),
          if (onEdit != null)
            PNIcon(PNGlyph.edit, size: 16, color: c.textSecondary)
          else if (locked)
            PNIcon(PNGlyph.lock, size: 15, color: c.textSecondary),
        ],
      ),
    );
    return SpringIn(
      // Without an edit action it isn't a button: the same card at full
      // strength, read as its label and value. (A PNPressable with nothing to
      // do draws as disabled, which would fade the card.)
      child: onEdit == null
          ? Semantics(label: spoken, excludeSemantics: true, child: card)
          : PNPressable(onTap: onEdit, scale: .98, semanticLabel: spoken, child: card),
    );
  }
}

/// One of a person's saved accounts that a flow can pay. [value] is what the
/// flow takes as its recipient.
class FlowScopeOption<T> {
  const FlowScopeOption({required this.value, required this.leading, required this.title, required this.line});
  final T value;
  final Widget leading;
  final String title;
  final String line;
}

/// A flow opened from one person's page (My Bennys): changing the recipient
/// stays among their saved accounts this flow can pay, so the money can't end
/// up with someone else.
class FlowScope<T> {
  const FlowScope({required this.firstName, required this.options, this.initial = 0});
  final String firstName;
  final List<FlowScopeOption<T>> options;

  /// The account the flow opened on.
  final int initial;

  /// With one account there is nothing to change to.
  bool get canChange => options.length > 1;
}

/// "Which account?": the person's accounts as tap-to-choose pills, the
/// current one purple. A tap commits and returns to the step it came from.
class ScopedAccountStep<T> extends StatelessWidget {
  const ScopedAccountStep({super.key, required this.scope, required this.selected, required this.onPick});
  final FlowScope<T> scope;
  final int selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(PNSpace.edge, 22, PNSpace.edge, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FlowQuestion(
            title: 'Which account?',
            subtitle: '${scope.firstName}’s saved accounts. To pay someone else, close and pick them.',
          ),
          const SizedBox(height: 16),
          for (final (i, o) in scope.options.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PNPressable(
                onTap: () => onPick(i),
                scale: .95,
                semanticLabel: '${o.title}, ${o.line}${i == selected ? ', selected' : ''}',
                child: Container(
                  constraints: const BoxConstraints(minHeight: 56),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    color: i == selected
                        ? context.pn.colors.accent.withAlpha(0xD9)
                        : Colors.white.withValues(alpha: c.isDark ? .08 : .55),
                    border: Border.all(
                      color: i == selected
                          ? Colors.white.withValues(alpha: .35)
                          : Colors.white.withValues(alpha: c.isDark ? .16 : .7),
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox.square(dimension: 36, child: Center(child: o.leading)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              o.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PNTypography.caption1Semi.copyWith(
                                color: i == selected ? Colors.white : c.textPrimary,
                                fontSize: 14,
                              ),
                            ),
                            Text(
                              o.line,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PNTypography.caption2.copyWith(
                                color: i == selected ? Colors.white.withValues(alpha: .85) : c.textSecondary,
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
        ],
      ),
    );
  }
}

/// "Is this the right person?" when the bank has no such account: "No Prime
/// NOW account found", the number and what to do, and Edit number (which
/// goes back to the number, kept). The one message a lookup can add.
class NotFoundPanel extends StatelessWidget {
  const NotFoundPanel({
    super.key,
    required this.bank,
    required this.number,
    required this.line,
    required this.onEditNumber,
  });
  final String bank;
  final String number;

  /// What to do: "Check the number with Farhan.", "Check the number and try again."
  final String line;
  final VoidCallback onEditNumber;

  static const soft = Color(0xFFFFC2C4);

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      key: const ValueKey('not-found'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('No $bank account found', style: PNTypography.titleL.copyWith(color: c.isDark ? soft : c.dangerText)),
        const SizedBox(height: 2),
        Text(
          '${group4(number)} isn’t a $bank account. $line',
          style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 12),
        PNButton(label: 'Edit number', expand: true, onPressed: onEditNumber),
      ],
    );
  }
}

/// A line glyph on a 38pt glass squircle (pinned card leading).
class GlyphAvatar extends StatelessWidget {
  const GlyphAvatar(this.glyph, {super.key});
  final PNGlyph glyph;

  @override
  Widget build(BuildContext context) => PNGlassIcon(size: 38, child: PNGlyphMark(svgBody: glyph.body, size: 18));
}

/// A wallet's mark (bKash, Nagad) on a glass circle, like [GlyphAvatar].
class WalletAvatar extends StatelessWidget {
  const WalletAvatar(this.wallet, {super.key, this.size = 38});
  final String wallet;
  final double size;

  @override
  Widget build(BuildContext context) => PNGlassIcon(
    size: size,
    child: WalletMark(wallet, size: size * .58),
  );
}

/// A wallet's own mark, sized to read like the bKash and Nagad marks.
class WalletMark extends StatelessWidget {
  const WalletMark(this.wallet, {super.key, required this.size});
  final String wallet;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = size * walletMarkScale(wallet);
    return SvgPicture.asset(walletAsset(wallet), width: s, height: s);
  }
}

/// A Liquid Glass chip. [primary] = purple.
class FlowChip extends StatelessWidget {
  const FlowChip({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.primary = false,
    this.height = 40,
  });
  final String label;
  final VoidCallback? onTap;
  final PNGlyph? icon;
  final bool primary;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final fg = primary ? Colors.white : c.textPrimary;
    return PNPressable(
      onTap: onTap,
      scale: .95,
      semanticLabel: label,
      child: PNNativeGlass(
        height: height,
        interactive: true,
        tint: primary ? context.pn.colors.accent.withAlpha(0xD9) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[PNIcon(icon!, size: 16, color: fg), const SizedBox(width: 6)],
              Text(label, style: PNTypography.caption1Semi.copyWith(color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

const flowAmber = Color(0xFFF5A524);

/// Amber note with an optional "Action ›".
class FlowWarning extends StatelessWidget {
  const FlowWarning(this.text, {super.key, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: flowAmber.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: flowAmber.withValues(alpha: .45)),
    ),
    child: Row(
      children: [
        const PNIcon(PNGlyph.info, size: 16, color: flowAmber),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: PNTypography.caption1.copyWith(color: flowAmber, height: 1.3)),
        ),
        if (action != null)
          PNPressable(
            onTap: onAction,
            semanticLabel: action,
            child: Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Text('$action ›', style: PNTypography.caption1Semi.copyWith(color: flowAmber)),
            ),
          ),
      ],
    ),
  );
}

/// What's wrong with an amount, shown above the keypad.
typedef AmountIssue = ({String message, String? action, VoidCallback? onAction});

/// What an amount can be, in the balance line's place ("You can borrow up to
/// ৳32,000"). [warn] turns it and the amount amber and holds Continue.
typedef AmountLine = ({String text, bool warn});

/// "How much?": the amount, the hidden available balance with its eye (or
/// [line]), quick chips, the glass keypad and Continue.
class AmountEntry extends StatefulWidget {
  const AmountEntry({
    super.key,
    required this.balance,
    required this.quick,
    required this.onContinue,
    this.initial,
    this.issue,
    this.line,
  });

  /// Replaces the available balance, for amounts that don't leave the account.
  final AmountLine Function(int value)? line;

  final double balance;
  final List<(String, int)> quick;
  final int? initial;

  /// Why [value] can't be used, or null.
  final AmountIssue? Function(int value)? issue;
  final ValueChanged<int> onContinue;

  @override
  State<AmountEntry> createState() => _AmountEntryState();
}

class _AmountEntryState extends State<AmountEntry> {
  late String _digits = widget.initial?.toString() ?? '';
  bool _showBalance = false;

  int get _value => int.tryParse(_digits) ?? 0;

  void _key(String k) {
    HapticFeedback.selectionClick();
    setState(() {
      if (k == '⌫') {
        if (_digits.isNotEmpty) _digits = _digits.substring(0, _digits.length - 1);
      } else if (_digits.length < 9) {
        _digits = (_digits + k).replaceFirst(RegExp(r'^0+'), '');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final issue = widget.issue?.call(_value);
    final line = widget.line?.call(_value);
    final warn = line?.warn ?? false;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Text(
            pnTaka(_value, decimals: false).replaceFirst(' ', ''),
            style: PNTypography.amountXL.copyWith(
              color: _value == 0 ? c.textSecondary : (warn ? flowAmber : c.textPrimary),
              fontSize: 40,
            ),
          ),
        ),
        if (line != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              line.text,
              textAlign: TextAlign.center,
              style: PNTypography.caption1.copyWith(color: warn ? flowAmber : c.textSecondary),
            ),
          )
        else
          Center(
            child: PNPressable(
              onTap: () => setState(() => _showBalance = !_showBalance),
              semanticLabel: _showBalance ? 'Hide available balance' : 'Show available balance',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Available ${_showBalance ? pnTaka(widget.balance).replaceFirst(' ', '') : '৳ ••••'}',
                      style: PNTypography.caption1.copyWith(color: c.textSecondary),
                    ),
                    const SizedBox(width: 6),
                    PNIcon(_showBalance ? PNGlyph.eyeOff : PNGlyph.eye, size: 14, color: c.textSecondary),
                  ],
                ),
              ),
            ),
          ),
        if (widget.quick.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.quick.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                FlowChip(
                  label: widget.quick[i].$1,
                  height: 34,
                  onTap: () => setState(() => _digits = '${widget.quick[i].$2}'),
                ),
              ],
            ],
          ),
        ],
        if (issue != null) ...[
          const SizedBox(height: 10),
          FlowWarning(issue.message, action: issue.action, onAction: issue.onAction),
        ],
        const SizedBox(height: 10),
        TransferKeypad(onKey: _key),
        const SizedBox(height: 10),
        PNButton(
          label: 'Continue',
          expand: true,
          onPressed: _value > 0 && issue == null && !warn ? () => widget.onContinue(_value) : null,
        ),
      ],
    );
  }
}

/// "Add a note?" with its chips and field, anchored to the bottom of the
/// screen (no panel), riding above the keyboard.
class NoteStep extends StatelessWidget {
  const NoteStep({super.key, required this.onDone, this.suggestions = const ['Family', 'Rent', 'Bills']});
  final ValueChanged<String> onDone;
  final List<String> suggestions;

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        PNSpace.edge,
        12,
        PNSpace.edge,
        keyboard ? 12 : MediaQuery.paddingOf(context).bottom + 12,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FlowQuestion(title: 'Add a note?'),
          const SizedBox(height: 16),
          NotePanel(onDone: onDone, suggestions: suggestions),
        ],
      ),
    );
  }
}

/// Quick notes as chips, and an always-open field to write one. Done
/// appears once something is typed. Without [skip] there's no Skip chip and
/// the note needs two characters (Split NOW's "What's it for?").
class NotePanel extends StatefulWidget {
  const NotePanel({
    super.key,
    required this.onDone,
    this.suggestions = const ['Family', 'Rent', 'Bills'],
    this.skip = true,
    this.hint = 'Write a note',
    this.done = 'Done',
  });
  final ValueChanged<String> onDone;
  final List<String> suggestions;
  final bool skip;
  final String hint;
  final String done;

  @override
  State<NotePanel> createState() => _NotePanelState();
}

class _NotePanelState extends State<NotePanel> {
  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final typed = _text.text.trim().length >= (widget.skip ? 1 : 2);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (widget.skip) FlowChip(label: 'Skip', onTap: () => widget.onDone('')),
            for (final n in widget.suggestions) FlowChip(label: n, onTap: () => widget.onDone(n)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: PNNativeGlass(
                height: 46,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      PNIcon(PNGlyph.edit, size: 16, color: c.textSecondary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _text,
                          maxLength: 60,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.done,
                          style: PNTypography.body.copyWith(color: c.textPrimary),
                          decoration: InputDecoration.collapsed(
                            hintText: widget.hint,
                            hintStyle: PNTypography.body.copyWith(color: c.textSecondary),
                          ).copyWith(counterText: ''),
                          onSubmitted: (v) => v.trim().length < (widget.skip ? 1 : 2) ? null : widget.onDone(v),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (typed) ...[
              const SizedBox(width: 8),
              FlowChip(label: widget.done, primary: true, height: 46, onTap: () => widget.onDone(_text.text)),
            ],
          ],
        ),
      ],
    );
  }
}

/// An empty list's line: a glyph and what will appear there. Plain icon +
/// text, no box and not tappable (a dashed box read as a button).
class FlowEmptyLine extends StatelessWidget {
  const FlowEmptyLine({super.key, required this.glyph, required this.text});
  final PNGlyph glyph;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(left: 2, top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PNIcon(glyph, size: 16, color: c.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}
