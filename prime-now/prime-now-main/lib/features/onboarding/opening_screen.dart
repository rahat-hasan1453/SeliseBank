import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../bills/otp_sheet.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../transfer/flow_ui.dart';
import 'address_sheet.dart';
import 'capture_screens.dart';
import 'nominee_list.dart';
import 'nominee_sheet.dart';
import 'onboarding_data.dart';
import 'onboarding_ui.dart';
import '../../brand/brand_config.dart';

const _stepCards = <Ready>[
  (
    glyph: PNGlyph.globe,
    color: Color(0xFFB4EC98),
    title: 'Quick compliance check',
    line: 'Two quick questions for tax rules',
  ),
  (glyph: PNGlyph.idCard, color: Color(0xFFB9A7FF), title: 'Your NID', line: 'Photos of the front and back'),
  (glyph: PNGlyph.smile, color: Color(0xFFFFB3C7), title: 'Face check', line: 'A 10-second selfie video'),
  (
    glyph: PNGlyph.bank,
    color: Color(0xFFFFD59E),
    title: 'Your $kBrandBank account',
    line: 'Only if you already bank with us',
  ),
  (glyph: PNGlyph.home, color: Color(0xFF9EE6C4), title: 'A few more details', line: 'Address, family and work'),
  (glyph: PNGlyph.users, color: Color(0xFF9ED8FF), title: 'Your nominee', line: 'Up to 10 people, and their shares'),
];

/// "Saved. Pick up where you left off any time." and Home's resume block.
void leaveOpening(BuildContext context, Onboarding f) {
  f.leaveOpening();
  showPNToast(context, 'Saved. Pick up where you left off any time.');
}

/// "Let's open your account": six staggered cards, then Let's go.
class OpeningIntro extends StatelessWidget {
  const OpeningIntro({super.key, required this.flow});
  final Onboarding flow;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      children: [
        FlowHeader(title: 'Open an', accent: ' account', onClose: flow.closeIntro),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(PNSpace.edge, 14, PNSpace.edge, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SpringIn(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: 'Let’s open your '),
                        TextSpan(
                          text: 'account',
                          style: TextStyle(color: c.accentWord),
                        ),
                      ],
                    ),
                    style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24, height: 1.2),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Six short steps · about 5 minutes · keep your NID card handy',
                  style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 20),
                const ReadyCards(_stepCards, numbered: true),
              ],
            ),
          ),
        ),
        ObDock(primary: 'Let’s go', onPrimary: flow.beginOpening),
      ],
    );
  }
}

/// One of the six steps, under the segments. ✕ saves and goes Home.
class OpeningView extends StatefulWidget {
  const OpeningView({super.key, required this.flow});
  final Onboarding flow;

  @override
  State<OpeningView> createState() => _OpeningViewState();
}

class _OpeningViewState extends State<OpeningView> {
  Onboarding get _f => widget.flow;

  void _complete(int i) {
    final toast = _f.complete(i);
    if (toast != null) showPNToast(context, toast);
  }

  Future<void> _scan() async {
    final ok = await openNidCamera(context, _f);
    if (ok == true && mounted) _f.setSub(OpenSub.nidReview);
  }

  void _rescan() {
    _f.frontScanned = _f.backScanned = false;
    _f.setSub(OpenSub.nidPrep);
  }

  Future<void> _fixDetail() async {
    final r = _f.nid!;
    final out = await showGlassSheet<NidRecord>(context, builder: (_) => _FixNid(record: r));
    if (out != null && mounted) {
      _f.nid = out;
      _f.changed();
    }
  }

  Future<void> _face() async {
    final ok = await openFaceCheck(context, _f);
    if (ok == true && mounted) _complete(2);
  }

  Future<void> _linkCode() async {
    final ok = await showOtpSheet(context, to: _f.nid?.recordPhone ?? '');
    if (ok == true && mounted) _complete(3);
  }

  Future<void> _presentElsewhere() async {
    final a = await showAddressSheet(context, title: 'Your present address');
    if (a == null || !mounted) return;
    _f.livesAtPermanent = false;
    _f.present = a;
    _f.nextDetail();
  }

  Future<void> _editPermanent() async {
    final a = await showAddressSheet(context, title: 'Your permanent address');
    if (a == null || !mounted) return;
    _f.permanent = a.line;
    _f.changed();
  }

