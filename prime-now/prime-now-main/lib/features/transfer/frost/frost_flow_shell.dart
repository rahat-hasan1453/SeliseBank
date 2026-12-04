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
    this.center,
    this.trailing,
    this.backdrop,
  });

  /// Replaces the blue glow behind the top of the page.
  final Widget? backdrop;

  final String title;

  /// Replaces the centred title (a search field, say).
  final Widget? center;

  /// A round button on the right of the header, like [FrostHeaderButton].
  final Widget? trailing;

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
          Positioned(top: 0, left: 0, right: 0, height: 300, child: backdrop ?? const _Glow()),
          Column(
            children: [
              SizedBox(height: mq.padding.top),
              SizedBox(
                height: 44,
                child: Stack(
                  alignment: Alignment.center,
                  fit: StackFit.expand,
                  children: [
                    if (center != null)
                      Padding(padding: const EdgeInsets.fromLTRB(60, 4, 60, 4), child: center)
                    else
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
                    if (trailing != null) Positioned(right: 16, top: 4, child: trailing!),
                  ],
                ),
              ),
              if (trail.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                  child: _Trail(trail),
                ),
              Expanded(child: child),
              if (cta != null)
                Padding(
                  // Sits above the system keyboard when a text field is up.
                  padding: EdgeInsets.fromLTRB(
                    16,
                    8,
                    16,
                    12 + (mq.viewInsets.bottom > mq.padding.bottom ? mq.viewInsets.bottom : mq.padding.bottom),
                  ),
                  child: cta,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The chips in a row that scrolls; the question now up is kept in view
/// (long trails, like account opening's, run off the screen).
class _Trail extends StatefulWidget {
  const _Trail(this.chips);

  final List<FrostTrailChip> chips;

  @override
  State<_Trail> createState() => _TrailState();
}

class _TrailState extends State<_Trail> {
  final _now = GlobalKey();

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(_Trail old) {
    super.didUpdateWidget(old);
    _reveal();
  }

  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final c = _now.currentContext;
    if (c != null && c.mounted) {
      Scrollable.ensureVisible(c, alignment: 0.5, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
    }
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 32,
    child: SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      // Clamped, so centring the first chips can't pull the row past its start.
      physics: const ClampingScrollPhysics(),
      child: Row(
        children: [
          for (final (i, chip) in widget.chips.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            chip.now ? KeyedSubtree(key: _now, child: chip) : chip,
          ],
        ],
      ),
    ),
  );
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

/// The round glass button used in the header (back, close, search).
class FrostHeaderButton extends _RoundButton {
  const FrostHeaderButton({super.key, required super.icon, required super.label, required super.onTap});
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({super.key, required this.icon, required this.label, required this.onTap});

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
  const FrostTrailChip({super.key, required this.label, this.leading, this.onTap}) : now = false, next = false;

  /// The question being asked now (a slowly marching dashed outline).
  const FrostTrailChip.now({super.key, required this.label})
    : now = true,
      next = false,
      leading = null,
      onTap = null;

  /// A step still to come: a faint ghost chip.
  const FrostTrailChip.next({super.key, required this.label})
    : now = false,
      next = true,
      leading = null,
      onTap = null;

  final String label;
  final Widget? leading;
  final bool now;
  final bool next;
  final VoidCallback? onTap;

  static const _blue = Color(0xFF9DB8FF);

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      style: PNFrost.style(12.5, FontWeight.w600, color: now ? _blue : next ? const Color(0x59FFFFFF) : PNFrost.text),
    );
    final body = Padding(
      padding: EdgeInsets.only(left: leading == null ? 12 : 5, right: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 6)],
          text,
          if (!now && !next) ...[
            const SizedBox(width: 6),
            const Icon(Icons.check_rounded, size: 13, color: Color(0xFF7BE89A)),
          ],
        ],
      ),
    );
    final chip = now
        ? _Marching(child: Center(child: body))
        : next
        ? DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x14FFFFFF)),
            ),
            child: Center(child: body),
          )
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

/// The dashed outline creeps round the pill; still when reduce motion is on.
class _Marching extends StatefulWidget {
  const _Marching({required this.child});

  final Widget child;

  @override
  State<_Marching> createState() => _MarchingState();
}

class _MarchingState extends State<_Marching> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.of(context).disableAnimations ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _DashedPill(FrostTrailChip._blue, _c),
    child: widget.child,
  );
}

class _DashedPill extends CustomPainter {
  _DashedPill(this.color, this.phase) : super(repaint: phase);

  final Color color;
  final Animation<double> phase;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2)).deflate(0.75);
    final path = Path()..addRRect(r);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      // One 6px dash period per loop of the animation.
      for (double d = phase.value * 6 - 6; d < m.length; d += 6) {
        canvas.drawPath(m.extractPath(d.clamp(0, m.length), (d + 3).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPill old) => old.color != color || old.phase != phase;
}

/// The big pill at the bottom of a step: always the white pill (the user
/// replaced the blue one app-wide); greyed out until the step can go on.
/// [blue] is kept so callers need not change, but no longer changes the look.
class FrostCta extends StatelessWidget {
  const FrostCta({super.key, required this.label, required this.onTap, this.enabled = true, this.blue = false});

  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final bool blue;

  @override
  Widget build(BuildContext context) {
    final fill = enabled ? PNFrost.text : const Color(0x1FFFFFFF);
    final ink = enabled ? const Color(0xFF0B1230) : const Color(0x66FFFFFF);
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
