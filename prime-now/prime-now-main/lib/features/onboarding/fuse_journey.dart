import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import 'ncc_journey.dart' show nomineeShares, passwordOk;

/// Behind "Create account": sign-up, the six account-opening steps, then Home.
/// Drawn after Fuse's onboarding (Mobbin): each stage is one list where only
/// the current step is open (coloured icon, big title, grey line, its input);
/// finished steps collapse into grey rows above with their answer, later
/// steps wait below. A colour wash at the top changes with each step. The
/// camera steps (NID, selfie) go dark. Same journey as [NccJourney], without
/// the debit card.
///
/// shortcut: a demo. The OTP takes any 6 digits, the NID and selfie are
/// tapped rather than captured, and the details and nominees are samples;
/// wire the real services before it ships.
class FuseJourney extends StatefulWidget {
  const FuseJourney({super.key, required this.onDone, required this.onExit, required this.skipped, this.resumeAt});

  /// The account steps skipped so far (shared with the gate): cleared as each one is done.
  final Set<String> skipped;

  /// Opens at this step's first page (a label from [openingStepLabels]); null: the start.
  final String? resumeAt;

  /// "Go to Home" once the account is ready.
  final VoidCallback onDone;

  /// Close (or Back on the first step): Welcome again.
  final VoidCallback onExit;

  @override
  State<FuseJourney> createState() => _FuseJourneyState();
}

enum _P {
  name,
  mobile,
  otp,
  login,
  faceId,
  hub,
  compliance,
  nidScan,
  nidCam,
  nidReview,
  live,
  phone,
  details,
  nominee,
  ready,
}

/// A row in a stage's list and the pages it covers.
typedef _Step = (PNGlyph icon, String label, List<_P> pages);

const _signUp = <_Step>[
  (PNGlyph.user, 'Name', [_P.name]),
  (PNGlyph.phone, 'Mobile', [_P.mobile]),
  (PNGlyph.messageSquare, 'Code', [_P.otp]),
  (PNGlyph.lock, 'Login', [_P.login]),
  (PNGlyph.scanFace, 'Face ID', [_P.faceId]),
];
const _account = <_Step>[
  (PNGlyph.shield, 'Compliance', [_P.compliance]),
  (PNGlyph.idCard, 'NID', [_P.nidScan, _P.nidCam, _P.nidReview]),
  (PNGlyph.smile, 'Selfie', [_P.live]),
  (PNGlyph.phone, 'Phone', [_P.phone]),
  (PNGlyph.home, 'Details', [_P.details]),
  (PNGlyph.users, 'Nominee', [_P.nominee]),
];

// Dark, like the rest of the app: light ink on the frost canvas.
const _ink = Color(0xFFF4F5F8);
const _soft = Color(0xFF8D93A0);
const _mute = Color(0xFF5A5F6B);
const _off = Color(0xFF1E2130); // a disabled button's fill
const _line = Color(0x1FFFFFFF);
const _card = Color(0x0DFFFFFF);
const _ok = Color(0xFF1FA866);
const _amber = Color(0xFFF59E0B);
const _night = PNFrost.canvas;

const _livePrompts = [
  'Blink your eyes',
  'Turn your head left',
  'Smile',
  'Turn your head right',
];
const _sampleNominees = [
  ('Sumaiya Akter', 'Sister', Color(0xFF4C7DFF)),
  ('Salma Akter', 'Sister', Color(0xFF8B5CF6)),
];

/// Each step's colour: the wash at the top and the open step's icon.
Color _colourOf(_P p) => switch (p) {
  _P.name => const Color(0xFF3D8BFF),
  _P.mobile || _P.nominee => const Color(0xFF22A6E8),
  _P.otp || _P.phone => const Color(0xFF7B61FF),
  _P.faceId || _P.details => const Color(0xFF14B8A6),
  _P.nidScan || _P.nidCam || _P.nidReview => const Color(0xFFF59E0B),
  _P.live => const Color(0xFFEC4899),
  _P.ready => _ok,
  _ => const Color(0xFF3B82F6),
};

TextStyle _t(double size, FontWeight weight, Color color, {double? height}) =>
    PNFrost.style(size, weight, color: color, height: height);

class _FuseJourneyState extends State<FuseJourney> {
  var _page = _P.name;
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _otp = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();

  /// One per typed page: the old and new pages overlap while they cross-fade.
  final _focuses = {
    for (final p in const [_P.name, _P.mobile, _P.otp, _P.login])
      p: FocusNode(),
  };
  bool _front = false,
      _back = false,
      _onFile = false,
      _showPass = false,
      _faceOn = false;

  /// Which NID side the camera is taking.
  bool _shootingBack = false;

  /// -1 before "I am ready", then each prompt, then [_livePrompts].length when done.
  int _live = -1;
  final _nominees = <(String, String, Color)>[];

  /// Labels of the account steps the person skipped and has not come back to.
  Set<String> get _skipped => widget.skipped;
  Timer? _timer, _wait;