  Future<void> _editParents() async {
    final out = await showGlassSheet<(String, String)>(
      context,
      builder: (_) => _Parents(father: _f.father ?? '', mother: _f.mother ?? ''),
    );
    if (out == null || !mounted) return;
    _f.father = out.$1;
    _f.mother = out.$2;
    _f.changed();
  }

  Future<void> _addNominee() async {
    final r = await showNomineeSheet(context, number: _f.nominees.length + 1, today: _f.today);
    if (r?.nominee case final n? when mounted) _f.addNominee(n);
  }

  /// Change a nominee's details (their share stays), or remove them.
  Future<void> _editNominee(int i) async {
    final old = _f.nominees[i];
    final r = await showNomineeSheet(
      context,
      number: i + 1,
      today: _f.today,
      editing: old,
      others: _f.nominees.length - 1,
    );
    if (r == null || !mounted) return;
    final name = firstName(old.name);
    if (r.removed) {
      _f.removeNominee(i);
      showPNToast(context, _f.nominees.length > 1 ? '$name removed. Shares reset to equal.' : '$name removed');
    } else if (r.nominee case final n?) {
      _f.updateNominee(i, n);
      showPNToast(context, '${firstName(n.name)} updated');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sub = _f.sub;
    final (children, dock) = switch (_f.step) {
      0 => _compliance(context),
      1 => _nid(context),
      2 => _facePrep(context),
      3 => _link(context),
      4 => _details(context),
      _ => _nominees(context),
    };
    return Column(
      children: [
        FlowHeader(
          title: 'Open an',
          accent: ' account',
          onClose: () => leaveOpening(context, _f),
          onBack: _f.canGoBack ? _f.backStep : null,
        ),
        Expanded(
          child: ObConversation(
            key: ValueKey(('step', _f.step)),
            stepKey: (_f.step, sub, _f.nominees.length),
            top: StepBar(current: _f.step, done: _f.done),
            dock: dock,
            children: children,
          ),
        ),
      ],
    );
  }

  // ── Step 1: compliance ──

  (List<Widget>, Widget?) _compliance(BuildContext context) {
    final c = context.pn.colors;
    if (_f.sub == OpenSub.complianceDone) {
      return (
        [
          ...pinsThen([
            PinnedCard(
              key: const ValueKey('us-done'),
              label: 'US tax rules',
              leading: pinGlyph(PNGlyph.globe),
              value: _f.usPerson == true ? 'One or more apply' : 'None apply',
              onEdit: () => _f.setSub(OpenSub.compliance),
            ),
            if (_f.usPerson == true)
              PinnedCard(
                key: const ValueKey('tin-done'),
                label: 'US tax number',
                leading: pinGlyph(PNGlyph.hash),
                value: _f.usTaxNumber,
                onEdit: () => _f.setSub(OpenSub.usTaxNumber),
              ),
          ]),
          const FlowQuestion(
            key: ValueKey('comp-done'),
            title: 'Compliance check done',
            subtitle: 'Tap an answer to change it.',
          ),
        ],
        ObDock(primary: 'Continue', onPrimary: () => _complete(0)),
      );
    }
    if (_f.sub == OpenSub.usTaxNumber) {
      return (
        [
          ...pinsThen([
            PinnedCard(
              key: const ValueKey('us'),
              label: 'US tax rules',
              leading: pinGlyph(PNGlyph.globe),
              value: 'One or more apply',
              onEdit: () => _f.setSub(OpenSub.compliance),
            ),
          ]),
          const FlowQuestion(
            key: ValueKey('tin'),
            title: 'What’s your US tax number?',
            subtitle: 'Your TIN or Social Security Number, 9 digits.',
          ),
        ],
        ObField(
          key: const ValueKey('tin-field'),
          hint: 'TIN or SSN',
          initial: _f.usTaxNumber,
          keyboard: TextInputType.number,
          formatters: const [DigitsFormatter(9)],
          valid: (v) => v.length == 9,
          onSubmit: (v) {
            _f.usTaxNumber = v;
            _complete(0);
          },
        ),
      );
    }
    return (
      [
        const SizedBox(height: 14),
        const FlowQuestion(
          key: ValueKey('comp'),
          title: 'Do any of these apply to you?',
          subtitle: 'Every bank has to ask this for US tax rules.',
        ),
        const SizedBox(height: 16),
        const InfoLines([
          (null, 'You’re a US citizen or green-card holder'),
          (null, 'You live in the US for tax'),
          (null, 'You have a US address or phone number'),
          (null, 'You own a share of a US business'),
        ]),
        const SizedBox(height: 4),
        Text(
          'By answering, you agree ${Brand.bank} may share this with tax authorities if required, and you’ll tell us '
          'within 30 days if it changes.',
          style: PNTypography.caption2.copyWith(color: c.textSecondary.withValues(alpha: .8), height: 1.5),
        ),
      ],
      ObDock(
        primary: 'None of these apply to me',
        onPrimary: () {
          _f.usPerson = false;
          _complete(0);
        },
        secondary: 'One or more apply to me',
        onSecondary: () {
          _f.usPerson = true;
          _f.setSub(OpenSub.usTaxNumber);
        },
      ),
    );
  }

  // ── Step 2: NID ──

  (List<Widget>, Widget?) _nid(BuildContext context) {
    if (_f.sub == OpenSub.nidReview && _f.nid != null) {
      final r = _f.nid!;
      final fresh = !_f.existing;
      return (
        [
          const SizedBox(height: 10),
          SpringIn(
            child: Row(
              children: [
                _Thumb(record: r, label: 'Front'),
                const SizedBox(width: 10),
                _Thumb(record: r, label: 'Back'),
              ],
            ),
          ),
          const SizedBox(height: 4),
          FlowQuestion(
            key: const ValueKey('nid-review'),
            title: 'Is this you?',
            subtitle: fresh
                ? 'Read from your NID. If we read something wrong, fix it.'
                : 'Read from your NID. If something’s wrong, scan it again.',
          ),
          const SizedBox(height: 14),
          ReadOut([('Name', r.name), ('NID number', r.nid), ('Date of birth', r.dob)]),
        ],
        ObDock(
          primary: _f.done.contains(1) ? 'Continue' : 'Yes, that’s me',
          onPrimary: () => _complete(1),
          secondary: fresh ? 'Fix a detail' : 'Scan again',
          onSecondary: fresh ? _fixDetail : _rescan,
        ),
      );
    }
    return (
      [
        const SizedBox(height: 14),
        const FlowQuestion(
          key: ValueKey('nid-prep'),
          title: 'Now, your NID card',
          subtitle: 'We’ll photograph both sides. The camera snaps by itself once the card is in the frame.',
        ),
        const SizedBox(height: 20),
        const ReadyCards([
          (
            glyph: PNGlyph.scan,
            color: Color(0xFFB9A7FF),
            title: 'The whole card in the frame',
            line: 'Nothing cut off at the edges',
          ),
          (glyph: PNGlyph.sun, color: Color(0xFFFFD59E), title: 'No glare or shadow', line: 'Every detail readable'),
          (
            glyph: PNGlyph.idCard,
            color: Color(0xFFB4EC98),
            title: 'Your original card',
            line: 'Not a copy, not expired',
          ),
          (
            glyph: PNGlyph.layers,
            color: Color(0xFF9ED8FF),
            title: 'A plain, dark surface',
            line: 'So the card stands out',
          ),
        ]),
      ],
      ObDock(primary: 'Scan the front', onPrimary: _scan),
    );
  }

  // ── Step 3: face check ──

  (List<Widget>, Widget?) _facePrep(BuildContext context) => _f.sub == OpenSub.faceDone
      ? (
          [
            const SizedBox(height: 14),
            const FlowQuestion(key: ValueKey('face-done'), title: 'Face check done'),
            const SizedBox(height: 16),
            const InfoLines([(PNGlyph.checkCircle, 'Matched with your NID photo')]),
          ],
          ObDock(primary: 'Continue', onPrimary: () => _complete(2), secondary: 'Redo', onSecondary: _face),
        )
      : _facePrepPage();

  (List<Widget>, Widget?) _facePrepPage() => (
    [
      const SizedBox(height: 14),
      const FlowQuestion(
        key: ValueKey('face-prep'),
        title: 'A quick face check',
        subtitle: 'To match you with your NID photo. It takes about 10 seconds.',
      ),
      const SizedBox(height: 20),
      const ReadyCards([
        (glyph: PNGlyph.sun, color: Color(0xFFFFD59E), title: 'Good, even light', line: 'Face a window or a lamp'),
        (
          glyph: PNGlyph.glasses,
          color: Color(0xFFFFB3C7),
          title: 'Glasses and cap off',
          line: 'Your whole face visible',
        ),
        (
          glyph: PNGlyph.device,
          color: Color(0xFF9ED8FF),
          title: 'Phone at eye level',
          line: 'Hold it steady, arm’s length',
        ),
        (glyph: PNGlyph.smile, color: Color(0xFFB4EC98), title: 'Follow the prompts', line: 'Blink, turn, smile'),
      ]),
    ],
    ObDock(primary: 'I’m ready', onPrimary: _face),
  );

  // ── Step 4: an existing customer's Prime Bank account ──

  (List<Widget>, Widget?) _link(BuildContext context) {
    if (_f.sub == OpenSub.linkDone) {
      return (
        [
          const SizedBox(height: 14),
          const FlowQuestion(key: ValueKey('link-done'), title: 'Your $kBrandBank account is linked'),
          const SizedBox(height: 14),
          ReadOut([('Number on record', _f.nid?.recordPhone ?? '')]),
          const SizedBox(height: 14),
          const InfoLines([(PNGlyph.checkCircle, 'Verified with a code to this number')]),
        ],
        ObDock(primary: 'Continue', onPrimary: () => _complete(3)),
      );
    }
    return (
      [
        const SizedBox(height: 14),
        FlowQuestion(
          key: const ValueKey('link'),
          title: 'Welcome back, ${_f.greetName}. You already bank with us.',
          subtitle: 'We’ll link your ${Brand.bank} account to ${Brand.app}. The code goes to the number on your bank record.',
        ),
        const SizedBox(height: 14),
        ReadOut([('Number on record', _f.nid?.recordPhone ?? '')]),
        const SizedBox(height: 12),
        SpringIn(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: PNIcon(PNGlyph.alertCircle, size: 15, color: Color(0xFFF5C26B)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'This can differ from the number you signed up with. If you no longer have it, please visit a '
                  'branch.',
                  style: PNTypography.caption1.copyWith(color: const Color(0xFFF5C26B), height: 1.5),
                ),
              ),
            ],
          ),
        ),
      ],
      ObDock(primary: 'Send the code', onPrimary: _linkCode),
    );
  }

  // ── Step 5: a few more details ──

  (List<Widget>, Widget?) _details(BuildContext context) {
    final r = _f.nid!;
    final lock = _f.existing;
    String? onRecord(String? v, String? record) =>
        lock && v != null && v == record ? 'On record · tap to change' : null;
    final pins = <Widget>[
      PinnedCard(
        key: const ValueKey('parents'),
        label: 'Parents',
        leading: pinGlyph(PNGlyph.users),
        value: '${_f.father} · ${_f.mother}',
        locked: lock,
        onEdit: lock ? null : _editParents,
      ),
      PinnedCard(
        key: const ValueKey('perm'),
        label: 'Permanent address',
        leading: pinGlyph(PNGlyph.home),
        value: _f.permanent ?? '',
        locked: lock,
        onEdit: lock ? null : _editPermanent,
      ),
      if (_f.livesAtPermanent != null)
        PinnedCard(
          key: const ValueKey('pres'),
          label: 'Present address',
          leading: pinGlyph(PNGlyph.mapPin),
          value: _f.livesAtPermanent! ? 'Same as permanent' : _f.present!.line,
          locked: lock,
          onEdit: lock
              ? null
              : () {
                  _f.livesAtPermanent = null;
                  _f.present = null;
                  _f.nextDetail();
                },
        ),
      if (_f.marital case final m?)
        PinnedCard(
          key: const ValueKey('marital'),
          label: 'Marital status',
          leading: pinGlyph(PNGlyph.heart),
          value: _f.spouse.isEmpty ? m : '$m · ${_f.spouse}',
          detail: onRecord(m, r.marital),
          onEdit: () {
            _f.marital = null;
            _f.spouse = '';
            _f.nextDetail();
          },
        ),
      if (_f.occupation case final o?)
        PinnedCard(
          key: const ValueKey('occ'),
          label: 'Occupation',
          leading: pinGlyph(PNGlyph.briefcase),
          value: o,
          detail: onRecord(o, r.occupation),
          onEdit: () {
            _f.occupation = null;
            _f.nextDetail();
          },
        ),
    ];
    final List<Widget> question;
    Widget? dock;
    switch (_f.sub) {
      case OpenSub.present:
        question = [
          const FlowQuestion(key: ValueKey('pres-q'), title: 'Do you still live at your permanent address?'),
          const SizedBox(height: 16),
          ChoiceList<bool>(
            key: const ValueKey('pres-list'),
            items: const [
              (value: true, title: 'Yes, I live there', line: null, tag: null),
              (value: false, title: 'No, I live somewhere else', line: 'You’ll pick your area step by step', tag: null),
            ],
            onPick: (v) {
              if (v) {
                _f.livesAtPermanent = true;
                _f.present = null;
                _f.nextDetail();
              } else {
                _presentElsewhere();
              }
            },
          ),
        ];
      case OpenSub.marital:
        question = [
          FlowQuestion(
            key: const ValueKey('marital-q'),
            title: 'Your marital status?',
            subtitle: lock ? 'Your record says ${r.marital}. Change it if it’s different now.' : null,
          ),
          const SizedBox(height: 16),
          ChoiceList<String>(
            key: const ValueKey('marital-list'),
            items: [for (final m in maritalStatuses) choice(m, tag: lock && m == r.marital ? 'On record' : null)],
            current: lock ? r.marital : null,
            onPick: _f.pickMarital,
          ),
        ];
      case OpenSub.spouse:
        question = [const FlowQuestion(key: ValueKey('spouse-q'), title: 'Your spouse’s name?')];
        dock = ObField(
          key: const ValueKey('spouse-field'),
          hint: 'Spouse’s full name',
          initial: _f.spouse,
          capitalization: TextCapitalization.words,
          valid: (v) => v.trim().length > 1,
          onSubmit: (v) {
            _f.spouse = v;
            _f.nextDetail();
          },
        );
      case OpenSub.occupation:
        question = [
          FlowQuestion(
            key: const ValueKey('occ-q'),
            title: 'What do you do?',
            subtitle: lock ? 'Your record says ${r.occupation}.' : null,
          ),
          const SizedBox(height: 16),
          ChoiceList<String>(
            key: const ValueKey('occ-list'),
            items: [for (final o in occupations) choice(o, tag: lock && o == r.occupation ? 'On record' : null)],
            current: lock ? r.occupation : null,
            onPick: (v) {
              _f.occupation = v;
              _f.nextDetail();
            },
          ),
        ];
      default:
        question = [
          FlowQuestion(
            key: const ValueKey('details-review'),
            title: lock ? 'Is this still right?' : 'All good?',
            subtitle: lock
                ? 'From your ${Brand.bank} record. Marital status and occupation can change, tap either to update it.'
                : 'Tap any answer to change it.',
          ),
        ];
        dock = ObDock(primary: _f.done.contains(4) ? 'Continue' : 'Looks right', onPrimary: () => _complete(4));
    }
    return ([...pinsThen(pins), ...question], dock);
  }

  // ── Step 6: nominees ──

  (List<Widget>, Widget?) _nominees(BuildContext context) {
    final c = context.pn.colors;
    final list = _f.nominees;
    if (list.isEmpty) {
      return (
        [
          const SizedBox(height: 14),
          const FlowQuestion(
            key: ValueKey('nom-empty'),
            title: 'Add your nominees',
            subtitle:
                'A nominee is the person $kBrandBank pays your account’s money to if you pass away. You can add up to '
                '10 and decide each one’s share.',
          ),
          const SizedBox(height: 16),
          SpringIn(
            child: _Group(
              child: PNPressable(
                onTap: _addNominee,
                scale: .98,
                semanticLabel: 'Add a nominee, 0 of 10 added',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      const _DashedPlus(),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Add a nominee', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                          Text(
                            '0 of $maxNominees added',
                            style: PNTypography.caption2.copyWith(color: c.textSecondary),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const ObLabel('For each nominee you’ll need'),
          const InfoLines([
            (PNGlyph.user, 'Full name and date of birth'),
            (PNGlyph.idCard, 'NID, or birth certificate if under 18'),
            (PNGlyph.camera, 'A photo'),
            (PNGlyph.shield, 'A guardian’s details, if under 18'),
          ]),
        ],
        null,
      );
    }
    final total = totalShare(list);
    return (
      [
        const SizedBox(height: 14),
        FlowQuestion(
          key: const ValueKey('nom-list'),
          title: 'Your nominees',
          subtitle: list.length == 1
              ? '${firstName(list.first.name)} gets 100%. Add another to share it, or tap to edit.'
              : 'Shared equally unless you change it. It has to add up to 100%. Tap a nominee to edit or remove.',
        ),
        const SizedBox(height: 16),
        NomineeShareList(
          items: [for (final n in list) (person: n, share: n.share)],
          onEdit: _editNominee,
          onNudge: _f.nudgeShare,
          onSplit: _f.splitEqually,
        ),
      ],
      ObDock(
        primary: 'Continue',
        onPrimary: total == 100 ? () => _complete(5) : null,
        secondary: list.length < maxNominees ? '+ Add another nominee · ${list.length} of $maxNominees' : null,
        onSecondary: _addNominee,
      ),
    );
  }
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

class _DashedPlus extends StatelessWidget {
  const _DashedPlus();

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return SizedBox.square(
      dimension: 38,
      child: CustomPaint(
        painter: _DashedCircle(c.textPrimary.withValues(alpha: .5)),
        child: Center(child: PNIcon(PNGlyph.plus, size: 18, color: c.textPrimary)),
      ),
    );
  }
}

class _DashedCircle extends CustomPainter {
  _DashedCircle(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final r = Rect.fromLTWH(1, 1, size.width - 2, size.height - 2);
    const n = 16;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(r, i * 2 * 3.14159 / n, 3.14159 / n, false, p);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCircle old) => old.color != color;
}

/// A nominee's initials on a coloured disc.
/// A small NID photo: the card's tint with "Front" or "Back".
class _Thumb extends StatelessWidget {
  const _Thumb({required this.record, required this.label});
  final NidRecord record;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    width: 64,
    height: 40,
    decoration: BoxDecoration(
      color: record.tint,
      borderRadius: BorderRadius.circular(7),
      boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 8, offset: Offset(0, 2))],
    ),
    child: Center(
      child: Text(label, style: PNTypography.caption3Semi.copyWith(color: record.ink, fontSize: 10)),
    ),
  );
}

