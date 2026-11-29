import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';

/// Scan QR | My QR (prototype `.qseg`, order swapped by the user), in the
/// shared frosted-glass segment ([PNFrostSegment]).
class FrostScanSegment extends StatelessWidget {
  const FrostScanSegment({super.key, required this.scan, required this.onChanged});
  final bool scan;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: PNFrostSegment(
        labels: const ['Scan QR', 'My QR'],
        icons: [HugeIcons.strokeRoundedScan, HugeIcons.strokeRoundedQrCode],
        index: scan ? 0 : 1,
        onChanged: (i) => onChanged(i == 0),
      ),
    );
  }
}