  List<TextEditingController> get _all => [_name, _mobile, _otp, _user, _pass];

  @override
  void initState() {
    super.initState();
    if (widget.resumeAt case final step?) {
      _page = _account.firstWhere((s) => s.$2 == step).$3.first;
    }
    for (final c in _all) {
      c.addListener(_redraw);
    }
    _focusSoon();
  }

  void _redraw() => setState(() {});

  @override
  void dispose() {
    _timer?.cancel();
    _wait?.cancel();
    for (final f in _focuses.values) {
      f.dispose();
    }
    for (final c in _all) {
      c.dispose();
    }
    super.dispose();
  }

  String get _first => _name.text.trim().split(' ').first;
  bool get _mobileOk => RegExp(r'^1[3-9]\d{8}$').hasMatch(_mobile.text);
  bool get _dark => _page == _P.nidCam || _page == _P.live;

  /// Plain autofocus loses to the page fading out under the new one.
  void _focusSoon() {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _focuses[_page]?.requestFocus();
    });
  }

  void _go(_P p) {
    _timer?.cancel();
    final typed = _focuses[p];
    // typed step to typed step: hand focus straight over so the keyboard stays up and the layout doesn't bounce
    if (typed == null) FocusScope.of(context).unfocus();
    setState(() => _page = p);
    if (p == _P.phone) _checkPhone();
    if (typed != null)
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => mounted ? typed.requestFocus() : null,
      );
  }

  void _next() {
    _skipped.remove(_account.where((s) => s.$3.contains(_page)).firstOrNull?.$2);
    _go(_P.values[_page.index + 1]);
  }

  void _previous() => switch (_page) {
    _P.name => widget.onExit(),
    _P.nidCam || _P.nidReview => _go(_P.nidScan),
    _P.live => _go(_P.nidReview),
    _P.details => _go(
      _P.live,
    ), // the phone step runs by itself, so Back skips it
    _ => _go(_P.values[_page.index - 1]),
  };

  /// The number is on the bank's record, so no second OTP: a moment, then on.
  void _checkPhone() {
    _onFile = false;
    _timer = Timer(const Duration(milliseconds: 1200), () {
      setState(() => _onFile = true);
      _timer = Timer(const Duration(milliseconds: 1200), _next);
    });
  }

  void _startLive() {
    setState(() => _live = 0);
    _timer = Timer.periodic(const Duration(milliseconds: 900), (t) {
      setState(() => _live++);
      if (_live >= _livePrompts.length) t.cancel();
    });
  }

  /// The answer a finished step left, shown on its row.
  String _answer(String label) => switch (label) {
    'Name' => _first,
    'Mobile' => '··${_mobile.text.substring(_mobile.text.length - 4)}',
    'Code' => 'Verified',
    'Login' => _user.text,
    'Face ID' => _faceOn ? 'On' : 'Skipped',
    'Compliance' => 'All true',
    'NID' => 'Checked',
    'Selfie' => 'It’s you',
    'Phone' => 'On file',
    'Details' => 'Checked',
    'Nominee' => '${_nominees.length} added',
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final v = _view();
    final colour = _colourOf(_page);
    // after Compliance, a text Skip sits under the primary button (phone has none, so it's alone)
    final cta = _skippable
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [?v.cta, _Link(label: 'Skip', onTap: _skipStep)],
          )
        : v.cta;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _previous();
        },
        child: Scaffold(
          backgroundColor: _night,
          body: Stack(
            children: [
              // the wash: the step's colour fading into the page
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: 360,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.topCenter,
                      radius: 1,
                      colors: [
                        colour.withValues(alpha: _dark ? .6 : .5),
                        colour.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_page == _P.ready) // the account exists: no going back, nothing to close
                      Expanded(
                        child: _Celebration(
                          name: _first,
                          pending: _skipped.isNotEmpty,
                          missing: _account
                              .where((s) => _skipped.contains(s.$2))
                              .map((s) => s.$2)
                              .join(', '),
                        ),
                      )
                    else ...[
                      _topBar(v.caption),
                      Expanded(
                        child: SingleChildScrollView(
                          reverse:
                              true, // short pages sit at the bottom, like Fuse
                          physics: const ClampingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(24, 12, 24, 8),
                          // only a change of stage (sign-up, account, camera) swaps the whole list;
                          // within a stage the rows stay put and each one animates itself
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 320),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            layoutBuilder: (current, previous) => Stack(
                              clipBehavior: Clip.none,
                              children: [
                                for (final p in previous)
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    bottom: 0,
                                    child: p,
                                  ),
                                ?current,
                              ],
                            ),
                            child: KeyedSubtree(
                              key: ValueKey(_stage),
                              child: _list(v, colour),
                            ),
                          ),
                        ),
                      ),
                    ],
                    AnimatedSize(
                      duration: _move,
                      curve: Curves.easeOutCubic,
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: cta == null
                            ? const SizedBox(width: double.infinity)
                            : Padding(
                                key: ValueKey(_page), // a new label fades in; enabling in place doesn't
                                padding: const EdgeInsets.fromLTRB(
                                  24,
                                  6,
                                  24,
                                  14,
                                ),
                                child: cta,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar(String caption) {
    Widget button(PNGlyph glyph, String label, VoidCallback onTap) =>
        PNPressable(
          onTap: onTap,
          semanticLabel: label,
          child: Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: Color(0x40FFFFFF),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: PNIcon(glyph, size: 16, color: Colors.white, stroke: 2.6),
            ),
          ),
        );
    final first =
        _page == _P.name; // nothing before it: Close is the only way out
    return Padding(
      padding: EdgeInsets.fromLTRB(first ? 24 : 18, 10, 18, 0),
      child: Row(
        children: [
          if (!first) ...[
            button(PNGlyph.chevronLeft, 'Previous step', _previous),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              caption,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _t(18, FontWeight.w700, Colors.white),
            ),
          ),
          button(PNGlyph.close, 'Close', widget.onExit),
        ],
      ),
    );
  }

  /// Every step after Compliance (the NID onward) can be skipped.
  bool get _skippable => _account.indexWhere((s) => s.$3.contains(_page)) > 0;

  /// Skips the rest of this step: straight to the first page of the next one.
  void _skipStep() {
    final i = _account.indexWhere((s) => s.$3.contains(_page));
    _skipped.add(_account[i].$2);
    _go(i + 1 < _account.length ? _account[i + 1].$3.first : _P.ready);
  }

  static const _move = Duration(milliseconds: 380);

  /// Which list is on screen; the rows inside one stay mounted from step to step.
  String get _stage => _dark
      ? 'camera'
      : _signUp.any((s) => s.$3.contains(_page))
      ? 'sign-up'
      : 'account';

  /// One place in the list. When its state changes (row → open, open → done, one page → the next)
  /// the old content fades out, the new fades and rises in, and the height eases between them.
  Widget _slot(String id, Object state, Widget child) => AnimatedSize(
    key: ValueKey(id),
    duration: _move,
    curve: Curves.easeOutCubic,
    alignment: Alignment.topCenter,
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, .06),
            end: Offset.zero,
          ).animate(a),
          child: child,
        ),
      ),
      // the outgoing content is positioned, so it doesn't hold the slot open: the height eases to the
      // new size at once, in step with the slot opening, and the list's total height stays steady
      layoutBuilder: (current, previous) => Stack(
        clipBehavior: Clip.none,
        children: [
          for (final p in previous)
            Positioned(left: 0, right: 0, top: 0, child: p),
          ?current,
        ],
      ),
      child: KeyedSubtree(key: ValueKey(state), child: child),
    ),
  );

  /// The stage's rows with the current step open among them.
  Widget _list(_View v, Color colour) {
    final steps = switch (_stage) {
      'sign-up' => _signUp,
      'account' => _account,
      _ => const <_Step>[], // the camera pages are the step alone
    };
    final at = _page == _P.hub
        ? -1
        : _page == _P.ready
        ? steps.length
        : steps.indexWhere((s) => s.$3.contains(_page));
    // while the keyboard is up there's no room for the steps still to come
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    final glyph =
        v.icon ??
        [
          ..._signUp,
          ..._account,
        ].where((s) => s.$3.contains(_page)).firstOrNull?.$1;
    final open = _Open(
      view: v,
      glyph: glyph ?? PNGlyph.sparkles,
      colour: colour,
      dark: _dark,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_dark) _slot('camera', _page, open),
        if (_stage == 'account')
          // the intro sits above the rows and folds away once the steps begin
          _slot(
            'hub',
            _page == _P.hub,
            _page == _P.hub
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      open,
                      const SizedBox(height: 14),
                      const _Row(
                        icon: PNGlyph.lock,
                        label: 'Create your login',
                        answer: 'Done',
                        strong: true,
                      ),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        for (final (i, (icon, label, pages)) in steps.indexed)
          _slot(
            label,
            i == at ? _page : (i < at ? 'done' : (typing ? 'hidden' : 'later')),
            i == at
                ? open
                : i < at
                ? _Recede(
                    // with more than 3 steps above, the ones further up fade and shrink like a scroll
                    distance: at > 3 ? at - i : 0,
                    child: _Row(
                      icon: icon,
                      label: label,
                      answer: _skipped.contains(label) ? 'Skipped' : _answer(label),
                      skipped: _skipped.contains(label),
                      onTap: () => _go(pages.first),
                    ),
                  )
                : typing
                ? const SizedBox(width: double.infinity)
                : _Row(icon: icon, label: label),
          ),
      ],
    );
  }

  _View _view() {
    const signUp = 'Creating account', account = 'Open your account';
    return switch (_page) {
      _P.name => _View(
        caption: signUp,
        title: 'What should we call you?',
        sub: 'This is how we’ll greet you in the app.',
        body: _Pill(
          controller: _name,
          focusNode: _focuses[_P.name]!,
          hint: 'First name',
          caps: TextCapitalization.words,
          enabled: _first.isNotEmpty,
          onGo: _next,
        ),
      ),
      _P.mobile => _View(
        caption: signUp,
        title: 'Your mobile number',
        sub: 'We’ll text you a code to check it’s yours.',
        body: _Pill(
          controller: _mobile,
          focusNode: _focuses[_P.mobile]!,
          hint: '1712 345 678',
          prefix: '+880',
          digits: true,
          maxLength: 10,
          enabled: _mobileOk,
          onGo: _next,
        ),
      ),
      _P.otp => _View(
        caption: signUp,
        title: 'Enter the code',
        sub: 'Sent to +880 ${_mobile.text}.',
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PNPressable(
              onTap: () => showPNToast(context, 'Code sent again'),
              semanticLabel: 'Resend code',
              child: const _Chip(label: 'Resend code'),
            ),
            const SizedBox(height: 12),
            _Otp(
              controller: _otp,
              focusNode: _focuses[_P.otp]!,
              onFull: () =>
                  Future.microtask(_next), // the 6th digit moves on, no button
            ),
          ],
        ),
      ),
      _P.login => _View(
        caption: signUp,
        title: 'Create your login',
        sub: 'A username and a password.',
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Field(
              label: 'Username',
              controller: _user,
              hint: 'At least 4 letters or numbers',
              focusNode: _focuses[_P.login],
              formatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9._]')),
              ],
            ),
            const SizedBox(height: 8),
            _Field(
              label: 'Password',
              controller: _pass,
              hint: 'Create a password',
              obscure: !_showPass,
              trailing: IconButton(
                tooltip: _showPass ? 'Hide password' : 'Show password',
                onPressed: () => setState(() => _showPass = !_showPass),
                icon: PNIcon(
                  _showPass ? PNGlyph.eyeOff : PNGlyph.eye,
                  size: 19,
                  color: _soft,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _Chip(
                  label: 'At least 8 characters',
                  ok: _pass.text.length >= 8,
                ),
                _Chip(
                  label: 'A letter and a number',
                  ok:
                      _pass.text.contains(RegExp('[A-Za-z]')) &&
                      _pass.text.contains(RegExp(r'\d')),
                ),
              ],
            ),
          ],
        ),
        cta: _Cta(
          label: 'Create login',
          icon: PNGlyph.lock,
          enabled: _user.text.length >= 4 && passwordOk(_pass.text),
          onTap: _next,
        ),
      ),
      _P.faceId => _View(
        caption: signUp,
        title: 'Turn on Face ID',
        sub: 'Log in with a glance instead of your password.',
        cta: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Cta(
              label: 'Turn on Face ID',
              icon: PNGlyph.scanFace,
              onTap: () {
                _faceOn = true;
                _next();
              },
            ),
            _Link(label: 'Skip for now', onTap: _next),
          ],
        ),
      ),
      _P.hub => _View(
        caption: account,
        icon: PNGlyph.sparkles,
        title: 'Let’s open your account, $_first',
        sub: '6 quick steps · about 5 minutes.',
        cta: _Cta(
          label: 'Start now',
          trailingIcon: PNGlyph.arrowRight,
          onTap: _next,
        ),
      ),
      _P.compliance => _View(
        caption: account,
        title: 'Stay compliant with us',
        sub: 'Confirm all of these are true.',
        body: _Box(
          children: [
            for (final s in const [
              'I am not a US citizen',
              'I am not a US resident',
              'I don’t hold a US Green Card',
              'No US address, PO box or phone number',
              'No substantial US ownership or business interest',
            ])
              Row(
                children: [
                  const PNIcon(
                    PNGlyph.check,
                    size: 15,
                    color: _ok,
                    stroke: 2.6,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(s, style: _t(13.5, FontWeight.w500, _ink)),
                  ),
                ],
              ),
          ],
        ),
        cta: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Cta(label: 'Yes, all true', onTap: _next),
            // shortcut: the design's tax-ID page for this answer isn't built; it says so.
            _Link(
              label: 'No, one isn’t',
              onTap: () => showPNToast(
                context,
                'Please visit a branch to open this account',
              ),
            ),
          ],
        ),
      ),
      _P.nidScan => _View(
        caption: account,
        title: 'Scan your NID',
        sub: 'Both sides of your National ID card.',
        body: Row(
          children: [
            Expanded(
              child: _Tile(
                label: 'Front',
                done: _front,
                onTap: () => _shoot(back: false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _Tile(
                label: 'Back',
                done: _back,
                onTap: () => _shoot(back: true),
              ),
            ),
          ],
        ),
        cta: _Cta(
          label: !_front
              ? 'Scan front side'
              : !_back
              ? 'Scan back side'
              : 'Continue',
          icon: _front && _back ? null : PNGlyph.camera,
          onTap: () => !_front
              ? _shoot(back: false)
              : !_back
              ? _shoot(back: true)
              : _go(_P.nidReview),
        ),
      ),
      _P.nidCam => _View(
        caption: _shootingBack ? 'Back of your NID' : 'Front of your NID',
        title: _shootingBack ? 'Back side' : 'Front side',
        sub: 'Fit your card in the frame. Good light, no glare.',
        body: const _Frame(),
        cta: _Cta(
          label: 'Capture',
          icon: PNGlyph.camera,
          onTap: () {
            setState(() => _shootingBack ? _back = true : _front = true);
            _go(_P.nidScan);
          },
        ),
      ),
      _P.nidReview => _View(
        caption: account,
        title: 'Does this look right?',
        sub: 'We read these from your NID.',
        body: _Box(
          children: [
            _Pair('Name', _name.text.trim()),
            const _Pair('NID number', '5092 902 5303 200'),
            const _Pair('Date of birth', '20 Nov 1990'),
          ],
        ),
        cta: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Cta(label: 'Yes, continue', onTap: _next),
            _Link(
              label: 'Re-scan',
              onTap: () {
                setState(() => _front = _back = false);
                _go(_P.nidScan);
              },
            ),
          ],
        ),
      ),
      _P.live => _View(
        caption: 'Quick selfie',
        title: _live < 0
            ? 'Let’s make sure it’s you'
            : _live >= _livePrompts.length
            ? 'Done. It’s you.'
            : _livePrompts[_live],
        sub: _live < 0
            ? 'Good light, plain background, face the camera.'
            : _live >= _livePrompts.length
            ? 'Your selfie matches your NID.'
            : 'Follow the prompts.',
        body: _Ring(
          progress: _live < 0 ? 0 : _live / _livePrompts.length,
          done: _live >= _livePrompts.length,
        ),
        cta: _Cta(
          label: _live >= _livePrompts.length ? 'Continue' : 'I am ready',
          enabled: _live < 0 || _live >= _livePrompts.length,
          onTap: _live < 0 ? _startLive : _next,
        ),
      ),
      _P.phone => _View(
        caption: account,
        spin: !_onFile,
        icon: PNGlyph.checkCircle,
        title: _onFile ? 'Your number is on file' : 'Checking your number',
        sub: _onFile
            ? 'No code needed. Moving you on…'
            : 'This takes a moment.',
      ),
      _P.details => _View(
        caption: account,
        title: 'A few more details',
        sub: 'Edit anything that’s changed.',
        body: _Box(
          children: [
            for (final (k, val) in const [
              ('Parents', 'Ruhul Amin · Rahima Khatun'),
              (
                'Permanent address',
                'House 20/3, Road 03, Block E, Dhanmondi, Dhaka 1207',
              ),
              ('Present address', 'Same as permanent'),
              ('Marital status', 'Married'),
            ])
              PNPressable(
                onTap: () => showPNToast(context, 'Coming soon'),
                semanticLabel: 'Edit $k',
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(k, style: _t(11.5, FontWeight.w500, _soft)),
                          Text(val, style: _t(14, FontWeight.w600, _ink)),
                        ],
                      ),
                    ),
                    PNIcon(
                      PNGlyph.edit,
                      size: 16,
                      color: _colourOf(_P.details),
                    ),
                  ],
                ),
              ),
          ],
        ),
        cta: _Cta(label: 'Continue', onTap: _next),
      ),
      _P.nominee => _View(
        caption: account,
        title: 'Who will be your nominee?',
        sub: 'They receive your balance if something happens to you.',
        body: _Box(
          children: [
            for (final (i, n) in _nominees.indexed)
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: n.$3,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      n.$1[0],
                      style: _t(14, FontWeight.w700, Colors.white),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(n.$1, style: _t(14, FontWeight.w600, _ink)),
                        Text(n.$2, style: _t(11.5, FontWeight.w500, _soft)),
                      ],
                    ),
                  ),
                  Text(
                    '${nomineeShares(_nominees.length)[i]}%',
                    style: _t(15, FontWeight.w700, _ink),
                  ),
                ],
              ),
            if (_nominees.length < _sampleNominees.length)
              PNPressable(
                onTap: () => setState(
                  () => _nominees.add(_sampleNominees[_nominees.length]),
                ),
                semanticLabel: 'Add nominee',
                child: Row(
                  children: [
                    PNIcon(
                      PNGlyph.plus,
                      size: 18,
                      color: _colourOf(_P.nominee),
                      stroke: 2.4,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _nominees.isEmpty ? 'Add nominee' : 'Add another nominee',
                      style: _t(14, FontWeight.w600, _colourOf(_P.nominee)),
                    ),
                  ],
                ),
              ),
          ],
        ),
        cta: _Cta(
          label: 'Continue',
          enabled: _nominees.isNotEmpty,
          onTap: _next,
        ),
      ),
      _P.ready => _View(
        caption: account,
        icon: PNGlyph.checkCircle,
        title: 'Congratulations, $_first!',
        sub: 'Your account is ready.',
        cta: _Cta(
          label: 'Proceed to home',
          trailingIcon: PNGlyph.arrowRight,
          onTap: widget.onDone,
        ),
      ),
    };
  }

  void _shoot({required bool back}) {
    _shootingBack = back;
    _go(_P.nidCam);
  }
}

