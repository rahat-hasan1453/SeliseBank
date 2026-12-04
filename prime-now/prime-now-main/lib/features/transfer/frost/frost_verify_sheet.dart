import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:local_auth/local_auth.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';

/// The demo code the dummy SMS carries.
const _demoCode = '461084';

/// "Confirm it's you" (Figma 15 / 16): a dummy SMS lands, its code fills the
/// six boxes by itself, the ring unlocks and holding it for a second sends.
/// Returns true once the hold completes.
///
/// [verb] finishes the prompts ("hold to send"); adding a beneficiary passes
/// 'save', and Block card passes 'block'.
Future<bool?> showFrostVerifySheet(BuildContext context, {String phone = '018••••••26', String verb = 'send'}) {
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (_, _, _) => _VerifySheet(phone: phone, verb: verb),
    transitionBuilder: (_, a, _, child) {
      final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return Stack(
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: c,
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: const IgnorePointer(child: ColoredBox(color: Color(0x80000000))), // taps reach the barrier
              ),
            ),
          ),
          SlideTransition(
            position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(c),
            child: child,
          ),
        ],
      );
    },
  );
}

/// The ring's glyph for what holding does.
List<List<dynamic>> _verbIcon(String verb) => switch (verb) {
  'send' => HugeIcons.strokeRoundedSent,
  'pay' => HugeIcons.strokeRoundedMoneySend01,
  'save' => HugeIcons.strokeRoundedUserAdd01,
  'block' => HugeIcons.strokeRoundedSquareLock01,
  'unblock' => HugeIcons.strokeRoundedSquareUnlock01,
  'close' => HugeIcons.strokeRoundedCancelCircle,
  _ => HugeIcons.strokeRoundedTick02,
};

class _VerifySheet extends StatefulWidget {
  const _VerifySheet({required this.phone, required this.verb});

  final String phone;
  final String verb;

  @override
  State<_VerifySheet> createState() => _VerifySheetState();
}

class _VerifySheetState extends State<_VerifySheet> with SingleTickerProviderStateMixin {
  static const _blue = Color(0xFF9DB8FF);

