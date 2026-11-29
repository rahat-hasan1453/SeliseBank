import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import 'frost_scan_data.dart';

/// History (prototype `#qhs`): a bottom sheet over My QR listing what was
/// added, sent and paid. The newest line is first.
Future<void> showFrostScanHistory(BuildContext context, List<FrostScanHistoryItem> items) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 450),
    pageBuilder: (_, _, _) => _Sheet(items),
    transitionBuilder: (_, a, _, child) {
      final c = CurvedAnimation(parent: a, curve: const Cubic(.3, 1.15, .5, 1), reverseCurve: Curves.easeInCubic);
      return Stack(
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: a,
              child: const ColoredBox(color: Color(0x99020410)),
            ),
          ),
          SlideTransition(
            position: Tween(begin: const Offset(0, 1.05), end: Offset.zero).animate(c),
            child: child,
          ),
        ],
      );
    },
  );
}

class _Sheet extends StatelessWidget {
  const _Sheet(this.items);
  final List<FrostScanHistoryItem> items;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(maxHeight: mq.size.height * .78),
          padding: EdgeInsets.only(top: 10, bottom: 30 + mq.padding.bottom * 0),
          decoration: const BoxDecoration(
            color: Color(0xFF11131B),
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
            border: Border(top: BorderSide(color: Color(0x24FFFFFF))),
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .2),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 12, bottom: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('History', style: PNFrost.style(17, FontWeight.w600)),
                        GestureDetector(
                          onTap: () => Navigator.of(context).pop(),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: .08),
                            ),
                            child: const Center(
                              child: HugeIcon(icon: HugeIcons.strokeRoundedCancel01, color: Colors.white, size: 16),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (var i = 0; i < items.length; i++) _Line(items[i], first: i == 0),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.item, {required this.first});
  final FrostScanHistoryItem item;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final base = PNFrost.style(14, FontWeight.w500);
    final bold = PNFrost.style(14, FontWeight.w700);
    final sent = item.amount != null;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: first ? null : const Border(top: BorderSide(color: Color(0x12FFFFFF))),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .07)),
            child: Center(
              child: HugeIcon(icon: item.icon, color: Colors.white, size: 18),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    style: base,
                    children: [
                      TextSpan(text: item.title),
                      TextSpan(text: item.name, style: bold),
                      TextSpan(text: item.suffix),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Text(item.sub, style: PNFrost.style(11.5, FontWeight.w400, color: Colors.white.withValues(alpha: .5))),
              ],
            ),
          ),
          if (sent)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(item.amount!, style: PNFrost.style(14, FontWeight.w700, color: const Color(0xFFFF8A6B))),
                const SizedBox(height: 3),
                Text(
                  item.note ?? '',
                  style: PNFrost.style(11.5, FontWeight.w500, color: Colors.white.withValues(alpha: .45)),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
