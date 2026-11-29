import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../account/account_state.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../settings/settings_data.dart' show SettingsProfile;
import 'family_data.dart';

/// Family's sheets: the shared glass sheet over a darker (50%) backdrop.
/// Other modules keep the default. No blur: it squares off the native glass behind.
Future<T?> showFamSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool tall = false,
  bool dismissible = true,
  bool scrim = true,
}) => showGlassSheet<T>(context, builder: builder, tall: tall, dismissible: dismissible, scrim: scrim, scrimAlpha: .5);

/// What Family needs from Home: the parent's account, and the ways out.
class FamilyHost {
  const FamilyHost({
    required this.family,
    required this.account,
    required this.onAddMoney,
    required this.onSendMoney,
    this.profile = const SettingsProfile(),
    this.onLocked,
  });

  /// Demo "Account not open yet": Family closes and Home shows its lock.
  final VoidCallback? onLocked;
  final FamilyState family;

  /// The parent (the card flows text their phone).
  final SettingsProfile profile;

  /// Rewards are paid from it, at the moment the parent approves.
  final AccountState account;
  final VoidCallback onAddMoney;

  /// Send money: Transfer to the child.
  final ValueChanged<Kid> onSendMoney;
}

/// Family's shared pieces: the glass card, avatars, the score ring, status
/// chips, the task card, section titles and the sample module cards.

const famPink = Color(0xFFF6B8CB);
const famGreen = PNPalette.neon;

/// Every child's rings and bars (score, borrowing, lessons, goals): one
/// colour, never the child's own, so a ring never melts into the avatar
/// beside it. The avatar and card tint already say whose it is.
const famRing = PNPalette.lilac;

/// A glass card in the app's grouped-row style (r20, white 9%, rim 18%).
/// [border] replaces the rim (amber when someone is waiting for review).
class FamGlass extends StatelessWidget {
  const FamGlass({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.border, this.tint});
  final Widget child;
  final EdgeInsets padding;
  final Color? border;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        // A tint sits on a dark base, so text never reads on bare colour over the glow.
        // A tint sits on a dark base, so text never reads on bare colour over the glow.
        color: tint == null
            ? Colors.white.withValues(alpha: c.isDark ? .09 : .5)
            : Color.alphaBlend(tint!.withValues(alpha: .24), const Color(0x521A1033)),
        border: Border.all(
          color: border ?? Colors.white.withValues(alpha: c.isDark ? .18 : .7),
          width: border == null ? 1 : 1.3,
        ),
      ),
      child: child,
    );
  }
}

/// A child's initial on their colour.
class KidAvatar extends StatelessWidget {
  const KidAvatar(this.kid, {super.key, this.size = 36});
  final Kid kid;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: kid.color,
      shape: BoxShape.circle,
      border: Border.all(color: const Color(0xFF1E1530), width: size < 24 ? 1.2 : 0),
    ),
    child: Text(
      kid.initial,
      style: PNTypography.bodySemi.copyWith(color: const Color(0xFF1E1530), fontSize: size * .42, height: 1),
    ),
  );
}

/// Overlapping mini avatars ("2 to do").
class KidStack extends StatelessWidget {
  const KidStack(this.kids, {super.key, this.size = 18});
  final List<Kid> kids;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size + (kids.length - 1) * size * .62,
    height: size,
    child: Stack(
      children: [
        for (final (i, k) in kids.indexed)
          Positioned(
            left: i * size * .62,
            child: KidAvatar(k, size: size),
          ),
      ],
    ),
  );
}

/// A ring filled to [value] (0–1) around [child].
class ScoreRing extends StatelessWidget {
  const ScoreRing({
    super.key,
    required this.value,
    required this.color,
    required this.size,
    required this.child,
    this.stroke = 5,
  });
  final double value;
  final Color color;
  final double size;
  final double stroke;
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _Ring(value.clamp(0, 1), color, stroke),
      child: Center(child: child),
    ),
  );
}

class _Ring extends CustomPainter {
  _Ring(this.value, this.color, this.stroke);
  final double value;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, math.pi * 2, false, p..color = Colors.white.withValues(alpha: .14));
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value, false, p..color = color);
  }

  @override
  bool shouldRepaint(_Ring old) => old.value != value || old.color != color;
}

/// A line icon in a tile tinted with its kind's colour.
class KindTile extends StatelessWidget {
  const KindTile(this.kind, {super.key, this.size = 44});
  final TaskKind kind;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * .3),
      // Neutral glass: colour in Family means a child, never a kind of task.
      color: Colors.white.withValues(alpha: .1),
      border: Border.all(color: Colors.white.withValues(alpha: .18)),
    ),
    child: PNIcon(kind.glyph, size: size * .45, color: Colors.white),
  );
}

