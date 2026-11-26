import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';

/// iOS jiggle: alternating ±1.8° (apps) / ±0.45° (widgets) at 260ms.
class Jiggle extends StatefulWidget {
  const Jiggle({super.key, required this.active, required this.child, this.widget = false, this.phase = 0});

  final bool active;
  final bool widget;
  final int phase;
  final Widget child;

  @override
  State<Jiggle> createState() => _JiggleState();
}

class _JiggleState extends State<Jiggle> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(Jiggle old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _sync();
  }

  void _sync() {
    if (widget.active) {
      _c.value = widget.phase.isOdd ? 1 : 0;
      _c.repeat(reverse: true);
    } else {
      _c.stop();
      _c.value = .5;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) return widget.child;
    final amp = (widget.widget ? .45 : 1.8) * math.pi / 180;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (_, child) =>
          Transform.rotate(angle: amp * (Curves.easeInOut.transform(_c.value) * 2 - 1), child: child),
    );
  }
}

/// Remove badge (24px) shown at an item's top-left while editing.
class MinusBadge extends StatelessWidget {
  const MinusBadge({super.key, required this.onTap, required this.semanticLabel});

  final VoidCallback onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    return PNPressable(
      onTap: onTap,
      scale: .9,
      semanticLabel: semanticLabel,
      // 44px hit area around the 24px badge.
      child: SizedBox.square(
        dimension: 44,
        child: Center(
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dark ? const Color(0xBF282234) : Colors.white.withValues(alpha: .9),
              border: Border.all(
                color: dark ? Colors.white.withValues(alpha: .3) : Colors.black.withValues(alpha: .08),
              ),
              boxShadow: dark ? null : const [BoxShadow(color: Color(0x2E381F99), offset: Offset(0, 2), blurRadius: 6)],
            ),
            child: Center(
              child: PNIcon(PNGlyph.minus, size: 12, stroke: 3, color: dark ? Colors.white : PNPalette.ink),
            ),
          ),
        ),
      ),
    );
  }
}
