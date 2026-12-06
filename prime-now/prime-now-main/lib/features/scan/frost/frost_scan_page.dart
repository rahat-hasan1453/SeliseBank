import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';
import 'frost_scan_camera_step.dart';
import 'frost_scan_carousel.dart';
import 'frost_scan_data.dart';
import 'frost_scan_done_step.dart';
import 'frost_scan_history_sheet.dart';
import 'frost_scan_segment.dart';

/// The Scan & Pay tab page (prototype `#qr`): shown in place of Home while the
/// nav's Scan tab is active; the nav stays on top. My QR: the account QR
/// carousel and receive tools. The Scan QR segment opens the scanner (next
/// milestone). Spec: docs/scan-pay-spec/.
class FrostScanPage extends StatefulWidget {
  const FrostScanPage({super.key, required this.onToast, this.onBack});

  final ValueChanged<String> onToast;

  /// Set only for Profile → My QR: the page is titled My QR, has no Scan QR /
  /// My QR tabs and shows a back button (the bottom nav is not over it).
  final VoidCallback? onBack;

  /// Profile → My QR, pushed as its own page; back returns to Profile.
  static Future<void> openMyQr(BuildContext context) => Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        backgroundColor: PNFrost.canvas,
        body: FrostScanPage(onToast: (m) => showPNToast(context, m), onBack: () => Navigator.of(context).pop()),
      ),
    ),
  );

  @override
  State<FrostScanPage> createState() => _FrostScanPageState();
}

class _FrostScanPageState extends State<FrostScanPage> {
  static const _blue = Color(0xFF9DB8FF);
  int _acc = 0;

  /// Scan QR is the default tab: the page opens straight into the scanner.
  late bool _scanSeg = widget.onBack == null;
  bool _swap = false; // the info text fades while it changes
  Timer? _t;
  final _history = List<FrostScanHistoryItem>.of(frostScanHistorySeed);

  @override
  void initState() {
    super.initState();
    if (widget.onBack != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openScanner();
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _changed(int i) {
    setState(() => _swap = true);
    _t?.cancel();
    _t = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      setState(() {
        _acc = i;
        _swap = false;
      });
    });
  }

  void _seg(bool scan) {
    setState(() => _scanSeg = scan);
    // The scanner opens 260 ms after the pill lands.
    if (scan) _openScanner(const Duration(milliseconds: 260));
  }

