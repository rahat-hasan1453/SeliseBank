import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import 'onboarding_data.dart';

/// "Your nominees" as a list: each nominee's avatar, name and "Relation · tap
/// to edit" (the whole name area opens them), −/+ steppers with the share in
/// 5% steps (one nominee: a plain 100%), then the total and "Share equally".
/// Account opening and Manage Nominees share it.
class NomineeShareList extends StatelessWidget {
  const NomineeShareList({
    super.key,
    required this.items,
    required this.onEdit,
    required this.onNudge,
    required this.onSplit,
  });

  /// Each nominee and their share (%).
  final List<({Nominee person, int share})> items;
  final ValueChanged<int> onEdit;

  /// −5 or +5 for the nominee at an index.
  final void Function(int index, int by) onNudge;
  final VoidCallback onSplit;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final total = items.fold(0, (t, x) => t + x.share);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Group(
          child: Column(
            children: [
              for (final (i, (person: n, share: share)) in items.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      // The name area opens their details; −/+ stay separate.
                      Expanded(
                        child: PNPressable(
                          onTap: () => onEdit(i),
                          scale: .98,
                          semanticLabel: 'Edit ${n.name}',
                          child: Row(
                            children: [
                              NomineeAvatar(person: n, index: i),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      n.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                                    ),
                                    Text(
                                      [
                                        n.relation,
                                        if (n.minor) 'guardian ${firstName(n.guardianName!)}',
                                        'tap to edit',
                                      ].join(' · '),
                                      style: PNTypography.caption2.copyWith(color: c.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (items.length > 1) ...[
                        _Step(glyph: PNGlyph.minus, label: 'Less for ${n.name}', onTap: () => onNudge(i, -5)),
                        SizedBox(
                          width: 48,
                          child: Text(
                            '$share%',
                            textAlign: TextAlign.center,
                            style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 15),
                          ),
                        ),
                        _Step(glyph: PNGlyph.plus, label: 'More for ${n.name}', onTap: () => onNudge(i, 5)),
                      ] else
                        Text('100%', style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 15)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (items.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    total == 100 ? 'Total 100% ✓' : 'Total $total% · needs to be 100%',
                    style: PNTypography.caption1Semi.copyWith(
                      color: total == 100 ? c.accentWord : const Color(0xFFF5C26B),
                    ),
                  ),
                ),
                PNPressable(
                  onTap: onSplit,
                  semanticLabel: 'Share equally',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      'Share equally',
                      style: PNTypography.bodySemi.copyWith(
                        color: c.textPrimary,
                        decoration: TextDecoration.underline,
                        decorationColor: c.textSecondary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The lilac, pink, mint and peach tiles nominees take in turn.
const nomineeTiles = [Color(0xFFB9A7FF), Color(0xFFFFB3C7), Color(0xFF9EE6C4), Color(0xFFFFD59E)];

/// A nominee's round avatar: initials on their colour. Without a photo (an
/// old-app nominee), a red dashed circle with a camera.
class NomineeAvatar extends StatelessWidget {
  const NomineeAvatar({super.key, required this.person, required this.index, this.size = 38});
  final Nominee person;
  final int index;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (!person.photo) {
      final danger = context.pn.colors.danger;
      return SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _DashedCircle(color: danger.withValues(alpha: .8)),
          child: Center(
            child: PNIcon(PNGlyph.camera, size: size * .42, color: danger),
          ),
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: nomineeTiles[index % nomineeTiles.length],
        border: Border.all(color: Colors.white.withValues(alpha: .5), width: 1.5),
      ),
      child: Center(
        child: Text(
          person.initials,
          style: PNTypography.caption1Semi.copyWith(color: PNPalette.ink, fontSize: size * .34),
        ),
      ),
    );
  }
}

class _DashedCircle extends CustomPainter {
  const _DashedCircle({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final r = size.width / 2 - 1;
    const dashes = 18;
    const sweep = 3.14159265 * 2 / dashes;
    for (var i = 0; i < dashes; i++) {
      final circle = Rect.fromCircle(center: size.center(Offset.zero), radius: r);
      canvas.drawArc(circle, i * sweep, sweep * .55, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedCircle old) => old.color != color;
}

/// A quiet glass group around rows.
class _Group extends StatelessWidget {
  const _Group({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white.withValues(alpha: c.isDark ? .11 : .5),
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
      ),
      child: child,
    );
  }
}

/// − or + beside a share.
class _Step extends StatelessWidget {
  const _Step({required this.glyph, required this.label, required this.onTap});
  final PNGlyph glyph;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    scale: .9,
    semanticLabel: label,
    child: PNNativeGlass(
      width: 34,
      height: 34,
      interactive: true,
      child: Center(child: PNIcon(glyph, size: 16, color: context.pn.colors.textPrimary)),
    ),
  );
}