/// A status's small white icon. Colour in Family only ever means a child;
/// a status is its icon and its word ("to review" is a lilac dot).
PNGlyph statusGlyph(KidStatus s) => switch (s) {
  KidStatus.review => PNGlyph.eye,
  KidStatus.overdue => PNGlyph.alertCircle,
  KidStatus.redo => PNGlyph.repeat,
  KidStatus.todo => PNGlyph.clock,
  KidStatus.paid => PNGlyph.check,
};

/// "to review", "overdue", "redo", "to do", "paid" (or "rewarded" for stars only).
String chipWord(KidStatus s, FamilyTask t) => switch (s) {
  KidStatus.review => 'to review',
  KidStatus.overdue => 'overdue',
  KidStatus.redo => 'redo',
  KidStatus.todo => 'to do',
  KidStatus.paid => t.starsOnly ? 'rewarded' : 'paid',
};

/// A child's own line on a profile card: "To review", "Paid · this week 11 of 14".
String kidLine(FamilyTask t, String kid) {
  final s = t.who[kid]!;
  final word = switch (s) {
    KidStatus.review => 'To review',
    KidStatus.overdue => 'Overdue',
    KidStatus.redo => 'Redo asked',
    KidStatus.todo => 'To do',
    KidStatus.paid => switch ((t.auto.contains(kid), t.starsOnly)) {
      (true, true) => 'Rewarded automatically',
      (true, false) => 'Paid automatically',
      (false, true) => 'Rewarded',
      (false, false) => 'Paid',
    },
  };
  final code = t.week[kid];
  if (t.daily && code != null) {
    // Days so far that count: not before it started, not still to come.
    final days = code.split('').where((c) => c != 'o' && c != ' ');
    return '$word · this week ${days.where((c) => c == 'd').length} of ${days.length}';
  }
  return word;
}

/// Every chip's surface: the app's plain glass. Nothing here is filled, so
/// no status ever looks like a button.
BoxDecoration chipDecoration() => BoxDecoration(
  borderRadius: BorderRadius.circular(99),
  color: Colors.white.withValues(alpha: .1),
  border: Border.all(color: Colors.white.withValues(alpha: .18)),
);

/// What needs the parent: a small lilac dot (like an unread badge).
class ReviewDot extends StatelessWidget {
  const ReviewDot({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 7,
    height: 7,
    decoration: BoxDecoration(
      color: PNPalette.lilac,
      shape: BoxShape.circle,
      boxShadow: [BoxShadow(color: PNPalette.lilac.withValues(alpha: .25), spreadRadius: 3)],
    ),
  );
}

/// A small glass pill ("1 to review" with its dot, "All caught up" with a tick).
class FamPill extends StatelessWidget {
  const FamPill(this.label, {super.key, this.glyph, this.review = false});
  final String label;
  final PNGlyph? glyph;

  /// Needs the parent: the lilac dot and bolder text.
  final bool review;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: chipDecoration(),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (review) ...[const ReviewDot(), const SizedBox(width: 7)],
        if (glyph != null && !review) ...[PNIcon(glyph!, size: 12, color: Colors.white), const SizedBox(width: 5)],
        Text(
          label,
          maxLines: 1,
          style: PNTypography.caption2.copyWith(
            color: Colors.white,
            fontWeight: review ? FontWeight.w700 : FontWeight.w500,
            fontSize: 11.5,
          ),
        ),
      ],
    ),
  );
}

/// A status chip: mini avatar(s) + text, on a solid pill of the status's colour.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.kids, required this.status, required this.task});
  final List<Kid> kids;
  final KidStatus status;
  final FamilyTask task;

  @override
  Widget build(BuildContext context) {
    final review = status == KidStatus.review;
    // "Arshia · to review": the dot keeps the name and the status apart, so it
    // can't read as Arshia doing the reviewing. "2 to do" when several share it.
    final text = kids.length == 1
        ? '${kids.first.name} · ${chipWord(status, task)}'
        : '${kids.length} ${chipWord(status, task)}';
    return Container(
      padding: const EdgeInsets.fromLTRB(3, 3, 9, 3),
      decoration: chipDecoration(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          KidStack(kids, size: 18),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption2.copyWith(
                color: Colors.white,
                fontWeight: review ? FontWeight.w700 : FontWeight.w500,
                fontSize: 12,
              ),
            ),
          ),
          const SizedBox(width: 6),
          if (review) const ReviewDot() else PNIcon(statusGlyph(status), size: 12, color: Colors.white),
        ],
      ),
    );
  }
}