/// The account is open: a glowing badge, the name large, confetti.
class _Celebration extends StatefulWidget {
  const _Celebration({
    required this.name,
    required this.pending,
    required this.missing,
  });
  final String name;

  /// Some steps were skipped: the registration is done, the account is not open yet.
  final bool pending;

  /// The skipped steps, e.g. "NID, Selfie".
  final String missing;

  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  )..forward();

  @override
  void initState() {
    super.initState();
    // the vibration lands as the tick starts to pop
    Future.delayed(const Duration(milliseconds: 150), HapticFeedback.vibrate);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // a stagger: each part eases in over its own slice of the first second and a half
  double _in(double from, double to, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((_c.value * 4.2 - from) / (to - from)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final badge = _in(0, .6, Curves.elasticOut);
        Widget rise(double from, Widget child) {
          final p = _in(from, from + .5);
          return Opacity(
            opacity: p,
            child: Transform.translate(
              offset: Offset(0, 16 * (1 - p)),
              child: child,
            ),
          );
        }

        return Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _Confetti(_c.value)),
              ),
            ),
            Positioned.fill(
              left: 28,
              right: 28,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Transform.scale(
                    scale: badge,
                    child: _Badge(color: widget.pending ? _amber : _ok),
                  ),
                  const SizedBox(height: 32),
                  rise(
                    .35,
                    Text(
                      'Registration successful!',
                      textAlign: TextAlign.center,
                      style: _t(
                        30,
                        FontWeight.w700,
                        Colors.white,
                        height: 1.1,
                      ).copyWith(letterSpacing: -.5),
                    ),
                  ),
                  const SizedBox(height: 10),
                  rise(
                    .5,
                    Text(
                      widget.pending
                          ? '${widget.name}, your account isn’t open yet. Finish ${widget.missing} to open it.'
                          : '${widget.name}, your account is open and ready to use.',
                      textAlign: TextAlign.center,
                      style: _t(15, FontWeight.w500, _soft),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// One burst of confetti that falls past the bottom and is gone.
class _Confetti extends CustomPainter {
  _Confetti(this.t);
  final double t;

  static const _colours = [
    _ok,
    Color(0xFF3B82F6),
    Color(0xFFEC4899),
    Color(0xFFF59E0B),
    Colors.white,
  ];
  static final _bits = List.generate(70, (i) {
    final r = Random(
      i * 7919,
    ); // fixed seeds: the same burst every time, and in tests
    return (
      x: r.nextDouble(),
      delay: r.nextDouble() * .25,
      speed: .6 + r.nextDouble() * .7,
      drift: r.nextDouble() * 2 - 1,
      spin: r.nextDouble() * 12,
      w: 5 + r.nextDouble() * 5,
      c: i % _colours.length,
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final b in _bits) {
      final p = ((t - b.delay) * b.speed * 1.6).clamp(0.0, 1.2);
      if (p <= 0) continue;
      final y = -20 + p * (size.height + 40);
      final x = b.x * size.width + sin(p * 6 + b.drift * 3) * 24 * b.drift;
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(p * b.spin);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: b.w, height: b.w * .45),
          const Radius.circular(1.5),
        ),
        Paint()
          ..color = _colours[b.c].withValues(alpha: (1.2 - p).clamp(0.0, 1.0)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Confetti old) => old.t != t;
}

/// What a page shows in its open step.
/// The solid green tick the success screen pops in.
class _Badge extends StatelessWidget {
  const _Badge({this.color = _ok});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 96,
    height: 96,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    child: const Center(
      child: PNIcon(PNGlyph.check, size: 44, color: Colors.white, stroke: 3),
    ),
  );
}

class _View {
  const _View({
    required this.caption,
    required this.title,
    required this.sub,
    this.body,
    this.cta,
    this.icon,
    this.spin = false,
  });
  final String caption, title, sub;
  final Widget? body, cta;

  /// Overrides the step's own icon.
  final PNGlyph? icon;

  /// A spinner in place of the icon.
  final bool spin;
}

/// The current step, open: its icon, title, line and input.
class _Open extends StatelessWidget {
  const _Open({
    required this.view,
    required this.glyph,
    required this.colour,
    required this.dark,
  });
  final _View view;
  final PNGlyph glyph;
  final Color colour;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 28,
            child: view.spin
                ? SizedBox.square(
                    dimension: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: colour,
                    ),
                  )
                : PNIcon(glyph, size: 28, color: colour, stroke: 2),
          ),
          const SizedBox(height: 10),
          Text(
            view.title,
            style: _t(
              28,
              FontWeight.w700,
              dark ? Colors.white : _ink,
              height: 1.1,
            ).copyWith(letterSpacing: -.5),
          ),
          const SizedBox(height: 8),
          Text(view.sub, style: _t(14, FontWeight.w500, _soft)),
          if (view.body != null) ...[const SizedBox(height: 16), view.body!],
        ],
      ),
    );
  }
}

