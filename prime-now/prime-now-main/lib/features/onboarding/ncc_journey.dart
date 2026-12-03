import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';

import '../../brand/brand_config.dart';
import '../../design_system/design_system.dart';
import '../transfer/frost/frost_flow_shell.dart';
import '../transfer/frost/frost_form.dart';

/// Behind "Create account" in the main build: sign-up, the six account-opening
/// steps, the card, then Home. Drawn like the app's own processes (Fund
/// Transfer's frost shell: dark canvas, blue glow, the trail of answers, frost
/// fields and the white pill). The journey of the PrimeNOW "New Customer
/// Onboarding (9 June)" Figma, without the limit upgrade.
///
/// shortcut: a demo. The OTP takes any 6 digits, the NID and selfie are
/// tapped rather than captured, and the details and nominees are samples;
/// wire the real services before it ships.
class NccJourney extends StatefulWidget {
  const NccJourney({super.key, required this.onDone, required this.onExit});

  /// "Go to Home" on the last page.
  final VoidCallback onDone;

  /// Back from the first page: Welcome again.
  final VoidCallback onExit;

  @override
  State<NccJourney> createState() => _NccJourneyState();
}

enum _Page { name, mobile, otp, login, faceId, hub, compliance, nidScan, nidReview, live, phone, details, nominee, ready, card, sent }

/// A chip in the trail and the pages it covers.
typedef _Stage = (String label, List<_Page> pages);

const _signUp = <_Stage>[
  ('Name', [_Page.name]),
  ('Mobile', [_Page.mobile]),
  ('Code', [_Page.otp]),
  ('Login', [_Page.login]),
  ('Face ID', [_Page.faceId]),
];
const _account = <_Stage>[
  ('Compliance', [_Page.compliance]),
  ('NID', [_Page.nidScan, _Page.nidReview]),
  ('Selfie', [_Page.live]),
  ('Phone', [_Page.phone]),
  ('Details', [_Page.details]),
  ('Nominee', [_Page.nominee]),
];

const _accent = Color(0xFF9DB8FF); // the trail's blue
const _livePrompts = ['Blink your eyes', 'Turn your head left', 'Smile', 'Turn your head right'];
const _sampleNominees = [('Sumaiya Akter', 'Sister', Color(0xFF4C7DFF)), ('Salma Akter', 'Sister', Color(0xFF8B5CF6))];
const _cardColours = [
  ('Blue', [Color(0xFF1A3A9E), Color(0xFF0C1452)]),
  ('Teal', [Color(0xFF0D96C8), Color(0xFF1846D2)]),
  ('Black', [Color(0xFF2A2E36), Color(0xFF0B0C12)]),
];

/// Equal shares of 100, the first nominee taking what doesn't divide.
List<int> nomineeShares(int n) => [for (var i = 0; i < n; i++) 100 ~/ n + (i == 0 ? 100 % n : 0)];

/// At least 8 characters with a letter and a number.
bool passwordOk(String p) => p.length >= 8 && p.contains(RegExp('[A-Za-z]')) && p.contains(RegExp(r'\d'));

class _NccJourneyState extends State<NccJourney> {
  var _page = _Page.name;
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _otp = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _cardName = TextEditingController();
  /// One per typed page: the old and new pages overlap while they cross-fade.
  final _focuses = {for (final p in const [_Page.name, _Page.mobile, _Page.otp, _Page.login]) p: FocusNode()};
  bool _front = false, _back = false, _onFile = false, _showPass = false, _faceOn = false;

  /// -1 before "I am ready", then each prompt, then [_livePrompts].length when done.
  int _live = -1;
  final _nominees = <(String, String, Color)>[];
  int _colour = 0;
  Timer? _timer, _wait;

  List<TextEditingController> get _all => [_name, _mobile, _otp, _user, _pass, _cardName];