/// "Fix a detail" (new customers): the three details read from the NID.
class _FixNid extends StatefulWidget {
  const _FixNid({required this.record});
  final NidRecord record;

  @override
  State<_FixNid> createState() => _FixNidState();
}

class _FixNidState extends State<_FixNid> {
  late final _name = TextEditingController(text: widget.record.name);
  late final _nid = TextEditingController(text: widget.record.nid);
  late final _dob = TextEditingController(text: widget.record.dob);

  @override
  void dispose() {
    _name.dispose();
    _nid.dispose();
    _dob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Fix a detail', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 4),
        Text('Correct anything we read wrong.', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        const SizedBox(height: 12),
        SheetInput(controller: _name, hint: 'Name', label: 'Name', fieldKey: const ValueKey('fix-name')),
        const SizedBox(height: 8),
        SheetInput(controller: _nid, hint: 'NID number', label: 'NID number', keyboard: TextInputType.number),
        const SizedBox(height: 8),
        SheetInput(controller: _dob, hint: 'Date of birth', label: 'Date of birth'),
        const SizedBox(height: 14),
        PNButton(
          label: 'Save',
          expand: true,
          onPressed: () => Navigator.of(context).pop(
            widget.record.copyWith(
              name: _name.text.trim().toUpperCase(),
              nid: _nid.text.trim(),
              dob: _dob.text.trim(),
            ),
          ),
        ),
      ],
    );
  }
}

/// The parents' names from the NID, to correct (new customers).
class _Parents extends StatefulWidget {
  const _Parents({required this.father, required this.mother});
  final String father;
  final String mother;

  @override
  State<_Parents> createState() => _ParentsState();
}

class _ParentsState extends State<_Parents> {
  late final _father = TextEditingController(text: widget.father);
  late final _mother = TextEditingController(text: widget.mother);

  @override
  void dispose() {
    _father.dispose();
    _mother.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Your parents', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 4),
        Text('As on your NID.', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        const SizedBox(height: 12),
        SheetInput(controller: _father, hint: 'Father’s name', label: 'Father'),
        const SizedBox(height: 8),
        SheetInput(controller: _mother, hint: 'Mother’s name', label: 'Mother'),
        const SizedBox(height: 14),
        PNButton(
          label: 'Save',
          expand: true,
          onPressed: () {
            final f = _father.text.trim(), m = _mother.text.trim();
            if (f.length < 2 || m.length < 2) return;
            Navigator.of(context).pop((f, m));
          },
        ),
      ],
    );
  }
}
