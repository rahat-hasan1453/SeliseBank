import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import 'onboarding_data.dart';

/// The PHYSICAL card as it will arrive: it keeps its printed design on every
/// skin (only the app's own card follows the skin, see PocketCard).
///
/// A Prime NOW debit card, portrait and numberless, from the real artwork.
/// The purple card's image carries its chip, contactless mark, Prime NOW mark
/// and Mastercard; orange and black are backgrounds with exactly those, lifted
/// off the purple card (`marks.png`), laid over them. Switching designs only
/// changes the background.
/// On all three: the last four down the right edge and the name on the card.
/// No number, expiry or CVV: those live in the app.
class PrimeCardArt extends StatelessWidget {
  const PrimeCardArt({
    super.key,
    required this.design,
    required this.nameOnCard,
    this.width = 170,
    this.last4 = '0003',
  });
  final CardDesign design;
  final String nameOnCard;
  final double width;
  final String last4;

  /// 788 : 1208.
  static const aspect = 1208 / 788;

  @override
  Widget build(BuildContext context) {
    final w = width, h = w * aspect;
    return Semantics(
      label: '${design.label} card${nameOnCard.isEmpty ? '' : ', $nameOnCard'}',
      excludeSemantics: true,
      child: Container(
        width: w,
        height: h,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(w * .075),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: .4), offset: Offset(0, w * .08), blurRadius: w * .18),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(w * .075),
          child: Stack(
            children: [
              Positioned.fill(child: Image.asset(design.asset, fit: BoxFit.cover, gaplessPlayback: true)),
              // The purple card's own printed chip, contactless mark, Prime NOW
              // mark and Mastercard, lifted off it at its exact size and place.
              if (!design.printed)
                Positioned.fill(child: Image.asset('assets/card/marks.png', fit: BoxFit.fill, gaplessPlayback: true)),
              // The last four, down the right edge.
              Positioned(
                left: w * .932,
                top: h * .11,
                child: RotatedBox(
                  quarterTurns: 1,
                  child: Text(
                    last4,
                    style: PNTypography.caption3Semi.copyWith(
                      color: Colors.white.withValues(alpha: .9),
                      fontSize: w * .036,
                      letterSpacing: w * .004,
                      height: 1,
                    ),
                  ),
                ),
              ),
              if (nameOnCard.isNotEmpty)
                Positioned(
                  left: w * .04,
                  right: w * .04,
                  top: h * .37,
                  child: Text(
                    nameOnCard.toUpperCase(),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.fade,
                    style: PNTypography.bodyMedium.copyWith(
                      color: Colors.white,
                      fontSize: w * .052,
                      letterSpacing: w * .006,
                      height: 1,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The card's artwork, small and portrait (a pinned answer's icon).
class CardSwatch extends StatelessWidget {
  const CardSwatch(this.design, {super.key, this.width = 14});
  final CardDesign design;
  final double width;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(width * .2),
    child: Image.asset(design.asset, width: width, height: width * PrimeCardArt.aspect, fit: BoxFit.cover),
  );
}
