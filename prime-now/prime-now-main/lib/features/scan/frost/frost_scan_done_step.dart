import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:lottie/lottie.dart';

import '../../../design_system/design_system.dart';
import 'frost_scan_data.dart';

/// Done (prototype `#paydone`): the Lottie check, "Payment successful", the
/// amount, who it went to, From / Reference / Date, Share receipt and Done.
class FrostScanDoneStep extends StatelessWidget {
  const FrostScanDoneStep({super.key, required this.receipt, required this.onDone});

  final FrostScanReceipt receipt;
  final VoidCallback onDone;

  /// Pushes the done screen; completes when it is closed with Done.
  static Future<void> open(BuildContext context, FrostScanReceipt receipt) {
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (ctx, _, _) => FrostScanDoneStep(receipt: receipt, onDone: () => Navigator.of(ctx).pop()),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ),
    );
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
                    Center(child: Text('Payment successful', style: PNFrost.style(20, FontWeight.w700))),
                    const SizedBox(height: 10),
                    Center(
                      child: Text(
                        '৳ ${fmtPaisa(receipt.amount)}',
                        style: PNFrost.style(44, FontWeight.w700, height: 1.1),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Center(
                      child: Text(
                        'to $frostMerchantName · ${frostMerchantPlace.split(',').first}',
                        style: PNFrost.style(15, FontWeight.w400, color: PNFrost.textSoft),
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
                          _Row('From', receipt.from),
                          _Row('Reference', receipt.reference, top: true),
                          _Row('Date', receipt.stamp, top: true),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + mq.padding.bottom),
                child: Row(
                  children: [
                    Expanded(
                      child: PNPressable(
                        onTap: () => showPNToast(context, 'Receipt share sheet opens'),
                        semanticLabel: 'Share receipt',
                        child: Container(
                          height: 52,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .08),
                            borderRadius: BorderRadius.circular(26),
                            border: Border.all(color: Colors.white.withValues(alpha: .12)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const HugeIcon(icon: HugeIcons.strokeRoundedShare01, color: Colors.white, size: 18),
                              const SizedBox(width: 8),
                              Text('Share receipt', style: PNFrost.style(15, FontWeight.w600)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: PNPressable(
                        onTap: onDone,
                        semanticLabel: 'Done',
                        child: Container(
                          height: 52,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFF9DB8FF),
                            borderRadius: BorderRadius.circular(26),
                          ),
                          child: Text(
                            'Done',
                            style: PNFrost.style(15, FontWeight.w700, color: const Color(0xFF0B1230)),
                          ),
                        ),
                      ),
                    ),
                  ],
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
