import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../transfer/flow_ui.dart';
import '../transfer/transfer_keypad.dart' show SlideToSend;
import 'card_art.dart';
import 'card_questions.dart';
import 'onboarding_data.dart';
import 'onboarding_ui.dart';

/// "Order your card": pick the card and the name on it, where to send it,
/// when to start using it, then slide to order.
class CardOrderView extends StatefulWidget {
  const CardOrderView({super.key, required this.flow});
  final Onboarding flow;

  @override
  State<CardOrderView> createState() => _CardOrderViewState();
}

class _CardOrderViewState extends State<CardOrderView> {
  Onboarding get _f => widget.flow;

  late final _questions = CardQuestions(order: _f.cardOrder, livesAt: _f.livesAt, onChanged: _f.changed);

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final step = _f.cardStep;
    final List<Widget> body;
    Widget? dock;
    if (step != CardStep.review) {
      body = _questions.body(context);
      dock = _questions.dock();
    } else {
      body = [
        const FlowQuestion(
          key: ValueKey('card-review'),
          title: 'Ready to order',
          subtitle: 'Tap any answer to change it.',
        ),
      ];
      dock = FlowPanel(
        child: Column(
          key: const ValueKey('order'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('Card fee', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                ),
                Text('Free', style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24)),
              ],
            ),
            const SizedBox(height: 12),
            SlideToSend(label: 'Slide to order', onComplete: _f.cardOrdered),
          ],
        ),
      );
    }
    return Column(
      children: [
        FlowHeader(title: 'Order your', accent: ' card', onClose: () => _f.go(ObScreen.home)),
        Expanded(
          child: ObConversation(stepKey: step, dock: dock, children: [...pinsThen(_questions.pins()), ...body]),
        ),
      ],
    );
  }
}

/// "Your card is on its way".
class CardOnItsWay extends StatelessWidget {
  const CardOnItsWay({super.key, required this.flow});
  final Onboarding flow;

  @override
  Widget build(BuildContext context) => ObMoment(
    topGap: 50,
    top: Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Transform.rotate(
        angle: -6 * 3.1415926535 / 180,
        child: PrimeCardArt(design: flow.design, nameOnCard: flow.nameOnCard, width: 150),
      ),
    ),
    title: 'Your card is',
    accent: 'on its way',
    text: [
      flow.activation == Activation.now
          ? 'Your virtual card is ready for online payments now.'
          : 'Activate it in the app when it arrives.',
      'It arrives in 2–3 working days. It’s numberless: the card number, expiry and CVV live safely in the app.',
    ].join(' '),
    button: 'Go to Home',
    onButton: () => flow.go(ObScreen.home),
  );
}
