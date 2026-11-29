import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../dashboard/data/home_controller.dart' show TileSize;
import '../settings/settings_data.dart' show AppRelease;
import 'feedback_data.dart';
import 'feedback_screen.dart' show StatusPill;
import '../../brand/brand_config.dart';

/// What the Feedback widget asks Home to open. Null: the hub.
abstract final class FeedbackAction {
  /// Share feedback / Raise a complaint, at the category.
  static const share = 'Share feedback';
  static const complain = 'Raise a complaint';

  /// "Submission:{id}": its detail.
  static String submission(String id) => 'Submission:$id';

  /// "Flow:{kind}:{feature}": that kind with the feature's category set
  /// (the after-a-flow card).
  static String fromFlow(SubmissionKind kind, String feature) => 'Flow:${kind.name}:$feature';
}

/// The app each flow belongs to (its glyph on the after-a-flow card).
PNApp featureApp(String feature) => switch (feature) {
  'Transfer' => PNApp.transfer,
  'Add Money' => PNApp.addmoney,
  'Bill pay' => PNApp.pay,
  'Top up' => PNApp.topup,
  'Open savings' => PNApp.savings,
  _ => PNApp.support,
};

/// The alpha tag (hidden once released).
const alphaTag = 'alpha v20';

/// "CM…8493".
String shortId(String id) => '${id.substring(0, 2)}…${id.substring(id.length - 4)}';

/// Feedback & Support on Home. The bank takes feedback and complaints only,
/// so the widget leads into those flows and shows what was submitted; no
/// ratings, no replies. Status shows only as the pill; the description never
/// shows on Home.
/// - S: the prompt, or the last submission (category, short ID, date).
/// - M, the first that applies: "Just used Add Money?" within 30 minutes of
///   a flow (Share feedback / Something went wrong, the category set); the
///   latest submission; or the alpha prompt.
/// - L: Share feedback / Raise a complaint, and the last three submissions.
class FeedbackWidget extends StatelessWidget {
  const FeedbackWidget({super.key, required this.size, required this.book, required this.open});

  final TileSize size;
  final FeedbackBook book;
  final void Function([String? action]) open;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: book,
    builder: (context, _) => switch (size) {
      TileSize.s || TileSize.icon => _small(context),
      TileSize.m => _medium(context),
      TileSize.l => _large(context),
    },
  );

  // ── S ──

  Widget _small(BuildContext context) {
    final c = context.pn.colors;
    final last = book.shown.firstOrNull;
    final muted = PNTypography.caption2Medium.copyWith(color: c.textSecondary);
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 14),
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PNAppTile(PNApp.support, size: 44),
              const Spacer(),
              if (last != null) StatusPill(last.status),
            ],
          ),
          const Spacer(),
          Text('Feedback', style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
          const SizedBox(height: 2),
          if (last == null)
            Text('Share an idea or a complaint', style: muted)
          else ...[
            Text(
              'Last: ${last.category}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption2Medium.copyWith(color: c.textPrimary),
            ),
            Text('${shortId(last.id)} · ${dayMonthShort(last.created)}', style: muted),
          ],
        ],
      ),
    );
  }

  // ── M ──

  Widget _medium(BuildContext context) => switch (book.card) {
    FeedbackCard.afterFlow => _afterFlow(context, book.justUsed ?? 'Add Money'), // forced (dev) without a flow
    FeedbackCard.latest => _latest(context),
    FeedbackCard.empty => _default(context),
  };

  /// Just used {feature}? Both buttons open the flow with its category set.
  Widget _afterFlow(BuildContext context, String feature) {
    final c = context.pn.colors;
    void go(SubmissionKind k) {
      book.dismissCheck();
      open(FeedbackAction.fromFlow(k, feature));
    }

    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 14),
      onTap: () => go(SubmissionKind.feedback),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              PNAppTile(featureApp(feature), size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Just used $feature?', style: _title(context)),
                    Text('Tell us how it went', style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                  ],
                ),
              ),
              PNPressable(
                onTap: book.dismissCheck,
                scale: .9,
                semanticLabel: 'Not now',
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: PNIcon(PNGlyph.close, size: 16, color: c.textSecondary),
                ),
              ),
            ],
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: _WideChip(
                  glyph: PNGlyph.messageSquare,
                  label: 'Share feedback',
                  light: true,
                  onTap: () => go(SubmissionKind.feedback),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _WideChip(
                  glyph: PNGlyph.alertCircle,
                  label: 'Something went wrong',
                  onTap: () => go(SubmissionKind.complaint),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// The latest submission.
  Widget _latest(BuildContext context) {
    final s = book.shown.first;
    return PNCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 14, 14),
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(trailing: _SeeAll(onTap: open)),
          const Spacer(),
          _SubmissionRow(submission: s, onTap: () => open(FeedbackAction.submission(s.id))),
          const Spacer(),
          _Actions(open: open),
        ],
      ),
    );
  }

  /// Nothing submitted (or nothing recent): the alpha prompt.
  Widget _default(BuildContext context) {
    final c = context.pn.colors;
    return PNCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 14, 14),
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Header(),
          const SizedBox(height: 4),
          Text(
            AppRelease.isAlpha
                ? '${Brand.app} is in alpha. Tell us what to fix or improve.'
                : 'Tell us what to fix or improve.',
            style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12),
          ),
          const Spacer(),
          _Actions(open: open),
        ],
      ),
    );
  }

  // ── L ──

  Widget _large(BuildContext context) {
    final c = context.pn.colors;
    final recent = book.shown.take(3).toList();
    return PNCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Header(),
          const SizedBox(height: 4),
          Text(
            AppRelease.isAlpha
                ? '${Brand.app} is in alpha. Your feedback shapes it.'
                : 'Your feedback shapes ${Brand.app}.',
            style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ActionTile(
                  glyph: PNGlyph.messageSquare,
                  title: 'Share feedback',
                  line: 'An idea or an opinion',
                  onTap: () => open(FeedbackAction.share),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionTile(
                  glyph: PNGlyph.alertCircle,
                  title: 'Raise a complaint',
                  line: 'Formal, tracked',
                  onTap: () => open(FeedbackAction.complain),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text('Your submissions', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
              ),
              if (recent.isNotEmpty) _SeeAll(onTap: open),
            ],
          ),
          const SizedBox(height: 4),
          if (recent.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PNIcon(PNGlyph.fileText, size: 24, color: c.textSecondary),
                    const SizedBox(height: 8),
                    Text(
                      'Nothing submitted yet. What you send shows here with its ID.',
                      textAlign: TextAlign.center,
                      style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
            )
          else
            for (final s in recent) _SubmissionRow(submission: s, onTap: () => open(FeedbackAction.submission(s.id))),
        ],
      ),
    );
  }

  TextStyle _title(BuildContext context) =>
      PNTypography.bodySemi.copyWith(color: context.pn.colors.textPrimary, fontSize: 15);
}