/// The reward on a card: "৳100 + 25★", with "each time" under it when it repeats.
class RewardText extends StatelessWidget {
  const RewardText(this.task, {super.key});
  final FamilyTask task;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          rewardText(task.amount, task.stars),
          style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
        ),
        if (task.repeating)
          Text('each time', style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11)),
      ],
    );
  }
}

/// The task card: icon, name, when, reward; then the status chips (or, on a
/// child's profile, that child's line). Amber rim when anyone is waiting.
class TaskCard extends StatelessWidget {
  const TaskCard({super.key, required this.task, required this.family, required this.onTap, this.only});
  final FamilyTask task;
  final FamilyState family;
  final VoidCallback onTap;

  /// On a child's profile: only their line.
  final String? only;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final ks = only == null ? family.kidsOn(task) : [only!];
    final waiting = ks.any((k) => task.who[k] == KidStatus.review);
    // One chip per status, most urgent first; several children share one.
    final groups = <KidStatus, List<Kid>>{};
    for (final k in ks) {
      groups.putIfAbsent(task.who[k]!, () => []).add(family.kid(k) ?? sampleKids.firstWhere((x) => x.id == k));
    }
    final order = groups.keys.toList()..sort((a, b) => urgency(a).compareTo(urgency(b)));
    return PNPressable(
      onTap: onTap,
      scale: .985,
      semanticLabel: '${task.name}, ${whenLine(task)}, ${rewardText(task.amount, task.stars)}',
      child: FamGlass(
        border: waiting ? PNPalette.lilac.withValues(alpha: .8) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                KindTile(task.kind),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(task.name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15.5)),
                      Text(
                        whenLine(task),
                        style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                RewardText(task),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
            ),
            if (only != null)
              Row(
                children: [
                  if (task.who[only] == KidStatus.review)
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 3), child: ReviewDot())
                  else
                    PNIcon(statusGlyph(task.who[only]!), size: 14, color: Colors.white),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      kidLine(task, only!),
                      style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 12.5),
                    ),
                  ),
                ],
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final s in order) StatusChip(kids: groups[s]!, status: s, task: task)],
              ),
          ],
        ),
      ),
    );
  }
}

/// "Tasks 8 ……… See all".
class FamSection extends StatelessWidget {
  const FamSection({super.key, required this.title, this.count, this.onSeeAll, this.trailing});
  final String title;
  final String? count;
  final VoidCallback? onSeeAll;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 10),
      child: Row(
        children: [
          // The title and count take the room left of the buttons and give
          // way (the count first) at large text sizes.
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 17),
                  ),
                ),
                if (count != null) ...[
                  const SizedBox(width: 8),
                  Text(count!, maxLines: 1, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          ?trailing,
          if (onSeeAll != null)
            PNPressable(
              onTap: onSeeAll,
              semanticLabel: 'See all $title',
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 0, 4),
                child: Text('See all', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
              ),
            ),
        ],
      ),
    );
  }
}

/// "All · Shakir · Zarin …": the child filter on the All Tasks, Goals and
/// Borrow Cash pages. [value] null is All.
class KidFilter extends StatelessWidget {
  const KidFilter({super.key, required this.kids, required this.value, required this.onChanged});
  final List<Kid> kids;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    Widget chip(String label, String? id) {
      final on = value == id;
      return PNPressable(
        onTap: () => onChanged(id),
        semanticLabel: '$label${on ? ', selected' : ''}',
        child: AnimatedContainer(
          duration: PNMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(99),
            color: on ? Colors.white : Colors.white.withValues(alpha: .08),
            border: Border.all(color: Colors.white.withValues(alpha: on ? 1 : .16)),
          ),
          child: Text(label, style: PNTypography.caption1Semi.copyWith(color: on ? PNPalette.ink : c.textPrimary)),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          chip('All', null),
          for (final k in kids) ...[const SizedBox(width: 8), chip(k.name, k.id)],
        ],
      ),
    );
  }
}

/// A sideways row of cards that scrolls only itself, as tall as its tallest
/// card (so larger text never clips).
class SideRow extends StatelessWidget {
  const SideRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, w) in children.indexed) ...[if (i > 0) const SizedBox(width: 10), w],
        ],
      ),
    ),
  );
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.color});
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(3),
    child: SizedBox(
      height: 5,
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        backgroundColor: Colors.white.withValues(alpha: .12),
        color: color,
      ),
    ),
  );
}

/// A bar for limits and borrowing.
class FamBar extends StatelessWidget {
  const FamBar({super.key, required this.value, required this.color});
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => _Bar(value: value, color: color);
}

/// A dashed rounded outline (a goal waiting for you).
class DashedRRect extends CustomPainter {
  DashedRRect(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(20)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(DashedRRect old) => old.color != color;
}
