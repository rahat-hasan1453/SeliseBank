import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../transfer/flow_ui.dart' show flowAmber;
import 'circle_data.dart';

/// Building blocks shared by Split NOW's pages and the Home widget.

/// The violet of action pills (Pay Now).
Color circleViolet(BuildContext context) => context.pn.colors.accent.withAlpha(0xD9);

/// Clear glass, r20.
class CircleGlass extends StatelessWidget {
  const CircleGlass({super.key, required this.child, this.padding = EdgeInsets.zero, this.tint, this.radius = 20});
  final Widget child;
  final EdgeInsetsGeometry padding;

  /// Coming In / Going Out cards are tinted green or pink, on a dark base
  /// so their white text reads over the hero glow.
  final Color? tint;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: tint == null
            ? Colors.white.withValues(alpha: c.isDark ? .11 : .55)
            : c.isDark
            ? Color.alphaBlend(tint!.withValues(alpha: .2), const Color(0x8C1A1033))
            : tint!.withValues(alpha: .12),
        border: Border.all(color: tint?.withValues(alpha: .6) ?? Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
      ),
      child: child,
    );
  }
}

/// A person's initials on their pastel disc.
class CircleFace extends StatelessWidget {
  const CircleFace(this.person, {super.key, this.size = 40});
  final CirclePerson person;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: person.color,
      border: Border.all(color: Colors.white.withValues(alpha: .5), width: size > 50 ? 2.5 : 1.5),
    ),
    alignment: Alignment.center,
    child: Text(
      person.initials,
      style: PNTypography.bodySemi.copyWith(color: PNPalette.ink, fontSize: size * .34, height: 1),
    ),
  );
}

/// The customer in the middle: their initial on a glowing violet disc.
class MeFace extends StatelessWidget {
  const MeFace(this.initial, {super.key, this.size = 64});
  final String initial;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const RadialGradient(colors: [Color(0xFF9B7BFF), Color(0xFF6A3DF0)], center: Alignment(-.3, -.4)),
      boxShadow: [BoxShadow(color: const Color(0xFF7B55FF).withValues(alpha: .55), blurRadius: size * .5)],
    ),
    alignment: Alignment.center,
    child: Text(
      initial,
      style: PNTypography.title.copyWith(color: Colors.white, fontSize: size * .38, height: 1),
    ),
  );
}

/// The Prime NOW mark beside an account: a small wave.
class PnMark extends StatelessWidget {
  const PnMark({super.key, this.size = 14, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _WavePainter(color ?? context.pn.colors.textSecondary));
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    final path = Path()
      ..moveTo(4 * k, 17 * k)
      ..cubicTo(7 * k, 16 * k, 9 * k, 11 * k, 12 * k, 11 * k)
      ..cubicTo(15 * k, 11 * k, 15 * k, 15 * k, 18 * k, 14 * k)
      ..cubicTo(21 * k, 13 * k, 21 * k, 9 * k, 21 * k, 9 * k);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * k
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.color != color;
}

/// A tag's colour: Pay Now violet (filled), Unpaid amber, Paid green,
/// Declined red.
Color tagColor(BuildContext context, CircleTag t) {
  final c = context.pn.colors;
  return switch (t) {
    CircleTag.payNow => circleViolet(context),
    CircleTag.unpaid => flowAmber,
    CircleTag.paid => c.kvPositive,
    CircleTag.declined => c.danger,
  };
}

/// A card's status pill.
class CircleTagPill extends StatelessWidget {
  const CircleTagPill(this.tag, {super.key});
  final CircleTag tag;

  @override
  Widget build(BuildContext context) {
    final t = tagColor(context, tag);
    // Solid fills: the label reads on any card, light or dark.
    final light = tag == CircleTag.payNow || tag == CircleTag.declined;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        color: t.withValues(alpha: 1),
        border: Border.all(color: Colors.white.withValues(alpha: .3)),
      ),
      child: Text(
        tag.label,
        style: PNTypography.caption3Semi.copyWith(
          color: light ? Colors.white : PNPalette.ink,
          fontSize: 10.5,
          letterSpacing: 0,
        ),
      ),
    );
  }
}

