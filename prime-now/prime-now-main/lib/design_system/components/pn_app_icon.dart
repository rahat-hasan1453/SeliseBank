import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/pn_theme.dart';
import '../tokens/pn_palette.dart';
import '../tokens/pn_tokens.dart';
import '../tokens/pn_typography.dart';
import 'pn_glass.dart';
import 'pn_liquid.dart';
import 'pn_pressable.dart';

/// Every app in the Prime NOW catalogue. `name` keys its glyph in `assets/app_icons/`.
enum PNApp {
  transfer('Transfer'),
  pay('Pay'),
  topup('Top Up'),
  addmoney('Add Money'),
  statement('Statement'),
  contacts('My Bennys'),
  settings('Settings'),
  expenditure('Wealth Management'),
  upcoming('Upcoming'),
  transactions('History'),
  savings('Savings'),
  /// Invoice financing with partners (Hishabee); WeGrow lives inside it.
  loan('Loan'),
  nowadvance('NOW Advance'),
  wegrow('WeGrow'),
  support('Feedback & Support'),
  circle('Split NOW'),

  /// The parent's side of Prime NOW Kids (stand-in glyph until the real one).
  family('Family'),

  /// Business banking (SME): a personal customer's businesses.
  business('Business'),
  appnow('All Apps'),

  /// The QR scanner (Scan & pay). Starts in the Dock.
  scan('Scan'),

  /// The customer's own QR, to get paid. Starts in the Dock beside Scan.
  myQr('My QR'),

  /// Business only: Collections today, what came in by Merchant QR (a Home
  /// widget of its own, so Merchant QR can stay in the Dock).
  collections('Collections');

  const PNApp(this._label);
  final String _label;

  /// Its name in rows, lists and titles (a mode may rename it: [appNames]).
  String get label => appNames[this]?.label ?? _label;

  /// Its liquid tile colour in the Colorful theme (config).
  PNLiquidColor get liquid => appLiquid[this] ?? PNLiquidColor.purple;

  /// The name where the app is icon-sized (a Home icon, the Dock, a square
  /// folder cell); [label] is for rows, lists and titles.
  String get shortLabel => switch (this) {
    _ when appNames[this] != null => appNames[this]!.short,
    nowadvance => 'NOW Adv.',
    support => 'Feedback',
    expenditure => 'Wealth',
    _ => label,
  };
}

/// The names apps take in the mode the app is in (Business: My QR is
/// "Merchant QR", "Merchant" where it's icon-sized). Empty in personal mode.
Map<PNApp, ({String label, String short})> appNames = const {};

/// Colorful theme: each app's liquid tile colour. Unlisted apps are purple.
const appLiquid = <PNApp, PNLiquidColor>{
  PNApp.pay: PNLiquidColor.amber,
  PNApp.topup: PNLiquidColor.green,
  PNApp.expenditure: PNLiquidColor.rose,
  PNApp.wegrow: PNLiquidColor.green,
  PNApp.savings: PNLiquidColor.green,
  PNApp.circle: PNLiquidColor.pink,
  PNApp.family: PNLiquidColor.blue,
  PNApp.business: PNLiquidColor.amber,
};

/// iOS "Clear" app icon: a transparent frosted-glass tile with one light-catching
/// edge, holding the app's line glyph in a white gradient (64px, r21.3).
class PNAppTile extends StatelessWidget {
  const PNAppTile(this.app, {super.key, this.size = PNSize.appIcon});

  final PNApp app;
  final double size;

  @override
  Widget build(BuildContext context) {
    return PNGlassIcon(
      size: size,
      liquid: app.liquid,
      child: PNAppGlyph(app, size: size),
    );
  }
}

/// The app's glyph from Figma (24939:10894): filled white artwork with its own
/// top-down fade (80% → 44%). Each SVG is laid out in the 60pt tile frame, so it
/// is drawn at the tile [size]. Off a tile in Colorful it's recoloured to
/// [color] (default ink), keeping the fade.
class PNAppGlyph extends StatelessWidget {
  const PNAppGlyph(this.app, {super.key, required this.size, this.color});