  @override
  void initState() {
    super.initState();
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

  /// Plain autofocus loses to the page fading out under the new one.
  void _focusSoon() {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _focuses[_page]?.requestFocus();
    });
  }

  void _go(_Page p) {
    _timer?.cancel();
    FocusScope.of(context).unfocus();
    setState(() => _page = p);
    if (p == _Page.phone) _checkPhone();
    if (p == _Page.card && _cardName.text.isEmpty) _cardName.text = _first;
    if (_focuses.containsKey(p)) _focusSoon();
  }

  void _next() => _go(_Page.values[_page.index + 1]);

  void _previous() => _page == _Page.name ? widget.onExit() : _go(_Page.values[_page.index - 1]);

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

  /// The answer an earlier stage left, shown on its chip.
  String _answer(String label) => switch (label) {
    'Name' => _first,
    'Mobile' => '··${_mobile.text.substring(_mobile.text.length - 4)}',
    'Code' => 'Verified',
    'Login' => _user.text,
    'Face ID' => _faceOn ? 'Face ID' : 'Skipped',
    _ => label,
  };

  List<FrostTrailChip> _trail() {
    final stages = _signUp.any((s) => s.$2.contains(_page))
        ? _signUp
        : _account.any((s) => s.$2.contains(_page))
        ? _account
        : const <_Stage>[];
    final at = stages.indexWhere((s) => s.$2.contains(_page));
    return [
      for (final (i, (label, pages)) in stages.indexed)
        if (i < at)
          FrostTrailChip(label: _answer(label), onTap: () => _go(pages.first))
        else if (i == at)
          FrostTrailChip.now(label: label)
        else
          FrostTrailChip.next(label: label),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final (title, body, cta) = _build();
    final first = _page == _Page.name;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _previous();
        },
        child: FrostFlowShell(
          title: title,
          closes: first,
          onLeading: _previous,
          trail: _trail(),
          cta: cta,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: KeyedSubtree(
              key: ValueKey(_page),
              child: ListView(
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
                children: [body],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _col(String h, String sub, List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [FrostH1(h, sub: sub), const SizedBox(height: 22), ...children],
  );

  (String, Widget, Widget?) _build() => switch (_page) {
    _Page.name => (
      'Sign up',
      _col('What should we call you?', 'This is how we’ll greet you in the app.', [
        FrostField(
          label: 'First name',
          controller: _name,
          hint: 'e.g. Mariah',
          focusNode: _focuses[_Page.name],
          caps: TextCapitalization.words,
        ),
      ]),
      FrostCta(label: 'Next', enabled: _first.isNotEmpty, onTap: _next),
    ),
    _Page.mobile => (
      'Sign up',
      _col('Your mobile number', 'We’ll send a code to check it’s yours.', [
        FrostField(
          label: 'Mobile number',
          controller: _mobile,
          hint: '1712 345 678',
          digits: true,
          maxLength: 10,
          focusNode: _focuses[_Page.mobile],
          prefix: Text('+880', style: PNFrost.style(16, FontWeight.w600)),
        ),
      ]),
      FrostCta(label: 'Next', enabled: RegExp(r'^1[3-9]\d{8}$').hasMatch(_mobile.text), onTap: _next),
    ),
    _Page.otp => (
      'Sign up',
      _col('Verify OTP', 'Enter the 6-digit code sent to +880 ${_mobile.text}.', [
        FrostField(label: 'Code', controller: _otp, hint: '••••••', digits: true, maxLength: 6, focusNode: _focuses[_Page.otp]),
        const SizedBox(height: 14),
        Center(
          child: TextButton(
            onPressed: () => showPNToast(context, 'Code sent again'),
            child: Text('Resend code', style: PNFrost.style(14, FontWeight.w600, color: _accent)),
          ),
        ),
      ]),
      FrostCta(label: 'Verify', enabled: _otp.text.length == 6, onTap: _next),
    ),
    _Page.login => (
      'Sign up',
      _col('Create your login', 'You’ll use these to log in.', [
        FrostField(
          label: 'Username',
          controller: _user,
          hint: 'At least 4 letters or numbers',
          focusNode: _focuses[_Page.login],
          formatters: [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9._]'))],
        ),
        const SizedBox(height: 10),
        FrostField(
          label: 'Password',
          controller: _pass,
          hint: 'Create a password',
          obscure: !_showPass,
          trailing: IconButton(
            tooltip: _showPass ? 'Hide password' : 'Show password',
            onPressed: () => setState(() => _showPass = !_showPass),
            icon: Icon(
              _showPass ? Icons.visibility_off_outlined : Icons.visibility_outlined,
              size: 20,
              color: PNFrost.textMuted,
            ),
          ),
        ),
        const SizedBox(height: 12),
        _Rule('At least 8 characters', _pass.text.length >= 8),
        _Rule('A letter and a number', _pass.text.contains(RegExp('[A-Za-z]')) && _pass.text.contains(RegExp(r'\d'))),
      ]),
      FrostCta(label: 'Continue', enabled: _user.text.length >= 4 && passwordOk(_pass.text), onTap: _next),
    ),
    _Page.faceId => (
      'Sign up',
      _col('Turn on Face ID', 'Log in with a glance instead of your password.', [
        const SizedBox(height: 30),
        Center(
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              color: PNFrost.cardBase,
              borderRadius: BorderRadius.circular(36),
              border: Border.all(color: const Color(0x1FFFFFFF)),
            ),
            child: const PNIcon(PNGlyph.scanFace, size: 60, color: _accent, stroke: 1.5),
          ),
        ),
      ]),
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FrostCta(
            label: 'Turn on Face ID',
            onTap: () {
              _faceOn = true;
              _next();
            },
          ),
          const SizedBox(height: 8),
          _Ghost(label: 'Skip for now', onTap: _next),
        ],
      ),
    ),
    _Page.hub => ('Open account', _Hub(name: _first), FrostCta(label: 'Start now', onTap: _next)),
    _Page.compliance => (
      'Open account',
      _col('Stay compliant with us', 'Please confirm that all of these are true.', [
        FrostCard(
          child: Column(
            children: [
              for (final s in const [
                'I am not a US citizen',
                'I am not a US resident',
                'I do not hold a US Permanent Resident Card (Green Card)',
                'I do not have a US address, PO box or phone number',
                'I have no substantial US ownership or business interest',
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(Icons.check_rounded, size: 17, color: Color(0xFF7BE89A)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(s, style: PNFrost.style(14, FontWeight.w400, color: PNFrost.textSoft))),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ]),
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // shortcut: the design's tax-ID page for this answer isn't built; it says so.
          _Ghost(label: 'No, one isn’t', onTap: () => showPNToast(context, 'Please visit a branch to open this account')),
          const SizedBox(height: 8),
          FrostCta(label: 'Yes, all true', onTap: _next),
        ],
      ),
    ),
    _Page.nidScan => (
      'Open account',
      _col('Scan your NID', 'Take a photo of both sides of your National ID card.', [
        _Capture(label: 'Front side', done: _front, onTap: () => setState(() => _front = true)),
        const SizedBox(height: 10),
        _Capture(label: 'Back side', done: _back, onTap: () => setState(() => _back = true)),
      ]),
      FrostCta(label: 'Continue', enabled: _front && _back, onTap: _next),
    ),
    _Page.nidReview => (
      'Open account',
      _col('Does this look right?', 'We read these from your NID.', [
        FrostCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              _Row('Name', _name.text.trim()),
              const _Row('NID number', '5092 902 5303 200'),
              const _Row('Date of birth', '20 Nov 1990', last: true),
            ],
          ),
        ),
      ]),
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Ghost(
            label: 'Re-scan',
            onTap: () {
              setState(() => _front = _back = false);
              _go(_Page.nidScan);
            },
          ),
          const SizedBox(height: 8),
          FrostCta(label: 'Yes, continue', onTap: _next),
        ],
      ),
    ),
    _Page.live => (
      'Open account',
      _col('Quick selfie check', 'Follow the prompts so we know it’s really you.', [
        const SizedBox(height: 10),
        Center(
          child: SizedBox.square(
            dimension: 210,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(
                  value: _live < 0 ? 0 : _live / _livePrompts.length,
                  strokeWidth: 6,
                  strokeCap: StrokeCap.round,
                  color: _accent,
                  backgroundColor: const Color(0x14FFFFFF),
                ),
                Center(
                  child: PNIcon(
                    _live >= _livePrompts.length ? PNGlyph.checkCircle : PNGlyph.scanFace,
                    size: 68,
                    color: _live >= _livePrompts.length ? const Color(0xFF7BE89A) : PNFrost.text,
                    stroke: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        Center(
          child: Text(
            _live < 0
                ? 'Good light, plain background, face the camera.'
                : _live >= _livePrompts.length
                ? 'Done. It’s you.'
                : _livePrompts[_live],
            textAlign: TextAlign.center,
            style: PNFrost.style(18, FontWeight.w600),
          ),
        ),
      ]),
      FrostCta(
        label: _live >= _livePrompts.length ? 'Continue' : 'I am ready',
        enabled: _live < 0 || _live >= _livePrompts.length,
        onTap: _live < 0 ? _startLive : _next,
      ),
    ),
    _Page.phone => (
      'Open account',
      _col(
        _onFile ? 'Your number is on file' : 'Almost there',
        _onFile ? 'No verification needed. Moving you on…' : 'Checking your phone number.',
        [
          const SizedBox(height: 50),
          Center(
            child: _onFile
                ? const Icon(Icons.check_circle_outline_rounded, size: 64, color: Color(0xFF7BE89A))
                : const SizedBox.square(dimension: 44, child: CircularProgressIndicator(strokeWidth: 3, color: _accent)),
          ),
        ],
      ),
      null,
    ),
    _Page.details => (
      'Open account',
      _col('A few more details', 'Check these and edit anything that’s changed.', [
        for (final (k, v) in const [
          ('Family', 'Father: Ruhul Amin · Mother: Rahima Khatun'),
          ('Permanent address', 'House 20/3, Road 03, Block E, Dhanmondi, Dhaka 1207'),
          ('Present address', 'House 20/3, Road 03, Block E, Dhanmondi, Dhaka 1207'),
          ('Marital status', 'Married'),
        ]) ...[
          FrostOption(
            title: v,
            sub: k,
            trailing: const PNIcon(PNGlyph.edit, size: 18, color: _accent),
            onTap: () => showPNToast(context, 'Coming soon'),
          ),
          const SizedBox(height: 8),
        ],
      ]),
      FrostCta(label: 'Continue', onTap: _next),
    ),
    _Page.nominee => (
      'Open account',
      _col('Who will be your nominee?', 'They receive your balance if something happens to you.', [
        for (final (i, n) in _nominees.indexed) ...[
          FrostOption(
            title: n.$1,
            sub: n.$2,
            leading: FrostMono(n.$1[0], n.$3),
            trailing: Text('${nomineeShares(_nominees.length)[i]}%', style: PNFrost.style(15, FontWeight.w700)),
          ),
          const SizedBox(height: 8),
        ],
        if (_nominees.length < _sampleNominees.length)
          _Ghost(
            label: 'Add nominee',
            icon: Icons.add_rounded,
            onTap: () => setState(() => _nominees.add(_sampleNominees[_nominees.length])),
          ),
      ]),
      FrostCta(label: 'Continue', enabled: _nominees.isNotEmpty, onTap: _next),
    ),
    _Page.ready => (
      'Open account',
      _Celebrate(title: 'Congratulations, $_first!', sub: 'Your account is ready. Now let’s get your debit card.'),
      FrostCta(label: 'Set up my card', onTap: _next),
    ),
    _Page.card => (
      'Debit card',
      _col('Choose your card', 'Pick a colour and the name to print on it.', [
        _CardFace(colours: _cardColours[_colour].$2, name: _cardName.text),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (i, c) in _cardColours.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: PNPressable(
                  onTap: () => setState(() => _colour = i),
                  semanticLabel: c.$1,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: c.$2),
                      border: Border.all(
                        color: i == _colour ? PNFrost.text : const Color(0x33FFFFFF),
                        width: i == _colour ? 2.5 : 1.5,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        FrostField(
          label: 'Name on card',
          controller: _cardName,
          maxLength: 20,
          caps: TextCapitalization.characters,
          formatters: [FilteringTextInputFormatter.allow(RegExp('[A-Za-z ]'))],
        ),
      ]),
      FrostCta(label: 'Request my card', enabled: _cardName.text.trim().length >= 2, onTap: _next),
    ),
    _Page.sent => (
      'Debit card',
      const _Celebrate(title: 'Your card is on its way', sub: 'Your request has been sent.'),
      FrostCta(label: 'Go to Home', onTap: widget.onDone),
    ),
  };
}

/// The account-opening overview: a vertical timeline (after the setup lists
/// of N26 and Coinbase on Mobbin). Sign-up shows as done; step 1 is next.
class _Hub extends StatelessWidget {
  const _Hub({required this.name});
  final String name;

  static const _steps = [
    ('Quick compliance check', 'A few yes or no questions'),
    ('Upload NID', 'Both sides of your card'),
    ('Liveliness check', 'A quick selfie'),
    ('Phone verification', 'Done for you'),
    ('Personal details', 'Address and family'),
    ('Add a nominee', 'Who receives your balance'),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FrostH1('Let’s open your account, $name', sub: '6 steps · about 5 minutes'),
      const SizedBox(height: 26),
      const _Node(state: _NodeState.done, mark: '', title: 'Create your login', sub: 'Done'),
      for (final (i, s) in _steps.indexed)
        _Node(
          state: i == 0 ? _NodeState.next : _NodeState.later,
          mark: '${i + 1}',
          title: s.$1,
          sub: s.$2,
          last: i == _steps.length - 1,
        ),
    ],
  );
}

enum _NodeState { done, next, later }

class _Node extends StatelessWidget {
  const _Node({required this.state, required this.mark, required this.title, required this.sub, this.last = false});
  final _NodeState state;
  final String mark, title, sub;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final done = state == _NodeState.done, next = state == _NodeState.next;
    final dot = Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? const Color(0xFF7BE89A) : next ? _accent.withValues(alpha: .18) : Colors.transparent,
        border: Border.all(color: done ? const Color(0xFF7BE89A) : next ? _accent : const Color(0x33FFFFFF), width: 1.5),
      ),
      child: done
          ? const Icon(Icons.check_rounded, size: 17, color: Color(0xFF0B1230))
          : Text(mark, style: PNFrost.style(13, FontWeight.w700, color: next ? _accent : PNFrost.textMuted)),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              dot,
              if (!last)
                Expanded(
                  child: Container(
                    width: 1.5,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: done ? const Color(0x667BE89A) : const Color(0x1FFFFFFF),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 4, bottom: last ? 0 : 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: PNFrost.style(15.5, FontWeight.w600, color: state == _NodeState.later ? PNFrost.textSoft : PNFrost.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: PNFrost.style(12.5, FontWeight.w500, color: done ? const Color(0xFF7BE89A) : PNFrost.textMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A password rule, ticked when met.
class _Rule extends StatelessWidget {
  const _Rule(this.text, this.ok);
  final String text;
  final bool ok;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6, left: 4),
    child: Row(
      children: [
        Icon(
          ok ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
          size: 15,
          color: ok ? const Color(0xFF7BE89A) : PNFrost.textMuted,
        ),
        const SizedBox(width: 8),
        Text(text, style: PNFrost.style(12.5, FontWeight.w500, color: ok ? PNFrost.textSoft : PNFrost.textMuted)),
      ],
    ),
  );
}

/// The quiet outlined pill under or over the white one.
class _Ghost extends StatelessWidget {
  const _Ghost({required this.label, required this.onTap, this.icon});
  final String label;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 52,
      decoration: BoxDecoration(
        color: const Color(0x12FFFFFF),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, size: 18, color: PNFrost.text), const SizedBox(width: 6)],
          Text(label, style: PNFrost.style(15, FontWeight.w600)),
        ],
      ),
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.last = false});
  final String label, value;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 13),
    decoration: BoxDecoration(
      border: last ? null : const Border(bottom: BorderSide(color: Color(0x14FFFFFF))),
    ),
    child: Row(
      children: [
        Text(label, style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft)),
        const SizedBox(width: 12),
        Expanded(child: Text(value, textAlign: TextAlign.right, style: PNFrost.style(14, FontWeight.w600))),
      ],
    ),
  );
}