/// A collapsed step: grey; finished ones show their answer and a green tick.
class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.label,
    this.answer,
    this.onTap,
    this.strong = false,
    this.skipped = false,
  });

  /// Passed over with Skip: amber, and no tick.
  final bool skipped;
  final PNGlyph icon;
  final String label;
  final String? answer;
  final VoidCallback? onTap;

  /// Drawn in ink, not grey: sign-up's tick above the account steps.
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final done = answer != null;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          PNIcon(icon, size: 18, color: strong ? _ok : _mute),
          const SizedBox(width: 12),
          Text(label, style: _t(15, FontWeight.w600, strong ? _ink : _soft)),
          const SizedBox(width: 12),
          if (done) ...[
            Expanded(
              child: Text(
                answer!,
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: _t(12.5, FontWeight.w500, skipped ? _amber : _soft),
              ),
            ),
            if (!skipped) ...[
              const SizedBox(width: 8),
              const PNIcon(PNGlyph.check, size: 15, color: _ok, stroke: 2.8),
            ],
          ],
        ],
      ),
    );
    return onTap == null
        ? row
        : PNPressable(
            onTap: onTap,
            semanticLabel: '$label: $answer. Change',
            child: row,
          );
  }
}

/// A finished row fades and shrinks with its distance above the open step (0 = no effect).
class _Recede extends StatelessWidget {
  const _Recede({required this.distance, required this.child});
  final int distance;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (distance <= 0) return child;
    final t = ((distance - 1) / 3).clamp(0.0, 1.0); // 0 right above the open step, 1 four steps up
    return Opacity(
      opacity: 1 - t * .9,
      child: Transform.scale(
        scale: 1 - t * .08,
        alignment: Alignment.centerLeft,
        child: child,
      ),
    );
  }
}

