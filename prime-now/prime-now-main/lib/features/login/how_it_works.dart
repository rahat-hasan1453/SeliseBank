import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../onboarding/onboarding_ui.dart';
import '../transfer/flow_ui.dart' show FlowHeader, SpringIn;
import 'login_screens.dart' show PillTag;
import '../../brand/brand_config.dart';

/// "How it works": the login update on one scrolling page. A numbered
/// timeline of five glass cards, each with a light looping picture of the
/// part of the screen it means (still with Reduce Motion).
class HowItWorksView extends StatelessWidget {
  const HowItWorksView({super.key, required this.name, required this.onBack, required this.onStart});
  final String name;
  final VoidCallback onBack;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final steps = <(String, String, String, _Mini)>[
      ('Your ', 'username', 'Start with the one you’ve always used.', _Mini.username),
      ('A quick ', 'code', 'We text it to the number on your bank record.', _Mini.code),
      ('A new ', 'username', 'Pick one for the updated app. Suggestions help.', _Mini.suggestion),
      ('A new ', 'mPIN', 'Six digits, typed twice.', _Mini.mpin),
      ('And you’re ', 'home', 'Everything just where you left it.', _Mini.home),
    ];
    return Column(
      children: [
        FlowHeader(title: 'How it', accent: ' works', onClose: null, onBack: onBack),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(PNSpace.edge, 10, PNSpace.edge, 20),
            child: SpringIn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(alignment: Alignment.centerLeft, child: PillTag('Your existing account')),
                  const SizedBox(height: 12),
                  Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: 'Same $kBrandApp, '),
                        TextSpan(
                          text: 'updated',
                          style: TextStyle(color: c.accentWord),
                        ),
                      ],
                    ),
                    style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24, height: 1.2),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Your account, money and cards don’t move. Only how you log in changes, once.',
                    style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  for (final (i, (lead, accent, line, mini)) in steps.indexed)
                    _TimelineStep(
                      number: i + 1,
                      last: i == steps.length - 1,
                      lead: lead,
                      accent: accent,
                      line: line,
                      picture: _MiniScreen(kind: mini, name: name),
                    ),
                ],
              ),
            ),
          ),
        ),
        ObDock(primary: 'Let’s start', onPrimary: onStart),
      ],
    );
  }
}

/// A green numbered circle on a thin green line, and its glass card.
class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.number,
    required this.last,
    required this.lead,
    required this.accent,
    required this.line,
    required this.picture,
  });
  final int number;
  final bool last;
  final String lead;
  final String accent;
  final String line;
  final Widget picture;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final g = c.accentWord;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: g),
                  child: Center(
                    child: Text('$number', style: PNTypography.caption1Semi.copyWith(color: PNPalette.ink)),
                  ),
                ),
                if (!last) Expanded(child: Container(width: 2, color: g.withValues(alpha: .45))),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 12),
              child: PNGlass(
                radius: BorderRadius.circular(20),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    picture,
                    const SizedBox(height: 10),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: lead),
                          TextSpan(
                            text: accent,
                            style: TextStyle(color: g),
                          ),
                        ],
                      ),
                      style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _Mini { username, code, suggestion, mpin, home }

/// The top half of a small phone screen, cropped to the part that matters,
/// looping every few seconds.
class _MiniScreen extends StatefulWidget {
  const _MiniScreen({required this.kind, required this.name});
  final _Mini kind;
  final String name;

  @override
  State<_MiniScreen> createState() => _MiniScreenState();
}

class _MiniScreenState extends State<_MiniScreen> with SingleTickerProviderStateMixin {
  late final _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_still) {
      _loop
        ..stop()
        ..value = 1;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return ExcludeSemantics(
      child: Container(
        height: 92,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: const Color(0xFF2A1A44),
          border: Border.all(color: Colors.white.withValues(alpha: .12)),
        ),
        child: AnimatedBuilder(
          animation: _loop,
          builder: (context, _) {
            // Most of the loop builds up; the end holds the finished picture.
            final t = (_loop.value / .75).clamp(0.0, 1.0);
            return Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: switch (widget.kind) {
                _Mini.username => _question('What’s your username?', _field(_typed('mariah.k', t), c)),
                _Mini.code => _question('Enter the code', _boxes(t, c)),
                _Mini.suggestion => _question('Pick a new username', _chips(c)),
                _Mini.mpin => _question('Set a new mPIN', _dots(t, c)),
                _Mini.home => _home(c),
              },
            );
          },
        ),
      ),
    );
  }

  String _typed(String s, double t) => s.substring(0, (s.length * t).round());

  Widget _question(String q, Widget below) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(q, style: PNTypography.caption1Semi.copyWith(color: Colors.white, fontSize: 12)),
      const SizedBox(height: 10),
      below,
    ],
  );

  Widget _field(String text, PNColors c) => Container(
    height: 32,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      color: Colors.white.withValues(alpha: .1),
      border: Border.all(color: Colors.white.withValues(alpha: .2)),
    ),
    child: Row(
      children: [
        Text(text, style: PNTypography.caption1.copyWith(color: Colors.white)),
        Container(width: 1.5, height: 14, color: c.accentWord),
      ],
    ),
  );

  Widget _boxes(double t, PNColors c) => Row(
    children: [
      for (var i = 0; i < 6; i++)
        Container(
          width: 26,
          height: 32,
          margin: const EdgeInsets.only(right: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            color: Colors.white.withValues(alpha: .08),
            border: Border.all(color: (t * 6).floor() == i ? c.accentWord : Colors.white.withValues(alpha: .2)),
          ),
          child: Center(
            child: Text(
              i < (t * 6).floor() ? '482913'[i] : '',
              style: PNTypography.caption1Semi.copyWith(color: Colors.white),
            ),
          ),
        ),
    ],
  );

  Widget _chips(PNColors c) {
    final s = widget.name.toLowerCase();
    final pulse = _still ? 1.0 : (1 + (_loop.value * 2 % 1 < .5 ? _loop.value * 2 % 1 : 1 - _loop.value * 2 % 1) * .12);
    Widget chip(String label, {bool on = false}) => Transform.scale(
      scale: on ? pulse : 1,
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        margin: const EdgeInsets.only(right: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: on ? context.pn.colors.accent.withAlpha(0xD9) : Colors.white.withValues(alpha: .1),
          border: Border.all(color: Colors.white.withValues(alpha: on ? .35 : .2)),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(label, style: PNTypography.caption2Medium.copyWith(color: Colors.white)),
        ),
      ),
    );
    return Row(children: [chip('${s}90', on: true), chip('$s.dhaka')]);
  }

  Widget _dots(double t, PNColors c) => Row(
    children: [
      for (var i = 0; i < 6; i++)
        Container(
          width: 12,
          height: 12,
          margin: const EdgeInsets.only(right: 10),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < (t * 6).floor() ? Colors.white : Colors.transparent,
            border: Border.all(color: Colors.white.withValues(alpha: .7), width: 1.3),
          ),
        ),
    ],
  );

  Widget _home(PNColors c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Balance', style: PNTypography.caption2.copyWith(color: Colors.white.withValues(alpha: .7))),
      Opacity(
        opacity: _still ? 1 : (_loop.value * 1.6).clamp(0.0, 1.0),
        child: Text('৳86,000.35', style: PNTypography.amountL.copyWith(color: Colors.white, fontSize: 20)),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: Container(
                height: 16,
                margin: EdgeInsets.only(right: i < 2 ? 6 : 0),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  color: Colors.white.withValues(alpha: .1),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}
