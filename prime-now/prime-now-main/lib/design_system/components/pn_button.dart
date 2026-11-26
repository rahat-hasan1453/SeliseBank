import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/pn_theme.dart';
import '../tokens/pn_tokens.dart';
import '../tokens/pn_typography.dart';
import 'pn_glass.dart';
import 'pn_fabric.dart';
import 'pn_icons.dart';
import 'pn_pressable.dart';

enum PNButtonVariant { primary, secondary, danger, ghost }

enum PNButtonSize { sm, md, lg }

/// ButtonsNow. Primary = violet CTA gradient; Secondary = lilac outline;
/// Danger = red outline; Ghost = text link.
class PNButton extends StatelessWidget {
  const PNButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = PNButtonVariant.primary,
    this.size = PNButtonSize.md,
    this.icon,
    this.expand = false,
    this.loading = false,
    this.loadingLabel,
  });

  const PNButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = PNButtonSize.md,
    this.icon,
    this.expand = false,
    this.loading = false,
    this.loadingLabel,
  }) : variant = PNButtonVariant.secondary;

  const PNButton.danger({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = PNButtonSize.md,
    this.icon,
    this.expand = false,
    this.loading = false,
    this.loadingLabel,
  }) : variant = PNButtonVariant.danger;

  const PNButton.ghost({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = PNButtonSize.sm,
    this.icon,
    this.expand = false,
    this.loading = false,
    this.loadingLabel,
  }) : variant = PNButtonVariant.ghost;

  final String label;
  final VoidCallback? onPressed;
  final PNButtonVariant variant;
  final PNButtonSize size;
  final PNGlyph? icon;
  final bool expand;
  final bool loading;

  /// While [loading], said beside the spinner ("Updating your address…").
  final String? loadingLabel;

  double get _height => switch (size) {
    PNButtonSize.sm => PNSize.buttonHeightSm,
    PNButtonSize.md => PNSize.buttonHeight,
    PNButtonSize.lg => PNSize.buttonHeightLg,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final (Gradient? grad, Color? fill, Color? border, Color fg, List<BoxShadow> shadow) = switch (variant) {
      PNButtonVariant.primary => (c.primaryGradient, null, null, c.primaryInk, c.primaryShadow),
      PNButtonVariant.secondary => (null, c.secondaryFill, c.secondaryBorder, c.secondaryText, const <BoxShadow>[]),
      PNButtonVariant.danger => (null, c.dangerFill, c.dangerBorder, c.dangerText, const <BoxShadow>[]),
      PNButtonVariant.ghost => (null, null, null, c.link, const <BoxShadow>[]),
    };
    final text = (size == PNButtonSize.sm ? PNTypography.buttonSm : PNTypography.button).copyWith(color: fg);

    final spinner = SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: fg));
    Widget content = loading && loadingLabel != null
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              spinner,
              const SizedBox(width: 10),
              Flexible(
                child: Text(loadingLabel!, style: text, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          )
        : loading
        ? spinner
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[PNIcon(icon!, size: 16, color: fg), const SizedBox(width: 6)],
              Flexible(
                child: Text(label, style: text, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          );

    final inner = Center(widthFactor: 1, child: content);
    final pad = EdgeInsets.symmetric(horizontal: size == PNButtonSize.sm ? 16 : 20);
    final Widget box = grad is LinearGradient && grad.colors.length >= 2
        // Primary: the gradient moves like fabric while the button is live.
        ? Container(
            height: _height,
            width: expand ? double.infinity : null,
            decoration: BoxDecoration(borderRadius: PNRadius.pillR, boxShadow: onPressed == null ? null : shadow),
            child: PNFabric(
              colors: (grad.colors.first, grad.colors.last),
              fallback: grad,
              borderRadius: PNRadius.pillR,
              animate: onPressed != null && !loading,
              child: Padding(padding: pad, child: inner),
            ),
          )
        : AnimatedContainer(
            duration: PNMotion.fast,
            height: _height,
            width: expand ? double.infinity : null,
            padding: pad,
            decoration: BoxDecoration(
              gradient: grad,
              color: fill,
              borderRadius: PNRadius.pillR,
              border: border == null ? null : Border.all(color: border),
              boxShadow: onPressed == null ? null : shadow,
            ),
            child: inner,
          );

    return PNPressable(
      onTap: loading ? null : onPressed,
      semanticLabel: loading ? (loadingLabel ?? label) : label,
      child: Opacity(opacity: onPressed == null && !loading ? .5 : 1, child: box),
    );
  }
}

