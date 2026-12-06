import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:lottie/lottie.dart';

import '../../../design_system/design_system.dart';

/// Small frost pieces shared by the transfer, recharge, bill and add money
/// steps: the question heading, a section label, a card, a labelled field,
/// an initials badge, a tappable option row and the amber warning.

class FrostH1 extends StatelessWidget {
  const FrostH1(this.text, {super.key, this.sub});

  final String text;
  final String? sub;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(text, style: PNFrost.style(24, FontWeight.w700)),
      if (sub != null) ...[
        const SizedBox(height: 6),
        Text(sub!, style: PNFrost.style(13.5, FontWeight.w400, color: PNFrost.textSoft)),
      ],
    ],
  );
}

class FrostLabel extends StatelessWidget {
  const FrostLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: PNFrost.style(11, FontWeight.w500, color: PNFrost.textMuted, tracking: 0.6));
}

class FrostCard extends StatelessWidget {
  const FrostCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.tint});

  final Widget child;
  final EdgeInsets padding;

  /// An accent for the border and a faint fill (warnings, selected).
  final Color? tint;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: tint?.withValues(alpha: 0.07) ?? PNFrost.cardBase,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: tint?.withValues(alpha: 0.4) ?? const Color(0x1FFFFFFF)),
    ),
    child: child,
  );
}

/// A rounded initials badge standing in for a bank or wallet logo.
class FrostMono extends StatelessWidget {
  const FrostMono(this.text, this.color, {super.key, this.size = 40});

  final String text;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size * 0.3)),
    child: Text(text, style: PNFrost.style(size * 0.32, FontWeight.w700)),
  );
}

/// A row in a card: leading, title, optional sub, trailing (a chevron by default).
class FrostOption extends StatelessWidget {
  const FrostOption({
    super.key,
    required this.title,
    this.sub,
    this.leading,
    this.trailing,
    this.onTap,
    this.dim = false,
    this.selected = false,
  });

  final String title;
  final String? sub;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool dim;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final row = Opacity(
      opacity: dim ? 0.4 : 1,
      child: FrostCard(
        tint: selected ? const Color(0xFF9DB8FF) : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: PNFrost.style(15, FontWeight.w600)),
                  if (sub != null) ...[
                    const SizedBox(height: 2),
                    Text(sub!, style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
                  ],
                ],
              ),
            ),
            trailing ?? const Icon(Icons.chevron_right_rounded, size: 20, color: PNFrost.textMuted),
          ],
        ),
      ),
    );
    return onTap == null || dim ? row : PNPressable(onTap: onTap, semanticLabel: title, child: row);
  }
}

/// A labelled glass text field.
class FrostField extends StatelessWidget {
  const FrostField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.digits = false,
    this.maxLength,
    this.onChanged,
    this.prefix,
    this.trailing,
    this.autofocus = false,
    this.obscure = false,
    this.focusNode,
    this.caps = TextCapitalization.none,
    this.formatters = const [],
    this.enabled = true,
    this.action,
    this.onSubmitted,
  });

  final String label;

  /// Off: dimmed and can't be typed in (e.g. account number before a branch).
  final bool enabled;
  final TextInputAction? action;
  final ValueChanged<String>? onSubmitted;
  final TextEditingController controller;
  final bool obscure;
  final FocusNode? focusNode;
  final TextCapitalization caps;

  /// Extra input filters, after [digits] and [maxLength].
  final List<TextInputFormatter> formatters;
  final String? hint;
  final bool digits;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final Widget? prefix;
  final Widget? trailing;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    duration: const Duration(milliseconds: 180),
    opacity: enabled ? 1 : 0.4,
    child: FrostCard(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      child: Row(
        children: [
          if (prefix != null) ...[prefix!, const SizedBox(width: 10)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: PNFrost.style(11.5, FontWeight.w500, color: PNFrost.textMuted)),
                const SizedBox(height: 4),
                TextField(
                  controller: controller,
                  onChanged: onChanged,
                  onSubmitted: onSubmitted,
                  textInputAction: action,
                  enabled: enabled,
                  autofocus: autofocus,
                  focusNode: focusNode,
                  obscureText: obscure,
                  textCapitalization: caps,
                  cursorColor: PNFrost.text,
                  keyboardType: digits ? TextInputType.number : TextInputType.text,
                  inputFormatters: [
                    if (digits) FilteringTextInputFormatter.digitsOnly,
                    if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
                    ...formatters,
                  ],
                  style: PNFrost.style(16, FontWeight.w600),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: hint,
                    hintStyle: PNFrost.style(16, FontWeight.w400, color: const Color(0x55FFFFFF)),
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}

/// Amber caution card.
class FrostWarn extends StatelessWidget {
  const FrostWarn(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => FrostCard(
    tint: const Color(0xFFF5B14C),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.warning_amber_rounded, size: 18, color: Color(0xFFF5B14C)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft)),
        ),
      ],
    ),
  );
}

/// Toggle chips in a wrap (Prepaid / Postpaid, note suggestions…).
class FrostChoice extends StatelessWidget {
  const FrostChoice({super.key, required this.options, required this.value, required this.onPick});

  final List<String> options;
  final String? value;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final o in options)
        PNPressable(
          onTap: () => onPick(o),
          semanticLabel: o,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: o == value ? const Color(0x339DB8FF) : const Color(0x12FFFFFF),
              borderRadius: BorderRadius.circular(19),
              border: Border.all(color: o == value ? const Color(0xFF9DB8FF) : const Color(0x1FFFFFFF)),
            ),
            child: Text(
              o,
              style: PNFrost.style(13.5, FontWeight.w600, color: o == value ? const Color(0xFFDCE4FF) : PNFrost.text),
            ),
          ),
        ),
    ],
  );
}