/// "Feedback & Support", and the alpha tag (or [trailing]).
class _Header extends StatelessWidget {
  const _Header({this.trailing});
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Expanded(child: PNAccentTitle('Feedback', ' & Support')),
      if (trailing != null)
        trailing!
      else if (AppRelease.isAlpha)
        Text(alphaTag, style: PNTypography.caption2.copyWith(color: context.pn.colors.textSecondary)),
    ],
  );
}

class _SeeAll extends StatelessWidget {
  const _SeeAll({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    scale: .95,
    semanticLabel: 'See all',
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text('See all ›', style: PNTypography.caption1Semi.copyWith(color: context.pn.colors.textPrimary)),
    ),
  );
}

/// Category, "{ID} · {kind} · {d MMM}", and the status pill.
class _SubmissionRow extends StatelessWidget {
  const _SubmissionRow({required this.submission, required this.onTap});
  final Submission submission;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final s = submission;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '${s.category}, ${s.status}, ${s.id}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
                  ),
                  Text(
                    '${s.id} · ${s.kind.label} · ${dayMonthShort(s.created)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusPill(s.status),
          ],
        ),
      ),
    );
  }
}

/// Share feedback · Raise complaint, each at the category.
class _Actions extends StatelessWidget {
  const _Actions({required this.open});
  final void Function([String? action]) open;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _WideChip(
          glyph: PNGlyph.messageSquare,
          label: 'Share feedback',
          onTap: () => open(FeedbackAction.share),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: _WideChip(
          glyph: PNGlyph.alertCircle,
          label: 'Raise complaint',
          onTap: () => open(FeedbackAction.complain),
        ),
      ),
    ],
  );
}

/// L's two ways in: a glyph, a title and a line.
class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.glyph, required this.title, required this.line, required this.onTap});
  final PNGlyph glyph;
  final String title;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .97,
      semanticLabel: '$title. $line',
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 10, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Colors.white.withValues(alpha: c.isDark ? .1 : .55),
          border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PNIcon(glyph, size: 20, color: c.textPrimary),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
            ),
            Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption2.copyWith(color: c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// A glass button; [light] is the primary one (light fill, dark text).
class _WideChip extends StatelessWidget {
  const _WideChip({required this.glyph, required this.label, required this.onTap, this.light = false});
  final PNGlyph glyph;
  final String label;
  final VoidCallback onTap;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final fg = light ? PNPalette.ink : c.textPrimary;
    return PNPressable(
      onTap: onTap,
      scale: .97,
      semanticLabel: label,
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(21),
          color: light ? Colors.white.withValues(alpha: .92) : Colors.white.withValues(alpha: c.isDark ? .1 : .55),
          border: light ? null : Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PNIcon(glyph, size: 16, color: fg),
            const SizedBox(width: 7),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, maxLines: 1, style: PNTypography.caption1Semi.copyWith(color: fg)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
