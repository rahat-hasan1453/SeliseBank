import 'package:flutter/material.dart';

import '../../brand/brand_config.dart';
import '../../brand/feature_flags.dart';
import '../../design_system/design_system.dart';

/// Home's light, moving background ([FeatureFlags.homeBackground]), shared by
/// both Homes: the skeleton (Rail) and the tab-bar Home.
abstract final class HomeBackdrop {
  /// The style in effect, or null when Home keeps the skin's dark canvas.
  static PNAmbientStyle? get style => switch (FeatureFlags.homeBackground) {
    HomeBackground.off => null,
    HomeBackground.liquid => PNAmbientStyle.liquid,
    HomeBackground.mesh => PNAmbientStyle.mesh,
    HomeBackground.silk => PNAmbientStyle.silk,
  };

  static bool get on => style != null;

  /// The colours for the current brand, or null when off.
  static PNAmbientPalette? get palette {
    final s = style;
    return s == null ? null : PNAmbientPalette.of(s, Brand.current);
  }

  /// Puts [child] in the light colours when the moving background is on (it
  /// is light, so text and glass go dark-on-light, with darker greys than
  /// the light theme's: text can sit on colour there). Only Home changes: the
  /// screens it opens keep the app's theme.
  static Widget theme({required WidgetBuilder builder}) {
    if (!on) return Builder(builder: builder);
    return Theme(
      data: PNTheme.ambient(),
      child: Builder(builder: builder),
    );
  }
}

/// The moving background itself, to fill Home's back layer.
///
/// It is Home's main motion, not a decorative loop: it moves at the app's
/// Medium animation level too, and stands still only for the system's Reduce
/// Motion or the app's Off.
class HomeBackdropLayer extends StatelessWidget {
  const HomeBackdropLayer({super.key});

  @override
  Widget build(BuildContext context) {
    final style = HomeBackdrop.style;
    if (style == null) return const SizedBox.shrink();
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(
        disableAnimations:
            View.of(context).platformDispatcher.accessibilityFeatures.disableAnimations ||
            PNMotion.level == MotionLevel.off,
      ),
      child: PNAmbient(style: style, palette: HomeBackdrop.palette!),
    );
  }
}