/// One side of the NID: tap to "capture" it.
class _Capture extends StatelessWidget {
  const _Capture({required this.label, required this.done, required this.onTap});
  final String label;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: done ? '$label captured' : 'Scan $label',
    child: SizedBox(
      height: 140,
      child: FrostCard(
        tint: done ? const Color(0xFF7BE89A) : null,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PNIcon(
                done ? PNGlyph.checkCircle : PNGlyph.camera,
                size: 30,
                color: done ? const Color(0xFF7BE89A) : PNFrost.text,
              ),
              const SizedBox(height: 8),
              Text(label, style: PNFrost.style(15, FontWeight.w600)),
              const SizedBox(height: 2),
              Text(done ? 'Captured' : 'Tap to scan', style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The success check (the transfer's Lottie), a headline and a line.
class _Celebrate extends StatelessWidget {
  const _Celebrate({required this.title, required this.sub});
  final String title, sub;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const SizedBox(height: 40),
      SizedBox(
        height: 104,
        width: 104,
        child: OverflowBox(
          maxHeight: 320,
          maxWidth: 320,
          child: Lottie.asset('assets/transfer_frost/success.json', repeat: false, height: 320),
        ),
      ),
      const SizedBox(height: 18),
      Text(title, textAlign: TextAlign.center, style: PNFrost.style(24, FontWeight.w700)),
      const SizedBox(height: 6),
      Text(sub, textAlign: TextAlign.center, style: PNFrost.style(13.5, FontWeight.w400, color: PNFrost.textSoft)),
    ],
  );
}

class _CardFace extends StatelessWidget {
  const _CardFace({required this.colours, required this.name});
  final List<Color> colours;
  final String name;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1.586, // ID-1 card
    child: AnimatedContainer(
      duration: PNMotion.base,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(PNFrost.radiusMd),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colours),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(Brand.app, style: PNFrost.style(17, FontWeight.w700)),
          Text('Debit', style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textSoft)),
          const Spacer(),
          Text(name.trim().toUpperCase(), style: PNFrost.style(15, FontWeight.w600, tracking: 1.5)),
        ],
      ),
    ),
  );
}