/// Fuse's pill input with the round arrow that moves on.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.enabled,
    required this.onGo,
    this.prefix,
    this.digits = false,
    this.maxLength,
    this.caps = TextCapitalization.none,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final String? prefix;
  final bool enabled, digits;
  final int? maxLength;
  final TextCapitalization caps;
  final VoidCallback onGo;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 6, 6, 6),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: _line, width: 1.5),
    ),
    child: Row(
      children: [
        if (prefix != null) ...[
          Text(prefix!, style: _t(16, FontWeight.w600, _soft)),
          const SizedBox(width: 6),
        ],
        Expanded(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            textCapitalization: caps,
            keyboardType: digits ? TextInputType.number : TextInputType.text,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              if (digits) FilteringTextInputFormatter.digitsOnly,
              if (maxLength != null)
                LengthLimitingTextInputFormatter(maxLength),
            ],
            onSubmitted: (_) => enabled ? onGo() : null,
            cursorColor: _ink,
            style: _t(16, FontWeight.w600, _ink),
            decoration: InputDecoration.collapsed(
              hintText: hint,
              hintStyle: _t(16, FontWeight.w500, _mute),
            ),
          ),
        ),
        PNPressable(
          onTap: enabled ? onGo : null,
          semanticLabel: 'Next',
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: enabled ? Colors.white : _off,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: PNIcon(
                PNGlyph.arrowRight,
                size: 18,
                color: enabled ? _night : _soft,
                stroke: 2.4,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// A labelled outlined field.
class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.controller,
    required this.hint,
    this.focusNode,
    this.obscure = false,
    this.trailing,
    this.formatters = const [],
  });
  final String label, hint;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final bool obscure;
  final Widget? trailing;
  final List<TextInputFormatter> formatters;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(16, 9, trailing == null ? 16 : 4, 9),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _line, width: 1.5),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: _t(11.5, FontWeight.w500, _soft)),
              const SizedBox(height: 2),
              TextField(
                controller: controller,
                focusNode: focusNode,
                obscureText: obscure,
                inputFormatters: formatters,
                cursorColor: _ink,
                style: _t(15.5, FontWeight.w600, _ink),
                decoration: InputDecoration.collapsed(
                  hintText: hint,
                  hintStyle: _t(15, FontWeight.w500, _mute),
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

/// Six boxes over one hidden field.
class _Otp extends StatelessWidget {
  const _Otp({
    required this.controller,
    required this.focusNode,
    required this.onFull,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onFull;

  @override
  Widget build(BuildContext context) {
    final text = controller.text;
    return Stack(
      children: [
        Row(
          children: [
            for (var i = 0; i < 6; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Container(
                width: 42,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: i == text.length ? _ink : _line,
                    width: 1.5,
                  ),
                ),
                child: Text(
                  i < text.length ? text[i] : '',
                  style: _t(21, FontWeight.w600, _ink),
                ),
              ),
            ],
          ],
        ),
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              keyboardType: TextInputType.number,
              showCursor: false,
              enableInteractiveSelection: false,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              onChanged: (s) {
                if (s.length == 6) onFull();
              },
              decoration: const InputDecoration.collapsed(hintText: ''),
            ),
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, this.ok = false});
  final String label;
  final bool ok;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 180),
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
    decoration: BoxDecoration(
      color: ok ? const Color(0x261FA866) : _card,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (ok) ...[
          const PNIcon(PNGlyph.check, size: 12, color: _ok, stroke: 3),
          const SizedBox(width: 5),
        ],
        Text(label, style: _t(12.5, FontWeight.w600, ok ? _ok : _soft)),
      ],
    ),
  );
}

