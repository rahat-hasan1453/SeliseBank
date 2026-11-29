import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../design_system/design_system.dart';
import 'card_state.dart';

/// Apple Wallet-style card pocket geometry (relative to the scroll content top).
abstract final class CardPocket {
  /// Card top: ~20pt below the header controls (which end at ~106).
  static const double cardTop = 126;
  static const double inset = 22;

  /// Figma card frame (24962:6951): 304×198.
  static const double aspect = 304 / 198;

  /// Card height for a screen [width] (card spans width − 2×[inset]).
  static double cardHeight(double width) => (width - inset * 2) / aspect;

  /// Card strip visible above the content panel at rest.
  static const double peek = 72;

  /// Where the content panel's lip sits at rest.
  static const double panelTop = cardTop + peek;

  /// Space for what's under the card when open (the buttons, the line under
  /// them and the card details) and its margins, until it's measured.
  static const double actionsHeight = 14 + 76 + 18 + 60 + 18;

  /// How far the panel drops when the pocket opens: whole card + [actions]
  /// (what's under it, measured; [actionsHeight] until then).
  static double openDrop(double width, [double actions = actionsHeight]) => cardHeight(width) - peek + actions;

  /// Springy open (slight overshoot).
  static const Duration duration = Duration(milliseconds: 550);
  static const Curve curve = Cubic(.34, 1.36, .64, 1);
}

/// Solid card render (never glass, it's content), with its state chip.
class PocketCard extends StatelessWidget {
  const PocketCard({super.key, required this.card, required this.onTap});

  final CardController card;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return switch (card.status) {
      CardStatus.none => _OrderSlot(onTap: onTap),
      _ => PNPressable(
        onTap: onTap,
        scale: .985,
        semanticLabel: card.open ? 'Close card' : 'Open card',
        child: _CardFace(card: card),
      ),
    };
  }
}

