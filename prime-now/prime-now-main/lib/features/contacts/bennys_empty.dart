import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../business/business_mode.dart' show inBusiness;

/// Empty My Bennys, told like onboarding's "How it works": a two-tone title,
/// then three steps, each beside a small looping picture of that moment. It
/// fits without scrolling; the docked field stays the way in.
class BennysCompact extends StatefulWidget {
  const BennysCompact({super.key});
  @override
  State<BennysCompact> createState() => _BennysCompactState();
}

class _BennysCompactState extends State<BennysCompact> with SingleTickerProviderStateMixin, _Loop {
  @override
  Duration get period => const Duration(milliseconds: 3200);
  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(context),
        const SizedBox(height: 16),
        AnimatedBuilder(
          animation: loop,
          builder: (context, _) {
            final t = (loop.value / .75).clamp(0.0, 1.0);
            return Column(
              children: [
                for (final (i, (lead, accent, line, k)) in _steps.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 112,
                          child: _frame(_Tiny(kind: k, t: t), height: 78),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: '${i + 1}  ',
                                      style: TextStyle(color: c.accentWord),
                                    ),
                                    TextSpan(text: '$lead$accent'),
                                  ],
                                ),
                                style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14),
                              ),
                              const SizedBox(height: 2),
                              Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

enum _Mini { add, accounts, send }

const _steps = <(String, String, String, _Mini)>[
  ('Add ', 'someone', 'Type their name or mobile number below.', _Mini.add),
  (
    'All their accounts, ',
    'together',
    'Bank accounts, wallets, top-up numbers and cards, under one Benny.',
    _Mini.accounts,
  ),
  ('Tap and ', 'send', 'Tap any of their accounts to send money, top up or pay their card bill.', _Mini.send),
];

Widget _frame(Widget child, {double height = 92}) => Container(
  height: height,
  clipBehavior: Clip.antiAlias,
  decoration: BoxDecoration(
    borderRadius: BorderRadius.circular(14),
    // Lighter than the onboarding minis: a soft glass, top a touch brighter.
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Colors.white.withValues(alpha: .16), Colors.white.withValues(alpha: .09)],
    ),
    border: Border.all(color: Colors.white.withValues(alpha: .22)),
  ),
  child: child,
);

Widget _title(BuildContext context, {bool centre = false}) {
  final c = context.pn.colors;
  return Column(
    crossAxisAlignment: centre ? CrossAxisAlignment.center : CrossAxisAlignment.start,
    children: [
      Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: 'No Bennys '),
            TextSpan(
              text: 'yet',
              style: TextStyle(color: c.accentWord),
            ),
          ],
        ),
        style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24, height: 1.2),
      ),
      const SizedBox(height: 4),
      Text(
        'The people you save, and their accounts, show here.',
        textAlign: centre ? TextAlign.center : TextAlign.start,
        style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
      ),
    ],
  );
}

mixin _Loop<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  Duration get period;
  late final loop = AnimationController(vsync: this, duration: period);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      loop
        ..stop()
        ..value = .99;
    } else if (!loop.isAnimating) {
      loop.repeat();
    }
  }

  @override
  void dispose() {
    loop.dispose();
    super.dispose();
  }
}

/// Small pictures drawn for their tile (about 100–130 × 70), so nothing is
/// cropped: one idea each, big and simple.
class _Tiny extends StatelessWidget {
  const _Tiny({required this.kind, required this.t});
  final _Mini kind;
  final double t;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final face = Container(
      width: 26,
      height: 26,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFB9A7FF),
        border: Border.all(color: Colors.white.withValues(alpha: .55), width: 1.5),
      ),
      child: Text(
        inBusiness ? 'MR' : 'FK',
        style: PNTypography.caption3Semi.copyWith(color: PNPalette.ink, fontSize: 9.5),
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(10),
      child: switch (kind) {
        // A field typing "Farh…", then a plus ready to add.
        _Mini.add => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 24,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Colors.white.withValues(alpha: .1),
                border: Border.all(color: Colors.white.withValues(alpha: .2)),
              ),
              child: Row(
                children: [
                  Text(
                    _example.substring(0, (6 * (t / .6).clamp(0.0, 1.0)).round()),
                    style: PNTypography.caption2.copyWith(color: Colors.white, fontSize: 10.5),
                  ),
                  Container(width: 1.2, height: 11, color: c.accentWord),
                ],
              ),
            ),
            const SizedBox(height: 7),
            Opacity(
              opacity: ((t - .6) / .25).clamp(0.0, 1.0),
              child: Row(
                children: [
                  Container(
                    width: 16,
                    height: 16,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: c.accent.withAlpha(0xD9)),
                    child: PNIcon(PNGlyph.plus, size: 10, color: Colors.white),
                  ),
                  const SizedBox(width: 5),
                  Text('Add', style: PNTypography.caption3Semi.copyWith(color: Colors.white, fontSize: 10)),
                ],
              ),
            ),
          ],
        ),
        // One face; their accounts gather under it as small marks.
        _Mini.accounts => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                face,
                const SizedBox(width: 6),
                Text(_example, style: PNTypography.caption3Semi.copyWith(color: Colors.white, fontSize: 10.5)),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 18,
              child: Stack(
                children: [
                  for (final (i, (l, col, ink)) in const [
                    ('N', Color(0xFF1E1238), Color(0xFFB4EC98)),
                    ('b', Color(0xFFE2136E), Colors.white),
                    ('n', Color(0xFFF26522), Colors.white),
                    ('+2', Color(0xFF4A3592), Colors.white),
                  ].indexed)
                    Positioned(
                      left: i * 13.0,
                      child: Opacity(
                        opacity: (t * 4 - i).clamp(0.0, 1.0),
                        child: Container(
                          width: 18,
                          height: 18,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: col,
                            border: Border.all(color: const Color(0xFF6B4FA8), width: 1.5),
                          ),
                          child: Text(
                            l,
                            style: PNTypography.caption3Semi.copyWith(color: ink, fontSize: 8.5, letterSpacing: 0),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        // Any of their accounts: a ring moves across them, one is picked, an amount follows.
        _Mini.send => Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 22,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  for (final (i, (l, col, ink)) in const [
                    ('N', Color(0xFF1E1238), Color(0xFFB4EC98)),
                    ('b', Color(0xFFE2136E), Colors.white),
                    ('n', Color(0xFFF26522), Colors.white),
                    ('+2', Color(0xFF4A3592), Colors.white),
                  ].indexed)
                    Positioned(
                      left: i * 17.0,
                      top: 2,
                      child: Container(
                        width: 18,
                        height: 18,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: col,
                          border: Border.all(
                            color: i == (t < .5 ? (t * 8).floor() % 4 : 0) ? Colors.white : const Color(0xFF6B4FA8),
                            width: i == (t < .5 ? (t * 8).floor() % 4 : 0) ? 2 : 1.5,
                          ),
                        ),
                        child: Text(
                          l,
                          style: PNTypography.caption3Semi.copyWith(color: ink, fontSize: 8.5, letterSpacing: 0),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Opacity(
              opacity: ((t - .5) / .25).clamp(0.0, 1.0),
              child: Row(
                children: [
                  Text('৳1,500', style: PNTypography.amountL.copyWith(color: Colors.white, fontSize: 16)),
                  const SizedBox(width: 6),
                  PNIcon(PNGlyph.send, size: 12, color: Colors.white.withValues(alpha: .8)),
                ],
              ),
            ),
          ],
        ),
      },
    );
  }
}

/// The explainer's example Benny: a friend, or (business) a supplier.
String get _example => inBusiness ? 'Meghna' : 'Farhan';
