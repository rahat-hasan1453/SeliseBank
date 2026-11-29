import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../design_system/design_system.dart';

import '../onboarding/address_sheet.dart' show SheetInput;
import '../onboarding/capture_screens.dart' show openFaceCheckFor;
import '../onboarding/onboarding_data.dart' show showDate;
import '../onboarding/onboarding_ui.dart';
import '../transfer/flow_ui.dart' show FlowHeader, FlowQuestion, popIfCurrent;
import 'family_data.dart';
import 'family_doc_camera.dart';
import 'family_parts.dart' show confirmMpin;
import 'family_ui.dart' show FamilyHost, showFamSheet;
import '../../brand/brand_config.dart';

/// Adding a child: the parent's side of Prime NOW Kids onboarding.
/// Their document first (a birth certificate, or their NID if they have one),
/// scanned and read ("Is this Nayeem?", fix a detail or scan again), then
/// your face check (you authorise their account) and, with an NID, the
/// child's own playful face check. The account opens, then their sign-in to
/// give them. Their side (signing in, setting up) shows on Family as a
/// status; the demo moves it along and can make a document fail.
Future<void> openAddChild(BuildContext context, FamilyHost host) => Navigator.of(context).push(
  CupertinoPageRoute<void>(
    builder: (_) => ObPage(child: _AddChild(host: host)),
  ),
);

enum _Step { choose, prep, review, problem, parentFace, childFace, creating, done }

/// What can stop a scanned document (the demo makes each happen once).
enum _Problem { old, notFound, tooOld, alreadyAdded }

/// Your details, from your verified account.
const _parentName = 'Mariah Khatun';

class _AddChild extends StatefulWidget {
  const _AddChild({required this.host});
  final FamilyHost host;

  @override
  State<_AddChild> createState() => _AddChildState();
}

class _AddChildState extends State<_AddChild> {
  FamilyState get _f => widget.host.family;

  _Step _step = _Step.choose;
  KidDocKind? _kind;
  KidDoc? _doc;
  _Problem? _problem;
  String? _relation;

  /// "You are their": picked for you from the document.
  bool _prePicked = false;

  /// The backend said no (the demo's "opening fails once").
  String? _error;
  Kid? _kid;
  KidInvite? _invite;

  bool get _isNid => _kind == KidDocKind.nid;
  String get _first => _doc?.first ?? 'your child';
  String get _docName => _isNid ? 'NID' : 'birth certificate';

  int get _age {
    final b = _doc!.dob, t = _f.today;
    var a = t.year - b.year;
    if (t.month < b.month || (t.month == b.month && t.day < b.day)) a--;
    return a;
  }

  void _go(_Step s) {
    FocusScope.of(context).unfocus();
    setState(() => _step = s);
  }

  Future<void> _close() async => Navigator.of(context).maybePop();

  // ── 1. Which document ──

  void _choose(KidDocKind k) {
    setState(() {
      _kind = k;
      _doc = null;
      _error = null;
    });
    _go(_Step.prep);
  }

  // ── 2. Scan it ──

  Future<void> _scan() async {
    final unreadable = _f.docUnreadable;
    _f.docUnreadable = false;
    final ok = await openDocCamera(context, kind: _kind!, unreadable: unreadable);
    if (ok == true && mounted) _read();
  }

  /// A photo or file you already have (no camera).
  void _fromFiles() => _read();

  /// Read the document, and check it with the government record.
  void _read() {
    final old = !_isNid && _f.docOld, tooOld = _f.docTooOld, notFound = !_isNid && _f.docNotFound;
    _f.docOld = false;
    _f.docTooOld = false;
    _f.docNotFound = false;
    final d = sampleKidDoc(_kind!, old: old, tooOld: tooOld);
    setState(() {
      _doc = d;
      _error = null;
      // Your name against the parents on the document.
      _relation = d.mother == _parentName
          ? 'Mother'
          : d.father == _parentName
          ? 'Father'
          : null;
      _prePicked = _relation != null;
      _problem = _f.usedDocs.containsKey(d.number)
          ? _Problem.alreadyAdded
          : old
          ? _Problem.old
          : notFound
          ? _Problem.notFound
          : tooOld
          ? _Problem.tooOld
          : null;
    });
    HapticFeedback.mediumImpact();
    _go(_problem != null ? _Step.problem : _Step.review);
  }

