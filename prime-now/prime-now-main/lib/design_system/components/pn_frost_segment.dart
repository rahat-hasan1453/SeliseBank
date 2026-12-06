import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../tokens/pn_frost.dart';

/// The frost segmented tabs (Scan QR | My QR, Accounts | Cards): a blurred,
/// faintly lit glass track with a bright rim, and a lighter glass pill that
/// springs across under the chosen tab.
///
/// One widget for every frost screen, so the tabs look the same everywhere.
class PNFrostSegment extends StatelessWidget {
  const PNFrostSegment({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.icons,
    this.height = 50,
    this.fontSize = 15,
    this.scrollable = false,
  }) : assert(labels.length >= 2),
       assert(icons == null || icons.length == labels.length);

  final List<String> labels;

  /// Optional icon in front of each label.
  final List<List<List<dynamic>>>? icons;

  /// The chosen tab.
  final int index;
  final ValueChanged<int> onChanged;
  final double height;
  final double fontSize;

  /// Tabs keep their natural width and the row scrolls sideways (for more
  /// tabs than fit, like Beneficiaries' five).
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    final n = labels.length;
    final r = height / 2;

    Widget tab(int i) {
      final on = index == i;
      final c = on ? Colors.white : Colors.white.withValues(alpha: .6);
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          label: labels[i],
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(i),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icons != null) ...[HugeIcon(icon: icons![i], color: c, size: 18), const SizedBox(width: 8)],
                // Shrinks a label that doesn't fit (Beneficiaries' five tabs) instead of overflowing.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 250),
                      style: PNFrost.style(fontSize, on ? FontWeight.w700 : FontWeight.w600, color: c),
                      child: Text(labels[i], maxLines: 1),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Scrollable: each tab is as wide as its label plus padding, and carries
    // its own pill, which fades in when chosen.
    Widget scrollTab(int i) {
      final on = index == i;
      return Builder(
        builder: (ctx) => Semantics(
          button: true,
          selected: on,
          label: labels[i],
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              onChanged(i);
              Scrollable.ensureVisible(ctx, alignment: .5, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
            },
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedOpacity(
                    opacity: on ? 1 : 0,
                    duration: const Duration(milliseconds: 250),
                    child: _GlassPill(radius: r - 4),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Center(
                    child: AnimatedDefaultTextStyle(
                      duration: const Duration(milliseconds: 250),
                      style: PNFrost.style(
                        fontSize,
                        on ? FontWeight.w700 : FontWeight.w600,
                        color: on ? Colors.white : Colors.white.withValues(alpha: .6),
                      ),
                      child: Text(labels[i], maxLines: 1),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(r),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          padding: const EdgeInsets.all(4),
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(r),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white.withValues(alpha: .10), Colors.white.withValues(alpha: .03)],
            ),
            border: Border.all(color: Colors.white.withValues(alpha: .16)),
          ),
          child: scrollable
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(r - 4),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0; i < n; i++) ...[if (i > 0) const SizedBox(width: 4), scrollTab(i)],
                      ],
                    ),
                  ),
                )
              : Stack(
            fit: StackFit.expand,
            children: [
              AnimatedAlign(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutBack,
                alignment: Alignment(-1 + 2 * index / (n - 1), 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / n,
                  heightFactor: 1,
                  child: _GlassPill(radius: r - 4),
                ),
              ),
              Row(children: [for (var i = 0; i < n; i++) tab(i)]),
            ],
          ),
        ),
      ),
    );
  }
}

/// The chosen tab's pill: lighter frosted glass with a bright rim, a top
/// highlight and a soft shadow under it.
class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.radius});

  final double radius;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white.withValues(alpha: .16), Colors.white.withValues(alpha: .06)],
      ),
      border: Border.all(color: Colors.white.withValues(alpha: .24)),
      boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 12, offset: Offset(0, 4))],
    ),
    child: DecoratedBox(
      // The glass's top edge catching light.
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.center,
          colors: [Colors.white.withValues(alpha: .10), Colors.white.withValues(alpha: 0)],
        ),
      ),
    ),
  );
}
