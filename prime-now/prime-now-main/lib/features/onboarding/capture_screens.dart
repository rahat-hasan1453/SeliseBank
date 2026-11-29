import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import 'onboarding_data.dart';
import '../../brand/brand_config.dart';

/// The simulator has no camera: the NID capture and the face check are
/// animated simulations, full screen and dark.

const _camBg = Color(0xFF08060C);
const _green = Color(0xFFB4EC98);

Route<bool> _fullScreen(Widget page) => PageRouteBuilder<bool>(
  pageBuilder: (_, _, _) => page,
  transitionDuration: PNMotion.base,
  reverseTransitionDuration: PNMotion.base,
  transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
);

/// Front then back; true once both are in. Without a sample NID picked (the
/// photos button, bottom left) the camera waits.
Future<bool?> openNidCamera(BuildContext context, Onboarding flow) =>
    Navigator.of(context).push(_fullScreen(NidCamera(flow: flow)));

/// True when the face matched; false for "Later".
Future<bool?> openFaceCheck(BuildContext context, Onboarding flow) =>
    Navigator.of(context).push(_fullScreen(FaceCheck(flow: flow)));

/// The same face check outside account opening (Family's add-a-child): your
/// own, or a child's with their own [prompts] and done lines.
Future<bool?> openFaceCheckFor(
  BuildContext context, {
  required String initials,
  List<(PNGlyph, String)>? prompts,
  String? doneTitle,
  String? doneLine,
  String? title,
}) => Navigator.of(context).push(
  _fullScreen(FaceCheck(initials: initials, prompts: prompts, doneTitle: doneTitle, doneLine: doneLine, title: title)),
);

class NidCamera extends StatefulWidget {
  const NidCamera({super.key, required this.flow});
  final Onboarding flow;

  @override
  State<NidCamera> createState() => _NidCameraState();
}

class _NidCameraState extends State<NidCamera> {
  Onboarding get _f => widget.flow;
  final _timers = <Timer>[];
  bool _framed = false;

  bool get _back => _f.frontScanned;

  @override
  void initState() {
    super.initState();
    _f.frontScanned = _f.backScanned = false;
    _auto();
  }

  @override
  void dispose() {
    _cancel();
    super.dispose();
  }

  void _cancel() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
  }

  /// With a card "in view": the frame turns green, then it snaps by itself.
  void _auto() {
    _cancel();
    setState(() => _framed = false);
    if (_f.persona == null) return;
    _timers.add(Timer(const Duration(milliseconds: 500), () => mounted ? setState(() => _framed = true) : null));
    _timers.add(Timer(const Duration(milliseconds: 1100), _snap));
  }

  void _snap() {
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    if (!_f.frontScanned) {
      _f.frontScanned = true;
      showPNToast(context, 'Front done. Now the back.');
      return _auto();
    }
    _f.backScanned = true;
    _cancel();
    Navigator.of(context).pop(true);
  }

  void _shutter() {
    if (_f.persona == null) return showPNToast(context, 'Demo: pick a sample NID first (photos button)');
    _cancel();
    _snap();
  }

  Future<void> _samples() async {
    final p = await showGlassSheet<Persona>(context, builder: (_) => const _SampleNids());
    if (p == null || !mounted) return;
    _f.pickPersona(p);
    _auto();
  }

  @override
  Widget build(BuildContext context) {
    final r = _f.persona == null ? null : _f.nid ?? sampleNids[_f.persona];
    final w = math.min(MediaQuery.sizeOf(context).width - 44, 330.0);
    return Scaffold(
      backgroundColor: _camBg,
      body: SafeArea(
        child: Column(
          children: [
            _CamTop(
              title: _back ? 'Back of your NID · 2 of 2' : 'Front of your NID · 1 of 2',
              onClose: () => Navigator.of(context).pop(false),
            ),
            const SizedBox(height: 60),
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: w,
              height: w * 210 / 330,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _framed ? _green : Colors.white.withValues(alpha: .7), width: 3),
              ),
              child: r == null
                  ? Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFDDDDDD),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: Text(
                          'Point the camera at your NID',
                          style: PNTypography.caption1.copyWith(color: const Color(0xFF666666)),
                        ),
                      ),
                    )
                  : _SlideIn(
                      key: ValueKey((_f.persona, _back)),
                      child: _NidFace(record: r, back: _back),
                    ),
            ),
            const SizedBox(height: 22),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Text(
                r == null ? 'Demo: tap the photos button to pick a sample NID' : (_framed ? 'Got it' : 'Hold still…'),
                textAlign: TextAlign.center,
                style: PNTypography.body.copyWith(color: Colors.white.withValues(alpha: .78), fontSize: 13),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 36),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _CamButton(glyph: PNGlyph.image, label: 'Choose a photo', onTap: _samples),
                  PNPressable(
                    onTap: _shutter,
                    scale: .92,
                    semanticLabel: 'Take photo',
                    child: Container(
                      width: 74,
                      height: 74,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        boxShadow: [BoxShadow(color: Colors.white.withValues(alpha: .3), spreadRadius: 5)],
                      ),
                    ),
                  ),
                  const _CamButton(glyph: PNGlyph.zap, label: 'Flash', onTap: null),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CamTop extends StatelessWidget {
  const _CamTop({required this.title, required this.onClose});
  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    child: Row(
      children: [
        _CamButton(glyph: PNGlyph.close, label: 'Close camera', onTap: onClose, size: 40),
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
  );
}

class _CamButton extends StatelessWidget {
  const _CamButton({required this.glyph, required this.label, required this.onTap, this.size = 46});
  final PNGlyph glyph;
  final String label;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final b = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .12)),
      child: Center(
        child: PNIcon(glyph, size: size * .4, color: Colors.white),
      ),
    );
    // The flash does nothing here, but it isn't disabled-looking.
    return onTap == null
        ? Semantics(label: label, child: b)
        : PNPressable(onTap: onTap, scale: .9, semanticLabel: label, child: b);
  }
}

