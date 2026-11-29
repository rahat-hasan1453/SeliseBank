import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';

const _blue = Color(0xFF9DB8FF);
const _ink = Color(0xFF0B1230);

/// Scan QR | My QR (prototype `.qseg`, order swapped by the user): the blue pill
/// springs across. Used on My QR and inside the scanner.
class FrostScanSegment extends StatelessWidget {
  const FrostScanSegment({required this.scan, required this.onChanged});
  final bool scan;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tab(bool isScan, List<List<dynamic>> icon, String label) {
      final on = scan == isScan;
      final c = on ? _ink : Colors.white.withValues(alpha: .65);
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(isScan),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                HugeIcon(icon: icon, color: c, size: 18),
                const SizedBox(width: 8),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 250),
                  style: PNFrost.style(15, FontWeight.w600, color: c),
                  child: Text(label),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      padding: const EdgeInsets.all(4),
      height: 50,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        color: Colors.white.withValues(alpha: .06),
        border: Border.all(color: Colors.white.withValues(alpha: .1)),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutBack,
            alignment: scan ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: .5,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(color: _blue, borderRadius: BorderRadius.circular(21)),
              ),
            ),
          ),
          Row(
            children: [
              tab(true, HugeIcons.strokeRoundedScan, 'Scan QR'),
              tab(false, HugeIcons.strokeRoundedQrCode, 'My QR'),
            ],
          ),
        ],
      ),
    );
  }
}
