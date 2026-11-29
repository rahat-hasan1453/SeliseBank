import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/pn_theme.dart';
import '../tokens/pn_tokens.dart';
import '../tokens/pn_typography.dart';
import 'pn_button.dart';
import 'pn_glass.dart';
import 'pn_native_glass.dart';
import 'pn_icons.dart';
import 'pn_pressable.dart';

Widget _scrim(BuildContext context, Animation<double> a) {
  final c = context.pn.colors;
  return FadeTransition(
    opacity: a,
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: PNBlur.scrim, sigmaY: PNBlur.scrim),
      child: ColoredBox(color: c.scrim, child: const SizedBox.expand()),
    ),
  );
}

// ───────────────────────────── Sheet ─────────────────────────────

/// Bottom sheet: r30 top, grabber, blurred scrim, iOS sheet curve.
Future<T?> showPNSheet<T>(BuildContext context, {required WidgetBuilder builder, bool scrollable = false}) {
  return Navigator.of(context).push<T>(
    PageRouteBuilder<T>(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      transitionDuration: PNMotion.sheetIn,
      reverseTransitionDuration: PNMotion.base,
      pageBuilder: (ctx, a, _) => PNNativeGlassCover(
        child: _PNSheetFrame(animation: a, child: builder(ctx)),
      ),
    ),
  );
}

class _PNSheetFrame extends StatelessWidget {
  const _PNSheetFrame({required this.animation, required this.child});

  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final slide = Tween(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: animation, curve: PNMotion.sheet, reverseCurve: Curves.easeIn));
    const r = BorderRadius.vertical(top: Radius.circular(PNRadius.card));
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(onTap: () => Navigator.of(context).maybePop(), child: _scrim(context, animation)),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SlideTransition(
            position: slide,
            child: CustomPaint(
              foregroundPainter: PNRimPainter(radius: r, strong: c.menuBorder, weak: c.menuBorder.withValues(alpha: 0)),
              child: ClipRRect(
                borderRadius: r,
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: PNBlur.sheet, sigmaY: PNBlur.sheet),
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: c.sheetFill),
                    child: Material(
                      type: MaterialType.transparency,
                      child: SafeArea(
                        top: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(PNSpace.edge, 10, PNSpace.edge, 30),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: PNSize.grabberW,
                                height: PNSize.grabberH,
                                margin: const EdgeInsets.only(bottom: PNSpace.x4),
                                decoration: BoxDecoration(color: c.grabber, borderRadius: BorderRadius.circular(99)),
                              ),
                              child,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Sheet header: optional leading button · centred title · optional trailing.
class PNSheetHeader extends StatelessWidget {
  const PNSheetHeader({super.key, required this.title, this.leading, this.trailing, this.onClose});

  final String title;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final close = onClose ?? () => Navigator.of(context).maybePop();
    return Padding(
      padding: const EdgeInsets.only(bottom: PNSpace.x4_5),
      child: Row(
        children: [
          SizedBox(
            width: 44,
            child: leading ?? PNIconButton(icon: PNGlyph.close, onPressed: close, semanticLabel: 'Close'),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: PNTypography.title.copyWith(color: c.textPrimary),
            ),
          ),
          SizedBox(width: 44, child: trailing),
        ],
      ),
    );
  }
}

// ───────────────────────────── Alert ─────────────────────────────

