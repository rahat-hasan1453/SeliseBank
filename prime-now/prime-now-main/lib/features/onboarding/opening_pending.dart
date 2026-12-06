import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';

/// The account steps after Compliance: the ones a person can skip, in order.
const openingStepLabels = ['Compliance', 'NID', 'Selfie', 'Phone', 'Details', 'Nominee'];

const _canvas = PNFrost.canvas;
const _ink = Color(0xFFF4F5F8);
const _soft = Color(0xFF8D93A0);
// The app's accent: the nav's Home pill (frost_nav.dart _blue / _ink).
const _accent = Color(0xFF9DB8FF);
const _accentInk = Color(0xFF0A1440);
const _ok = _accent;
const _green = _accent;
const _amber = Color(0xFFF59E0B);
const _blue = Colors.white; // the next step
const _line = Color(0x1FFFFFFF);
const _card = Color(0x0DFFFFFF);

TextStyle _t(double size, FontWeight w, Color c) =>
    TextStyle(fontFamily: 'Urbanist', fontSize: size, fontWeight: w, color: c);

/// The first skipped step, or '' when none is left.
String _nextOf(Set<String> pending) => openingStepLabels.firstWhere(pending.contains, orElse: () => '');

/// What a locked feature says when tapped.
const kOpeningLockedToast = 'Finish opening your account to unlock';

/// [OpeningHero]'s height: it takes the balance block's place on Home.
const kOpeningHeroHeight = 218.0;

/// Home's top block while the account isn't open: the steps to finish, in the balance's place.
class OpeningHero extends StatelessWidget {
  const OpeningHero({super.key, required this.pending, required this.resume});

  /// The skipped steps still to finish.
  final Set<String> pending;

  /// Opens the journey at a step (its label), or null to start over.
  final void Function(String? step) resume;

  @override
  Widget build(BuildContext context) {
    final next = _nextOf(pending);
    return SizedBox(
      height: kOpeningHeroHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // one line, as in the reference: it shrinks to fit narrow phones rather than wrap
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                const TextSpan(
                  children: [
                    TextSpan(text: 'Finish opening '),
                    TextSpan(text: 'your account', style: TextStyle(color: _green)),
                  ],
                ),
                maxLines: 1,
                style: _t(28, FontWeight.w700, _ink).copyWith(letterSpacing: -.5),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Row(
                children: [
                  for (final (i, s) in openingStepLabels.indexed) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          color: !pending.contains(s)
                              ? _green
                              : s == next
                              ? _blue
                              : const Color(0x33FFFFFF),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              next.isEmpty ? 'Nothing left to finish' : 'Next: $next · about ${pending.length * 2} min left',
              textAlign: TextAlign.center,
              style: _t(15, FontWeight.w500, const Color(0xCCFFFFFF)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 34),
              child: _Pill(
                label: 'Resume',
                solid: false,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => OpeningChecklist(pending: pending, resume: resume)),
                ),
              ),
            ),
            _Link(label: 'Start over', onTap: () => resume(null)),
          ],
        ),
      ),
    );
  }
}

/// An existing Home section before the account is open: faded, a lock at its top-right corner,
/// and a tap anywhere on it says what to finish.
class LockedSection extends StatelessWidget {
  const LockedSection({super.key, required this.child, this.badgeTop = -10});

  final Widget child;

  /// Where the lock sits; the Hub puts it inside its clipped panel.
  final double badgeTop;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => showPNToast(context, kOpeningLockedToast),
    child: Semantics(
      label: 'Locked. $kOpeningLockedToast',
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          IgnorePointer(child: Opacity(opacity: .4, child: child)),
          Positioned(
            top: badgeTop,
            right: 10, // inside the screen even on the full-width cards row
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xE6101426),
                border: Border.all(color: const Color(0x40FFFFFF)),
              ),
              child: const Center(child: PNIcon(PNGlyph.lock, size: 14, color: _ink)),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The steps to finish, with the ones skipped marked; "Resume" goes to the first of them.
class OpeningChecklist extends StatelessWidget {
  const OpeningChecklist({super.key, required this.pending, required this.resume});

  final Set<String> pending;
  final void Function(String? step) resume;

  /// Leaves this page, then opens the journey at [step] (null: start over).
  void _go(BuildContext context, String? step) {
    Navigator.of(context).pop();
    resume(step);
  }

