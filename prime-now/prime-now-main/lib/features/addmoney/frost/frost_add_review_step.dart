import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import 'frost_add_data.dart';
import 'frost_add_widgets.dart';

/// Step 3 · Review: from the card, to the account, and the total.
class FrostAddReviewStep extends StatelessWidget {
  const FrostAddReviewStep({super.key, required this.card, required this.to, required this.amount});

  final FrostSavedCard card;
  final FrostAccount to;
  final int amount;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      children: [
        FrostGlass(
          radius: 22,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: _Party(
                  tag: 'From',
                  name: card.label,
                  sub: '${card.type} · ${card.holder ?? frostCardHolder}',
                  lead: FrostCardBadge(card, large: true),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 38),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    height: 22,
                    child: CustomPaint(painter: _Connector(), size: const Size(2, 22)),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _Party(
                  tag: 'To',
                  name: to.name,
                  sub: '••${to.no} · ${Brand.bank}',
                  lead: Container(
                    width: 52,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: const Color(0xFF26272D), borderRadius: BorderRadius.circular(9)),
                    child: HugeIcon(icon: to.icon, size: 19, color: const Color(0xFFE6E8EE)),
                  ),
                ),
              ),
              const Divider(height: 1, thickness: 1, color: Color(0x14FFFFFF)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  children: [
                    _Line('Total amount', '৳${fmtTaka(amount)}', big: true),
                    const SizedBox(height: 10),
                    const _Line('Added fees', 'No charge'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Party extends StatelessWidget {
  const _Party({required this.tag, required this.name, required this.sub, required this.lead});

  final String tag, name, sub;
  final Widget lead;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      lead,
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tag.toUpperCase(), style: PNFrost.style(10, FontWeight.w500, color: PNFrost.textMuted, tracking: 0.6)),
            const SizedBox(height: 2),
            Text(name, style: PNFrost.style(15.5, FontWeight.w700)),
            const SizedBox(height: 1),
            Text(sub, style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
          ],
        ),
      ),
    ],
  );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.big = false});

  final String label, value;
  final bool big;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: PNFrost.style(13.5, FontWeight.w400, color: PNFrost.textSoft)),
      Text(value, style: PNFrost.style(big ? 18 : 13.5, big ? FontWeight.w700 : FontWeight.w500)),
    ],
  );
}

class _Connector extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x4DFFFFFF)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (double y = 2; y < size.height; y += 5) {
      canvas.drawLine(Offset(1, y), Offset(1, y + 1.5), p);
    }
  }

  @override
  bool shouldRepaint(_Connector old) => false;
}