/// The card slides up into the frame.
class _SlideIn extends StatelessWidget {
  const _SlideIn({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 500),
    curve: Curves.easeOut,
    builder: (_, t, child) => Opacity(
      opacity: .2 + .8 * t,
      child: Transform.translate(
        offset: Offset(0, 30 * (1 - t)),
        child: Transform.rotate(angle: -.05 * (1 - t), child: child),
      ),
    ),
    child: child,
  );
}

/// A stand-in NID face: the front with the photo block and three details,
/// the back with the address and a barcode.
class _NidFace extends StatelessWidget {
  const _NidFace({required this.record, required this.back});
  final NidRecord record;
  final bool back;

  @override
  Widget build(BuildContext context) {
    final ink = record.ink;
    final small = PNTypography.caption3.copyWith(color: ink, fontSize: 9.5, height: 1.6);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(color: record.tint, borderRadius: BorderRadius.circular(10)),
      child: back
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 12,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: .25),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 8),
                Text('Address: ${record.permanent}', style: small),
                const Spacer(),
                SizedBox(height: 34, child: CustomPaint(painter: _Barcode())),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'গণপ্রজাতন্ত্রী বাংলাদেশ সরকার',
                  style: small.copyWith(fontWeight: FontWeight.w600, fontSize: 10.5),
                ),
                Text('National ID Card', style: small),
                const SizedBox(height: 8),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 52,
                        height: 62,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: .18),
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Name: ${record.name}\nDate of Birth: ${record.dob}\nID NO: ${record.nid}',
                          style: small,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _Barcode extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0xFF222222);
    for (var x = 0.0; x < size.width; x += 4) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 2, size.height), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// "Sample NIDs · Demo only": whose NID to "scan" decides the path.
class _SampleNids extends StatelessWidget {
  const _SampleNids();

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    Widget row(Persona p, String title, String line) {
      final r = sampleNids[p]!;
      return PNPressable(
        onTap: () => Navigator.of(context).pop(p),
        scale: .98,
        semanticLabel: '$title, $line',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 40,
                decoration: BoxDecoration(
                  color: r.tint,
                  borderRadius: BorderRadius.circular(7),
                  boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 8, offset: Offset(0, 2))],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                    Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                  ],
                ),
              ),
              PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
            ],
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('Sample NIDs', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0x80F5A524)),
              ),
              child: Text(
                'Demo only',
                style: PNTypography.caption3Semi.copyWith(color: const Color(0xFFF5C26B), fontSize: 10),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Pick whose NID to “scan”. It decides which path the rest of the demo takes.',
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 8),
        row(Persona.existing, 'Mariah Khatun', 'Already banks with ${Brand.bank} · existing-customer path'),
        row(Persona.fresh, 'Rafiq Uddin', 'New to ${Brand.bank} · new-customer path'),
      ],
    );
  }
}