  /// Opens the scanner; coming back, the pill returns to My QR.
  void _openScanner([Duration delay = Duration.zero]) {
    {
      Timer(delay, () async {
        if (!mounted) return;
        final receipt = await FrostScanCameraStep.open(context);
        if (mounted) setState(() => _scanSeg = false);
        if (receipt == null || !mounted) return;
        await FrostScanDoneStep.open(context, receipt);
        if (!mounted) return;
        // Done adds the payment to History.
        setState(
          () => _history.insert(
            0,
            FrostScanHistoryItem(
              title: 'Paid ',
              name: frostMerchantName,
              sub: 'Just now · ${receipt.from.split(' ••').first}',
              amount: '- ৳ ${fmtPaisa(receipt.amount)}',
              note: 'QR payment',
            ),
          ),
        );
        widget.onToast('Payment added to history');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final top = mq.padding.top;
    final acc = frostQrAccounts[_acc];
    final header = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          if (widget.onBack != null) ...[
            _GlassCircle(icon: HugeIcons.strokeRoundedArrowLeft02, label: 'Back', onTap: widget.onBack!),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.onBack == null ? 'Scan & Pay' : 'My QR',
                  style: PNFrost.style(24, FontWeight.w600, tracking: -.4),
                ),
                if (widget.onBack == null) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Swipe to receive into another account',
                    style: PNFrost.style(13, FontWeight.w400, color: Colors.white.withValues(alpha: .6)),
                  ),
                ],
              ],
            ),
          ),
          _GlassCircle(
            icon: HugeIcons.strokeRoundedClock01,
            label: 'History',
            onTap: () => showFrostScanHistory(context, _history),
          ),
        ],
      ),
    );
    final group = <Widget>[
      FrostQrCarousel(onChanged: _changed),
      const SizedBox(height: 16),
      AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: _swap ? 0 : 1,
        child: Column(
          children: [
            Text(acc.name.replaceAll('{bank}', Brand.bank), style: PNFrost.style(18, FontWeight.w600)),
            const SizedBox(height: 3),
            Text(
              '${Brand.bank} · A/C ${acc.no}',
              style: PNFrost.style(13, FontWeight.w400, color: Colors.white.withValues(alpha: .6)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _Dots(count: frostQrAccounts.length, index: _acc),
    ];
    final card = Container(
      margin: EdgeInsets.fromLTRB(16, widget.onBack == null ? 22 : 0, 16, 0),
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Colors.white.withValues(alpha: .1)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white.withValues(alpha: .08), Colors.white.withValues(alpha: .03)],
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _Action(
                icon: HugeIcons.strokeRoundedLink01,
                label: 'Copy link',
                onTap: () => widget.onToast('Link copied · ${acc.name.replaceAll('{bank}', Brand.bank)}'),
              ),
              _Action(
                icon: HugeIcons.strokeRoundedShare01,
                label: 'Share',
                onTap: () => widget.onToast('Share sheet opens · ${acc.name.replaceAll('{bank}', Brand.bank)}'),
              ),
              _Action(
                icon: HugeIcons.strokeRoundedDownload01,
                label: 'Save',
                onTap: () => widget.onToast('QR saved to Photos · ${acc.name.replaceAll('{bank}', Brand.bank)}'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => widget.onToast('Opens QR with amount'),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .05),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: _blue.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Center(
                      child: HugeIcon(icon: HugeIcons.strokeRoundedMoney03, color: _blue, size: 20),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Generate QR with amount', style: PNFrost.style(15, FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(
                          'Ask for a fixed amount, like a bill split',
                          style: PNFrost.style(12.5, FontWeight.w400, color: Colors.white.withValues(alpha: .6)),
                        ),
                      ],
                    ),
                  ),
                  HugeIcon(
                    icon: HugeIcons.strokeRoundedArrowRight01,
                    color: Colors.white.withValues(alpha: .5),
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    // Profile → My QR: the actions card sits 32pt above the bottom and the QR is centred in the space above it.
    if (widget.onBack != null) {
      return ColoredBox(
        color: PNFrost.canvas,
        child: Padding(
          padding: EdgeInsets.only(top: top + 6, bottom: 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              header,
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: mq.size.width,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: group),
                    ),
                  ),
                ),
              ),
              card,
            ],
          ),
        ),
      );
    }
    return ColoredBox(
      color: PNFrost.canvas,
      child: SingleChildScrollView(
        padding: EdgeInsets.only(top: top + 6, bottom: 130),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            FrostScanSegment(scan: _scanSeg, onChanged: _seg),
            const SizedBox(height: 10),
            ...group,
            card,
          ],
        ),
      ),
    );
  }
}

class _GlassCircle extends StatelessWidget {
  const _GlassCircle({required this.icon, required this.label, required this.onTap});
  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.black.withValues(alpha: .2),
          border: Border.all(color: Colors.white.withValues(alpha: .5)),
        ),
        child: Center(
          child: HugeIcon(icon: icon, color: Colors.white, size: 20),
        ),
      ),
    ),
  );
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});
  final int count;
  final int index;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < count; i++)
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          margin: EdgeInsets.only(left: i == 0 ? 0 : 4),
          width: i == index ? 29 : 6,
          height: 6,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: i == index ? Colors.white : Colors.white.withValues(alpha: .4),
          ),
        ),
    ],
  );
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});
  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 72,
        child: Column(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: .08),
                border: Border.all(color: Colors.white.withValues(alpha: .12)),
              ),
              child: Center(
                child: HugeIcon(icon: icon, color: Colors.white, size: 21),
              ),
            ),
            const SizedBox(height: 8),
            Text(label, style: PNFrost.style(13, FontWeight.w500, color: Colors.white.withValues(alpha: .85))),
          ],
        ),
      ),
    ),
  );
}
