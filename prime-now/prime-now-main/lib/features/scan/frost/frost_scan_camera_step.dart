import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_send_from_sheet.dart';
import '../../transfer/frost/frost_verify_sheet.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import 'frost_scan_data.dart';
import 'frost_scan_pay_sheet.dart';
import 'frost_scan_qr_art.dart';

/// The scanner (prototype `#scanv`): a drifting fake camera with the demo
/// merchant QR in the frame; after 2.4 s it "finds" the code (corners turn
/// green, "Code found"). Gallery finds it at once. Full screen over the nav.
/// The real camera comes in a later milestone. Spec: docs/scan-pay-spec/.
class FrostScanCameraStep extends StatefulWidget {
  const FrostScanCameraStep({super.key, this.onFound});

  /// The code was found (380 ms after the corners turn green).
  final VoidCallback? onFound;

  /// Completes with the receipt once a payment went through, else null.
  static Future<FrostScanReceipt?> open(BuildContext context, {VoidCallback? onFound}) {
    return Navigator.of(context, rootNavigator: true).push<FrostScanReceipt>(
      PageRouteBuilder<FrostScanReceipt>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, _, _) => FrostScanCameraStep(onFound: onFound),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ),
    );
  }

  @override
  State<FrostScanCameraStep> createState() => _FrostScanCameraStepState();
}

class _FrostScanCameraStepState extends State<FrostScanCameraStep> with TickerProviderStateMixin {
  static const _blue = Color(0xFF9DB8FF);
  static const _green = Color(0xFF6EE7A8);