/// A circular selfie with a progress ring and one prompt at a time, then
/// "Done. That's you.", or "We couldn't see you clearly" with Later and Try again.
class FaceCheck extends StatefulWidget {
  const FaceCheck({super.key, this.flow, this.initials, this.prompts, this.doneTitle, this.doneLine, this.title});

  /// The camera's header ("Your face check", "Tahmid's face check").
  final String? title;

  /// Account opening's flow (its demo failures and NID); null elsewhere.
  final Onboarding? flow;
  final String? initials;
  final List<(PNGlyph, String)>? prompts;
  final String? doneTitle;
  final String? doneLine;

  @override
  State<FaceCheck> createState() => _FaceCheckState();
}

class _FaceCheckState extends State<FaceCheck> {
  static const _prompts = [
    (PNGlyph.eye, 'Blink'),
    (PNGlyph.arrowLeft, 'Turn your head left'),
    (PNGlyph.smile, 'Smile'),
    (PNGlyph.arrowRight, 'Turn your head right'),
  ];
  List<(PNGlyph, String)> get _list => widget.prompts ?? _prompts;
  int _k = 0;
  int _fails = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _run() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 900), (t) {
      if (!mounted) return t.cancel();
      if (_k >= _list.length) {
        t.cancel();
        Navigator.of(context).pop(true);
        return;
      }
      // A check that can't see the face stops partway.
      if (_k == 2 && (widget.flow?.faceCheckFailures ?? 0) > 0) {
        widget.flow!.faceCheckFailures--;
        _fail();
        return;
      }
      HapticFeedback.selectionClick();
      setState(() => _k++);
    });
  }

  Future<void> _fail() async {
    _timer?.cancel();
    HapticFeedback.heavyImpact();
    _fails++;
    final left = 3 - _fails;
    final again = await showPNAlert(
      context,
      title: 'We couldn’t see you clearly',
      message:
          'Find brighter light, take off glasses and hold the phone at eye level.'
          '${left > 0 ? ' $left ${left == 1 ? 'try' : 'tries'} left.' : ''}',
      cancelLabel: 'Later',
      confirmLabel: 'Try again',
    );
    if (!mounted) return;
    if (again != true) return Navigator.of(context).pop(false);
    setState(() => _k = 0);
    _run();
  }

  @override
  Widget build(BuildContext context) {
    final done = _k >= _list.length;
    final initials = widget.initials ?? widget.flow?.nid?.initials ?? 'MK';
    final white2 = Colors.white.withValues(alpha: .78);
    return Scaffold(
      backgroundColor: _camBg,
      body: SafeArea(
        child: Column(
          children: [
            _CamTop(title: widget.title ?? 'Face check', onClose: () => Navigator.of(context).pop(false)),
            const SizedBox(height: 60),
            SizedBox(
              width: 260,
              height: 260,
              child: CustomPaint(
                painter: _Ring(progress: math.min(_k, 4) / 4),
                child: Center(
                  child: Container(
                    width: 228,
                    height: 228,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        center: Alignment(0, -.2),
                        colors: [Color(0xFFC7A88E), Color(0xFF7A5C48)],
                        stops: [0, .7],
                      ),
                    ),
                    child: Center(
                      child: Text(
                        initials,
                        style: PNTypography.greeting.copyWith(color: Colors.white.withValues(alpha: .5), fontSize: 40),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 30),
            AnimatedSwitcher(
              duration: PNMotion.fast,
              child: Column(
                key: ValueKey(_k),
                children: [
                  if (done)
                    Text(
                      widget.doneTitle ?? 'Done. That’s you.',
                      style: PNTypography.titleL.copyWith(color: Colors.white, fontSize: 20),
                    )
                  else ...[
                    PNIcon(_list[_k].$1, size: 26, color: Colors.white),
                    const SizedBox(height: 6),
                    Text(_list[_k].$2, style: PNTypography.titleL.copyWith(color: Colors.white, fontSize: 20)),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    done ? (widget.doneLine ?? 'Matched with your NID photo') : '${_k + 1} of ${_list.length}',
                    style: PNTypography.caption1.copyWith(color: white2),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  _Ring({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(7, 7, size.width - 14, size.height - 14);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..color = Colors.white.withValues(alpha: .15);
    canvas.drawArc(r, 0, math.pi * 2, false, base);
    if (progress > 0) {
      canvas.drawArc(
        r,
        -math.pi / 2,
        math.pi * 2 * progress,
        false,
        base
          ..color = _green
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_Ring old) => old.progress != progress;
}
