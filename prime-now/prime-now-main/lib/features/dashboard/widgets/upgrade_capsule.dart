import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../design_system/design_system.dart';
import '../../account/account_state.dart';

/// The client's limit badge, in its own magenta.
const limitBadgeAsset = 'assets/icons/limit_badge.svg';

/// Home's fixed "Raise your limits" line for a Simplified account.
///
/// Not a widget: it sits above the grid, outside the Home layout, and can't
/// be moved, resized or removed. Long-press does nothing; in Edit Home it
/// stays still and ignores taps. [enabled] false (stage 0 / 0.x) hides it.
/// After the upgrade it waits until Home is uncovered again, then fades
/// out while its space collapses.
class UpgradeCapsule extends StatefulWidget {
  const UpgradeCapsule({
    super.key,
    required this.account,
    required this.onTap,
    this.enabled = true,
    this.editing = false,
  });

  final AccountState account;
  final VoidCallback onTap;
  final bool enabled;
  final bool editing;

  @override
  State<UpgradeCapsule> createState() => _UpgradeCapsuleState();
}

class _UpgradeCapsuleState extends State<UpgradeCapsule> with SingleTickerProviderStateMixin {
  late final _t = AnimationController(vsync: this, duration: PNMotion.base, value: _wanted ? 1 : 0);
  late final _curve = CurvedAnimation(parent: _t, curve: PNMotion.press);
  Animation<double>? _covered;

  bool get _wanted => widget.enabled && widget.account.simplified;

  @override
  void initState() {
    super.initState();
    widget.account.addListener(_sync);
  }

  @override
  void didUpdateWidget(UpgradeCapsule old) {
    super.didUpdateWidget(old);
    if (old.account != widget.account) {
      old.account.removeListener(_sync);
      widget.account.addListener(_sync);
    }
    // A stage switch isn't a moment to animate: it just is or isn't there.
    if (old.enabled != widget.enabled) _t.value = _wanted ? 1 : 0;
  }

  void _sync() {
    if (_wanted) {
      _t.value = 1;
      return;
    }
    if (_t.value == 0) return;
    // The upgrade finishes on top of Home: leave once Home shows again.
    final covered = ModalRoute.of(context)?.secondaryAnimation;
    if (covered == null || covered.isDismissed) {
      _t.reverse();
      return;
    }
    _covered?.removeStatusListener(_uncovered);
    _covered = covered..addStatusListener(_uncovered);
  }

  void _uncovered(AnimationStatus s) {
    if (s != AnimationStatus.dismissed) return;
    _covered?.removeStatusListener(_uncovered);
    _covered = null;
    if (mounted && !_wanted) _t.reverse();
  }

  @override
  void dispose() {
    widget.account.removeListener(_sync);
    _covered?.removeStatusListener(_uncovered);
    _curve.dispose();
    _t.dispose();
    super.dispose();
  }

  /// The skin's hue as a rich mid-dark tone: deeper than the widgets' glass,
  /// still clearly purple / blue / pink, never near-black.
  static Color _deep(PNColors c) {
    final h = HSLColor.fromColor(c.heroBase);
    final saturation = h.saturation < .1 ? h.saturation : h.saturation.clamp(.5, .7);
    return h.withSaturation(saturation).withLightness(.36).toColor();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final lime = c.isDark ? PNPalette.neon : PNPalette.greenWordLight;
    return AnimatedBuilder(
      animation: _t,
      builder: (_, child) => _t.value == 0
          ? const SizedBox.shrink()
          : SizeTransition(
              sizeFactor: _curve,
              alignment: Alignment.topCenter,
              child: FadeTransition(opacity: _curve, child: child),
            ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(PNSpace.gutter, 0, PNSpace.gutter, 18),
        child: IgnorePointer(
          ignoring: widget.editing,
          // Swallows the long-press so Home's empty-space menu doesn't open.
          child: GestureDetector(
            onLongPress: () {},
            child: PNPressable(
              onTap: widget.onTap,
              scale: .98,
              semanticLabel: 'Simplified account. Raise your limits',
              child: PNGlass(
                radius: BorderRadius.circular(99),
                // A shade deeper in the skin's own hue (never black): it stands
                // apart from the widgets and its text reads; blur and rim stay.
                fill: c.isDark
                    ? LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [_deep(c).withValues(alpha: .5), _deep(c).withValues(alpha: .42)],
                      )
                    : null,
                padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
                child: Row(
                  children: [
                    SvgPicture.asset(limitBadgeAsset, width: 22, height: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Simplified account',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PNTypography.caption1.copyWith(
                          color: c.isDark ? Colors.white.withValues(alpha: .86) : c.textSecondary,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Raise your limits',
                      maxLines: 1,
                      softWrap: false,
                      style: PNTypography.caption1Semi.copyWith(color: lime, fontSize: 13.5),
                    ),
                    PNIcon(PNGlyph.chevronRight, size: 16, color: lime, stroke: 2.2),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
