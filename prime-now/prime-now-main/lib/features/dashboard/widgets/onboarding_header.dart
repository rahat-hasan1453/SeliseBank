import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import '../data/home_controller.dart';
import '../data/home_data_state.dart';

/// Room the onboarding header takes above the widgets (in place of the card).
const onboardingHeaderHeight = 214.0;

/// The top of Home before the account is open (stages 0 and 0.x), centred
/// where the card normally sits. From stage 1 the card's spot takes over.
/// - Open an account: what it is, how long it takes, and what to have ready.
/// - Resume: progress through the steps, the next one, Resume, and a quiet
///   Start over.
class OnboardingHeader extends StatelessWidget {
  const OnboardingHeader({
    super.key,
    required this.stage,
    required this.onPrimary,
    this.onStartOver,
    this.resumeDone = resumeStep,
    this.resumeNext,
  });

  /// Resume: steps done, and the next one's name.
  final int resumeDone;
  final String? resumeNext;

  final OnboardingStage stage;

  /// Open an account, or Resume.
  final VoidCallback onPrimary;

  /// Resume's "Start over" (asks first).
  final VoidCallback? onStartOver;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final muted = PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13);
    return SizedBox(
      height: onboardingHeaderHeight,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: switch (stage) {
          OnboardingStage.resume => [
            const _Title('Finish opening', ' your account'),
            const SizedBox(height: 14),
            OpeningSteps(done: resumeDone, total: 6),
            const SizedBox(height: 10),
            Text(
              'Next: ${resumeNext ?? onboardingSteps[resumeStep]} · ~${6 - resumeDone} min left',
              style: muted,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 200,
              child: PNButton(label: 'Resume', expand: true, onPressed: onPrimary),
            ),
            PNPressable(
              onTap: onStartOver,
              scale: .96,
              semanticLabel: 'Start over',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Text(
                  'Start over',
                  style: PNTypography.caption1Semi.copyWith(
                    color: c.textSecondary,
                    decoration: TextDecoration.underline,
                    decorationColor: c.textSecondary,
                  ),
                ),
              ),
            ),
          ],
          _ => [
            const _Title('Banking that moves', ' with you'),
            const SizedBox(height: 6),
            Text('Open an account in about 5 minutes', style: muted),
            const SizedBox(height: 18),
            LightPill(label: 'Open an account', onTap: onPrimary),
            const SizedBox(height: 12),
            ExcludeSemantics(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PNIcon(PNGlyph.card, size: 14, color: c.textSecondary),
                  const SizedBox(width: 4),
                  Text('NID', style: muted.copyWith(fontSize: 12)),
                  Text('  ·  ', style: muted.copyWith(fontSize: 12)),
                  PNIcon(PNGlyph.scanFace, size: 14, color: c.textSecondary),
                  const SizedBox(width: 4),
                  Text('selfie', style: muted.copyWith(fontSize: 12)),
                ],
              ),
            ),
          ],
        },
      ),
    );
  }
}

/// Opening's progress: a segment per step, done green, the next blue.
/// Home's resume header and Settings' "Finish opening" row share it.
class OpeningSteps extends StatelessWidget {
  const OpeningSteps({super.key, required this.done, required this.total, this.width = 240});
  final int done;
  final int total;

  /// Null: as wide as its parent.
  final double? width;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Step ${done + 1} of $total',
    child: SizedBox(
      width: width,
      child: Row(
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Container(
                height: 5,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(3),
                  color: i < done
                      ? const Color(0xFFA6E88A)
                      : i == done
                      ? const Color(0xFF5FA8F5)
                      : Colors.white.withValues(alpha: .15),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// Centred title with a green accent word.
class _Title extends StatelessWidget {
  const _Title(this.first, this.accent);
  final String first;
  final String accent;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: first),
          TextSpan(
            text: accent,
            style: TextStyle(color: c.accentWord),
          ),
        ],
      ),
      textAlign: TextAlign.center,
      style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24, height: 1.2),
    );
  }
}

/// The header's primary action: a light pill with dark text.
class LightPill extends StatelessWidget {
  const LightPill({super.key, required this.label, required this.onTap, this.icon});
  final String label;
  final VoidCallback? onTap;
  final PNGlyph? icon;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    scale: .96,
    semanticLabel: label,
    child: Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[PNIcon(icon!, size: 16, color: PNPalette.ink), const SizedBox(width: 6)],
          Text(label, style: PNTypography.bodySemi.copyWith(color: PNPalette.ink)),
        ],
      ),
    ),
  );
}

/// A small lock on a locked widget's corner.
class LockBadge extends StatelessWidget {
  const LockBadge({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.black.withValues(alpha: .35),
      border: Border.all(color: Colors.white.withValues(alpha: .35)),
    ),
    child: const Center(child: PNIcon(PNGlyph.lock, size: 12, color: Colors.white)),
  );
}

/// Tapping a locked widget: its icon, why it's locked, and the way in.
class LockedSheet extends StatelessWidget {
  const LockedSheet({super.key, required this.item, required this.stage, required this.onPrimary});
  final HomeItem item;
  final OnboardingStage stage;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final app = (item as AppItem).app;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        PNAppTile(app, size: 56),
        const SizedBox(height: 14),
        Text(
          stage == OnboardingStage.resume
              ? 'Finish opening your account to use ${item.widgetName}'
              : 'Open an account to use ${item.widgetName}',
          textAlign: TextAlign.center,
          style: PNTypography.title.copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: 18),
        PNButton(
          label: stage == OnboardingStage.resume ? 'Resume' : 'Open an account',
          expand: true,
          onPressed: onPrimary,
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}
