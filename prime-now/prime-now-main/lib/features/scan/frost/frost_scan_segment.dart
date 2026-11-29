import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';

/// Scan QR | My QR (prototype `.qseg`, order swapped by the user), in frosted
/// glass: a blurred, faintly lit track with a bright rim, and a lighter glass
/// pill that springs across under the chosen tab.
class FrostScanSegment extends StatelessWidget {
  const FrostScanSegment({super.key, required this.scan, required this.onChanged});
  final bool scan;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tab(bool isScan, List<List<dynamic>> icon, String label) {
      final on = scan == isScan;
      final c = on ? Colors.white : Colors.white.withValues(alpha: .6);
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
                  style: PNFrost.style(15, on ? FontWeight.w700 : FontWeight.w600, color: c),
                  child: Text(label),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(25),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            padding: const EdgeInsets.all(4),
            height: 50,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(25),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.white.withValues(alpha: .10), Colors.white.withValues(alpha: .03)],
              ),
              border: Border.all(color: Colors.white.withValues(alpha: .16)),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedAlign(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutBack,
                  alignment: scan ? Alignment.centerLeft : Alignment.centerRight,
                  child: const FractionallySizedBox(widthFactor: .5, heightFactor: 1, child: _GlassPill()),
                ),
                Row(
                  children: [
                    tab(true, HugeIcons.strokeRoundedScan, 'Scan QR'),
                    tab(false, HugeIcons.strokeRoundedQrCode, 'My QR'),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The chosen tab's pill: lighter frosted glass with a bright rim, a top
/// highlight and a soft shadow under it.
class _GlassPill extends StatelessWidget {
  const _GlassPill();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(21),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white.withValues(alpha: .16), Colors.white.withValues(alpha: .06)],
      ),
      border: Border.all(color: Colors.white.withValues(alpha: .24)),
      boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 12, offset: Offset(0, 4))],
    ),
    child: DecoratedBox(
      // The glass's top edge catching light.
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(21),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.center,
          colors: [Colors.white.withValues(alpha: .10), Colors.white.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}
