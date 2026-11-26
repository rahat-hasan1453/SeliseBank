import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../onboarding/onboarding_ui.dart' show ChoiceList, ObLabel;
import 'overlays/widget_sheets.dart' show showGlassSheet;

/// One demo topic for the Demo sheet's "Examples": a title, a short line,
/// its choices (a name and a plain line each), the one picked, how to pick.
typedef DemoTopic = ({
  String title,
  String line,
  List<(String, String)> options,
  int Function() picked,
  void Function(int) pick,
});

/// Home registers its topics while it's up (personal mode); null otherwise.
List<DemoTopic> Function()? demoExamples;

/// "Examples" in the Demo sheet: a row per topic with its current choice.
/// Empty when Home isn't up (or in business).
class DemoExamples extends StatefulWidget {
  const DemoExamples({super.key});

  @override
  State<DemoExamples> createState() => _DemoExamplesState();
}

class _DemoExamplesState extends State<DemoExamples> {
  @override
  Widget build(BuildContext context) {
    final topics = demoExamples?.call();
    if (topics == null || topics.isEmpty) return const SizedBox.shrink();
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ObLabel('Examples'),
        Container(
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .07),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: .1)),
          ),
          child: Column(
            children: [
              for (final (i, t) in topics.indexed) ...[
                if (i > 0)
                  Container(
                    height: 1,
                    margin: const EdgeInsets.only(left: 16),
                    color: Colors.white.withValues(alpha: .08),
                  ),
                PNPressable(
                  onTap: () async {
                    await showGlassSheet<void>(context, builder: (_) => _TopicSheet(topic: t));
                    if (mounted) setState(() {});
                  },
                  semanticLabel: t.title,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                    child: Row(
                      children: [
                        Expanded(child: Text(t.title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary))),
                        Text(
                          t.options[t.picked()].$1,
                          style: PNTypography.caption1.copyWith(color: c.textSecondary),
                        ),
                        const SizedBox(width: 6),
                        PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// A topic: its title and line, then the choices; picking one sets it,
/// closes and says so.
class _TopicSheet extends StatelessWidget {
  const _TopicSheet({required this.topic});
  final DemoTopic topic;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(topic.title, style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 4),
        Text(topic.line, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        const SizedBox(height: 12),
        ChoiceList<int>(
          items: [for (final (i, o) in topic.options.indexed) (value: i, title: o.$1, line: o.$2, tag: null)],
          current: topic.picked(),
          onPick: (i) {
            topic.pick(i);
            Navigator.of(context).pop();
            showPNToast(context, '${topic.title}: ${topic.options[i].$1}');
          },
        ),
      ],
    );
  }
}
