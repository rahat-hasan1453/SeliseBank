import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design_system/design_system.dart';
import '../../settings/profile_screen.dart' show ProfilePhoto;
import '../../settings/settings_data.dart' show sampleProfilePhoto;
import '../../../brand/brand_config.dart';
import '../../home/home_background.dart';

/// Purple tint for the header's Liquid Glass controls (#6F45F0 at .35: low
/// enough that the glass still bends and shows its rim).
// Over the light, moving background the glass needs more colour for its white
// glyphs and label to read.
Color _glassTint(BuildContext context) => context.pn.colors.accent.withAlpha(HomeBackdrop.on ? 0xFF : 0x59);

/// Sticky top bar: logo · "My Account" capsule · avatar (390×70).
/// While editing the Home Screen (iOS 26): a glass "+" at the top left opens
/// the widget gallery and a glass checkmark at the top right is Done.
class DashboardTopBar extends StatelessWidget {
  const DashboardTopBar({
    super.key,
    required this.onAccount,
    required this.onAvatar,
    this.editing = false,
    this.onAddWidget,
    this.onDone,
    this.onReset,
    this.onLogoHold,
    this.me,
  });

  /// The customer's photo (null: removed) and initials, as My Profile and
  /// Profile set them. Null: the demo photo.
  final HomeMe? me;

  /// Edit mode: "Reset to default layout" (asks first).
  final VoidCallback? onReset;

  /// "My Account" capsule — opens the Account sheet.
  final VoidCallback onAccount;
  final VoidCallback onAvatar;
  final bool editing;
  final VoidCallback? onAddWidget;
  final VoidCallback? onDone;

  /// Press and hold the logo (~0.6s). Only the onboarding demo sets it (to
  /// restart); otherwise the logo takes no touches.
  final VoidCallback? onLogoHold;

  @override
  Widget build(BuildContext context) {
    Widget swap(Widget child) => AnimatedSwitcher(
      duration: PNMotion.base,
      switchInCurve: PNMotion.press,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: .9, end: 1.0).animate(a), child: child),
      ),
      child: child,
    );
    // No band behind the bar: its blur edge drew a hard line above the card.
    return SizedBox(
      height: 70,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Logo artwork includes its glow: 111×79 drawn at (1,12) for a 75×43 mark at (19,27).
          Positioned(
            left: editing ? 16 : 1,
            top: editing ? 26.5 : 12,
            child: swap(
              editing
                  ? _GlassButton(
                      key: const ValueKey('add'),
                      label: 'Add widget',
                      icon: PNGlyph.plus,
                      onTap: onAddWidget,
                    )
                  : onLogoHold == null
                  ? IgnorePointer(
                      key: const ValueKey('logo'),
                      child: const SizedBox(width: 111, height: 79, child: Padding(padding: EdgeInsets.only(left: 18, top: 18), child: Align(alignment: Alignment.topLeft, child: PNLogoMark(width: 75)))),
                    )
                  : _LogoHold(key: const ValueKey('logo'), onHold: onLogoHold!),
            ),
          ),
          Positioned(
            right: 16,
            top: 26.5,
            child: swap(
              editing
                  ? Row(
                      key: const ValueKey('done'),
                      children: [
                        if (onReset != null) ...[
                          _GlassButton(label: 'Reset', icon: PNGlyph.history, onTap: onReset),
                          const SizedBox(width: 8),
                        ],
                        _GlassButton(
                          label: 'Done',
                          icon: PNGlyph.check,
                          tint: context.pn.colors.accent.withAlpha(0xD9),
                          onTap: onDone,
                        ),
                      ],
                    )
                  : Row(
                      key: const ValueKey('normal'),
                      children: [
                        BalanceCapsule(onTap: onAccount),
                        const SizedBox(width: 10),
                        HomeAvatar(onTap: onAvatar, me: me),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The logo, held for [onHold]. Only the mark (75×43 at 18,15 in the artwork)
/// takes the touch, so the glow around it doesn't.
class _LogoHold extends StatelessWidget {
  const _LogoHold({super.key, required this.onHold});
  final VoidCallback onHold;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 111,
    height: 79,
    child: Stack(
      children: [
        IgnorePointer(child: const SizedBox(width: 111, height: 79, child: Padding(padding: EdgeInsets.only(left: 18, top: 18), child: Align(alignment: Alignment.topLeft, child: PNLogoMark(width: 75))))),
        Positioned(
          left: 18,
          top: 15,
          width: 75,
          height: 43,
          child: Semantics(
            label: '${Brand.app}',
            hint: 'Press and hold to restart the demo',
            child: RawGestureDetector(
              behavior: HitTestBehavior.opaque,
              gestures: {
                LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                  () => LongPressGestureRecognizer(duration: const Duration(milliseconds: 600)),
                  (r) => r.onLongPress = () {
                    HapticFeedback.mediumImpact();
                    onHold();
                  },
                ),
              },
            ),
          ),
        ),
      ],
    ),
  );
}

/// 44pt round Liquid Glass control for edit mode.
class _GlassButton extends StatelessWidget {
  const _GlassButton({super.key, required this.label, required this.icon, required this.onTap, this.tint});

  final String label;
  final PNGlyph icon;
  final VoidCallback? onTap;
  final Color? tint;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    scale: .92,
    semanticLabel: label,
    child: PNNativeGlass(
      width: 44,
      height: 44,
      tint: tint ?? _glassTint(context),
      interactive: true,
      child: Center(child: PNIcon(icon, size: 22, color: Colors.white, stroke: 2.6)),
    ),
  );
}

/// Purple Liquid Glass capsule (44pt): "My Account". Opens the Account sheet.
class BalanceCapsule extends StatelessWidget {
  const BalanceCapsule({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PNPressable(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      haptic: false,
      scale: .96,
      semanticLabel: 'My Account',
      child: PNNativeGlass(
        height: 44,
        tint: _glassTint(context),
        interactive: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Center(
            widthFactor: 1,
            child: Text(
              'My Account',
              maxLines: 1,
              style: PNTypography.bodySemi.copyWith(color: Colors.white, letterSpacing: -.1, height: 1),
            ),
          ),
        ),
      ),
    );
  }
}

/// Who is on Home: the photo (null: removed) and the initials.
typedef HomeMe = ({ImageProvider? photo, String initials});

/// The photo in its glass ring (opens Profile, or business Settings). With
/// [me], the customer's own photo (or initials), so a new photo shows at once.
class HomeAvatar extends StatelessWidget {
  const HomeAvatar({super.key, required this.onTap, this.me});
  final VoidCallback onTap;
  final HomeMe? me;

  @override
  Widget build(BuildContext context) {
    return PNPressable(
      onTap: onTap,
      scale: .92,
      semanticLabel: 'Profile',
      // Glass ring around the photo.
      child: PNNativeGlass(
        width: 44,
        height: 44,
        tint: _glassTint(context),
        interactive: true,
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: ProfilePhoto(
            size: 38,
            photo: me == null ? sampleProfilePhoto : me!.photo,
            initials: me?.initials ?? '',
            initialsSize: 14,
          ),
        ),
      ),
    );
  }
}