/// Card face from Figma (24962:6951): purple artwork (r16), vertical Mastercard
/// mark at the top right, glass status chip at the top left. Scales with width.
class _CardFace extends StatelessWidget {
  const _CardFace({required this.card});
  final CardController card;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: CardPocket.aspect,
      child: LayoutBuilder(
        builder: (context, box) {
          final k = box.maxWidth / 304; // Figma frame → this width
          final r = BorderRadius.circular(16 * k);
          Widget face = Container(
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: .02), borderRadius: r),
            child: Stack(
              children: [
                // Artwork "f": 302×197 at (1,0), r15.
                Positioned(
                  left: 1 * k,
                  right: 1 * k,
                  top: 0,
                  height: 197 * k,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15 * k),
                    // Figma crops the artwork's white margins: 102.6%×103.01% at (−1.56%, −1.13%).
                    child: LayoutBuilder(
                      builder: (context, art) => Stack(
                        clipBehavior: Clip.hardEdge,
                        children: [
                          Positioned(
                            left: -.0156 * art.maxWidth,
                            top: -.0113 * art.maxHeight,
                            width: 1.026 * art.maxWidth,
                            height: 1.0301 * art.maxHeight,
                            // The app's card follows the skin (Purple: the art as is).
                            child: switch (context.pn.colors.skinColors.cardFilter) {
                              final f? => ColorFiltered(
                                colorFilter: f,
                                child: Image.asset('assets/card/card_face.png', fit: BoxFit.fill),
                              ),
                              null => Image.asset('assets/card/card_face.png', fit: BoxFit.fill),
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Mastercard, rotated -90°: 40.5×66.3 at (252.5, 12).
                Positioned(
                  left: 252.46 * k,
                  top: 12.06 * k,
                  width: 40.46 * k,
                  height: 66.34 * k,
                  child: RotatedBox(
                    quarterTurns: 3,
                    child: SvgPicture.asset('assets/card/mastercard.svg', fit: BoxFit.fill),
                  ),
                ),
                // Details sit below the resting peek (~63 Figma units), so they only
                // show once the card is out of the pocket. Card Info reveals them.
                Positioned(
                  left: 18 * k,
                  top: 84 * k,
                  child: _CardNumber(card: card, k: k),
                ),
                Positioned(
                  left: 18 * k,
                  top: 116 * k,
                  child: _Field(label: 'EXPIRY DATE', value: card.revealed ? card.expiry : '••/••', k: k),
                ),
                Positioned(
                  left: 104 * k,
                  top: 116 * k,
                  child: _Field(
                    label: 'CVV',
                    value: card.revealed ? card.cvv : '•••',
                    color: card.revealed ? PNPalette.neon : null,
                    k: k,
                  ),
                ),
                Positioned(
                  left: 18 * k,
                  bottom: 20 * k,
                  child: Text(
                    card.holder,
                    style: PNTypography.caption1Semi.copyWith(
                      color: Colors.white.withValues(alpha: .85),
                      fontSize: 12 * k,
                      letterSpacing: 1 * k,
                    ),
                  ),
                ),
                Positioned(
                  right: 18 * k,
                  bottom: 18 * k,
                  child: PNLogoMark(width: 34 * k),
                ),
              ],
            ),
          );

          if (card.stopped) {
            face = Stack(
              children: [
                ColorFiltered(colorFilter: const ColorFilter.matrix(_desaturate25), child: face),
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: r,
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 1, sigmaY: 1),
                      child: ColoredBox(color: Colors.white.withValues(alpha: .12)),
                    ),
                  ),
                ),
              ],
            );
          } else if (card.status == CardStatus.inactive) {
            face = Opacity(opacity: .55, child: face);
          }

          return Stack(
            children: [
              Positioned.fill(child: face),
              Positioned(
                left: 14 * k,
                top: 13 * k,
                child: _StateChip(card: card),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// "5293 6051 0158 9621" when revealed, the 2nd and 4th groups in lilac;
/// otherwise only the last four show.
class _CardNumber extends StatelessWidget {
  const _CardNumber({required this.card, required this.k});
  final CardController card;
  final double k;

  @override
  Widget build(BuildContext context) {
    final style = PNTypography.titleL.copyWith(
      color: Colors.white,
      fontSize: 17 * k,
      letterSpacing: 1.2 * k,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final groups = card.revealed ? card.number.split(' ') : ['••••', '••••', '••••', card.last4];
    return Text.rich(
      TextSpan(
        children: [
          for (var i = 0; i < groups.length; i++)
            TextSpan(
              text: i == groups.length - 1 ? groups[i] : '${groups[i]} ',
              style: card.revealed && i.isOdd ? style.copyWith(color: PNPalette.lilac) : null,
            ),
        ],
      ),
      style: style,
      semanticsLabel: card.revealed ? 'Card number ${card.number}' : 'Card number ending ${card.last4}',
    );
  }
}

/// Small caps label over a value: EXPIRY DATE / CVV.
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value, required this.k, this.color});
  final String label;
  final String value;
  final double k;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: PNTypography.caption3.copyWith(
            color: Colors.white.withValues(alpha: .7),
            fontSize: 8.5 * k,
            letterSpacing: .6 * k,
          ),
        ),
        SizedBox(height: 2 * k),
        Text(
          value,
          style: PNTypography.bodySemi.copyWith(
            color: color ?? Colors.white,
            fontSize: 13 * k,
            letterSpacing: .8 * k,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

/// Keeps 25% of the original saturation.
const _desaturate25 = <double>[
  0.25 + 0.75 * 0.2126, 0.75 * 0.7152, 0.75 * 0.0722, 0, 0, //
  0.75 * 0.2126, 0.25 + 0.75 * 0.7152, 0.75 * 0.0722, 0, 0, //
  0.75 * 0.2126, 0.75 * 0.7152, 0.25 + 0.75 * 0.0722, 0, 0, //
  0, 0, 0, 1, 0, //
];

/// Figma "Status" chip: white 5% glass pill (r40), 8×4 padding, Poppins
/// SemiBold Italic 11 (Chips/11). Text colour carries the state.
class _StateChip extends StatelessWidget {
  const _StateChip({required this.card});
  final CardController card;

  @override
  Widget build(BuildContext context) {
    final muted = Colors.white.withValues(alpha: .8);
    final (String label, Color tint, PNGlyph? icon) = switch (card.status) {
      CardStatus.inactive => ('Inactive', muted, null),
      CardStatus.active => ('Active', PNPalette.neon, null),
      CardStatus.blocked || CardStatus.blockedForGood => ('Blocked', PNPalette.dangerDarkText, PNGlyph.minusCircle),
      CardStatus.cancelled => ('Cancelled', muted, null),
      CardStatus.suspended => ('Suspended', muted, null),
      CardStatus.none => ('', Colors.transparent, null),
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(40),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: PNBlur.chip, sigmaY: PNBlur.chip),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .05),
            borderRadius: BorderRadius.circular(40),
            border: Border.all(color: Colors.white.withValues(alpha: .42)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[PNIcon(icon, size: 12, color: tint), const SizedBox(width: 4)],
              Text(label, style: PNTypography.chip.copyWith(color: tint)),
            ],
          ),
        ),
      ),
    );
  }
}

