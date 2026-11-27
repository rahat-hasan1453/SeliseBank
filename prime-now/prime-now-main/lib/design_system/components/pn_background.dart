import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../brand/brand_config.dart';
import '../theme/pn_skins.dart';
import '../theme/pn_theme.dart';
import '../tokens/pn_palette.dart';
import '../tokens/pn_tokens.dart';

/// The Prime NOW "N" brand shape (Figma vector, 289×182).
const _nPath =
    'M186.29 175.11C168.23 174.83 156.45 161.64 149.55 146.48C143.84 133.94 140.77 120.28 133.94 108.28L133.94 108.26C122.56 88.27 78.64 158.01 71.13 166.83C61.97 177.58 51.01 184.12 36.35 181.37C1.87 174.89-6.08 146.27 4.14 117.07C14.68 86.93 27.81 57.62 43.91 29.89C48.6 21.82 53.68 13.72 61.09 7.87C69.98.85 81.88-2.34 92.82 1.92C103.24 5.99 110.31 15.78 112.17 26.33C112.35 27.38 112.68 28.49 113.53 29.18C114.95 30.36 116.84 29.18 118.06 28.27C126.52 21.97 133.77 14.18 142.59 8.37C158.11-1.85 183.32-2.98 189.87 17.86C191.67 23.59 191.85 29.66 192.15 35.64C192.68 45.99 191.18 95.41 214.3 85.85C232.73 78.21 249.26 63.5 268.01 57.54C272.85 56 278.49 55.61 282.74 58.32C287.82 61.56 289.37 68.18 288.93 74.07C288.23 83.16 283.87 91.59 279.09 99.43C261.61 128.11 225.29 175.7 186.29 175.11Z';

class PNBrandShape extends StatelessWidget {
  const PNBrandShape({super.key, required this.color, this.width = 289, this.height = 182, this.dot = false});

  final Color color;

  /// The N's size; the logo's dot (with [dot]) sits past its right edge.
  final double width;
  final double height;

  /// The whole logo, dot included (the watermark). The glows are the N alone.
  final bool dot;

  /// With the dot the drawing is 336 wide: the N's 289 plus the dot, which
  /// overlaps the N's top right as on the logo (measured from its artwork).
  static const _dotWidth = 336.0;

  /// The dot's width in the drawing: an ellipse there, so it stays round
  /// however the box stretches the N.
  double get _dotRx => 25 * (height / 182) / (width / 289);

  @override
  Widget build(BuildContext context) {
    final w = dot ? _dotWidth : 289.0;
    final picture = SvgPicture.string(
      '<svg viewBox="0 0 ${w.toInt()} 182" xmlns="http://www.w3.org/2000/svg"><path fill="#000" d="$_nPath"/>'
      '${dot ? '<ellipse fill="#000" cx="311" cy="29" rx="${_dotRx.toStringAsFixed(2)}" ry="25"/>' : ''}</svg>',
      width: width * w / 289,
      height: height,
      fit: BoxFit.fill,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
    if (!dot) return picture;
    // The N keeps its box (and place); the dot draws past its right edge.
    return SizedBox(
      width: width,
      height: height,
      child: OverflowBox(alignment: Alignment.topLeft, minWidth: 0, maxWidth: double.infinity, child: picture),
    );
  }
}

/// The brand's logo mark, in its gradient (top to bottom) or one [color].
/// [width] is the whole mark's; its box is 336 × 182.
class PNLogoMark extends StatelessWidget {
  const PNLogoMark({super.key, required this.width, this.color});

  final double width;
  final Color? color;

  static const aspect = 336 / 182;

  static String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  /// The brand's neutral mark: three rising pillars and a dot, in the same
  /// 336 × 182 box the N used, so every placement keeps its size.
  static const _shapes =
      '<rect x="0" y="92" width="78" height="90" rx="39"/>'
      '<rect x="104" y="46" width="78" height="136" rx="39"/>'
      '<rect x="208" y="70" width="78" height="112" rx="39"/>'
      '<circle cx="311" cy="29" r="25"/>';