/// The white pill.
class _Cta extends StatelessWidget {
  const _Cta({
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.icon,
    this.trailingIcon,
  });
  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final PNGlyph? icon, trailingIcon;

  @override
  Widget build(BuildContext context) {
    final fg = enabled ? _night : _soft;
    return PNPressable(
      onTap: enabled ? onTap : null,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 56,
        decoration: BoxDecoration(
          color: enabled ? Colors.white : _off,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              PNIcon(icon!, size: 18, color: fg),
              const SizedBox(width: 8),
            ],
            Text(label, style: _t(16, FontWeight.w600, fg)),
            if (trailingIcon != null) ...[
              const SizedBox(width: 8),
              PNIcon(trailingIcon!, size: 18, color: fg),
            ],
          ],
        ),
      ),
    );
  }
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
        style: _t(15, FontWeight.w600, _ink),
      ),
    ),
  );
}

/// A bordered list with hairlines between its rows.
class _Box extends StatelessWidget {
  const _Box({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _line),
    ),
    child: Column(
      children: [
        for (final (i, c) in children.indexed)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              border: i == 0
                  ? null
                  : const Border(top: BorderSide(color: _line)),
            ),
            child: c,
          ),
      ],
    ),
  );
}

class _Pair extends StatelessWidget {
  const _Pair(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(label, style: _t(13, FontWeight.w500, _soft)),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.right,
          style: _t(14, FontWeight.w600, _ink),
        ),
      ),
    ],
  );
}

