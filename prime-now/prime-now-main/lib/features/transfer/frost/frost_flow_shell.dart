import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';

/// The frame every frost flow screen sits in (Figma "Fund transfer": a blue
/// glow over [PNFrost.canvas], a round back/close button, a centred title and
/// the trail of answers given so far).
///
/// Reused by Fund Transfer first, then Bill Payment, Add Money and Recharge.
class FrostFlowShell extends StatelessWidget {
  const FrostFlowShell({
    super.key,
    required this.title,
    required this.onLeading,
    required this.child,
    this.trail = const [],
    this.closes = false,
    this.cta,
  });

  final String title;

  /// Back arrow, or a ✕ when [closes] (the first step).
  final VoidCallback onLeading;
  final bool closes;

  /// Answers so far, then the question now up (see [FrostTrailChip]).
  final List<FrostTrailChip> trail;

  final Widget child;

  /// Pinned at the bottom (the Review / Confirm button).
  final Widget? cta;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: PNFrost.canvas,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          const Positioned(top: 0, left: 0, right: 0, height: 300, child: _Glow()),
          Column(
            children: [
              SizedBox(height: mq.padding.top),
              SizedBox(
                height: 44,
                child: Stack(
                  alignment: Alignment.center,
                  fit: StackFit.expand,
                  children: [
                    Center(child: Text(title, style: PNFrost.style(15, FontWeight.w600))),
                    Positioned(
                      left: 16,
                      top: 4,
                      child: _RoundButton(
                        icon: closes ? HugeIcons.strokeRoundedCancel01 : HugeIcons.strokeRoundedArrowLeft02,
                        label: closes ? 'Close' : 'Back',
                        onTap: onLeading,
                      ),
                    ),
                  ],
                ),
              ),
              if (trail.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: SizedBox(
                    height: 32,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: trail.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (_, i) => trail[i],
                    ),
                  ),
                ),
              Expanded(child: child),
              if (cta != null)
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + mq.padding.bottom),
                  child: cta,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The blue light at the top, fading into the canvas.
class _Glow extends StatelessWidget {
  const _Glow();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E3A9E), Color(0xFF0B1A5C), PNFrost.canvas],
          stops: [0.0, 0.45, 0.9],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00040716), PNFrost.canvas],
            stops: [0.35, 1.0],
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.onTap});

  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PNPressable(
      onTap: onTap,
      semanticLabel: label,
      child: ClipOval(
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0x14FFFFFF),
              border: Border.all(color: const Color(0x1FFFFFFF)),
            ),
            child: Center(child: HugeIcon(icon: icon, size: 18, color: PNFrost.text)),
          ),
        ),
      ),
    );
  }
}

/// One answer in the trail: "Sonia ✓", "৳10,000 ✓", or the question now up
/// ("How much?", dashed). Tapping an answered chip goes back to that step.
class FrostTrailChip extends StatelessWidget {
  const FrostTrailChip({super.key, required this.label, this.leading, this.onTap}) : now = false;

  /// The question being asked now (dashed, not tappable).
  const FrostTrailChip.now({super.key, required this.label})
    : now = true,
      leading = null,
      onTap = null;

  final String label;
  final Widget? leading;
  final bool now;
  final VoidCallback? onTap;

  static const _blue = Color(0xFF9DB8FF);

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      style: PNFrost.style(12.5, FontWeight.w600, color: now ? _blue : PNFrost.text),
    );
    final body = Padding(
      padding: EdgeInsets.only(left: leading == null ? 12 : 5, right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 6)],
          text,
          if (!now) ...[
            const SizedBox(width: 6),
            const Icon(Icons.check_rounded, size: 13, color: Color(0xFF7BE89A)),
          ],
        ],
      ),
    );
    final chip = now
        ? CustomPaint(painter: _DashedPill(_blue), child: Center(child: body))
        : DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0x14FFFFFF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x1FFFFFFF)),
            ),
            child: Center(child: body),
          );
    final sized = SizedBox(height: 32, child: chip);
    return onTap == null ? sized : PNPressable(onTap: onTap, semanticLabel: 'Change $label', child: sized);
  }
}

class _DashedPill extends CustomPainter {
  _DashedPill(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2)).deflate(0.75);
    final path = Path()..addRRect(r);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 6) {
        canvas.drawPath(m.extractPath(d, (d + 3).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPill old) => old.color != color;
}

/// The big pill at the bottom of a step: white "Review" (or [blue] for
/// "Confirm & verify"); greyed out until the step can go on.
class FrostCta extends StatelessWidget {
  const FrostCta({super.key, required this.label, required this.onTap, this.enabled = true, this.blue = false});

  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final bool blue;

  @override
  Widget build(BuildContext context) {
    // "blue" is the tab bar's active pill (#9DB8FF, ink #0A1440).
    final fill = !enabled
        ? const Color(0x1FFFFFFF)
        : blue
        ? const Color(0xFF9DB8FF)
        : PNFrost.text;
    final ink = !enabled
        ? const Color(0x66FFFFFF)
        : blue
        ? const Color(0xFF0A1440)
        : const Color(0xFF0B1230);
    return PNPressable(
      onTap: enabled ? onTap : null,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(26)),
        child: Text(label, style: PNFrost.style(15, FontWeight.w700, color: ink)),
      ),
    );
  }
}
