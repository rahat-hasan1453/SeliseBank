import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import 'frost_scan_data.dart';
import 'frost_scan_qr_art.dart';

/// The My QR carousel (prototype `#qtrack`): one glass tile per account, the
/// centre one full size, the sides 72% and faded; drag, arrows or a tap on a
/// side tile move it. Tiles are 236 on a 258pt step of 214pt.
class FrostQrCarousel extends StatefulWidget {
  const FrostQrCarousel({super.key, required this.onChanged});

  /// The account now in the middle.
  final ValueChanged<int> onChanged;

  @override
  State<FrostQrCarousel> createState() => _FrostQrCarouselState();
}

class _FrostQrCarouselState extends State<FrostQrCarousel> with SingleTickerProviderStateMixin {
  static const _w = 258.0;
  static const _count = 3;
  late final AnimationController _anim = AnimationController(vsync: this)..addListener(_tick);
  double _pos = 0;
  double _from = 0;
  double _to = 0;
  int _shown = 0;

  void _tick() {
    final e = Curves.easeOutCubic.transform(_anim.value);
    setState(() => _pos = _from + (_to - _from) * e);
    _report();
  }

  void _report() {
    final c = _pos.round().clamp(0, _count - 1);
    if (c != _shown) {
      _shown = c;
      HapticFeedback.selectionClick();
      widget.onChanged(c);
    }
  }

  void _go(double t) {
    t = t.clamp(0.0, _count - 1.0);
    _from = _pos;
    _to = t;
    _anim
      ..duration = const Duration(milliseconds: 420)
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tiles = <(int, Widget)>[];
    for (var i = 0; i < _count; i++) {
      final k = i - _pos;
      final a = k.abs().clamp(0.0, 2.0);
      final opacity = k.abs() > 1.6 ? 0.0 : 1 - .45 * a.clamp(0.0, 1.0);
      final scale = 1 - .28 * a.clamp(0.0, 1.0);
      tiles.add((
        20 - (a * 4).round(),
        Positioned(
          left: 0,
          right: 0,
          top: 22,
          height: 236,
          child: Center(
            child: Opacity(
              opacity: opacity,
              child: Transform.translate(
                offset: Offset(k * 214, 0),
                child: Transform.scale(
                  scale: scale,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _go(i.toDouble()),
                    child: _QrTile(frostQrAccounts[i]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
    }
    tiles.sort((a, b) => a.$1.compareTo(b.$1));
    final c = _pos.round();
    return SizedBox(
      height: 258,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => _anim.stop(),
        onHorizontalDragUpdate: (d) {
          var p = _pos - d.delta.dx / _w;
          if (p < 0) p = _pos - d.delta.dx / _w * .3;
          if (p > _count - 1) p = _pos - d.delta.dx / _w * .3;
          setState(() => _pos = p);
          _report();
        },
        onHorizontalDragEnd: (d) {
          final v = (d.primaryVelocity ?? 0) / 1000; // px per ms
          _go((_pos - (v.abs() > .4 ? v.sign * .5 : 0)).roundToDouble());
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (final t in tiles) t.$2,
            Positioned(
              left: 16,
              top: 118,
              child: _Arrow(left: true, show: c > 0, onTap: () => _go(c - 1)),
            ),
            Positioned(
              right: 16,
              top: 118,
              child: _Arrow(left: false, show: c < _count - 1, onTap: () => _go(c + 1)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({required this.left, required this.show, required this.onTap});
  final bool left;
  final bool show;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    duration: const Duration(milliseconds: 200),
    opacity: show ? 1 : 0,
    child: IgnorePointer(
      ignoring: !show,
      child: Semantics(
        button: true,
        label: left ? 'Previous account' : 'Next account',
        child: GestureDetector(
          onTap: onTap,
          child: ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xB8141828),
                  border: Border.all(color: Colors.white.withValues(alpha: .18)),
                ),
                child: Center(
                  child: HugeIcon(
                    icon: left ? HugeIcons.strokeRoundedArrowLeft01 : HugeIcons.strokeRoundedArrowRight01,
                    color: Colors.white,
                    size: 19,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// One glass QR tile (prototype `.qc`): tinted glass, bright rim, a glow
/// pooling underneath, the QR and the owner's initials badge in the middle.
class _QrTile extends StatelessWidget {
  const _QrTile(this.account);
  final FrostQrAccount account;

  @override
  Widget build(BuildContext context) {
    final a = account.a, b = account.b;
    final glow = Color.lerp(a, Colors.white, .0)!;
    return SizedBox(
      width: 236,
      height: 236,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // The glow under the tile: 12% in, 30 tall, 34 below, blur 22.
          Positioned(
            left: 236 * .12,
            right: 236 * .12,
            bottom: -34,
            height: 30,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: DecoratedBox(
                decoration: BoxDecoration(color: glow.withValues(alpha: .55), borderRadius: BorderRadius.circular(100)),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(56),
                border: Border.all(color: Colors.white.withValues(alpha: .55), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: a.withValues(alpha: .8),
                    blurRadius: 50,
                    spreadRadius: -18,
                    offset: const Offset(0, 26),
                  ),
                ],
                gradient: LinearGradient(
                  begin: const Alignment(-.3, -1),
                  end: const Alignment(.3, 1),
                  colors: [a.withValues(alpha: .55), b.withValues(alpha: .75)],
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(54),
                  gradient: RadialGradient(
                    center: const Alignment(0, 1.2),
                    radius: .95,
                    colors: [Color.lerp(a, Colors.white, .10)!.withValues(alpha: .85), Colors.transparent],
                    stops: const [0, .7],
                  ),
                ),
              ),
            ),
          ),
          // Inner top highlight, the inset glow of the glass.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(56),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.white.withValues(alpha: .22), Colors.transparent],
                    stops: const [0, .12],
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: SizedBox(width: 168, height: 168, child: CustomPaint(painter: FrostQrPainter(account.no))),
          ),
          Center(
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: Text(frostQrInitials, style: PNFrost.style(13, FontWeight.w700, color: b)),
            ),
          ),
        ],
      ),
    );
  }
}
