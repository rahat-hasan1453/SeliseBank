import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import 'frost_add_data.dart';

/// Step 5 · Done: the money is in. Green glow, the Lottie check, a short
/// receipt and "Done".
class FrostAddDoneStep extends StatelessWidget {
  const FrostAddDoneStep({
    super.key,
    required this.card,
    required this.to,
    required this.amount,
    required this.reference,
    required this.when,
    required this.onDone,
  });

  final FrostSavedCard card;
  final FrostAccount to;
  final int amount;
  final String reference;
  final DateTime when;
  final VoidCallback onDone;

  String get _stamp {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final h = when.hour % 12 == 0 ? 12 : when.hour % 12;
    final mm = when.minute.toString().padLeft(2, '0');
    return '$h:$mm ${when.hour < 12 ? 'AM' : 'PM'} · ${when.day.toString().padLeft(2, '0')} ${m[when.month - 1]} ${when.year}';
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: PNFrost.canvas,
      body: Stack(
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 380,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.6),
                  radius: 1.0,
                  colors: [Color(0x663CC765), Color(0x00040716)],
                ),
              ),
            ),
          ),
          Column(
            children: [
              Expanded(
                child: ListView(
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(16, mq.padding.top + 56, 16, 12),
                  children: [
                    Center(
                      child: SizedBox(
                        height: 104,
                        width: 104,
                        child: OverflowBox(
                          maxHeight: 320,
                          maxWidth: 320,
                          child: Lottie.asset(
                            'assets/transfer_frost/success.json',
                            repeat: false,
                            height: 320,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Center(child: Text('৳${fmtTaka(amount)}', style: PNFrost.style(44, FontWeight.w700, height: 1.1))),
                    const SizedBox(height: 4),
                    Center(
                      child: Text(
                        'added to ${to.name}',
                        style: PNFrost.style(15, FontWeight.w400, color: PNFrost.textSoft),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: Text(
                        '$_stamp · Ref $reference',
                        style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: PNFrost.cardBase,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0x1FFFFFFF)),
                      ),
                      child: Column(
                        children: [
                          _Row('From', card.label),
                          _Row('To', '${to.label} · ${Brand.bank}', top: true),
                          _Row('Added fees', 'No charge', top: true),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + mq.padding.bottom),
                child: PNPressable(
                  onTap: onDone,
                  semanticLabel: 'Done',
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: const Color(0xFF9DB8FF), borderRadius: BorderRadius.circular(26)),
                    child: Text('Done', style: PNFrost.style(15, FontWeight.w700, color: const Color(0xFF0B1A5C))),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.top = false});

  final String label, value;
  final bool top;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(
      border: top ? const Border(top: BorderSide(color: Color(0x14FFFFFF))) : null,
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: PNFrost.style(13.5, FontWeight.w400, color: PNFrost.textSoft)),
        Flexible(
          child: Text(value, textAlign: TextAlign.right, style: PNFrost.style(13.5, FontWeight.w600)),
        ),
      ],
    ),
  );
}
