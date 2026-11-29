import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../transfer/flow_ui.dart';
import 'address_sheet.dart';
import 'card_art.dart';
import 'onboarding_data.dart';
import 'onboarding_ui.dart';

/// The three card questions (shared by onboarding's "Order your card" and a
/// re-issue): their pins, the question being asked and its dock. [livesAt]
/// is where the customer lives now; [onChanged] rebuilds the flow.
class CardQuestions {
  const CardQuestions({required this.order, required this.livesAt, required this.onChanged});

  final CardOrder order;
  final String livesAt;
  final VoidCallback onChanged;

  void _go(CardStep s) {
    order.step = s;
    onChanged();
  }

  void _answered() => _go(order.next);

  /// Answered questions, each tappable to change.
  List<Widget> pins() {
    final step = order.step;
    return [
      if (step != CardStep.design)
        PinnedCard(
          key: const ValueKey('c-design'),
          label: 'Card',
          leading: Center(child: CardSwatch(order.design)),
          value: '${order.design.label} debit card',
          detail: order.nameOnCard,
          onEdit: () => _go(CardStep.design),
        ),
      if (order.delivery case final d? when step != CardStep.deliver)
        PinnedCard(
          key: const ValueKey('c-deliver'),
          label: 'Deliver to',
          leading: pinGlyph(PNGlyph.truck),
          value: d == Delivery.present ? 'Where I live now' : 'Another address',
          detail: d == Delivery.present ? livesAt : order.deliveryAddress?.line,
          onEdit: () => _go(CardStep.deliver),
        ),
      if (order.activation case final a? when step != CardStep.activation)
        PinnedCard(
          key: const ValueKey('c-act'),
          label: 'Start using it',
          leading: pinGlyph(PNGlyph.zap),
          value: a == Activation.now ? 'Online, right away' : 'When the card arrives',
          onEdit: () => _go(CardStep.activation),
        ),
    ];
  }

  Future<void> _elsewhere(BuildContext context) async {
    final a = await showAddressSheet(context, title: 'Deliver to');
    if (a == null) return;
    order
      ..delivery = Delivery.other
      ..deliveryAddress = a;
    _answered();
  }

  /// The question being asked (empty once all are answered).
  List<Widget> body(BuildContext context) {
    final c = context.pn.colors;
    switch (order.step) {
      case CardStep.design:
        return [
          const FlowQuestion(key: ValueKey('design-q'), title: 'Pick your card'),
          const SizedBox(height: 18),
          Center(
            child: PrimeCardArt(design: order.design, nameOnCard: order.nameOnCard, width: 200),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final d in CardDesign.values)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: PNPressable(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      order.design = d;
                      onChanged();
                    },
                    scale: .9,
                    semanticLabel: '${d.label}${d == order.design ? ', selected' : ''}',
                    child: AnimatedContainer(
                      duration: PNMotion.fast,
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: d == order.design ? Colors.white : Colors.white.withValues(alpha: .15),
                            spreadRadius: d == order.design ? 3 : 2,
                          ),
                        ],
                      ),
                      child: _Dot(d),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${order.design.label} · numberless Mastercard debit',
            textAlign: TextAlign.center,
            style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
          ),
        ];
      case CardStep.deliver:
        return [
          const FlowQuestion(key: ValueKey('deliver-q'), title: 'Where should we send it?'),
          const SizedBox(height: 16),
          ChoiceList<Delivery>(
            key: const ValueKey('deliver-list'),
            items: [
              (value: Delivery.present, title: 'Where I live now', line: livesAt, tag: null),
              (value: Delivery.other, title: 'Another address', line: 'An office or somewhere else', tag: null),
            ],
            onPick: (d) {
              if (d == Delivery.other) {
                _elsewhere(context);
                return;
              }
              order
                ..delivery = Delivery.present
                ..deliveryAddress = null;
              _answered();
            },
          ),
        ];
      case CardStep.activation:
        return [
          const FlowQuestion(
            key: ValueKey('act-q'),
            title: 'When do you want to start using it?',
            subtitle: 'It arrives in 2–3 working days either way.',
          ),
          const SizedBox(height: 16),
          ChoiceList<Activation>(
            key: const ValueKey('act-list'),
            items: const [
              (
                value: Activation.now,
                title: 'Online, right away',
                line: 'A virtual card now for online shopping; the plastic card for shops and ATMs when it arrives',
                tag: null,
              ),
              (
                value: Activation.onArrival,
                title: 'When the card arrives',
                line: 'Everything switches on once you activate the plastic card',
                tag: null,
              ),
            ],
            onPick: (a) {
              order.activation = a;
              _answered();
            },
          ),
        ];
      case CardStep.review:
        return const [];
    }
  }

  /// The docked "Name on card" field while picking the card; null otherwise.
  Widget? dock() {
    if (order.step != CardStep.design) return null;
    return ObField(
      key: const ValueKey('card-name'),
      hint: 'Name on card',
      label: 'Name on card',
      initial: order.nameOnCard,
      autofocus: false,
      capitalization: TextCapitalization.characters,
      formatters: const [CardNameFormatter()],
      valid: validCardName,
      note: (v) => 'Up to 20 letters. No symbols.',
      onChanged: (v) {
        if (v == order.nameOnCard) return;
        order.nameOnCard = v;
        onChanged();
      },
      onSubmit: (v) {
        order.nameOnCard = v.trim();
        _answered();
      },
    );
  }
}

/// A colour circle: only the card's background, its artwork scaled up and
/// anchored on the plain middle of the card (no chip, logo or Mastercard).
class _Dot extends StatelessWidget {
  const _Dot(this.design);
  final CardDesign design;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: OverflowBox(
      maxWidth: 34 * 3.3,
      maxHeight: 34 * 3.3 * PrimeCardArt.aspect,
      // Like CSS `background-position: 50% 58%`.
      alignment: const Alignment(0, .16),
      child: Image.asset(design.asset, width: 34 * 3.3, fit: BoxFit.cover),
    ),
  );
}

/// Capitals and spaces only, up to 20.
class CardNameFormatter extends TextInputFormatter {
  const CardNameFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var t = newValue.text.toUpperCase().replaceAll(RegExp('[^A-Z ]'), '').replaceAll(RegExp(' {2,}'), ' ');
    if (t.length > 20) t = t.substring(0, 20);
    return TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
  }
}
