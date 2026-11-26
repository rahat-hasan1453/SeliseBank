import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/pn_tokens.dart';

/// Press feedback used by every tappable: scale-down with the PN press curve,
/// light haptic, no ripple. Mirrors CSS `:active{transform:scale(.96)}`.
class PNPressable extends StatefulWidget {
  const PNPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = PNMotion.pressScale,
    this.haptic = true,
    this.semanticLabel,
    this.highlight,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  final String? semanticLabel;

  /// While pressed, a faint fill in this shape behind the child (for things
  /// that are plain text at rest, so a tap visibly lands).
  final BorderRadius? highlight;

  @override
  State<PNPressable> createState() => _PNPressableState();
}

class _PNPressableState extends State<PNPressable> {
  bool _down = false;

  bool get _enabled => widget.onTap != null || widget.onLongPress != null;

  void _set(bool v) {
    if (_enabled && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic) HapticFeedback.selectionClick();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                widget.onLongPress!();
              },
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: reduce ? Duration.zero : PNMotion.fast,
          curve: PNMotion.press,
          child: Opacity(
            opacity: _enabled ? 1 : .4,
            child: widget.highlight == null
                ? widget.child
                : AnimatedContainer(
                    duration: reduce ? Duration.zero : PNMotion.fast,
                    decoration: BoxDecoration(
                      borderRadius: widget.highlight,
                      color: Colors.white.withValues(alpha: _down ? .1 : 0),
                    ),
                    child: widget.child,
                  ),
          ),
        ),
      ),
    );
  }
}