  late final AnimationController _hold = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _sent();
    });

  final _timers = <Timer>[];
  Timer? _tick;
  int _filled = 0;
  bool _verified = false;
  bool _sms = false;
  int _secs = 119;

  @override
  void initState() {
    super.initState();
    _play();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _secs = _secs > 0 ? _secs - 1 : 119);
    });
  }

  /// The dummy SMS arrives, then its code types itself in.
  void _play() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    setState(() {
      _filled = 0;
      _verified = false;
      _sms = false;
      _secs = 119;
    });
    _timers.add(
      Timer(const Duration(milliseconds: 1200), () {
        if (!mounted) return;
        HapticFeedback.mediumImpact();
        setState(() => _sms = true);
      }),
    );
    for (var i = 0; i < 6; i++) {
      _timers.add(
        Timer(Duration(milliseconds: 2300 + i * 90), () {
          if (!mounted) return;
          HapticFeedback.selectionClick();
          setState(() => _filled = i + 1);
        }),
      );
    }
    _timers.add(
      Timer(const Duration(milliseconds: 3150), () {
        if (!mounted) return;
        setState(() => _verified = true);
      }),
    );
    _timers.add(
      Timer(const Duration(milliseconds: 4200), () {
        if (mounted) setState(() => _sms = false);
      }),
    );
  }

  Future<void> _faceId() async {
    var ok = false;
    try {
      final a = LocalAuthentication();
      // No enrolled biometrics (the simulator): the demo just verifies.
      ok = await a.canCheckBiometrics
          ? await a.authenticate(localizedReason: 'Confirm your transfer', biometricOnly: true)
          : true;
    } catch (_) {
      ok = false;
    }
    if (!ok || !mounted) return;
    for (final t in _timers) {
      t.cancel();
    }
    setState(() {
      _filled = 6;
      _verified = true;
      _sms = false;
    });
  }

  void _sent() {
    HapticFeedback.heavyImpact();
    if (mounted) Navigator.of(context).pop(true);
  }

  void _down() {
    if (!_verified) return;
    HapticFeedback.selectionClick();
    _hold.duration = const Duration(milliseconds: 1000);
    _hold.forward();
  }

  void _up() {
    if (_hold.status == AnimationStatus.completed) return;
    _hold.reverse();
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _tick?.cancel();
    _hold.dispose();
    super.dispose();
  }

  String get _mmss => '${(_secs ~/ 60).toString().padLeft(2, '0')}:${(_secs % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(18, 10, 18, 14 + mq.padding.bottom),
              decoration: const BoxDecoration(
                color: Color(0xFF0F1530),
                borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                border: Border(top: BorderSide(color: Color(0x26FFFFFF))),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(color: const Color(0x40FFFFFF), borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text("Confirm it's you", style: PNFrost.style(22, FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    'Enter the code sent to ${widget.phone}, then hold to ${widget.verb}.',
                    style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      for (var i = 0; i < 6; i++) ...[
                        if (i > 0) const SizedBox(width: 7),
                        Expanded(
                          child: _Box(char: i < _filled ? _demoCode[i] : '', done: _verified),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Text('Expires in ', style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
                      Text(_mmss, style: PNFrost.style(12, FontWeight.w700)),
                      const Spacer(),
                      PNPressable(
                        onTap: _play,
                        semanticLabel: 'Resend code',
                        child: Row(
                          children: [
                            const Icon(Icons.refresh_rounded, size: 14, color: _blue),
                            const SizedBox(width: 4),
                            Text('Resend', style: PNFrost.style(12, FontWeight.w600, color: _blue)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Column(
                      children: [
                        Listener(
                          onPointerDown: (_) => _down(),
                          onPointerUp: (_) => _up(),
                          onPointerCancel: (_) => _up(),
                          child: Semantics(
                            button: true,
                            enabled: _verified,
                            label: 'Hold to ${widget.verb}',
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 250),
                              opacity: _verified ? 1 : 0.4,
                              child: SizedBox(
                                width: 92,
                                height: 92,
                                child: AnimatedBuilder(
                                  animation: _hold,
                                  builder: (_, _) => CustomPaint(
                                    painter: _RingPainter(_hold.value),
                                    child: Center(
                                      child: Transform.scale(
                                        scale: 1 - 0.1 * _hold.value,
                                        child: Container(
                                          width: 70,
                                          height: 70,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: const Color(0xFF26346F),
                                            boxShadow: _verified
                                                ? const [
                                                    BoxShadow(
                                                      color: Color(0x669DB8FF),
                                                      blurRadius: 26,
                                                      spreadRadius: -6,
                                                    ),
                                                  ]
                                                : null,
                                          ),
                                          child: Center(
                                            child: HugeIcon(
                                              icon: _verbIcon(widget.verb),
                                              size: 26,
                                              color: _blue,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        AnimatedBuilder(
                          animation: _hold,
                          builder: (_, _) => Text(
                            !_verified
                                ? 'Verify to ${widget.verb}'
                                : _hold.value > 0 && _hold.value < 1
                                ? 'Keep holding…'
                                : 'Hold to ${widget.verb}',
                            style: PNFrost.style(
                              14,
                              FontWeight.w700,
                              color: _verified ? PNFrost.text : PNFrost.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!_verified) ...[
                    const SizedBox(height: 14),
                    PNPressable(
                      onTap: _faceId,
                      semanticLabel: 'Use Face ID instead',
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0x14FFFFFF),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0x1FFFFFFF)),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const HugeIcon(icon: HugeIcons.strokeRoundedFaceId, size: 18, color: PNFrost.text),
                            const SizedBox(width: 8),
                            Text('Use Face ID instead', style: PNFrost.style(13.5, FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          // The dummy SMS, dropping in from the top like a notification.
          AnimatedPositioned(
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutBack,
            top: _sms ? mq.padding.top + 6 : -160,
            left: 12,
            right: 12,
            child: const _SmsBanner(),
          ),
        ],
      ),
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.char, required this.done});

  final String char;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final filled = char.isNotEmpty;
    final border = done ? const Color(0xFF7BE89A) : (filled ? const Color(0xFF9DB8FF) : const Color(0x1FFFFFFF));
    final fill = done ? const Color(0x2422C55E) : (filled ? const Color(0x249DB8FF) : const Color(0x12FFFFFF));
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 50,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border, width: filled ? 1.5 : 1),
      ),
      child: Text(char, style: PNFrost.style(21, FontWeight.w700)),
    );
  }
}

class _SmsBanner extends StatelessWidget {
  const _SmsBanner();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xCC2A2D3C),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0x26FFFFFF)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF5BE17A), Color(0xFF1FB84A)],
                  ),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(Icons.chat_bubble_rounded, size: 21, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('${Brand.bank} Alert', style: PNFrost.style(13.5, FontWeight.w700)),
                        const Spacer(),
                        Text('now', style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$_demoCode is your ${Brand.bank} verification code. Never share it with anyone.',
                      style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 3;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = const Color(0x339DB8FF),
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 5
        ..color = const Color(0xFF9DB8FF),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}