  Future<void> _fix() async {
    final d = _doc!;
    final out = await showFamSheet<(String, String?)>(context, builder: (_) => _FixDetail(doc: d));
    if (out == null || !mounted) return;
    setState(() {
      d.name = out.$1;
      d.gender = out.$2;
    });
    showPNToast(context, 'Saved');
  }

  // ── 3. Face checks: yours, then (NID) theirs ──

  Future<void> _parentCheck() async {
    final ok = await openFaceCheckFor(context, initials: 'MK', title: 'Your face check');
    if (ok != true || !mounted) return;
    if (_isNid) {
      _go(_Step.childFace);
    } else {
      _start();
    }
  }

  Future<void> _childCheck() async {
    final name = _first;
    final ok = await openFaceCheckFor(
      context,
      initials: name.isEmpty ? 'K' : name[0],
      prompts: const [
        (PNGlyph.eye, 'Blink at the camera!'),
        (PNGlyph.arrowLeft, 'Peek to the left'),
        (PNGlyph.smile, 'Big smile!'),
        (PNGlyph.arrowRight, 'Now peek right'),
      ],
      title: '$name’s face check',
      doneTitle: 'Great job, $name!',
      doneLine: 'Matched with their NID photo',
    );
    if (ok == true && mounted) _start();
  }

  void _start() {
    _go(_Step.creating);
    _create();
  }

  /// The backend: checks it's unique, opens the account, makes the sign-in.
  Future<void> _create() async {
    await Future<void>.delayed(const Duration(milliseconds: 2600));
    if (!mounted) return;
    if (_f.createFails) {
      _f.createFails = false;
      setState(() {
        _error = 'This $_docName already has a ${Brand.app} Kids account. Check it’s the right one.';
        _step = _Step.review;
      });
      return;
    }
    final d = _doc!;
    final digits = d.number;
    final last4 = digits.substring(digits.length - 4);
    final k = Kid(
      id: 'new-${DateTime.now().microsecondsSinceEpoch}',
      name: d.first,
      age: _age,
      color: const Color(0xFFB9A7FF),
      balance: 0,
      approveTasks: true,
      card: KidCard.none,
      account: last4,
      score: 0,
    );
    final inv = KidInvite(username: '${d.first.toLowerCase()}.$last4', password: nextKidPassword());
    _f.addChild(k, inv);
    _f.usedDocs[d.number] = d.first;
    HapticFeedback.mediumImpact();
    setState(() {
      _kid = k;
      _invite = inv;
      _step = _Step.done;
    });
  }

  // ── Build ──