  @override
  Widget build(BuildContext context) {
    // Depend on the theme: a brand switch changes it, so the mark repaints
    // even where it was built const.
    Theme.of(context);
    final fill = color;
    final b = Brand.current;
    final svg = fill == null
        ? '<svg viewBox="0 0 336 182" xmlns="http://www.w3.org/2000/svg"><defs>'
              '<linearGradient id="n" x1="0" y1="0" x2="0" y2="182" gradientUnits="userSpaceOnUse">'
              '<stop offset="0" stop-color="${_hex(b.markTop)}"/><stop offset="1" stop-color="${_hex(b.markBottom)}"/>'
              '</linearGradient></defs><g fill="url(#n)">$_shapes</g></svg>'
        : '<svg viewBox="0 0 336 182" xmlns="http://www.w3.org/2000/svg"><g fill="${_hex(fill)}" '
              'fill-opacity="${fill.a.toStringAsFixed(3)}">$_shapes</g></svg>';
    return SvgPicture.string(svg, width: width, height: width / aspect, fit: BoxFit.fill);
  }
}

/// Hero background: violet → plum → canvas gradient with the green and purple
/// N glows and the faint logo watermark (the N and its dot). Designed on a
/// 390×904 frame and scaled to the screen width. Place it behind scroll
/// content (it can scroll with it).
class PNHeroBackground extends StatelessWidget {
  const PNHeroBackground({super.key, this.flow = false});

  /// A flow screen (Transfer, Pay…): in Colorful the purple stays behind the
  /// header only, so questions and lists sit on the light canvas.
  final bool flow;

