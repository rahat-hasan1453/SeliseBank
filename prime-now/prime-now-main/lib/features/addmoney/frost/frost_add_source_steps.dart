import 'package:flutter/material.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_form.dart';
import 'frost_add_data.dart';

/// Own bank: "Which card?" — a card (16 digits) or account (13 digits)
/// number, then "Is this yours?" before going on.
class FrostAddNumberStep extends StatelessWidget {
  const FrostAddNumberStep({
    super.key,
    required this.account,
    required this.number,
    required this.onAccount,
    required this.onChanged,
    required this.onMine,
  });

  final bool account;
  final TextEditingController number;
  final ValueChanged<bool> onAccount;
  final VoidCallback onChanged;
  final VoidCallback onMine;

  int get _len => account ? 13 : 16;

  @override
  Widget build(BuildContext context) {
    final full = number.text.length == _len;
    final last4 = full ? number.text.substring(_len - 4) : '';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        FrostH1(account ? 'Which account?' : 'Which card?'),
        const SizedBox(height: 14),
        FrostChoice(
          options: const ['Account', 'Card'],
          value: account ? 'Account' : 'Card',
          onPick: (v) => onAccount(v == 'Account'),
        ),
        const SizedBox(height: 12),
        FrostField(
          label: account ? 'Account number · 13 digits' : 'Card number · 16 digits',
          controller: number,
          digits: true,
          maxLength: _len,
          autofocus: true,
          onChanged: (_) => onChanged(),
        ),
        if (full) ...[
          const SizedBox(height: 14),
          FrostCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  frostCardHolder.toUpperCase(),
                  style: PNFrost.style(12, FontWeight.w600, color: PNFrost.textMuted, tracking: 0.8),
                ),
                const SizedBox(height: 4),
                Text(
                  account ? '${Brand.bank} Savings ··$last4' : '${Brand.bank} Mastercard ··$last4 · Credit card',
                  style: PNFrost.style(15, FontWeight.w600),
                ),
                const SizedBox(height: 14),
                Text('Is this yours?', style: PNFrost.style(18, FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  'You can only add money from your own cards and accounts.',
                  style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(child: _Btn('Yes, that’s mine', primary: true, onTap: onMine)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Btn('No, edit number', onTap: () {
                        number.clear();
                        onChanged();
                      }),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(
          'Account numbers are 13 digits, card numbers 16.',
          style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
        ),
      ],
    );
  }
}

/// A new card: expiry and CVV, asked once; optionally saved.
class FrostAddCardSecStep extends StatelessWidget {
  const FrostAddCardSecStep({
    super.key,
    required this.last4,
    required this.expiry,
    required this.cvv,
    required this.save,
    required this.onSave,
    required this.onChanged,
  });

  final String last4;
  final TextEditingController expiry, cvv;
  final bool save;
  final ValueChanged<bool> onSave;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
    children: [
      FrostH1('Expiry and CVV', sub: 'On the back of your Mastercard ··$last4. Asked once for a new card.'),
      const SizedBox(height: 16),
      Row(
        children: [
          Expanded(
            child: FrostField(
              label: 'Expiry (MM/YY)',
              controller: expiry,
              digits: true,
              maxLength: 4,
              hint: 'MMYY',
              autofocus: true,
              onChanged: (_) => onChanged(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FrostField(label: 'CVV', controller: cvv, digits: true, maxLength: 3, hint: '•••', onChanged: (_) => onChanged()),
          ),
        ],
      ),
      const SizedBox(height: 14),
      FrostToggleRow(title: 'Save this card', sub: 'Add from it in one tap next time', value: save, onChanged: onSave),
    ],
  );
}

/// Another bank: the secure payment page's choices (wallet, any card, net banking).
class FrostAddGatewayStep extends StatelessWidget {
  const FrostAddGatewayStep({super.key, required this.amount, required this.to, required this.pick, required this.onPick});

  final TextEditingController amount;
  final String to;
  final int pick;
  final ValueChanged<int> onPick;

  static const options = [
    ('bKash', 'Wallet · approve in the bKash app', 'bK', Color(0xFFE2136E)),
    ('Nagad', 'Wallet · approve in the Nagad app', 'N', Color(0xFFEC1C24)),
    ('Any bank’s card', 'VISA, Mastercard, Amex', '▭', Color(0xFF3949AB)),
    ('Net banking', 'Sign in to your other bank', '⌂', Color(0xFF00897B)),
  ];

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
    children: [
      Row(
        children: [
          const Icon(Icons.lock_outline_rounded, size: 16, color: Color(0xFF7BE89A)),
          const SizedBox(width: 6),
          Text('Secure payment page', style: PNFrost.style(12.5, FontWeight.w600, color: const Color(0xFF7BE89A))),
        ],
      ),
      const SizedBox(height: 10),
      FrostField(label: 'Adding to $to', controller: amount, digits: true, maxLength: 6, hint: 'Amount', prefix: Text('৳', style: PNFrost.style(18, FontWeight.w600))),
      const SizedBox(height: 18),
      const FrostLabel('Pay with'),
      const SizedBox(height: 10),
      for (var i = 0; i < options.length; i++) ...[
        FrostOption(
          title: options[i].$1,
          sub: options[i].$2,
          leading: FrostMono(options[i].$3, options[i].$4, size: 38),
          selected: i == pick,
          trailing: Icon(
            i == pick ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
            size: 20,
            color: i == pick ? const Color(0xFF9DB8FF) : PNFrost.textMuted,
          ),
          onTap: () => onPick(i),
        ),
        const SizedBox(height: 8),
      ],
      const SizedBox(height: 6),
      Text(
        'If the payment doesn’t go through, you’ll see why (for example, declined by your bank) and can try again.',
        style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted),
      ),
    ],
  );
}

class _Btn extends StatelessWidget {
  const _Btn(this.label, {required this.onTap, this.primary = false});

  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: primary ? PNFrost.text : const Color(0x12FFFFFF),
        borderRadius: BorderRadius.circular(22),
        border: primary ? null : Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: Text(
        label,
        style: PNFrost.style(13.5, FontWeight.w700, color: primary ? const Color(0xFF0B1230) : PNFrost.text),
      ),
    ),
  );
}