  void _back() => switch (_step) {
    _Step.prep || _Step.problem => _go(_Step.choose),
    _Step.review => _go(_Step.prep),
    _Step.parentFace => _go(_Step.review),
    _Step.childFace => _go(_Step.parentFace),
    _ => null,
  };

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == _Step.choose || _step == _Step.done,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    child: AnimatedSwitcher(
      duration: PNMotion.base,
      switchInCurve: PNMotion.press,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(begin: const Offset(.12, 0), end: Offset.zero).animate(a),
          child: child,
        ),
      ),
      child: KeyedSubtree(
        key: ValueKey(_step),
        child: switch (_step) {
          _Step.choose => _choosePage(context),
          _Step.prep => _prepPage(context),
          _Step.review => _reviewPage(context),
          _Step.problem => _problemPage(context),
          _Step.parentFace => _parentFacePage(context),
          _Step.childFace => _childFacePage(context),
          _Step.creating => _Creating(name: _first),
          _Step.done => _done(context),
        },
      ),
    ),
  );

  Widget _header({bool back = true}) =>
      FlowHeader(title: 'Add', accent: ' a Child', onClose: back ? null : _close, onBack: back ? _back : null);

  Widget _page(List<Widget> children, Widget dock, {bool back = true}) => Column(
    children: [
      _header(back: back),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16), children: children),
      ),
      dock,
    ],
  );

  Widget _choosePage(BuildContext context) => _page(
    [
      const SizedBox(height: 6),
      const FlowQuestion(
        key: ValueKey('kid-doc-q'),
        title: 'Which document does your child have?',
        subtitle: 'We read their details from it, so there’s nothing to type.',
      ),
      const SizedBox(height: 16),
      ChoiceList<KidDocKind>(
        items: const [
          (
            value: KidDocKind.birthCertificate,
            title: 'Birth certificate',
            line: 'Any age · the one with a 17-digit number',
            tag: null,
          ),
          (
            value: KidDocKind.nid,
            title: 'NID',
            line: 'If they have one · they’ll do a quick face check too',
            tag: null,
          ),
        ],
        current: _kind,
        onPick: _choose,
      ),
      const SizedBox(height: 14),
      const InfoLines([(PNGlyph.shield, 'After the scan, a quick face check: you authorise their account.')]),
    ],
    const SizedBox(height: 24),
    back: false,
  );

  Widget _prepPage(BuildContext context) => _page(
    [
      const SizedBox(height: 6),
      FlowQuestion(
        key: ValueKey('kid-prep-$_kind'),
        title: _isNid ? 'Now, their NID card' : 'Now, their birth certificate',
        subtitle: _isNid
            ? 'We’ll photograph both sides. The camera snaps by itself once the card is in the frame.'
            : 'One photo of the whole page. Or choose a photo or PDF you already have.',
      ),
      const SizedBox(height: 20),
      ReadyCards(
        _isNid
            ? const [
                (
                  glyph: PNGlyph.scan,
                  color: Color(0xFFB9A7FF),
                  title: 'The whole card in the frame',
                  line: 'Nothing cut off at the edges',
                ),
                (
                  glyph: PNGlyph.sun,
                  color: Color(0xFFFFD59E),
                  title: 'No glare or shadow',
                  line: 'Every detail readable',
                ),
                (glyph: PNGlyph.idCard, color: Color(0xFFB4EC98), title: 'Their original card', line: 'Not a copy'),
              ]
            : const [
                (
                  glyph: PNGlyph.scan,
                  color: Color(0xFFB9A7FF),
                  title: 'The whole page in the frame',
                  line: 'All four corners showing',
                ),
                (
                  glyph: PNGlyph.sun,
                  color: Color(0xFFFFD59E),
                  title: 'No glare or shadow',
                  line: 'Every detail readable',
                ),
                (
                  glyph: PNGlyph.fileText,
                  color: Color(0xFFB4EC98),
                  title: 'The 17-digit certificate',
                  line: 'Older 16-digit ones aren’t accepted',
                ),
                (
                  glyph: PNGlyph.layers,
                  color: Color(0xFF9ED8FF),
                  title: 'Flat, on a plain surface',
                  line: 'No folds across the text',
                ),
              ],
      ),
    ],
    ObDock(
      primary: _isNid ? 'Scan the card' : 'Scan the certificate',
      onPrimary: _scan,
      secondary: _isNid ? 'Choose from photos' : 'Choose from photos or files',
      onSecondary: _fromFiles,
    ),
  );

  Widget _reviewPage(BuildContext context) {
    final c = context.pn.colors;
    final d = _doc!;
    final rows = <(String, String)>[
      ('Name', d.name),
      ('Date of birth', showDate(d.dob)),
      ('Age', '$_age ${_age == 1 ? 'year' : 'years'}'),
      (_isNid ? 'NID number' : 'Certificate no.', d.number),
      if (!_isNid) ...[
        ('Gender', d.gender ?? '—'),
        ('Mother', d.mother ?? '—'),
        ('Father', d.father ?? '—'),
        ('Place of birth', d.birthPlace ?? '—'),
      ],
    ];
    return _page(
      [
        const SizedBox(height: 6),
        FlowQuestion(
          key: const ValueKey('kid-review'),
          title: 'Is this $_first?',
          subtitle: 'Read from their $_docName. If we read something wrong, fix it or scan again.',
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          InfoLines([(PNGlyph.alertCircle, _error!)]),
        ],
        const SizedBox(height: 14),
        ReadOut(rows),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: PNButton.secondary(label: 'Fix a detail', icon: PNGlyph.edit, expand: true, onPressed: _fix),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PNButton.secondary(label: 'Scan again', icon: PNGlyph.scan, expand: true, onPressed: _scan),
            ),
          ],
        ),
        ObLabel('You are $_first’s'),
        ChoiceList<String>(
          items: const [
            (value: 'Mother', title: 'Mother', line: null, tag: null),
            (value: 'Father', title: 'Father', line: null, tag: null),
          ],
          current: _relation,
          onPick: (v) => setState(() {
            _relation = v;
            _prePicked = false;
          }),
        ),
        if (_prePicked)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
            child: Text(
              'Picked for you: your name matches the ${_relation!.toLowerCase()} on the certificate.',
              style: PNTypography.caption2.copyWith(color: c.textSecondary),
            ),
          ),
        const ObLabel('You'),
        const ReadOut([
          ('Name', _parentName),
          ('NID', '•••• •••• 7731'),
          ('Mobile', '01795 942968'),
          ('Account', '$kBrandApp •• 9621'),
        ]),
        const SizedBox(height: 10),
        const InfoLines([(PNGlyph.shield, 'From your verified account, so there’s nothing to fill in.')]),
      ],
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_relation == null)
            Text(
              'Still needed: Mother or Father',
              textAlign: TextAlign.center,
              style: PNTypography.caption2.copyWith(color: c.textSecondary),
            ),
          ObDock(primary: 'Continue', onPrimary: _relation == null ? null : () => _go(_Step.parentFace)),
        ],
      ),
    );
  }

  Widget _problemPage(BuildContext context) {
    final (title, accent, text) = switch (_problem!) {
      _Problem.old => (
        'This is an old ',
        'certificate',
        'Its number has 16 digits. Get the 17-digit certificate from your union or ward office, then scan that one.',
      ),
      _Problem.notFound => (
        'We couldn’t find ',
        'this certificate',
        'Its number and date of birth aren’t in the government’s birth register. Check it’s the latest certificate and scan it again.',
      ),
      _Problem.tooOld => (
        '${Brand.app} Kids is ',
        'for under-18s',
        '$_first is $_age. At 18 they can open their own ${Brand.app} account.',
      ),
      _Problem.alreadyAdded => (
        '$_first is already ',
        'in your family',
        'This $_docName was used to add $_first. Their card is on Family: each child is added once.',
      ),
    };
    final stop = _problem == _Problem.tooOld || _problem == _Problem.alreadyAdded;
    final c = context.pn.colors;
    return Column(
      children: [
        _header(),
        Expanded(
          child: ObMoment(
            topGap: 40,
            top: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: .1),
                border: Border.all(color: Colors.white.withValues(alpha: .28), width: 1.5),
              ),
              child: Center(child: PNIcon(PNGlyph.alertCircle, size: 44, color: c.textPrimary)),
            ),
            title: title,
            accent: accent,
            text: text,
            button: stop ? 'Done' : 'Scan again',
            onButton: stop ? _close : _scan,
            secondary: stop ? null : 'Use their ${_isNid ? 'birth certificate' : 'NID'} instead',
            onSecondary: stop ? null : () => _choose(_isNid ? KidDocKind.birthCertificate : KidDocKind.nid),
          ),
        ),
      ],
    );
  }

  Widget _faceTop(BuildContext context, PNGlyph g) => Container(
    width: 96,
    height: 96,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: .1),
      border: Border.all(color: Colors.white.withValues(alpha: .28), width: 1.5),
    ),
    child: Center(child: PNIcon(g, size: 44, color: context.pn.colors.textPrimary)),
  );

  Widget _parentFacePage(BuildContext context) => Column(
    children: [
      _header(),
      Expanded(
        child: ObMoment(
          topGap: 40,
          top: _faceTop(context, PNGlyph.scanFace),
          title: _isNid ? 'First,' : 'Now,',
          accent: 'your face check',
          text: _isNid
              ? '1 of 2 · You authorise $_first’s account, so you go first. Then it’s $_first’s turn.'
              : 'You authorise $_first’s account. $_first doesn’t need one: a birth certificate has no photo to match.',
          extra: const InfoLines([
            (PNGlyph.shield, 'You’ll be the account’s authoriser: a new phone signing in needs your OK.'),
            (PNGlyph.eye, 'Good light, glasses off, phone at eye level.'),
          ]),
          button: 'Start face check',
          onButton: _parentCheck,
        ),
      ),
    ],
  );

  Widget _childFacePage(BuildContext context) => Column(
    children: [
      _header(),
      Expanded(
        child: ObMoment(
          topGap: 40,
          top: _faceTop(context, PNGlyph.smile),
          title: 'Now,',
          accent: '$_first’s face check',
          text:
              '2 of 2 · Your check is done. Hand the phone to $_first: a quick, fun check that matches them with their NID photo.',
          extra: const InfoLines([
            (PNGlyph.sun, 'Find a bright spot'),
            (PNGlyph.smile, 'Follow the fun prompts: blink, peek, smile'),
          ]),
          button: 'Start $_first’s check',
          onButton: _childCheck,
        ),
      ),
    ],
  );

  // ── 4. Their sign-in, to give them ──

  Widget _done(BuildContext context) {
    final k = _kid!, inv = _invite!;
    return Column(
      children: [
        const SizedBox(height: 60),
        Expanded(
          child: ObMoment(
            topGap: 0,
            top: const ObCheck(),
            title: '${k.possessive} account is ',
            accent: 'ready',
            text:
                'Now give ${k.name} their sign-in. ${Brand.app} Kids opens only through this link or QR. '
                'It stays on ${k.possessive} card in Family until they sign in.',
            extra: SignInCard(kid: k, invite: inv),
            button: 'Done',
            onButton: () => Navigator.of(context).maybePop(),
          ),
        ),
      ],
    );
  }
}

