import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton;
import 'flow_ui.dart' show popIfCurrent;
import 'transfer_data.dart';
import '../../brand/brand_config.dart';

/// Full-screen QR scanner. Returns the payee from a Prime NOW receive QR or a
/// Bangla QR, or null ("Enter manually" / close). Split NOW's Connect gives
/// its own [title] and [hint], has no "Enter manually" ([manual]) and takes
/// only Prime NOW QRs ([primeNowOnly]). [sample]: the debug build's sample QR.
Future<QrPayee?> showQrScanner(
  BuildContext context, {
  String? title,
  String? hint,
  bool manual = true,
  bool primeNowOnly = false,
  String sample = sampleQr,
}) => Navigator.of(context).push<QrPayee>(
  PageRouteBuilder(
    transitionDuration: PNMotion.base,
    pageBuilder: (_, a, _) => FadeTransition(
      opacity: a,
      child: _Scanner(title: title, hint: hint, manual: manual, primeNowOnly: primeNowOnly, sample: sample),
    ),
  ),
);

/// The demo's scanned code: a Prime Bank customer's, with an amount.
const sampleQr = 'primenow://pay?ac=2901223005551&name=MD.%20RAFIQUL%20HASAN&bank=Prime%20Bank&amt=500';

class _Scanner extends StatefulWidget {
  const _Scanner({this.title, this.hint, this.manual = true, this.primeNowOnly = false, this.sample = sampleQr});
  final String sample;
  final String? title;
  final String? hint;
  final bool manual;
  final bool primeNowOnly;

  @override
  State<_Scanner> createState() => _ScannerState();
}

class _ScannerState extends State<_Scanner> {
  final _camera = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _handled = false;
  String? _unknown;

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  /// Leaves once: the camera keeps reading while the scanner closes, and a
  /// second pop would close the screen behind it.
  void _leave([QrPayee? q]) {
    if (_handled) return;
    _handled = true;
    popIfCurrent(context, q);
  }

  void _detect(BarcodeCapture capture) {
    if (_handled || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw == null) continue;
      final q = parseQr(raw);
      if (q != null && (!widget.primeNowOnly || q.verified)) {
        HapticFeedback.mediumImpact();
        _leave(q);
        return;
      }
      setState(
        () => _unknown = widget.primeNowOnly
            ? 'This isn’t a ${Brand.app} QR code.'
            : 'This QR isn’t a ${Brand.app} or Bangla QR payment code.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      backgroundColor: Colors.black,
      // No camera (the simulator, or permission refused): only the message
      // and Enter manually; no viewfinder, torch or "Point at" line.
      body: ValueListenableBuilder<MobileScannerState>(
        valueListenable: _camera,
        builder: (context, state, _) {
          final noCamera = state.error != null;
          return Stack(
            children: [
              Positioned.fill(
                child: MobileScanner(
                  controller: _camera,
                  onDetect: _detect,
                  errorBuilder: (context, error) => _NoCamera(manual: widget.manual),
                ),
              ),
              // Viewfinder.
              if (!noCamera)
                Center(
                  child: Container(
                    width: 250,
                    height: 250,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: Colors.white.withValues(alpha: .85), width: 3),
                    ),
                  ),
                ),
              Positioned(
                top: pad.top + 8,
                left: PNSpace.edge,
                right: PNSpace.edge,
                child: Row(
                  children: [
                    GlassCircleButton(
                      icon: PNGlyph.close,
                      label: 'Close scanner',
                      size: 44,
                      onTap: _leave,
                    ),
                    Expanded(
                      child: widget.title == null
                          ? const SizedBox()
                          : Text(
                              widget.title!,
                              textAlign: TextAlign.center,
                              style: PNTypography.title.copyWith(color: Colors.white, fontSize: 18),
                            ),
                    ),
                    noCamera
                        ? const SizedBox(width: 44)
                        : GlassCircleButton(
                            icon: PNGlyph.flashlight,
                            label: 'Torch',
                            size: 44,
                            onTap: _camera.toggleTorch,
                          ),
                  ],
                ),
              ),
              Positioned(
                left: PNSpace.edge,
                right: PNSpace.edge,
                bottom: pad.bottom + 20,
                child: Column(
                  children: [
                    if (!noCamera || _unknown != null)
                      Text(
                        _unknown ?? widget.hint ?? 'Point at a ${Brand.app} or Bangla QR',
                        textAlign: TextAlign.center,
                        style: PNTypography.bodySemi.copyWith(color: Colors.white),
                      ),
                    if (widget.manual) ...[
                      const SizedBox(height: 14),
                      PNPressable(
                        onTap: _leave,
                        semanticLabel: 'Enter manually',
                        child: PNNativeGlass(
                          height: 48,
                          overlay: true,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 22),
                            child: Center(
                              widthFactor: 1,
                              child: Text('Enter manually', style: PNTypography.button.copyWith(color: Colors.white)),
                            ),
                          ),
                        ),
                      ),
                    ],
                    // The simulator has no camera: a debug-only sample QR to try the flow.
                    if (kDebugMode) ...[
                      const SizedBox(height: 10),
                      PNPressable(
                        onTap: () => _leave(parseQr(widget.sample)),
                        semanticLabel: 'Use a sample QR',
                        child: Text(
                          'Debug: use a sample ${Brand.app} QR',
                          style: PNTypography.caption1.copyWith(color: Colors.white.withValues(alpha: .7)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _NoCamera extends StatelessWidget {
  const _NoCamera({required this.manual});

  /// "Enter manually" is offered: say so.
  final bool manual;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0xFF15102A),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Text(
          manual
              ? 'The camera isn’t available. You can enter the account number instead.'
              : 'The camera isn’t available.',
          textAlign: TextAlign.center,
          style: PNTypography.body.copyWith(color: Colors.white.withValues(alpha: .8)),
        ),
      ),
    ),
  );
}
