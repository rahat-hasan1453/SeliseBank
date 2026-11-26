import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/pn_theme.dart';
import '../tokens/pn_palette.dart';
import '../tokens/pn_tokens.dart';
import '../tokens/pn_typography.dart';
import 'pn_glass.dart';
import 'pn_icons.dart';
import 'pn_pressable.dart';

enum PNCardStyle {
  /// Liquid Glass (LG2 prototypes): specular highlight + lensing rim.
  liquid,

  /// Frosted widget (Figma dashboard): blur 32, translucent fill, hairline border.
  frosted,
}

/// Home widget / content card: r30, 16 padding, optional tap.
class PNCard extends StatelessWidget {
  const PNCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding = const EdgeInsets.all(PNSpace.x4),
    this.height,
    this.width,
    this.radius = PNRadius.card,
    this.style = PNCardStyle.liquid,
    this.color,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry padding;
  final double? height;
  final double? width;
  final double radius;
  final PNCardStyle style;

  /// Flat fill instead of the theme material (e.g. the Savings card).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    final Widget card = switch (style) {
      PNCardStyle.liquid => PNGlass(
        radius: r,
        padding: padding,
        height: height,
        width: width,
        color: color,
        child: child,
      ),
      PNCardStyle.frosted => _frosted(context, r),
    };
    if (onTap == null && onLongPress == null) return card;
    return PNPressable(onTap: onTap, onLongPress: onLongPress, scale: .97, child: card);
  }
}

extension on PNCard {
  Widget _frosted(BuildContext context, BorderRadius r) {
    final c = context.pn.colors;
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: PNOuterShadowPainter(radius: r, shadows: c.widgetShadow),
        child: ClipRRect(
          borderRadius: r,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: PNBlur.frosted, sigmaY: PNBlur.frosted),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                gradient: color == null ? c.widgetFill : null,
                color: color,
                borderRadius: r,
                border: Border.all(color: color == null ? c.widgetBorder : Colors.black.withValues(alpha: .2)),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Two-tone title: "Transfer" + green "Money".
class PNAccentTitle extends StatelessWidget {
  const PNAccentTitle(
    this.first,
    this.accent, {
    super.key,
    this.large = false,
    this.compact = false,
    this.textAlign,
    this.onHero = false,
  });

  /// On the purple hero (flow headers): white with a neon accent in both themes.
  final bool onHero;

  final String first;
  final String accent;

  /// 18px — full-width widgets.
  final bool large;

  /// 15px — half-width widgets (`.wcenter .tt`).
  final bool compact;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    var base = (large ? PNTypography.titleL : PNTypography.title).copyWith(
      color: onHero ? c.textOnHero : c.textPrimary,
    );
    if (compact) base = base.copyWith(fontSize: 15, letterSpacing: -.3);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: first),
          TextSpan(
            text: accent,
            style: TextStyle(color: onHero && !c.isDark ? PNPalette.neon : c.accentWord),
          ),
        ],
      ),
      style: base,
      maxLines: compact ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      textAlign: textAlign,
    );
  }
}

/// Small round arrow used at widget top-right (`.go2`).
class PNGoArrow extends StatelessWidget {
  const PNGoArrow({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.tintFill, shape: BoxShape.circle),
      child: PNIcon(PNGlyph.arrowUpRight, size: size * .5, color: c.isDark ? Colors.white : c.link),
    );
  }
}

enum PNTone { expense, income, positive, muted }

/// Label/value pair ("Exp." ৳ 10,690.00).
class PNKeyValue extends StatelessWidget {
  const PNKeyValue({super.key, required this.label, required this.value, this.tone = PNTone.muted});

  final String label;
  final String value;
  final PNTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final lc = switch (tone) {
      PNTone.expense => c.kvExpense,
      PNTone.income => c.kvIncome,
      PNTone.positive => c.kvPositive,
      PNTone.muted => c.textSecondary,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: PNTypography.label.copyWith(color: lc)),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
        ),
      ],
    );
  }
}

/// Payment breakdown bar (10px, r30, white separators).
class PNBreakdownBar extends StatelessWidget {
  const PNBreakdownBar({super.key, required this.parts, this.colors, this.height = 10});

  /// Relative weights, e.g. [31, 46, 6, 17].
  final List<double> parts;
  final List<Color>? colors;
  final double height;

  @override
  Widget build(BuildContext context) {
    final palette = colors ?? context.pn.colors.breakdown;
    return ClipRRect(
      borderRadius: BorderRadius.circular(PNRadius.card),
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < parts.length; i++) ...[
              if (i > 0) const SizedBox(width: 1, child: ColoredBox(color: Colors.white)),
              Expanded(
                flex: (parts[i] * 100).round(),
                child: ColoredBox(color: palette[i % palette.length]),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