/// The primary button as a circle around a glyph (the search bar's +): the
/// same moving gradient and shadow as [PNButton]'s primary. Null [onTap]:
/// dimmed, still, no shadow.
class PNPrimaryCircle extends StatelessWidget {
  const PNPrimaryCircle({super.key, required this.icon, required this.label, required this.onTap, this.size = 40});
  final PNGlyph icon;
  final String label;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final grad = c.primaryGradient;
    final round = BorderRadius.circular(size / 2);
    final glyph = Center(child: PNIcon(icon, size: size * .45, color: c.primaryInk, stroke: 2.2));
    return PNPressable(
      onTap: onTap,
      scale: .92,
      semanticLabel: label,
      child: Opacity(
        opacity: onTap == null ? .5 : 1,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(borderRadius: round, boxShadow: onTap == null ? null : c.primaryShadow),
          child: grad is LinearGradient && grad.colors.length >= 2
              ? PNFabric(
                  colors: (grad.colors.first, grad.colors.last),
                  fallback: grad,
                  borderRadius: round,
                  animate: onTap != null,
                  child: glyph,
                )
              : DecoratedBox(
                  decoration: BoxDecoration(gradient: grad, borderRadius: round),
                  child: glyph,
                ),
        ),
      ),
    );
  }
}

/// The plain-text action under a primary button ("I already have an account"
/// under "Get started", "Not now" under "Use Face ID"). Text at rest; a
/// full-width 44pt tap target that starts [gap] below the button above, so
/// the two never touch; a faint rounded fill while pressed.
class PNTextButton extends StatelessWidget {
  const PNTextButton({super.key, required this.label, required this.onTap, this.color, this.gap = 8});
  final String label;
  final VoidCallback? onTap;

  /// The label's colour (danger for "Remove nominee"); text-primary by default.
  final Color? color;

  /// Clear space above the tap target.
  final double gap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: gap),
    child: PNPressable(
      onTap: onTap,
      scale: 1,
      highlight: BorderRadius.circular(14),
      semanticLabel: label,
      child: SizedBox(
        height: PNSize.minTap,
        width: double.infinity,
        child: Center(
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PNTypography.bodySemi.copyWith(
              color: (color ?? context.pn.colors.textPrimary).withValues(alpha: .88),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Round control. `glass` = header style (logout, taka); otherwise the tinted
/// 44px `ibtn` used inside sheets.
class PNIconButton extends StatelessWidget {
  const PNIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.semanticLabel,
    this.size = PNSize.tapTarget,
    this.glass = false,
    this.color,
  });

  final PNGlyph icon;
  final VoidCallback? onPressed;
  final String semanticLabel;
  final double size;
  final bool glass;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final fg = color ?? (glass ? Colors.white : c.iconButtonFg);
    final glyph = PNIcon(icon, size: size * .46, color: fg);
    return PNPressable(
      onTap: onPressed,
      scale: .93,
      semanticLabel: semanticLabel,
      child: glass
          ? PNHeaderGlass(width: size, height: size, child: glyph)
          : Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.iconButtonFill, shape: BoxShape.circle),
              child: glyph,
            ),
    );
  }
}

/// Header glass control (logout circle, ৳ pill) — always sits on the violet hero,
/// so it uses fixed white-on-glass values in both themes.
class PNHeaderGlass extends StatelessWidget {
  const PNHeaderGlass({super.key, required this.child, required this.width, required this.height});

  final Widget child;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(PNRadius.full);
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        foregroundPainter: PNRimPainter(radius: r, strong: const Color(0x8CFFFFFF), weak: const Color(0x24FFFFFF)),
        child: ClipRRect(
          borderRadius: r,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: PNBlur.control, sigmaY: PNBlur.control),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-.56, -.84),
                  radius: 1.2,
                  colors: [Color(0x47FFFFFF), Color(0x14FFFFFF)],
                  stops: [0, .45],
                ),
              ),
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}
