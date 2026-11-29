import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import 'loan_data.dart';

/// A partner's mark: its letters on a white plate.
class PartnerPlate extends StatelessWidget {
  const PartnerPlate(this.partner, {super.key, this.size = 36});
  final LoanPartner partner;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(size * .3)),
    child: Text(
      partner.plate,
      style: PNTypography.caption2.copyWith(
        color: const Color(0xFF2A1A3A),
        fontWeight: FontWeight.w700,
        fontSize: size * .32,
        letterSpacing: 0,
      ),
    ),
  );
}

/// The limit: used in white, available in green, on the track.
class LimitBar extends StatelessWidget {
  const LimitBar({super.key, required this.used, required this.limit, this.height = 8});
  final double used;
  final double limit;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final f = limit <= 0 ? 0.0 : (used / limit).clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (f > 0)
              Expanded(
                flex: (f * 1000).round(),
                child: ColoredBox(color: c.textPrimary),
              ),
            if (f < 1)
              Expanded(
                flex: ((1 - f) * 1000).round(),
                child: ColoredBox(color: c.accentWord.withValues(alpha: .85)),
              ),
          ],
        ),
      ),
    );
  }
}

/// Status colour: on chips and text only.
enum LoanTone { plain, amber, red, green }

LoanTone toneOf(LoanStatus s) => switch (s) {
  LoanStatus.active => LoanTone.plain,
  LoanStatus.dueSoon => LoanTone.amber,
  LoanStatus.overdue => LoanTone.red,
  LoanStatus.repaid => LoanTone.green,
};

Color toneText(BuildContext context, LoanTone t) {
  final c = context.pn.colors;
  return switch (t) {
    LoanTone.plain => c.textPrimary,
    LoanTone.amber => c.amberText,
    LoanTone.red => c.dangerText,
    LoanTone.green => c.accentWord,
  };
}

/// "Due in 2 days" on its tone.
class LoanChip extends StatelessWidget {
  const LoanChip(this.label, {super.key, this.tone = LoanTone.plain});
  final String label;
  final LoanTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final fill = switch (tone) {
      LoanTone.plain => c.textPrimary.withValues(alpha: .12),
      LoanTone.amber => c.amberFill,
      LoanTone.red => c.dangerFill,
      LoanTone.green => c.accentWord.withValues(alpha: .18),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: fill),
      child: Text(
        label,
        maxLines: 1,
        style: PNTypography.caption3.copyWith(color: toneText(context, tone), fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// A loan's chip at [today].
class LoanStatusChip extends StatelessWidget {
  const LoanStatusChip(this.loan, {super.key, required this.today});
  final Loan loan;
  final DateTime today;

  @override
  Widget build(BuildContext context) => LoanChip(loan.chip(today), tone: toneOf(loan.status(today)));
}

/// The clear glass of Loan's cards.
class LoanGlass extends StatelessWidget {
  const LoanGlass({super.key, required this.child, this.padding = const EdgeInsets.all(14)});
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

/// A pill button; [light] is the primary one (light fill, dark text). Null
/// [onTap]: dimmed.
class LoanPill extends StatelessWidget {
  const LoanPill({
    super.key,
    required this.label,
    required this.onTap,
    this.light = false,
    this.height = 40,
    this.glyph,
  });
  final String label;
  final VoidCallback? onTap;
  final bool light;
  final double height;
  final PNGlyph? glyph;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final fg = light ? PNPalette.ink : c.textPrimary;
    return Opacity(
      opacity: onTap == null ? .45 : 1,
      child: PNPressable(
        onTap: onTap,
        scale: .97,
        semanticLabel: label,
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(height / 2),
            color: light ? Colors.white.withValues(alpha: .92) : Colors.white.withValues(alpha: c.isDark ? .1 : .55),
            border: light ? null : Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (glyph != null) ...[PNIcon(glyph!, size: 15, color: fg), const SizedBox(width: 6)],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, maxLines: 1, style: PNTypography.caption1Semi.copyWith(color: fg)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A label on the left, a value on the right.
class LoanKv extends StatelessWidget {
  const LoanKv(this.label, this.value, {super.key, this.strong = false, this.trailing});
  final String label;
  final String value;
  final bool strong;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: strong
                  ? PNTypography.bodySemi.copyWith(color: c.textPrimary)
                  : PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 14),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: strong
                  ? PNTypography.title.copyWith(color: c.textPrimary)
                  : PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 14),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// A note on quiet glass with the info glyph; [color] tints the text.
class LoanNote extends StatelessWidget {
  const LoanNote(this.text, {super.key, this.color, this.glyph = PNGlyph.info});
  final String text;
  final Color? color;
  final PNGlyph glyph;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final fg = color ?? c.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: c.textPrimary.withValues(alpha: .07)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: PNIcon(glyph, size: 16, color: fg),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: PNTypography.caption1.copyWith(color: fg, fontSize: 13, height: 1.35)),
          ),
        ],
      ),
    );
  }
}