/// No card yet: a dashed outline with "Get your free debit card" in the visible strip.
class _OrderSlot extends StatelessWidget {
  const _OrderSlot({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: 'Get your free debit card',
      child: CustomPaint(
        painter: _DashedRRect(Colors.white.withValues(alpha: .4)),
        child: AspectRatio(
          aspectRatio: CardPocket.aspect,
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.only(top: 22),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PNIcon(PNGlyph.card, size: 18, color: Colors.white),
                  const SizedBox(width: 8),
                  Text('Get your free debit card', style: PNTypography.bodySemi.copyWith(color: Colors.white)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedRRect extends CustomPainter {
  _DashedRRect(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, d + 6), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) => old.color != color;
}

/// What a button (or row) under the card opens.
enum CardAction { block, unblock, activate, changePin, newCard, support }

/// Under the open card: the buttons for its state, a line about it, and the
/// card's details.
class CardActions extends StatelessWidget {
  const CardActions({super.key, required this.card, required this.onAction});

  final CardController card;
  final ValueChanged<CardAction> onAction;

  @override
  Widget build(BuildContext context) {
    final s = card.status;
    final info = _Action(
      icon: card.revealed ? PNGlyph.eyeOff : PNGlyph.eye,
      label: card.revealed ? 'Hide Info' : 'Card Info',
      onTap: card.canReveal || card.revealed ? card.toggleReveal : null,
    );
    final buttons = switch (s) {
      CardStatus.inactive => [
        _Action(icon: PNGlyph.minusCircle, label: 'Block', onTap: () => onAction(CardAction.block)),
        info,
        _Action(icon: PNGlyph.zap, label: 'Activate', onTap: () => onAction(CardAction.activate)),
      ],
      CardStatus.active => [
        _Action(icon: PNGlyph.minusCircle, label: 'Block', onTap: () => onAction(CardAction.block)),
        info,
        _Action(icon: PNGlyph.lock, label: 'Change PIN', onTap: () => onAction(CardAction.changePin)),
      ],
      CardStatus.blocked => [
        _Action(icon: PNGlyph.minusCircle, label: 'Unblock', onTap: () => onAction(CardAction.unblock)),
        const _Action(icon: PNGlyph.eye, label: 'Card Info', onTap: null),
        const _Action(icon: PNGlyph.lock, label: 'Change PIN', onTap: null),
      ],
      CardStatus.blockedForGood => [
        _Action(icon: PNGlyph.plus, label: 'New Card', onTap: () => onAction(CardAction.newCard)),
      ],
      CardStatus.cancelled || CardStatus.suspended || CardStatus.none => const <Widget>[],
    };
    final line = switch (s) {
      CardStatus.inactive =>
        'Arriving by ${card.arrives}. Got it? Tap Activate and scan the QR on its letter.'
            '${card.virtualCard ? ' Until then, your virtual card works online.' : ''}',
      CardStatus.blockedForGood => 'This card is blocked for good. Get a new one anytime.',
      CardStatus.cancelled => 'The bank has cancelled this card.',
      CardStatus.suspended => 'The bank has paused this card for now.',
      _ => null,
    };
    final glyph = switch (s) {
      CardStatus.inactive => PNGlyph.truck,
      CardStatus.blockedForGood => PNGlyph.minusCircle,
      _ => PNGlyph.alertCircle,
    };
    final support = s == CardStatus.cancelled || s == CardStatus.suspended;
    final soft = Colors.white.withValues(alpha: .75);
    return LayoutBuilder(
      builder: (context, box) {
        // One left edge for everything under the buttons: the card's own text.
        final edge = 18 * box.maxWidth / 304;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (buttons.isNotEmpty) Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: buttons),
            if (line != null) ...[
              SizedBox(height: buttons.isEmpty ? 0 : 18),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: edge),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: PNIcon(glyph, size: 16, color: soft),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(line, style: PNTypography.caption1.copyWith(color: soft, fontSize: 13)),
                          if (support)
                            PNPressable(
                              onTap: () => onAction(CardAction.support),
                              semanticLabel: 'Contact support',
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Text(
                                  'Contact support',
                                  style: PNTypography.caption1Semi.copyWith(
                                    color: Colors.white,
                                    fontSize: 13,
                                    decoration: TextDecoration.underline,
                                    decorationColor: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            SizedBox(height: support ? 12 : 18),
            // The card's details: information, not a button.
            PNNativeGlass(
              radius: 22,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: edge, vertical: 12),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: _Detail(label: 'Card holder name', value: card.holderName),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: VerticalDivider(width: 1, thickness: 1, color: Colors.white.withValues(alpha: .18)),
                      ),
                      Expanded(
                        child: _Detail(label: 'Date of issue', value: card.issued),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A small label over a value, as plain text.
class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: PNTypography.caption2.copyWith(color: Colors.white.withValues(alpha: .7))),
      const SizedBox(height: 2),
      Text(value, style: PNTypography.bodySemi.copyWith(color: Colors.white)),
    ],
  );
}

/// Reports its child's size after layout whenever it changes (what's under
/// the card sets how far the panel drops).
class MeasureSize extends SingleChildRenderObjectWidget {
  const MeasureSize({super.key, required this.onChange, required super.child});
  final ValueChanged<Size> onChange;

  @override
  RenderObject createRenderObject(BuildContext context) => _MeasureBox(onChange);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _MeasureBox).onChange = onChange;
}

class _MeasureBox extends RenderProxyBox {
  _MeasureBox(this.onChange);
  ValueChanged<Size> onChange;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _last) return;
    _last = size;
    final s = size;
    WidgetsBinding.instance.addPostFrameCallback((_) => onChange(s));
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});

  final PNGlyph icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    // Disabled: 35%, and it does nothing.
    return Opacity(
      opacity: onTap == null ? .35 : 1,
      child: PNPressable(
        onTap: onTap,
        scale: .92,
        semanticLabel: onTap == null ? '$label, not available' : label,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PNNativeGlass(
              width: 50,
              height: 50,
              interactive: onTap != null,
              child: Center(child: PNIcon(icon, size: 22, color: Colors.white)),
            ),
            const SizedBox(height: 6),
            Text(label, style: PNTypography.caption2Medium.copyWith(color: Colors.white)),
          ],
        ),
      ),
    );
  }
}