/// "Fix a detail": the name's spelling and (birth certificate) the gender.
/// The number and date of birth change only by scanning again.
class _FixDetail extends StatefulWidget {
  const _FixDetail({required this.doc});
  final KidDoc doc;

  @override
  State<_FixDetail> createState() => _FixDetailState();
}

class _FixDetailState extends State<_FixDetail> {
  late final _name = TextEditingController(text: widget.doc.name);
  late String? _gender = widget.doc.gender;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final d = widget.doc;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Fix a detail', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 4),
        Text(
          'The number and date of birth come from the document: scan again to change them.',
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 14),
        SheetInput(controller: _name, hint: 'Full name', label: 'Name', fieldKey: const ValueKey('fix-kid-name')),
        if (!d.isNid) ...[
          const ObLabel('Gender'),
          ChoiceList<String>(
            items: const [
              (value: 'Male', title: 'Male', line: null, tag: null),
              (value: 'Female', title: 'Female', line: null, tag: null),
              (value: 'Third gender', title: 'Third gender', line: null, tag: null),
            ],
            current: _gender,
            onPick: (v) => setState(() => _gender = v),
          ),
        ],
        const SizedBox(height: 16),
        ObPrimaryButton(
          label: 'Save',
          onTap: _name.text.trim().length < 2 ? null : () => popIfCurrent(context, (_name.text.trim(), _gender)),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// "Setting up {name}'s account": the backend's three steps, ticked as they
/// pass (checking it's unique, opening the account, making their sign-in).
class _Creating extends StatefulWidget {
  const _Creating({required this.name});
  final String name;

  @override
  State<_Creating> createState() => _CreatingState();
}

class _CreatingState extends State<_Creating> {
  int _done = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 800), (t) {
      if (!mounted || _done >= 3) return t.cancel();
      setState(() => _done++);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final steps = ['Checking the details', 'Opening ${widget.name}’s account', 'Making their sign-in'];
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Setting up ${widget.name}’s account',
              style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 22),
            ),
            const SizedBox(height: 18),
            for (final (i, s) in steps.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: i < _done
                          ? Container(
                              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFB9E894)),
                              child: const Center(
                                child: PNIcon(PNGlyph.check, size: 13, color: PNPalette.ink, stroke: 3),
                              ),
                            )
                          : i == _done
                          ? CircularProgressIndicator(strokeWidth: 2, color: c.textPrimary)
                          : Container(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: c.textPrimary.withValues(alpha: .3)),
                              ),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      s,
                      style: PNTypography.body.copyWith(
                        color: i <= _done ? c.textPrimary : c.textSecondary,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The child's sign-in: a QR (the link, with its token), the username and a
/// temporary password, and Share link. Used on the done page and in the
/// child's "Not signed in yet" sheet.
class SignInCard extends StatefulWidget {
  const SignInCard({super.key, required this.kid, required this.invite});
  final Kid kid;
  final KidInvite invite;

  @override
  State<SignInCard> createState() => _SignInCardState();
}

class _SignInCardState extends State<SignInCard> {
  bool _show = false;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final inv = widget.invite;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: Colors.white.withValues(alpha: c.isDark ? .09 : .5),
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .2 : .7)),
      ),
      child: Column(
        children: [
          Container(
            width: 168,
            height: 168,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Image.asset('assets/account/receive_qr.png', fit: BoxFit.contain),
          ),
          const SizedBox(height: 8),
          Text(
            'Scan with ${widget.kid.possessive} phone camera',
            style: PNTypography.caption2.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: Colors.white.withValues(alpha: c.isDark ? .06 : .45),
              border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .1 : .6)),
            ),
            child: Column(
              children: [
                _row(context, 'Username', inv.username),
                Divider(height: 1, color: c.textPrimary.withValues(alpha: .1)),
                _row(
                  context,
                  'Password',
                  _show ? inv.password : '••••••••',
                  trailing: PNPressable(
                    onTap: () => setState(() => _show = !_show),
                    scale: .9,
                    semanticLabel: _show ? 'Hide password' : 'Show password',
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: PNIcon(_show ? PNGlyph.eyeOff : PNGlyph.eye, size: 16, color: c.textSecondary),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PNButton.secondary(
            label: 'Share sign-in link',
            icon: PNGlyph.share,
            expand: true,
            onPressed: () => SharePlus.instance.share(
              ShareParams(
                text:
                    'Hi ${widget.kid.name}! Sign in to ${Brand.app} Kids with this link (it only opens in the app):\n'
                    'https://primenow.app/kids/sign-in/${inv.username}\nYour username: ${inv.username}',
              ),
            ),
          ),
          const SizedBox(height: 10),
          InfoLines([
            (PNGlyph.lock, '${widget.kid.name} changes the password the first time they sign in.'),
            (PNGlyph.bell, 'You’ll get a request to approve their sign-in.'),
          ]),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, String k, String v, {Widget? trailing}) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Text(k, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
          const Spacer(),
          Text(v, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 14, letterSpacing: .3)),
          ?trailing,
          PNPressable(
            onTap: () {
              Clipboard.setData(ClipboardData(text: k == 'Password' ? widget.invite.password : v));
              showPNToast(context, '$k copied');
            },
            scale: .9,
            semanticLabel: 'Copy $k',
            child: Padding(
              padding: const EdgeInsets.only(left: 10),
              child: PNIcon(PNGlyph.copy, size: 16, color: c.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

/// A child who hasn't finished their side: tap their card. Not signed in yet
/// (their sign-in again, or new details); asking to sign in (approve with
/// your mPIN, or decline); setting up (nothing to do yet).
Future<void> showInviteSheet(BuildContext context, FamilyHost host, Kid k) {
  final f = host.family;
  return showFamSheet<void>(
    context,
    // Every stage fits its content (the sign-in sheet isn't full height).
    builder: (ctx) => ListenableBuilder(
      listenable: f,
      builder: (ctx, _) {
        final c = ctx.pn.colors;
        final inv = f.invites[k.id];
        if (inv == null) return const SizedBox.shrink();
        Widget head(String title, String line) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: PNTypography.titleL.copyWith(color: c.textPrimary)),
            const SizedBox(height: 4),
            Text(line, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            const SizedBox(height: 14),
          ],
        );
        return switch (inv.stage) {
          InviteStage.sent => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              head('${k.name} hasn’t signed in yet', 'Give them their sign-in. It works on one phone.'),
              Flexible(
                child: SingleChildScrollView(
                  child: SignInCard(kid: k, invite: inv),
                ),
              ),
            ],
          ),
          InviteStage.asking => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              head('${k.name} wants to sign in', 'Approve it only if you gave them their sign-in.'),
              ReadOut([('Phone', inv.device), ('Where', 'Dhaka'), ('When', 'Just now')]),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: PNButton.secondary(
                      label: 'Decline',
                      expand: true,
                      onPressed: () async {
                        final ok = await showPNAlert(
                          ctx,
                          title: 'Decline this sign-in?',
                          message: 'The phone is signed out. You can make new sign-in details for ${k.name}.',
                          confirmLabel: 'Decline',
                          cancelLabel: 'Keep',
                          destructive: true,
                        );
                        if (ok != true) return;
                        f.setInvite(k.id, InviteStage.sent);
                        if (ctx.mounted) popIfCurrent(ctx);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PNButton(
                      label: 'Approve',
                      expand: true,
                      onPressed: () async {
                        if (!await confirmMpin(ctx, line: 'Approve ${k.possessive} sign-in on ${inv.device}')) return;
                        f.setInvite(k.id, InviteStage.settingUp);
                        if (ctx.mounted) {
                          popIfCurrent(ctx);
                          showPNToast(context, '${k.name} is signed in');
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
          InviteStage.settingUp => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              head('${k.name} is setting up', 'Nothing for you to do.'),
              InfoLines([
                (PNGlyph.smile, 'They do a playful check and pick their avatar.'),
                (PNGlyph.bell, 'They show here like your other children once they’re done.'),
              ]),
              const SizedBox(height: 14),
              ObPrimaryButton(label: 'OK', onTap: () => popIfCurrent(ctx)),
              const SizedBox(height: 8),
            ],
          ),
        };
      },
    ),
  );
}