/// "9:41 AM · 02 Dec 2026".
String frostStamp(DateTime w) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final h = w.hour % 12 == 0 ? 12 : w.hour % 12;
  return '$h:${w.minute.toString().padLeft(2, '0')} ${w.hour < 12 ? 'AM' : 'PM'} · '
      '${w.day.toString().padLeft(2, '0')} ${m[w.month - 1]} ${w.year}';
}

/// A finished flow: green glow, the check, a headline, receipt rows, small
/// actions (Share / Receipt…), an optional extra (a "save" toggle) and Done.
class FrostDoneScreen extends StatelessWidget {
  const FrostDoneScreen({
    super.key,
    required this.title,
    required this.sub,
    required this.rows,
    required this.onDone,
    this.doneLabel = 'Done',
    this.actions = const [],
    this.extra,
  });

  final String title;
  final String sub;
  final List<(String, String)> rows;
  final List<(IconData, String, VoidCallback)> actions;
  final Widget? extra;
  final VoidCallback onDone;

  /// The bottom button's text ("Back to Home" for Block card).
  final String doneLabel;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: PNFrost.canvas,
      body: Stack(
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 380,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(center: Alignment(0, -0.6), colors: [Color(0x663CC765), Color(0x00040716)]),
              ),
            ),
          ),
          Column(
            children: [
              Expanded(
                child: ListView(
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(16, mq.padding.top + 48, 16, 12),
                  children: [
                    Center(
                      child: SizedBox(
                        height: 104,
                        width: 104,
                        child: OverflowBox(
                          maxHeight: 320,
                          maxWidth: 320,
                          child: Lottie.asset('assets/transfer_frost/success.json', repeat: false, height: 320),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(title, textAlign: TextAlign.center, style: PNFrost.style(24, FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(
                      sub,
                      textAlign: TextAlign.center,
                      style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
                    ),
                    const SizedBox(height: 22),
                    FrostCard(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                      child: Column(
                        children: [
                          for (var i = 0; i < rows.length; i++) ...[
                            if (i > 0) const Divider(height: 1, thickness: 1, color: Color(0x14FFFFFF)),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  Text(rows[i].$1, style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      rows[i].$2,
                                      textAlign: TextAlign.right,
                                      style: PNFrost.style(13.5, FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (actions.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          for (var i = 0; i < actions.length; i++) ...[
                            if (i > 0) const SizedBox(width: 10),
                            Expanded(
                              child: PNPressable(
                                onTap: actions[i].$3,
                                semanticLabel: actions[i].$2,
                                child: Container(
                                  height: 46,
                                  decoration: BoxDecoration(
                                    color: const Color(0x12FFFFFF),
                                    borderRadius: BorderRadius.circular(23),
                                    border: Border.all(color: const Color(0x1FFFFFFF)),
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(actions[i].$1, size: 17, color: PNFrost.text),
                                      const SizedBox(width: 6),
                                      Text(actions[i].$2, style: PNFrost.style(14, FontWeight.w600)),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                    if (extra != null) ...[const SizedBox(height: 14), extra!],
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + mq.padding.bottom),
                child: _DoneButton(label: doneLabel, onTap: onDone),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DoneButton extends StatelessWidget {
  const _DoneButton({required this.label, required this.onTap});

  final String label;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: PNFrost.text, borderRadius: BorderRadius.circular(26)),
      child: Text(label, style: PNFrost.style(15, FontWeight.w700, color: const Color(0xFF0B1230))),
    ),
  );
}

/// A row with a label and a switch ("Save this bill", "Add to favourites").
class FrostToggleRow extends StatelessWidget {
  const FrostToggleRow({super.key, required this.title, this.sub, required this.value, required this.onChanged});

  final String title;
  final String? sub;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => FrostOption(
    title: title,
    sub: sub,
    trailing: Switch.adaptive(value: value, onChanged: onChanged, activeTrackColor: const Color(0xFF4C7DFF)),
  );
}

/// The glass search pill (Beneficiaries, Which bank?).
class FrostSearch extends StatelessWidget {
  const FrostSearch({super.key, required this.controller, required this.hint, required this.onChanged, this.autofocus = false});

  /// Opens with the keyboard up (Recharge's Enter Number).
  final bool autofocus;

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(26),
    child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
      child: Container(
        height: 52,
        padding: const EdgeInsets.only(left: 16, right: 12),
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0x26FFFFFF)),
        ),
        child: Row(
          children: [
            const HugeIcon(icon: HugeIcons.strokeRoundedSearch01, size: 18, color: PNFrost.textMuted),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                autofocus: autofocus,
                autocorrect: false,
                enableSuggestions: false,
                style: PNFrost.style(15, FontWeight.w500),
                cursorColor: PNFrost.text,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: hint,
                  hintStyle: PNFrost.style(15, FontWeight.w400, color: const Color(0x66FFFFFF)),
                ),
              ),
            ),
            if (controller.text.isNotEmpty)
              PNPressable(
                onTap: () {
                  controller.clear();
                  onChanged('');
                },
                semanticLabel: 'Clear search',
                child: const Icon(Icons.close_rounded, size: 18, color: PNFrost.textMuted),
              ),
          ],
        ),
      ),
    ),
  );
}