  /// Colorful hero (Figma PrimeNOW 25170:6098): a diagonal wash from a
  /// greyed violet at the top right to the CTA violet at the bottom left.
  static const _wash = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFF665399), Color(0xFF5834B9), Color(0xFF4A16DC)],
    stops: [0, .5, 1],
  );

  /// Colorful flows: the wash behind the header, fading into the canvas.
  static const _flowFade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x00EDE7FE), Color(0x00EDE7FE), PNPalette.lavender100],
    stops: [0, .45, 1],
  );

  @override
  Widget build(BuildContext context) {
    final base = _base(context);
    // A look's own mark behind flow headers (Business: its faint seal).
    final motif = flow ? context.pn.colors.skinColors.flowMotif : null;
    if (motif == null) return base;
    return Stack(children: [base, Positioned.fill(child: IgnorePointer(child: motif))]);
  }

  Widget _base(BuildContext context) {
    final c = context.pn.colors;
    final dark = c.isDark;
    if (flow && !dark) {
      return LayoutBuilder(
        builder: (context, box) {
          final s = box.maxWidth / PNSize.screenWidth;
          return SizedBox(
            height: 230 * s,
            child: ClipRect(
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: DecoratedBox(decoration: BoxDecoration(gradient: _wash)),
                  ),
                  const Positioned.fill(
                    child: DecoratedBox(decoration: BoxDecoration(gradient: _flowFade)),
                  ),
                  Positioned(
                    left: -40 * s,
                    top: 10 * s,
                    child: Opacity(
                      opacity: .7,
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(
                          sigmaX: PNBlur.glow * s,
                          sigmaY: PNBlur.glow * s,
                          tileMode: TileMode.decal,
                        ),
                        child: PNBrandShape(color: PNPalette.neonB, width: 220 * s, height: 140 * s),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final s = box.maxWidth / PNSize.screenWidth;
        Widget glow(Color col, double l, double t, double w, double h, double op, double sigma) => Positioned(
          left: l * s,
          top: t * s,
          child: Opacity(
            opacity: op,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: sigma * s, sigmaY: sigma * s, tileMode: TileMode.decal),
              child: PNBrandShape(color: col, width: w * s, height: h * s),
            ),
          ),
        );

        return SizedBox(
          height: c.heroHeight * s,
          child: ClipRect(
            child: Stack(
              children: [
                Positioned.fill(child: ColoredBox(color: c.heroBase)),
                // Colorful: the Figma wash, then the hero gradient fades it into the canvas.
                if (!dark)
                  const Positioned.fill(
                    child: DecoratedBox(decoration: BoxDecoration(gradient: _wash)),
                  ),
                Positioned.fill(
                  child: DecoratedBox(decoration: BoxDecoration(gradient: c.heroGradient)),
                ),
                // Blue and Pink: the skin's light corner, a dim for small white
                // text, then down into the canvas (Purple's gradient does both).
                if (c.heroOverlay case final o?)
                  Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(gradient: o))),
                if (c.heroDim > 0)
                  Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: c.heroDim))),
                if (c.skin != PNSkin.purple)
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [c.canvas.withValues(alpha: 0), c.canvas.withValues(alpha: 0), c.canvas],
                          stops: const [0, .3, .62],
                        ),
                      ),
                    ),
                  ),
                if (dark) ...[
                  if (c.skinColors.greenGlow > 0)
                    glow(PNPalette.glowGreen, -56, -8, 289, 182, c.skinColors.greenGlow, PNBlur.glow),
                  glow(c.glowAccent, 25, 160, 353, 222, c.skin == PNSkin.purple ? 1 : .55, PNBlur.glow),
                ] else ...[
                  // Colorful: the neon green glow top-left.
                  glow(PNPalette.neonB, -40, 15, 250, 160, .8, PNBlur.glow),
                ],
                Positioned(
                  left: -116 * s,
                  top: 95 * s,
                  child: PNBrandShape(
                    color: PNPalette.surfaceGrey.withValues(alpha: .06),
                    width: 485 * s,
                    height: 290 * s,
                    dot: true,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Body panel that starts under the hero. Light: transparent (white comes from
/// the background) with a 20px frosted edge strip. Dark: the Welcome-style sheet
/// that fades hero colours into near-black.
class PNBodySheet extends StatelessWidget {
  const PNBodySheet({super.key, required this.child, this.minHeight = 720});

  final Widget child;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    const top = BorderRadius.vertical(top: Radius.circular(PNRadius.card));
    if (!c.isDark) {
      return ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: PNSize.edgeStrip,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(PNRadius.lg)),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: PNBlur.edgeStrip, sigmaY: PNBlur.edgeStrip),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .04),
                      border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .35))),
                    ),
                  ),
                ),
              ),
            ),
            child,
          ],
        ),
      );
    }
    return ClipRRect(
      borderRadius: top,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: PNBlur.scrim, sigmaY: PNBlur.scrim),
        child: Container(
          constraints: BoxConstraints(minHeight: minHeight),
          decoration: BoxDecoration(
            borderRadius: top,
            border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .28))),
          ),
          child: Stack(
            children: [
              // Hero colours dissolving into near-black, green + plum glows at the top corners.
              Positioned.fill(
                child: DecoratedBox(decoration: BoxDecoration(gradient: c.bodyGradient)),
              ),
              if (c.bodyGlows) const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(.72, -1),
                      radius: .7,
                      colors: [Color(0xE66E3E83), Color(0x8C4A2C59), Color(0x00000000)],
                      stops: [0, .45, 1],
                    ),
                  ),
                ),
              ),
              if (c.bodyGlows) const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(-.84, -1),
                      radius: .6,
                      colors: [Color(0xD9343F3C), Color(0x732B3932), Color(0x00000000)],
                      stops: [0, .45, 1],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 64,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.white.withValues(alpha: .16), Colors.white.withValues(alpha: 0)],
                    ),
                  ),
                ),
              ),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom fade behind the dock.
class PNBottomFade extends StatelessWidget {
  const PNBottomFade({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return IgnorePointer(
      child: SizedBox(
        height: c.isDark ? 190 : 91,
        width: double.infinity,
        child: DecoratedBox(decoration: BoxDecoration(gradient: c.bottomFade)),
      ),
    );
  }
}