  @override
  Widget build(BuildContext context) {
    final next = _nextOf(pending);
    final done = 7 - pending.length; // the login, plus the account steps not skipped
    return Scaffold(
      backgroundColor: _canvas,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PNPressable(
                      onTap: () => Navigator.of(context).pop(),
                      semanticLabel: 'Back',
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x1FFFFFFF)),
                        child: const Center(child: PNIcon(PNGlyph.chevronLeft, size: 18, color: _ink)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text('Open your account', style: _t(13, FontWeight.w500, _soft)),
                  const SizedBox(height: 6),
                  Text(
                    'Finish opening your account',
                    style: _t(28, FontWeight.w700, _ink).copyWith(letterSpacing: -.4),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your features unlock once all steps are done.',
                    style: _t(15, FontWeight.w500, _soft),
                  ),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: done / 7,
                      minHeight: 8,
                      backgroundColor: const Color(0x1AFFFFFF),
                      color: _ok,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text('$done of 7 done', style: _t(13, FontWeight.w500, _soft)),
                      const Spacer(),
                      Text('about ${pending.length * 2} min left', style: _t(13, FontWeight.w500, _soft)),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Container(
                    decoration: BoxDecoration(
                      color: _card,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: _line),
                    ),
                    child: Column(
                      children: [
                        const _Step(label: 'Create your login', sub: 'Done', state: _S.done),
                        for (final s in openingStepLabels)
                          _Step(
                            label: s,
                            sub: pending.contains(s) ? 'Skipped' : 'Done',
                            state: pending.contains(s) ? (s == next ? _S.next : _S.skipped) : _S.done,
                            onTap: pending.contains(s) ? () => _go(context, s) : null,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: 'Only '),
                        TextSpan(text: 'finishing these steps', style: _t(13.5, FontWeight.w700, _ink)),
                        const TextSpan(text: ' unlocks your features. Tap a step to continue from there.'),
                      ],
                    ),
                    textAlign: TextAlign.center,
                    style: _t(13.5, FontWeight.w500, _soft).copyWith(height: 1.45),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Pill(
                    label: next.isEmpty ? 'Continue' : 'Resume at $next',
                    solid: true,
                    onTap: () => _go(context, next.isEmpty ? null : next),
                  ),
                  _Link(label: 'Start over', onTap: () => _go(context, null)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _S { done, skipped, next }

class _Step extends StatelessWidget {
  const _Step({required this.label, required this.sub, required this.state, this.onTap});

  final String label, sub;
  final _S state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (Color c, Widget mark) = switch (state) {
      _S.done => (_ok, const PNIcon(PNGlyph.check, size: 14, color: _accentInk, stroke: 2.8)),
      _S.skipped => (_amber, Text('!', style: _t(14, FontWeight.w700, _amber))),
      _S.next => (_blue, Text('›', style: _t(16, FontWeight.w700, _accentInk))),
    };
    final row = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      decoration: BoxDecoration(
        color: state == _S.next ? const Color(0x129DB8FF) : null,
        border: const Border(top: BorderSide(color: _line)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: state == _S.skipped ? const Color(0x29F59E0B) : c,
              border: state == _S.skipped ? Border.all(color: const Color(0x80F59E0B)) : null,
            ),
            child: Center(child: mark),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: _t(16, FontWeight.w600, _ink)),
                Text(sub, style: _t(12.5, FontWeight.w500, state == _S.skipped ? _amber : _soft)),
              ],
            ),
          ),
          if (onTap != null) Text('›', style: _t(18, FontWeight.w500, _soft)),
        ],
      ),
    );
    return onTap == null
        ? row
        : PNPressable(onTap: onTap, semanticLabel: '$label: $sub. Continue', child: row);
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.solid, required this.onTap});

  final String label;
  final bool solid;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 58,
      margin: const EdgeInsets.only(top: 22),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: solid ? Colors.white : _accent,
        borderRadius: BorderRadius.circular(29),
        boxShadow: solid ? null : [BoxShadow(color: _accent.withValues(alpha: .3), blurRadius: 30, offset: const Offset(0, 10))],
      ),
      child: Text(label, style: _t(17, FontWeight.w600, solid ? const Color(0xFF14161C) : _accentInk)),
    ),
  );
}

class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 4),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: _t(15, FontWeight.w600, _ink).copyWith(decoration: TextDecoration.underline),
      ),
    ),
  );
}