/// One NID side: dashed until captured, then green.
class _Tile extends StatelessWidget {
  const _Tile({required this.label, required this.done, required this.onTap});
  final String label;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: done ? '$label captured' : 'Scan $label',
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: 84,
      decoration: BoxDecoration(
        color: done ? const Color(0x1A1FA866) : _card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: done ? _ok : _line, width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          PNIcon(
            done ? PNGlyph.checkCircle : PNGlyph.camera,
            size: 22,
            color: done ? _ok : _colourOf(_P.nidScan),
          ),
          const SizedBox(height: 6),
          Text(
            done ? '$label ✓' : label,
            style: _t(13, FontWeight.w600, done ? _ok : _soft),
          ),
        ],
      ),
    ),
  );
}

/// The camera's viewfinder.
class _Frame extends StatelessWidget {
  const _Frame();

  @override
  Widget build(BuildContext context) {
    Widget corner(Alignment a) => Align(
      alignment: a,
      child: Container(
        width: 30,
        height: 30,
        margin: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          border: Border(
            top: a.y < 0
                ? const BorderSide(color: Colors.white, width: 3)
                : BorderSide.none,
            bottom: a.y > 0
                ? const BorderSide(color: Colors.white, width: 3)
                : BorderSide.none,
            left: a.x < 0
                ? const BorderSide(color: Colors.white, width: 3)
                : BorderSide.none,
            right: a.x > 0
                ? const BorderSide(color: Colors.white, width: 3)
                : BorderSide.none,
          ),
        ),
      ),
    );
    return Container(
      height: 210,
      decoration: BoxDecoration(
        color: const Color(0xFF15171D),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x40FFFFFF)),
      ),
      child: Stack(
        children: [
          for (final a in const [
            Alignment.topLeft,
            Alignment.topRight,
            Alignment.bottomLeft,
            Alignment.bottomRight,
          ])
            corner(a),
          const Center(
            child: PNIcon(
              PNGlyph.idCard,
              size: 54,
              color: Color(0x33FFFFFF),
              stroke: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

/// The selfie ring, filling as each prompt passes.
class _Ring extends StatelessWidget {
  const _Ring({required this.progress, required this.done});
  final double progress;
  final bool done;

  @override
  Widget build(BuildContext context) => Center(
    child: SizedBox.square(
      dimension: 200,
      child: Stack(
        fit: StackFit.expand,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: progress),
            duration: const Duration(milliseconds: 500),
            builder: (context, v, _) => CircularProgressIndicator(
              value: v,
              strokeWidth: 6,
              strokeCap: StrokeCap.round,
              color: _colourOf(_P.live),
              backgroundColor: const Color(0x1AFFFFFF),
            ),
          ),
          Center(
            child: PNIcon(
              done ? PNGlyph.checkCircle : PNGlyph.scanFace,
              size: 64,
              color: done ? const Color(0xFF7BE89A) : Colors.white,
              stroke: 1.4,
            ),
          ),
        ],
      ),
    ),
  );
}
