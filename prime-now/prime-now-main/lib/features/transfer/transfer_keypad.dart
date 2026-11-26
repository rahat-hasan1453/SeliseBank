import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';

/// Glass number keypad: 1–9, then [bottomLeft] (00 for amounts), 0, ⌫.
/// Each key is a native Liquid Glass control.
class TransferKeypad extends StatelessWidget {
  const TransferKeypad({super.key, required this.onKey, this.bottomLeft = '00', this.keyHeight = 50});

  /// Receives '0'–'9', [bottomLeft] or '⌫'.
  final ValueChanged<String> onKey;

  /// '00', or '' for none (PIN), or a custom action label.
  final String bottomLeft;
  final double keyHeight;

  @override
  Widget build(BuildContext context) {
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];
    final all = [
      ...rows,
      [bottomLeft, '0', '⌫'],
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < all.length; r++) ...[
          if (r > 0) const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: all[r][i].isEmpty
                      ? SizedBox(height: keyHeight)
                      : _Key(label: all[r][i], height: keyHeight, onTap: () => onKey(all[r][i])),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.height, required this.onTap});
  final String label;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      haptic: false,
      scale: .94,
      semanticLabel: label == '⌫' ? 'Delete' : label,
      child: PNNativeGlass(
        height: height,
        radius: 16,
        interactive: true,
        child: Center(
          child: label == '⌫'
              ? PNIcon(PNGlyph.delete, size: 22, color: c.textPrimary)
              : Text(label, style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24)),
        ),
      ),
    );
  }
}

/// Slide to send: a glass track with a purple knob; completes past 85%.
/// VoiceOver (activate) and the keyboard (Enter / Space) complete it too.
class SlideToSend extends StatefulWidget {
  const SlideToSend({super.key, required this.onComplete, this.label = 'Slide to send'});
  final VoidCallback onComplete;
  final String label;

  @override
  State<SlideToSend> createState() => _SlideToSendState();
}

class _SlideToSendState extends State<SlideToSend> with SingleTickerProviderStateMixin {
  static const _h = 60.0, _knob = 52.0;
  late final AnimationController _back = AnimationController(vsync: this, duration: PNMotion.base)
    ..addListener(() => setState(() => _x = _from * (1 - Curves.easeOut.transform(_back.value))));
  double _x = 0, _from = 0;
  bool _done = false;

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  void _complete() {
    if (_done) return;
    HapticFeedback.mediumImpact();
    setState(() => _done = true);
    widget.onComplete();
    // Ready again if the PIN sheet is dismissed.
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      setState(() {
        _done = false;
        _x = 0;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return LayoutBuilder(
      builder: (context, box) {
        final max = box.maxWidth - _knob - 8;
        final x = _done ? max : _x;
        return Semantics(
          button: true,
          label: widget.label,
          onTap: _complete,
          excludeSemantics: true,
          child: Focus(
            onKeyEvent: (_, e) {
              if (e is KeyDownEvent &&
                  (e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.space)) {
                _complete();
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: SizedBox(
              height: _h,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: PNNativeGlass(
                      radius: _h / 2,
                      child: Center(
                        child: Opacity(
                          opacity: (1 - x / max * 1.4).clamp(0, 1),
                          child: Text(widget.label, style: PNTypography.bodySemi.copyWith(color: c.textSecondary)),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 4 + x,
                    top: 4,
                    child: GestureDetector(
                      onHorizontalDragUpdate: _done
                          ? null
                          : (d) {
                              _back.stop();
                              setState(() => _x = (_x + d.delta.dx).clamp(0, max));
                            },
                      onHorizontalDragEnd: _done
                          ? null
                          : (_) {
                              if (_x > max * .85) {
                                _complete();
                              } else {
                                _from = _x;
                                _back.forward(from: 0);
                              }
                            },
                      child: Container(
                        width: _knob,
                        height: _knob,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: context.pn.colors.accent,
                          boxShadow: [
                            BoxShadow(
                              color: context.pn.colors.accent.withAlpha(0x66),
                              blurRadius: 14,
                              offset: const Offset(0, 4),
                            ),
                          ],
                          border: Border.all(color: Colors.white.withValues(alpha: .3)),
                        ),
                        child: const Center(child: PNIcon(PNGlyph.arrowRight, size: 24, color: Colors.white)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
