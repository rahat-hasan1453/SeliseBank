import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import 'frost_add_data.dart';

/// The small card badge: VISA wordmark or the two Mastercard circles on the
/// card's gradient.
class FrostCardBadge extends StatelessWidget {
  const FrostCardBadge(this.card, {super.key, this.large = false});

  final FrostSavedCard card;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final w = large ? 52.0 : 46.0, h = large ? 34.0 : 30.0;
    return Container(
      width: w,
      height: h,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(7),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [card.from, card.to]),
        border: Border.all(color: const Color(0x40FFFFFF), width: .6),
      ),
      child: card.brand != 'mastercard'
          ? Text(card.brandName, style: PNFrost.style(11, FontWeight.w800, color: Colors.white, tracking: .6))
          : SizedBox(
              width: 24,
              height: 15,
              child: Stack(
                children: [
                  Positioned(left: 0, child: _dot(const Color(0xFFEB001B))),
                  Positioned(left: 9, child: _dot(const Color(0xFFF79E1B).withValues(alpha: .95))),
                ],
              ),
            ),
    );
  }

  Widget _dot(Color c) => Container(
    width: 15,
    height: 15,
    decoration: BoxDecoration(shape: BoxShape.circle, color: c),
  );
}

/// The frosted rounded card used by every Add money step.
class FrostGlass extends StatelessWidget {
  const FrostGlass({super.key, required this.child, this.radius = 20, this.padding});

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: PNFrost.cardBase,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: const Color(0x1FFFFFFF)),
    ),
    child: child,
  );
}

class FrostAddLabel extends StatelessWidget {
  const FrostAddLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted));
}
