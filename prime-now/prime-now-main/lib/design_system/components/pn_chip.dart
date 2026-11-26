import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/pn_theme.dart';
import 'pn_icons.dart';
import 'pn_pressable.dart';
import '../tokens/pn_palette.dart';
import '../tokens/pn_tokens.dart';
import '../tokens/pn_typography.dart';

enum PNChipKind {
  /// Glass tag with neon italic text — "Active" on the debit card.
  status,

  /// Soft tinted tag — "Transfer" on a transaction.
  tag,

  /// Solid gradient pill — account type ("Simplified", "Regular").
  badge,

  /// Neutral pill with optional leading avatar — favourites.
  pill,
}

class PNChip extends StatelessWidget {
  const PNChip(this.label, {super.key, this.kind = PNChipKind.tag, this.color, this.leading});

  final String label;
  final PNChipKind kind;

  /// Tag/badge tint. Defaults: tag → accent pink, badge → violet CTA.
  final Color? color;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    switch (kind) {
      case PNChipKind.status:
        return ClipRRect(
          borderRadius: BorderRadius.circular(40),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: PNBlur.chip, sigmaY: PNBlur.chip),
            child: Container(
              height: 22,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .05),
                borderRadius: BorderRadius.circular(40),
                border: Border.all(color: Colors.white.withValues(alpha: .42)),
              ),
              child: _fit(Text(label, style: PNTypography.chip.copyWith(color: color ?? PNPalette.neon))),
            ),
          ),
        );
      case PNChipKind.tag:
        final t = color ?? PNPalette.accentPink;
        return Container(
          height: 18,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: t.withValues(alpha: c.isDark ? .18 : .1),
            borderRadius: BorderRadius.circular(PNRadius.full),
          ),
          child: _fit(Text(label, style: PNTypography.chipSm.copyWith(color: c.isDark ? PNPalette.pink : t))),
        );
      case PNChipKind.badge:
        return Container(
          height: 24,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            gradient: color == null
                ? c.primaryGradient
                : LinearGradient(colors: [color!, color!.withValues(alpha: .8)]),
            borderRadius: BorderRadius.circular(PNRadius.full),
          ),
          child: _fit(Text(label, style: PNTypography.caption1Semi.copyWith(color: c.primaryInk, letterSpacing: 0))),
        );
      case PNChipKind.pill:
        return Container(
          height: 30,
          padding: EdgeInsets.only(left: leading == null ? 10 : 4, right: 10),
          decoration: BoxDecoration(color: c.tintFill, borderRadius: BorderRadius.circular(PNRadius.card)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 6)],
              Text(label, style: PNTypography.caption2Medium.copyWith(color: c.textPrimary)),
            ],
          ),
        );
    }
  }

  /// Centres vertically without expanding horizontally.
  static Widget _fit(Widget child) => Center(widthFactor: 1, child: child);
}

/// The small glass "+ New" pill in a widget's top-right corner (Pay, Top Up),
/// as released.
class PNNewPill extends StatelessWidget {
  const PNNewPill({super.key, required this.onTap, this.label = 'New'});
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .95,
      semanticLabel: label,
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: Colors.white.withValues(alpha: c.isDark ? .1 : .5),
          border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PNIcon(PNGlyph.plus, size: 13, color: c.textPrimary),
            const SizedBox(width: 4),
            Text(label, style: PNTypography.caption2Medium.copyWith(color: c.textPrimary)),
          ],
        ),
      ),
    );
  }
}
