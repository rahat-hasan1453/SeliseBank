import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import 'family_data.dart';

/// The camera for a child's document (simulated, like account opening's NID
/// camera): a birth certificate is one page in a tall frame; an NID is the
/// front, then the back, in a card frame. It snaps by itself once the
/// document is in the frame. The photos button (bottom left) takes one you
/// already have. True once it's read; false for ✕ or "Later".
///
/// [unreadable] (the demo's one-shot) makes the first try fail with "We
/// couldn't read it".
Future<bool?> openDocCamera(BuildContext context, {required KidDocKind kind, bool unreadable = false}) =>
    Navigator.of(context).push(
      PageRouteBuilder<bool>(
        pageBuilder: (_, _, _) => _DocCamera(kind: kind, unreadable: unreadable),
        transitionDuration: PNMotion.base,
        reverseTransitionDuration: PNMotion.base,
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ),
    );

const _camBg = Color(0xFF08060C);
const _green = Color(0xFFB4EC98);

class _DocCamera extends StatefulWidget {
  const _DocCamera({required this.kind, required this.unreadable});
  final KidDocKind kind;
  final bool unreadable;

  @override
  State<_DocCamera> createState() => _DocCameraState();
}

class _DocCameraState extends State<_DocCamera> {
  bool get _nid => widget.kind == KidDocKind.nid;

  /// 0: the certificate or the NID's front; 1: the NID's back.
  int _side = 0;
  bool _snapped = false;
  late bool _fail = widget.unreadable;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _arm();
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _arm() {
    _t?.cancel();
    _t = Timer(const Duration(milliseconds: 1600), _snap);
  }

  Future<void> _snap() async {
    if (!mounted || _snapped) return;
    if (_fail) {
      _fail = false;
      HapticFeedback.heavyImpact();
      final again = await showPNAlert(
        context,
        title: 'We couldn’t read it',
        message: _nid
            ? 'Hold the card flat, away from glare, with all four corners in the frame.'
            : 'Lay the page flat in good light, with the whole page in the frame.',
        cancelLabel: 'Later',
        confirmLabel: 'Try again',
      );
      if (!mounted) return;
      if (again != true) return Navigator.of(context).pop(false);
      _arm();
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _snapped = true);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (!mounted) return;
    if (_nid && _side == 0) {
      setState(() {
        _side = 1;
        _snapped = false;
      });
      _arm();
      return;
    }
    Navigator.of(context).pop(true);
  }

  /// A photo or file you already have: read straight away.
  void _fromPhotos() {
    _t?.cancel();
    _fail = false;
    _snapped = false;
    _snap();
  }

  @override
  Widget build(BuildContext context) {
    final title = _nid ? (_side == 0 ? 'NID · front' : 'NID · back') : 'Birth certificate';
    final hint = _snapped
        ? 'Got it'
        : _nid
        ? (_side == 0 ? 'The front of the card, inside the frame' : 'Now turn it over: the back')
        : 'The whole page, inside the frame';
    final frame = _nid ? const Size(320, 204) : const Size(280, 380);
    return Scaffold(
      backgroundColor: _camBg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  _CamButton(
                    glyph: PNGlyph.close,
                    label: 'Close camera',
                    size: 40,
                    onTap: () => Navigator.of(context).pop(false),
                  ),
                  Expanded(
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: PNTypography.bodySemi.copyWith(color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: PNMotion.fast,
                      width: frame.width,
                      height: frame.height,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: _snapped ? _green : Colors.white.withValues(alpha: .7), width: 2),
                      ),
                      child: KeyedSubtree(
                        key: ValueKey(_side),
                        child: _nid ? _NidPreview(back: _side == 1) : const _PagePreview(),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_snapped) ...[
                          const PNIcon(PNGlyph.checkCircle, size: 18, color: _green),
                          const SizedBox(width: 6),
                        ],
                        Text(
                          hint,
                          style: PNTypography.body.copyWith(
                            color: _snapped ? _green : Colors.white.withValues(alpha: .85),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _CamButton(
                    glyph: PNGlyph.image,
                    label: _nid ? 'Choose from photos' : 'Choose from photos or files',
                    onTap: _fromPhotos,
                  ),
                  // The shutter: it snaps by itself, but a tap snaps now.
                  PNPressable(
                    onTap: () {
                      _t?.cancel();
                      _snap();
                    },
                    scale: .92,
                    semanticLabel: 'Take the photo',
                    child: Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(5),
                        child: Container(
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 46),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A birth certificate page as the camera sees it.
class _PagePreview extends StatelessWidget {
  const _PagePreview();

  @override
  Widget build(BuildContext context) {
    Widget line(double w, [double h = 6]) => Container(
      width: w,
      height: h,
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(color: const Color(0x332A1D3A), borderRadius: BorderRadius.circular(3)),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      decoration: BoxDecoration(color: const Color(0xFFF3EEE4), borderRadius: BorderRadius.circular(6)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x332E7D4F)),
          ),
          const SizedBox(height: 10),
          line(150, 8),
          line(110),
          const SizedBox(height: 10),
          for (var i = 0; i < 7; i++)
            Row(
              children: [
                line(60),
                const SizedBox(width: 12),
                Expanded(child: line(double.infinity)),
              ],
            ),
        ],
      ),
    );
  }
}

/// An NID card side as the camera sees it.
class _NidPreview extends StatelessWidget {
  const _NidPreview({required this.back});
  final bool back;

  @override
  Widget build(BuildContext context) {
    Widget line(double w) => Container(
      width: w,
      height: 6,
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: const Color(0x332A1D3A), borderRadius: BorderRadius.circular(3)),
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        gradient: const LinearGradient(colors: [Color(0xFFE9F3EA), Color(0xFFF6EFE3)]),
      ),
      child: back
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                line(200),
                line(160),
                line(220),
                const Spacer(),
                Container(height: 22, color: const Color(0x552A1D3A)),
              ],
            )
          : Row(
              children: [
                Container(
                  width: 62,
                  height: 76,
                  decoration: BoxDecoration(color: const Color(0x332A1D3A), borderRadius: BorderRadius.circular(6)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [line(140), line(100), line(120), line(80)],
                  ),
                ),
              ],
            ),
    );
  }
}

class _CamButton extends StatelessWidget {
  const _CamButton({required this.glyph, required this.label, required this.onTap, this.size = 46});
  final PNGlyph glyph;
  final String label;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    scale: .9,
    semanticLabel: label,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .12)),
      child: Center(
        child: PNIcon(glyph, size: size * .4, color: Colors.white),
      ),
    ),
  );
}
