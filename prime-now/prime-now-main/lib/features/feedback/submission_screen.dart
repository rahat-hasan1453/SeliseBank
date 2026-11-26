import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton, showGlassSheet;
import 'feedback_data.dart';
import 'feedback_screen.dart';

/// Back, and a centred title.
class SubmissionHeader extends StatelessWidget {
  const SubmissionHeader({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 8),
    child: SizedBox(
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: GlassCircleButton(
              icon: PNGlyph.chevronLeft,
              label: 'Back',
              size: 44,
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ),
          PNAccentTitle(title, '', large: true, onHero: true),
        ],
      ),
    ),
  );
}

/// One submission, read only: the category and the bank's status, the ID
/// (copy), the kind and date, for a complaint the sub-category and reason,
/// what the customer said and the attachment. No replies in the app.
class SubmissionScreen extends StatelessWidget {
  const SubmissionScreen({super.key, required this.submission});
  final Submission submission;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final s = submission;
    final muted = PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12);
    return Scaffold(
      backgroundColor: c.canvas,
      body: Stack(
        children: [
          const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                SubmissionHeader(title: s.kind.label),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(PNSpace.edge, 4, PNSpace.edge, 24),
                    children: [
                      FeedbackGlass(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(s.category, style: PNTypography.title.copyWith(color: c.textPrimary)),
                                ),
                                const SizedBox(width: 8),
                                Padding(padding: const EdgeInsets.only(top: 3), child: StatusPill(s.status)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            IdLine(id: s.id, style: muted),
                            Row(
                              children: [
                                Text(s.kind.label, style: muted.copyWith(color: c.accentWord)),
                                Text('  ·  ${submittedLine(s.created)}', style: muted),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Divider(height: 1, color: c.textPrimary.withValues(alpha: .14)),
                            ),
                            if (s.sub != null) ...[
                              Text(
                                [s.sub, ?s.reason].join(' · '),
                                style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
                              ),
                              const SizedBox(height: 6),
                            ],
                            Text(s.text, style: PNTypography.body.copyWith(color: c.textPrimary, height: 1.35)),
                            if (s.attachment case final a?) ...[
                              const SizedBox(height: 12),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: _AttachmentChip(attachment: a),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: c.textPrimary.withValues(alpha: .07),
                        ),
                        child: Row(
                          children: [
                            PNIcon(PNGlyph.info, size: 16, color: c.textSecondary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'We’re reviewing this. Any update will show here.',
                                style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The attached image; opens a preview.
class _AttachmentChip extends StatelessWidget {
  const _AttachmentChip({required this.attachment});
  final Attachment attachment;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final a = attachment;
    return PNPressable(
      onTap: () => showGlassSheet<void>(
        context,
        builder: (ctx) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(a.name, style: PNTypography.title.copyWith(color: c.textPrimary)),
            Text(sizeLine(a.mb), style: PNTypography.caption2.copyWith(color: c.textSecondary)),
            const SizedBox(height: 12),
            // MOCK: the image itself, until uploads land.
            Container(
              height: 320,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: c.textPrimary.withValues(alpha: .08),
              ),
              child: Center(child: PNIcon(PNGlyph.image, size: 40, color: c.textSecondary)),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
      scale: .96,
      semanticLabel: 'Attachment ${a.name}, preview',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: c.textPrimary.withValues(alpha: .1)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PNIcon(PNGlyph.image, size: 15, color: c.textPrimary),
            const SizedBox(width: 6),
            Text(a.name, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
            Text('  ${sizeLine(a.mb)}', style: PNTypography.caption2.copyWith(color: c.textSecondary)),
          ],
        ),
      ),
    );
  }
}