  final PNApp app;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final white = context.pn.isDark;
    return SvgPicture.asset(
      'assets/app_icons/${app.name}.svg',
      width: size,
      height: size,
      colorFilter: white ? null : ColorFilter.mode(color ?? const Color(0xFF3A3550), BlendMode.srcIn),
    );
  }
}

/// The glass tile behind every icon (apps, dock controls). [child] is centred.
/// In Colorful a [liquid] colour cloud drifts inside the glass, behind the
/// white glyph (purple when not given); [tinted] false keeps it plain.
class PNGlassIcon extends StatelessWidget {
  const PNGlassIcon({super.key, required this.child, this.size = PNSize.appIcon, this.liquid, this.tinted = true});

  final Widget child;
  final double size;
  final PNLiquidColor? liquid;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    final r = BorderRadius.circular(size / PNSize.appIcon * PNRadius.appIcon);
    final flow = context.pn.colors.liquidIcons && tinted ? (liquid ?? PNLiquidColor.purple) : null;
    final mark = flow == null ? child : PNGlowGlyph(color: flow.outer, child: child);
    Widget plate = DecoratedBox(
      decoration: BoxDecoration(
        // Clear glass: barely-there white with a brighter top (light from above).
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          // Clear in both themes (Colorful's glyph carries the colour).
          colors: [Colors.white.withValues(alpha: .22), Colors.white.withValues(alpha: .08)],
        ),
      ),
      child: Center(child: mark),
    );
    if (flow != null) {
      // Glass, then the colour cloud, the sheen, and the glowing white glyph.
      plate = Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(decoration: BoxDecoration(color: Colors.white.withValues(alpha: .1))),
          PNLiquidBlob(color: flow, size: size),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.center,
                colors: [Color(0x38FFFFFF), Color(0x00FFFFFF)],
                stops: [0, .9],
              ),
            ),
          ),
          Center(child: mark),
        ],
      );
    }
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        foregroundPainter: PNRimPainter(
          radius: r,
          strong: Colors.white.withValues(alpha: dark ? .62 : .8),
          weak: Colors.white.withValues(alpha: .16),
        ),
        child: ClipRRect(
          borderRadius: r,
          // No blur on blur: inside a frosted surface the tile is plate only.
          child: PNFrostedSurface.of(context)
              ? plate
              : BackdropFilter(filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12), child: plate),
        ),
      ),
    );
  }
}

/// A line glyph painted with the iOS Clear white gradient (bright top → softer bottom).
/// Light theme uses an ink gradient so glyphs stay legible on pale glass.
class PNGlyphMark extends StatelessWidget {
  const PNGlyphMark({super.key, required this.svgBody, this.size = 32, this.stroke = 2.1});

  final String svgBody;
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: dark ? const [Color(0xFFFFFFFF), Color(0xB3FFFFFF)] : const [Color(0xFF3A3550), Color(0xB33A3550)],
      ).createShader(r),
      child: SvgPicture.string(
        '<svg viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="$stroke" '
        'stroke-linecap="round" stroke-linejoin="round" xmlns="http://www.w3.org/2000/svg">$svgBody</svg>',
        width: size,
        height: size,
      ),
    );
  }
}

/// Tile + label, with spring press. Used on Home grid, folders and pickers.
class PNAppIcon extends StatelessWidget {
  const PNAppIcon(
    this.app, {
    super.key,
    this.onTap,
    this.onLongPress,
    this.size = PNSize.appIcon,
    this.label,
    this.ring,
  });

  /// A thin ring around the tile, to draw the eye (Add Money at ৳0).
  final Color? ring;

  final PNApp app;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double size;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      onLongPress: onLongPress,
      scale: PNMotion.iconPressScale,
      semanticLabel: label ?? app.label,
      child: SizedBox(
        width: 86,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (ring case final r?)
              DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(size / PNSize.appIcon * PNRadius.appIcon),
                  border: Border.all(color: r.withValues(alpha: .8), width: 1.5),
                ),
                child: PNAppTile(app, size: size),
              )
            else
              PNAppTile(app, size: size),
            const SizedBox(height: 7),
            Text(
              label ?? app.shortLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: PNTypography.appLabel.copyWith(color: c.labelOnCanvas),
            ),
          ],
        ),
      ),
    );
  }
}