  late final _drift = AnimationController(vsync: this, duration: const Duration(seconds: 7))..repeat(reverse: true);
  late final _line = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);

  /// The real camera. Without one (the simulator, or permission refused) the
  /// fake camera and its demo QR stay and the code is "found" after 2.4 s.
  final _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  Timer? _hitT;
  bool _hit = false;
  bool _flash = false;
  bool _sheet = false; // the pay sheet is up
  FrostAccount _from = frostAccounts[0];
  final _pay = GlobalKey<FrostScanPaySheetState>();

  @override
  void initState() {
    super.initState();
    // The demo finds its code after 2.4 s, unless a real camera is running.
    _hitT = Timer(const Duration(milliseconds: 2400), () {
      if (!_camera.value.isRunning) _detect();
    });
  }

  @override
  void dispose() {
    _hitT?.cancel();
    _camera.dispose();
    _drift.dispose();
    _line.dispose();
    super.dispose();
  }

  void _detect() {
    _hitT?.cancel();
    if (_hit || !mounted) return;
    setState(() => _hit = true);
    Timer(const Duration(milliseconds: 380), () {
      if (!mounted) return;
      widget.onFound?.call();
      setState(() => _sheet = true);
      // The keyboard opens as the sheet lands.
      Timer(const Duration(milliseconds: 300), () => _pay.currentState?.focus());
    });
  }

  /// Pay: the shared verify sheet (SMS code fills itself, hold to send), then
  /// the scanner closes with the receipt.
  Future<void> _verifyAndPay(double v) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final ok = await showFrostVerifySheet(context);
    if (ok != true || !mounted) return;
    final now = DateTime.now();
    Navigator.of(context)
        .pop(FrostScanReceipt(amount: v, from: _from.label, reference: FrostScanReceipt.refFor(now), when: now));
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // The fake camera: soft blurred light that drifts.
          AnimatedBuilder(
            animation: _drift,
            builder: (_, _) {
              final t = Curves.easeInOut.transform(_drift.value);
              return Transform.translate(
                offset: Offset(14 * t, -10 * t),
                child: Transform.scale(
                  scale: 1 + .04 * t,
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 18, sigmaY: 18, tileMode: TileMode.decal),
                    child: const _CamLight(),
                  ),
                ),
              );
            },
          ),
          // The real camera, over the fake one while it runs.
          Positioned.fill(
            child: MobileScanner(
              controller: _camera,
              onDetect: (c) {
                if (c.barcodes.any((b) => b.rawValue != null)) _detect();
              },
              errorBuilder: (_, _) => const SizedBox.shrink(),
            ),
          ),
          Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: .35))),
          // Everything outside the frame is dimmed 45%.
          Positioned.fill(
            child: CustomPaint(
              painter: _FrameDim(Rect.fromLTWH((MediaQuery.of(context).size.width - 250) / 2, 230, 250, 250)),
            ),
          ),
          // The merchant's printed QR as the camera sees it.
          Positioned(
            left: 0,
            right: 0,
            top: 230,
            height: 250,
            child: ValueListenableBuilder<MobileScannerState>(
              valueListenable: _camera,
              builder: (_, s, _) => s.isRunning ? const SizedBox.shrink() : Center(child: _MerchantQr(hit: _hit)),
            ),
          ),
          // Frame corners and the scan line.
          Positioned(
            left: (MediaQuery.of(context).size.width - 250) / 2,
            top: 230,
            width: 250,
            height: 250,
            child: _Frame(color: _hit ? _green : _blue, line: _line, showLine: !_hit),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 500,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Text(
                _hit ? 'Code found' : 'Point at a Bangla QR or merchant code',
                key: ValueKey(_hit),
                textAlign: TextAlign.center,
                style: PNFrost.style(14, FontWeight.w400, color: Colors.white.withValues(alpha: .85)),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            top: top + 6,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Glass(
                  icon: HugeIcons.strokeRoundedCancel01,
                  label: 'Close scanner',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
                Text('Scan QR', style: PNFrost.style(17, FontWeight.w600)),
                const _Glass(icon: HugeIcons.strokeRoundedHelpCircle, label: 'Help'),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 56,
            // Tools in a block 2/3 of the screen wide: Flash and Gallery side
            // by side, My QR full width under them.
            child: Center(
              child: SizedBox(
                width: MediaQuery.of(context).size.width * 2 / 3,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _Tool(
                            icon: HugeIcons.strokeRoundedFlash,
                            label: 'Flash',
                            on: _flash,
                            onTap: () {
                              setState(() => _flash = !_flash);
                              if (_camera.value.isRunning) _camera.toggleTorch();
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _Tool(icon: HugeIcons.strokeRoundedImage01, label: 'Gallery', onTap: _detect),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _Tool(
                      icon: HugeIcons.strokeRoundedQrCode,
                      label: 'My QR',
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: MediaQuery.of(context).viewInsets.bottom,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 450),
              curve: const Cubic(.3, 1.15, .5, 1),
              offset: _sheet ? Offset.zero : const Offset(0, 1.05),
              child: FrostScanPaySheet(
                key: _pay,
                from: _from,
                onClose: () => Navigator.of(context).maybePop(),
                onPickFrom: (v) async {
                  final a = await showSendFromSheet(
                    context,
                    need: v.ceil(),
                    current: _from,
                    title: 'Pay from',
                    hint: v > 0
                        ? 'Paying ৳${fmtPaisa(v)} to $frostMerchantName.'
                        : 'Choose which account pays $frostMerchantName.',
                    cardsNote: '*Card payments may have additional fees.',
                  );
                  if (a != null && mounted) setState(() => _from = a);
                },
                onPay: _verifyAndPay,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The two soft lights and the dark base of the fake camera.
class _CamLight extends StatelessWidget {
  const _CamLight();

  @override
  Widget build(BuildContext context) => OverflowBox(
    minWidth: 0,
    minHeight: 0,
    maxWidth: double.infinity,
    maxHeight: double.infinity,
    child: SizedBox(
      width: MediaQuery.of(context).size.width + 60,
      height: MediaQuery.of(context).size.height + 60,
      child: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1B1D26), Color(0xFF0C0D12)],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(-.4, -.4),
                  radius: .7,
                  colors: [Color(0xFF3A3F52), Color(0x003A3F52)],
                ),
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(.5, .3),
                  radius: .6,
                  colors: [Color(0xFF4B3A2C), Color(0x004B3A2C)],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _FrameDim extends CustomPainter {
  _FrameDim(this.hole);
  final Rect hole;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(hole, const Radius.circular(28)))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, Paint()..color = Colors.black.withValues(alpha: .45));
  }

  @override
  bool shouldRepaint(_FrameDim old) => old.hole != hole;
}

/// Four corner brackets (44, 4pt, outer corner radius 28) and the scan line.
class _Frame extends StatelessWidget {
  const _Frame({required this.color, required this.line, required this.showLine});
  final Color color;
  final Animation<double> line;
  final bool showLine;

  @override
  Widget build(BuildContext context) {
    Widget corner({bool l = false, bool t = false}) {
      const r = Radius.circular(28);
      return Positioned(
        left: l ? -2 : null,
        right: l ? null : -2,
        top: t ? -2 : null,
        bottom: t ? null : -2,
        width: 44,
        height: 44,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            border: Border(
              left: l ? BorderSide(color: color, width: 4) : BorderSide.none,
              right: l ? BorderSide.none : BorderSide(color: color, width: 4),
              top: t ? BorderSide(color: color, width: 4) : BorderSide.none,
              bottom: t ? BorderSide.none : BorderSide(color: color, width: 4),
            ),
            borderRadius: BorderRadius.only(
              topLeft: l && t ? r : Radius.zero,
              topRight: !l && t ? r : Radius.zero,
              bottomLeft: l && !t ? r : Radius.zero,
              bottomRight: !l && !t ? r : Radius.zero,
            ),
          ),
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        corner(l: true, t: true),
        corner(t: true),
        corner(l: true),
        corner(),
        Positioned(
          left: 18,
          right: 18,
          top: 0,
          bottom: 0,
          child: AnimatedBuilder(
            animation: line,
            builder: (_, _) => Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 18 + (228 - 18) * Curves.easeInOut.transform(line.value),
                  height: 2,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 200),
                    opacity: showLine ? 1 : 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFF9DB8FF),
                        borderRadius: BorderRadius.circular(2),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF9DB8FF).withValues(alpha: .7),
                            blurRadius: 16,
                            spreadRadius: 3,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The demo merchant's printed QR (Starbucks, Gulshan 2), tilted a little and
/// softened, as if seen through the camera.
class _MerchantQr extends StatelessWidget {
  const _MerchantQr({required this.hit});
  final bool hit;

  @override
  Widget build(BuildContext context) {
    final b = hit ? .95 : .88;
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, -.002)
        ..rotateX(8 * math.pi / 180)
        ..rotateZ(-4 * math.pi / 180),
      child: ColorFiltered(
        colorFilter: ColorFilter.matrix([b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, b, 0, 0, 0, 0, 0, 1, 0]),
        child: Container(
          width: 188,
          height: 188,
          decoration: BoxDecoration(
            color: const Color(0xFFF4F1EA),
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [
              BoxShadow(color: Color(0x99000000), blurRadius: 30, spreadRadius: -10, offset: Offset(0, 18)),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 158,
                height: 158,
                child: CustomPaint(painter: FrostQrPainter('starbucks-gulshan-2', ink: const Color(0xFF1B1D26))),
              ),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF00704A),
                  border: Border.all(color: const Color(0xFFF4F1EA), width: 3),
                ),
                child: const Center(
                  child: HugeIcon(icon: HugeIcons.strokeRoundedCoffee01, color: Colors.white, size: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Glass extends StatelessWidget {
  const _Glass({required this.icon, required this.label, this.onTap});
  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback? onTap;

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

/// A glass pill tool under the scanner: icon and label in a row; [on] turns it
/// white (Flash lit).
class _Tool extends StatelessWidget {
  const _Tool({required this.icon, required this.label, required this.onTap, this.on = false});
  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;
  final bool on;

  @override
  Widget build(BuildContext context) {
    final ink = on ? const Color(0xFF0B1230) : Colors.white;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                color: on ? Colors.white : Colors.white.withValues(alpha: .14),
                border: Border.all(color: Colors.white.withValues(alpha: .2)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  HugeIcon(icon: icon, color: ink, size: 20),
                  const SizedBox(width: 8),
                  Text(label, style: PNFrost.style(14, FontWeight.w600, color: ink)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