/// "৳4,000" with "NET" over it when money goes both ways, or "New".
class NetChip extends StatelessWidget {
  const NetChip({super.key, required this.net, required this.both, this.small = false});
  final num net;
  final bool both;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final t = net > 0
        ? c.kvPositive
        : net < 0
        ? c.kvExpense
        : c.textSecondary;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: small ? 5 : 7, vertical: small ? 1 : 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        color: net == 0 ? const Color(0xFF3B2A63).withValues(alpha: .92) : t.withValues(alpha: .9),
        border: net == 0 ? Border.all(color: Colors.white.withValues(alpha: .35)) : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (net != 0 && both)
            Text(
              'NET',
              style: PNTypography.caption3Semi.copyWith(color: PNPalette.ink, fontSize: small ? 6 : 7, height: 1),
            ),
          Text(
            net == 0 ? 'New' : circleTaka(net.abs()),
            style: PNTypography.caption3Semi.copyWith(
              color: net == 0 ? Colors.white : PNPalette.ink,
              fontSize: small ? 9 : 10.5,
              letterSpacing: 0,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// You in the middle, up to six people on one ring with their net, evenly
/// spaced; "+N people" (or "All") always bottom right, the others round
/// from it. [avatar] sizes the people; the ring fits the box.
class CircleSolar extends StatelessWidget {
  const CircleSolar({
    super.key,
    required this.book,
    required this.me,
    required this.onPerson,
    required this.onAll,
    this.avatar = 44,
    this.you = 64,
    this.small = false,
  });
  final CircleBook book;
  final String me;
  final ValueChanged<CirclePerson> onPerson;
  final VoidCallback onAll;
  final double avatar;
  final double you;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final (:shown, :more) = book.solar();
    final slots = shown.length + 1;
    return LayoutBuilder(
      builder: (context, box) {
        final cx = box.maxWidth / 2, cy = box.maxHeight / 2;
        // Room for an avatar and its chip outside the ring.
        final rx = (cx - avatar / 2 - 6).clamp(0.0, cx);
        // Below the avatar hangs its amount chip (two lines with "NET"), so
        // the bottom of the ring leaves room for it too.
        final ry = (cy - avatar / 2 - (small ? 18 : 24)).clamp(0.0, cy);
        final ring = c.isDark ? Colors.white.withValues(alpha: .2) : c.textPrimary.withValues(alpha: .16);
        Widget at(int k, Widget child) {
          final o = CircleBook.slot(k, slots);
          final w = avatar + 28;
          return Positioned(left: cx + rx * o.dx - w / 2, top: cy + ry * o.dy - avatar / 2, width: w, child: child);
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _RingsPainter(rx: rx, ry: ry, color: ring),
              ),
            ),
            Positioned(
              left: cx - you / 2,
              top: cy - you / 2,
              child: MeFace(me, size: you),
            ),
            for (final (k, s) in shown.indexed)
              at(
                k + 1,
                PNPressable(
                  onTap: () => onPerson(s.person),
                  scale: .92,
                  semanticLabel: [
                    s.person.firstName,
                    if (s.net == 0)
                      'new'
                    else
                      '${s.both ? 'net ' : ''}${s.net > 0 ? 'coming in' : 'going out'} ${circleTaka(s.net.abs())}',
                  ].join(', '),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleFace(s.person, size: avatar),
                      Transform.translate(
                        offset: const Offset(0, -5),
                        child: NetChip(net: s.net, both: s.both, small: small),
                      ),
                    ],
                  ),
                ),
              ),
            at(
              0,
              PNPressable(
                onTap: onAll,
                scale: .92,
                semanticLabel: more > 0 ? '$more more people' : 'Everyone you’re connected with',
                child: Center(
                  child: CustomPaint(
                    painter: _DashedCirclePainter(c.textPrimary.withValues(alpha: .45)),
                    child: SizedBox.square(
                      dimension: avatar + (small ? 2 : 8),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            more > 0 ? '+$more' : 'All',
                            style: PNTypography.bodySemi.copyWith(
                              color: c.textPrimary,
                              fontSize: small ? 12 : 16,
                              height: 1.1,
                            ),
                          ),
                          Text(
                            'PEOPLE',
                            style: PNTypography.caption3Semi.copyWith(
                              color: c.textSecondary,
                              fontSize: small ? 5.5 : 7,
                              letterSpacing: .3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The ring and a fainter inner one.
class _RingsPainter extends CustomPainter {
  _RingsPainter({required this.rx, required this.ry, required this.color});
  final double rx, ry;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawOval(Rect.fromCenter(center: centre, width: rx * 2, height: ry * 2), p..color = color);
    canvas.drawOval(
      Rect.fromCenter(center: centre, width: rx * 1.1, height: ry * 1.1),
      p..color = color.withValues(alpha: color.a * .55),
    );
  }

  @override
  bool shouldRepaint(_RingsPainter old) => old.rx != rx || old.ry != ry || old.color != color;
}

class _DashedCirclePainter extends CustomPainter {
  _DashedCirclePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2 - 1;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    const n = 22;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * 3.14159 / n;
      canvas.drawArc(Rect.fromCircle(center: size.center(Offset.zero), radius: r), a, 3.14159 / n, false, p);
    }
  }

  @override
  bool shouldRepaint(_DashedCirclePainter old) => old.color != color;
}

/// One activity card (PDF anatomy): "Type · Direction" and the date; the
/// name, A/C and the Prime NOW mark, and the amount; a divider; the reason
/// and its tag. A group the customer sent: their faces and "Paid : ৳X".
class ActivityCard extends StatelessWidget {
  const ActivityCard({super.key, required this.book, required this.parts, required this.onTap});
  final CircleBook book;
  final List<CirclePart> parts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final r = parts.first;
    final many = parts.length > 1;
    final p = book.person(r.other);
    final tag = r.tag;
    final total = sumOf(parts);
    final paid = CircleBook.groupPaid(parts);
    final direction = many ? 'Requested From Group' : r.direction;
    final small = PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5);
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: [
        '${r.kind.short} · $direction',
        if (many) parts.map((x) => book.person(x.to).firstName).join(', ') else '${p.firstName}, A/C ${p.last4}',
        circleTaka(total),
        r.why,
        if (many) 'Paid ${circleTaka(paid)}' else ?tag?.label,
        circleDay(r.date),
      ].join(', '),
      child: CircleGlass(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: r.kind.short,
                          style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w600),
                        ),
                        TextSpan(text: ' · $direction'),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: small,
                  ),
                ),
                Text(circleDay(r.date), style: small),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: many
                      ? Align(
                          alignment: Alignment.centerLeft,
                          child: FaceStack([for (final x in parts) book.person(x.to)]),
                        )
                      : Row(
                          children: [
                            Text(
                              p.firstName,
                              style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                            ),
                            Flexible(
                              child: Text(
                                ' · A/C …${p.last4} ',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: small,
                              ),
                            ),
                            const PnMark(size: 13),
                          ],
                        ),
                ),
                Text(circleTaka(total), style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 16)),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    r.why,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.caption1.copyWith(color: c.textSecondary, fontStyle: FontStyle.italic),
                  ),
                ),
                const SizedBox(width: 8),
                if (many)
                  Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: 'Paid : '),
                        TextSpan(
                          text: circleTaka(paid),
                          style: TextStyle(color: c.kvPositive, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    style: small,
                  )
                else if (tag != null)
                  CircleTagPill(tag),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Up to four faces, overlapping.
class FaceStack extends StatelessWidget {
  const FaceStack(this.people, {super.key, this.size = 24});
  final List<CirclePerson> people;
  final double size;

  @override
  Widget build(BuildContext context) {
    final shown = people.take(4).toList();
    return SizedBox(
      height: size,
      width: size + (shown.length - 1) * size * .65,
      child: Stack(
        children: [
          for (final (i, p) in shown.indexed)
            Positioned(
              left: i * size * .65,
              child: CircleFace(p, size: size),
            ),
        ],
      ),
    );
  }
}

/// A line on Coming In / Going Out and a profile: its kind and reason, the
/// amount and date.
class PartLine extends StatelessWidget {
  const PartLine({super.key, required this.part, required this.onTap});
  final CirclePart part;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final r = part;
    return PNPressable(
      onTap: onTap,
      scale: .99,
      semanticLabel: [r.lineKind, r.why, circleTaka(r.amount), circleDay(r.date)].join(', '),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.lineKind,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13.5),
                  ),
                  Text(
                    r.why,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.caption1.copyWith(color: c.textSecondary, fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  circleTaka(r.amount),
                  style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 14),
                ),
                Text(circleDay(r.date), style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A small dot in front of "Coming in" / "Going out".
class Dot extends StatelessWidget {
  const Dot(this.color, {super.key});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 8,
    height: 8,
    margin: const EdgeInsets.only(right: 6),
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );
}

/// Paired monthly bars: in (green) and out (pink), one pair per month.
class MonthBars extends StatelessWidget {
  const MonthBars({super.key, required this.moves, required this.months, this.from = 0, this.height = 90});
  final List<CircleMove> moves;
  final List<DateTime> months;

  /// The first month shown (0–5).
  final int from;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final values = [
      for (var m = from; m < 6; m++)
        (
          moves.where((x) => x.month == m && x.incoming).fold<num>(0, (a, x) => a + x.amount),
          moves.where((x) => x.month == m && !x.incoming).fold<num>(0, (a, x) => a + x.amount),
        ),
    ];
    final top = values.fold<num>(1, (a, v) => [a, v.$1, v.$2].reduce((x, y) => x > y ? x : y));
    Widget bar(num v, Color color) => Container(
      width: 7,
      height: v == 0 ? 2 : (height - 4) * v / top + 2,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
    );
    return ExcludeSemantics(
      child: Row(
        children: [
          for (final (i, (inn, out)) in values.indexed)
            Expanded(
              child: Column(
                children: [
                  SizedBox(
                    height: height,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [bar(inn, c.kvPositive), const SizedBox(width: 3), bar(out, c.kvExpense)],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    monthName(months[from + i]),
                    style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A label over a group ("8 PEOPLE", "OCT 2026").
class CircleLabel extends StatelessWidget {
  const CircleLabel(this.text, {super.key, this.top = 18});
  final String text;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(2, top, 2, 8),
    child: Text(
      text.toUpperCase(),
      style: PNTypography.caption2Medium.copyWith(color: context.pn.colors.textSecondary, letterSpacing: 1.2),
    ),
  );
}