/// Centered glass alert (282 wide, r24). Returns true when [confirmLabel] is
/// tapped. With no [confirmLabel], only [cancelLabel] (a "can't do that").
/// [icon] sits on a tinted disc ([iconColor]) above the title; [stacked]
/// puts the confirm button on top and the cancel one under it (a primary
/// action and its plain alternative).
Future<bool?> showPNAlert(
  BuildContext context, {
  required String title,
  String? message,
  String cancelLabel = 'Cancel',
  required String? confirmLabel,
  bool destructive = false,
  PNGlyph? icon,
  Color? iconColor,
  bool stacked = false,
}) {
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss',
    barrierColor: Colors.transparent,
    transitionDuration: PNMotion.base,
    pageBuilder: (ctx, a, _) {
      final c = ctx.pn.colors;
      return PNNativeGlassCover(
        child: Stack(
          children: [
            Positioned.fill(child: IgnorePointer(child: _scrim(ctx, a))), // taps reach the barrier
            Center(
              child: ScaleTransition(
                scale: Tween(begin: 1.08, end: 1.0).animate(CurvedAnimation(parent: a, curve: PNMotion.press)),
                child: FadeTransition(
                  opacity: a,
                  child: Material(
                    type: MaterialType.transparency,
                    child: PNGlass(
                      width: 282,
                      radius: BorderRadius.circular(PNRadius.xl),
                      blur: PNBlur.menu,
                      color: c.menuFill,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (icon != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 20),
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: (iconColor ?? c.danger).withValues(alpha: .2),
                                ),
                                child: Center(child: PNIcon(icon, size: 20, color: iconColor ?? c.danger)),
                              ),
                            ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(18, icon == null ? 22 : 12, 18, 6),
                            child: Text(
                              title,
                              textAlign: TextAlign.center,
                              style: PNTypography.title.copyWith(color: c.textPrimary),
                            ),
                          ),
                          if (message != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
                              child: Text(
                                message,
                                textAlign: TextAlign.center,
                                style: PNTypography.caption1.copyWith(color: c.textSecondary),
                              ),
                            ),
                          if (stacked)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                              child: Column(
                                children: [
                                  if (confirmLabel != null) ...[
                                    PNButton(
                                      label: confirmLabel,
                                      onPressed: () => Navigator.of(ctx).pop(true),
                                      expand: true,
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  PNButton.secondary(
                                    label: cancelLabel,
                                    onPressed: () => Navigator.of(ctx).pop(false),
                                    expand: true,
                                  ),
                                ],
                              ),
                            )
                          else
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: PNButton.secondary(
                                      label: cancelLabel,
                                      onPressed: () => Navigator.of(ctx).pop(false),
                                      expand: true,
                                    ),
                                  ),
                                  if (confirmLabel != null) ...[
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: destructive
                                          ? PNButton.danger(
                                              label: confirmLabel,
                                              onPressed: () => Navigator.of(ctx).pop(true),
                                              expand: true,
                                            )
                                          : PNButton(
                                              label: confirmLabel,
                                              onPressed: () => Navigator.of(ctx).pop(true),
                                              expand: true,
                                            ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

// ───────────────────────────── Menu ─────────────────────────────

/// Context menu panel (258 wide, r24). Compose with [PNMenuRow]s.
class PNMenu extends StatelessWidget {
  const PNMenu({super.key, required this.children, this.header});

  final List<Widget> children;
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNGlass(
      width: 258,
      radius: BorderRadius.circular(PNRadius.xl),
      blur: PNBlur.menu,
      color: c.menuFill,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (header != null) Padding(padding: const EdgeInsets.all(PNSpace.x3), child: header),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0 || header != null) Divider(height: 1, thickness: 1, color: c.divider),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Menu row, iOS 18 style: leading glyph + label. Destructive rows are red.
class PNMenuRow extends StatelessWidget {
  const PNMenuRow({super.key, required this.label, this.icon, this.onTap, this.destructive = false});

  final String label;
  final PNGlyph? icon;
  final VoidCallback? onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final fg = destructive ? c.danger : c.textPrimary;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: PNSize.menuRow),
        padding: const EdgeInsets.symmetric(horizontal: PNSpace.x4),
        child: Row(
          children: [
            if (icon != null) ...[PNIcon(icon!, size: 20, color: fg), const SizedBox(width: PNSpace.x3)],
            Expanded(
              child: Text(label, style: PNTypography.bodyMedium.copyWith(color: fg, fontSize: 15)),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Toast ─────────────────────────────

OverlayEntry? _toast;
Timer? _toastTimer;

/// Glass pill toast with a status dot, floating at the bottom so it never
/// covers header controls. It sits [PNToast.floor] above the screen bottom
/// (a screen with a Dock sets this to just above the Dock) and draws over
/// any open sheet. [action] adds a text button ("Undo") that closes it.
void showPNToast(
  BuildContext context,
  String message, {
  Duration duration = const Duration(seconds: 2),
  ({String label, VoidCallback onTap})? action,
}) {
  _toastTimer?.cancel();
  _toast?.remove();
  final overlay = Overlay.of(context, rootOverlay: true);
  final bottom = PNToast.floor ?? MediaQuery.paddingOf(context).bottom + 16;
  _toast = OverlayEntry(
    builder: (ctx) => Positioned(
      bottom: bottom,
      left: 0,
      right: 0,
      child: Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: PNMotion.base,
          curve: PNMotion.press,
          builder: (_, t, child) => Opacity(
            opacity: t,
            child: Transform.translate(offset: Offset(0, 16 * (1 - t)), child: child),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: PNToast(
              message,
              action: action == null
                  ? null
                  : (
                      label: action.label,
                      onTap: () {
                        _toastTimer?.cancel();
                        _toast?.remove();
                        _toast = null;
                        action.onTap();
                      },
                    ),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(_toast!);
  _toastTimer = Timer(duration, () {
    _toast?.remove();
    _toast = null;
  });
}

class PNToast extends StatelessWidget {
  const PNToast(this.message, {super.key, this.action});

  /// Distance from the screen bottom for toasts; null = just above the home
  /// indicator. Home sets it to sit 12pt above the Dock.
  static double? floor;

  final String message;

  /// A text button after the message ("Undo").
  final ({String label, VoidCallback onTap})? action;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNGlass(
      height: PNSize.toastHeight,
      radius: BorderRadius.circular(PNRadius.card),
      blur: PNBlur.glass,
      color: c.menuFill,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: c.success, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 290),
            child: Text(
              message,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.label.copyWith(color: c.textPrimary, letterSpacing: 0),
            ),
          ),
          if (action case final a?) ...[
            const SizedBox(width: 14),
            PNPressable(
              onTap: a.onTap,
              scale: .92,
              semanticLabel: a.label,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(a.label, style: PNTypography.label.copyWith(color: c.accentWord, letterSpacing: 0)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
