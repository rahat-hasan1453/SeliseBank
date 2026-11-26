import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design_system/design_system.dart';
import '../../business/business_mode.dart';
import '../../business/business_ui.dart';
import 'dashboard_top.dart' show HomeAvatar;

/// The business Home's top area, in place of the logo, My Account and the
/// card's spot (the card peeks below it). It scrolls with Home.
///
/// "⇄ Personal" on the left; Business Account and the photo on the right; then
/// "WELCOME TO BUSINESS", the business's name and its seal. Holding the seal
/// (~0.6s) opens the Demo sheet (there's no NOW logo here).
class BusinessHomeTop extends StatelessWidget {
  const BusinessHomeTop({
    super.key,
    required this.onPersonal,
    required this.onAccount,
    required this.onAvatar,
    this.onSealHold,
    this.editing = false,
  });

  final VoidCallback onPersonal;
  final VoidCallback onAccount;
  final VoidCallback onAvatar;
  final VoidCallback? onSealHold;

  /// Edit Home: the bar's Add widget / Done take the top row.
  final bool editing;

  /// The card's top and the widget panel's, in the Home frame (personal's
  /// panel starts at 198).
  static const double cardTop = 258;
  static const double panelTop = 300;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final seal = Semantics(
      label: '$businessName seal',
      hint: onSealHold == null ? null : 'Press and hold for the demo',
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: {
          if (onSealHold != null)
            LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(duration: const Duration(milliseconds: 600)),
              (r) => r.onLongPress = () {
                HapticFeedback.mediumImpact();
                onSealHold!();
              },
            ),
        },
        child: const BusinessSeal(size: 104),
      ),
    );
    return SizedBox(
      height: top + cardTop - 60,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 16,
            right: 16,
            top: top + 2,
            child: AnimatedOpacity(
              opacity: editing ? 0 : 1,
              duration: PNMotion.base,
              child: IgnorePointer(
                ignoring: editing,
                child: Row(
                  children: [
                    ToPersonalButton(onTap: onPersonal),
                    const Spacer(),
                    _AccountCapsule(onTap: onAccount),
                    const SizedBox(width: 8),
                    HomeAvatar(onTap: onAvatar),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 22,
            right: 26 + 104 + 8,
            top: top + 72,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'WELCOME TO BUSINESS',
                  style: PNTypography.caption2Medium.copyWith(
                    color: PNPalette.neon,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  businessName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.greeting.copyWith(color: Colors.white, fontSize: 30, height: 1.1),
                ),
              ],
            ),
          ),
          Positioned(right: 26, top: top + 72, child: seal),
        ],
      ),
    );
  }
}

/// "Business Account" (glass, 40pt): the business account's sheet. Not
/// "My Account": that's the personal one.
class _AccountCapsule extends StatelessWidget {
  const _AccountCapsule({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: () {
      HapticFeedback.lightImpact();
      onTap();
    },
    haptic: false,
    scale: .96,
    semanticLabel: 'Business Account',
    child: Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0x33FFFFFF),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: Colors.white.withValues(alpha: .35)),
      ),
      child: Text('Business Account', style: PNTypography.bodySemi.copyWith(color: Colors.white, fontSize: 15)),
    ),
  );
}
