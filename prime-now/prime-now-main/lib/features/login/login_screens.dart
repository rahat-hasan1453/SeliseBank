import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../bills/otp_sheet.dart';
import '../dashboard/demo_examples.dart' show DemoExamples;
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../onboarding/address_sheet.dart' show sheetMaxHeight;
import '../onboarding/onboarding_data.dart';
import '../onboarding/onboarding_ui.dart';
import '../settings/security_screen.dart' show showMpinCheck;
import '../transfer/flow_ui.dart';
import '../../brand/brand_config.dart';

/// Logging in. The phone decides which of three cases applies:
/// a Prime NOW customer new to this phone (username, then mPIN), a phone
/// that remembers them ("Good morning, Mariah"), or an old-app customer
/// updating how they log in, once. The client set the order of every step.

/// Links whose destination the client hasn't decided yet.
void comingSoon(BuildContext context) => showPNToast(context, 'Coming soon');

/// "Leave the update?": ✕ anywhere in the old-app customer's update.
Future<void> leaveUpdate(BuildContext context, Onboarding flow) async {
  final yes = await showPNAlert(
    context,
    title: 'Leave the update?',
    message: 'You’ll need to start it again next time.',
    confirmLabel: 'Leave',
    destructive: true,
  );
  if (yes == true) flow.pickOwner(PhoneOwner.migrate);
}

/// "What's your username?": a new phone, or the update's first step. Back
/// from the update's step 3 shows this step finished (found and verified).
class LoginUsernameView extends StatefulWidget {
  const LoginUsernameView({super.key, required this.flow, required this.onClose, required this.onHelp});
  final Onboarding flow;

  /// ✕: a new phone goes straight to Welcome; the update asks first.
  final VoidCallback onClose;

  /// The update's "?": How it works.
  final VoidCallback onHelp;

  @override
  State<LoginUsernameView> createState() => _LoginUsernameViewState();
}

class _LoginUsernameViewState extends State<LoginUsernameView> {
  Onboarding get _f => widget.flow;
  bool get _update => _f.owner == PhoneOwner.migrate;

  @override
  void initState() {
    super.initState();
    if (_f.codeDue) WidgetsBinding.instance.addPostFrameCallback((_) => _code());
  }

  /// The update's step 2: a code to the number on the bank record.
  Future<void> _code() async {
    _f.codeDue = false;
    final ok = await showOtpSheet(context, to: 'the number on your bank record, ${Onboarding.recordPhone}');
    if (ok == true && mounted) {
      _f.codeVerified = true;
      _f.setUpdateStep(UpdateStep.secure);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final header = _update
        ? FlowHeader(
            title: 'Update your',
            accent: ' login',
            onClose: widget.onClose,
            trailing: _HelpButton(onTap: widget.onHelp),
          )
        : FlowHeader(title: 'Log', accent: ' in', onClose: widget.onClose);
    if (_update && _f.codeVerified) {
      return Column(
        children: [
          header,
          Expanded(
            child: ObConversation(
              stepKey: 'username-done',
              top: const StepBar(current: 1, done: {0, 1}, titles: updateSteps),
              dock: ObDock(primary: 'Continue', onPrimary: () => _f.setUpdateStep(UpdateStep.secure)),
              children: [
                ...pinsThen([
                  PinnedCard(
                    key: const ValueKey('found'),
                    label: 'Username',
                    leading: pinGlyph(PNGlyph.atSign),
                    value: _f.loginUsername,
                    confirmed: 'Verified',
                    onEdit: () {
                      _f.codeVerified = false;
                      _f.changed();
                    },
                  ),
                ]),
                const FlowQuestion(
                  key: ValueKey('found-q'),
                  title: 'Account found and verified',
                  subtitle: 'Tap your username to change it.',
                ),
              ],
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        header,
        Expanded(
          child: ObConversation(
            stepKey: 'username',
            top: _update ? const StepBar(current: 0, done: {}, titles: updateSteps) : null,
            dock: ObField(
              key: const ValueKey('login-username'),
              hint: 'Username',
              initial: _f.loginUsername,
              formatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
              valid: (v) => v.trim().length > 2,
              onSubmit: _f.checkUsername,
            ),
            children: [
              const SizedBox(height: 14),
              FlowQuestion(
                key: const ValueKey('username-q'),
                title: 'What’s your username?',
                subtitle: _update
                    ? 'The one you’ve always logged in with.'
                    : 'The one you created when you joined ${Brand.app}.',
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: PNPressable(
                  onTap: () => comingSoon(context),
                  semanticLabel: 'Having trouble?',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Having trouble?',
                      style: PNTypography.bodySemi.copyWith(
                        color: c.textPrimary,
                        decoration: TextDecoration.underline,
                        decorationColor: c.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HelpButton extends StatelessWidget {
  const _HelpButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    scale: .9,
    semanticLabel: 'How it works',
    child: PNNativeGlass(
      width: 44,
      height: 44,
      interactive: true,
      overlay: true,
      child: Center(
        child: Text('?', style: PNTypography.title.copyWith(color: context.pn.colors.textPrimary, fontSize: 18)),
      ),
    ),
  );
}

/// "Checking your username / This won't take long."
class CheckingView extends StatefulWidget {
  const CheckingView({super.key, required this.flow});
  final Onboarding flow;

  @override
  State<CheckingView> createState() => _CheckingViewState();
}

class _CheckingViewState extends State<CheckingView> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1100), widget.flow.checked);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Center(
      child: Semantics(
        liveRegion: true,
        label: 'Checking your username. This won’t take long.',
        excludeSemantics: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 34,
              child: CircularProgressIndicator(strokeWidth: 3, color: c.accentWord),
            ),
            const SizedBox(height: 18),
            Text('Checking your username', style: PNTypography.title.copyWith(color: c.textPrimary)),
            const SizedBox(height: 4),
            Text('This won’t take long.', style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

/// "Welcome back, Mariah": the mPIN, logging in on the sixth digit.
class LoginPinView extends StatefulWidget {
  const LoginPinView({super.key, required this.flow});
  final Onboarding flow;

  @override
  State<LoginPinView> createState() => _LoginPinViewState();
}

class _LoginPinViewState extends State<LoginPinView> {
  Onboarding get _f => widget.flow;
  String _entry = '';

  /// Six digits are in: further keys do nothing, and it moves on once.
  bool _done = false;

  void _key(String k) {
    if (_done) return;
    HapticFeedback.selectionClick();
    setState(() {
      if (k == '⌫') {
        if (_entry.isNotEmpty) _entry = _entry.substring(0, _entry.length - 1);
      } else if (_entry.length < 6) {
        _entry += k;
      }
    });
    if (_entry.length == 6) {
      _done = true;
      Future<void>.delayed(const Duration(milliseconds: 200), () {
        // Back during the pause already left this screen (it fades out still mounted).
        if (!mounted || _f.screen != ObScreen.loginPin) return;
        // Any six digits work in the demo. The Face ID offer comes once.
        _f.faceId == null ? _f.go(ObScreen.loginFaceId) : _f.loggedIn();
      });
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FlowHeader(
        title: 'Log',
        accent: ' in',
        onClose: () => _f.pickOwner(PhoneOwner.fresh),
        onBack: () => _f.go(ObScreen.login),
      ),
      Expanded(
        child: ObConversation(
          stepKey: 'pin',
          dock: MpinPad(
            length: _entry.length,
            onKey: _key,
            below: PNTextButton(label: 'Forgot mPIN?', onTap: () => comingSoon(context)),
          ),
          children: [
            const SizedBox(height: 14),
            // The small logo over the greeting: no avatar.
            Align(
              alignment: Alignment.centerLeft,
              child: const ObLogo(width: 52),
            ),
            const SizedBox(height: 18),
            LoginGreeting(first: 'Welcome back,', name: _f.ownerName),
            const SizedBox(height: 6),
            Text(
              'Enter your 6-digit mPIN to log in.',
              style: PNTypography.caption1.copyWith(color: context.pn.colors.textSecondary, fontSize: 13),
            ),
          ],
        ),
      ),
    ],
  );
}

/// The login's two-line greeting, left-aligned: "Welcome back," / "Mariah"
/// with the name in green.
class LoginGreeting extends StatelessWidget {
  const LoginGreeting({super.key, required this.first, required this.name});
  final String first;
  final String name;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: '$first\n'),
          TextSpan(
            text: name,
            style: TextStyle(color: c.accentWord),
          ),
        ],
      ),
      style: PNTypography.greeting.copyWith(color: c.textPrimary, fontSize: 32, height: 1.15),
    );
  }
}

/// "Log in with Face ID next time?" after logging in on a new phone.
class LoginFaceIdView extends StatelessWidget {
  const LoginFaceIdView({super.key, required this.flow});
  final Onboarding flow;

  void _answer(bool yes) {
    flow.faceId = yes;
    flow.loggedIn();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const FlowHeader(title: 'Log', accent: ' in', onClose: null),
      Expanded(
        child: ObConversation(
          stepKey: 'faceid',
          dock: ObDock(
            primary: 'Use Face ID',
            onPrimary: () => _answer(true),
            secondary: 'Not now',
            onSecondary: () => _answer(false),
          ),
          children: [const SizedBox(height: 14), ...faceIdOffer(title: 'Log in with Face ID next time?')],
        ),
      ),
    ],
  );
}

/// "Update your login": the old-app customer's one-time update, after the
/// code. Why, a new username, a new mPIN twice, the Face ID offer.
class UpdateLoginView extends StatefulWidget {
  const UpdateLoginView({super.key, required this.flow});
  final Onboarding flow;

  @override
  State<UpdateLoginView> createState() => _UpdateLoginViewState();
}

class _UpdateLoginViewState extends State<UpdateLoginView> {
  Onboarding get _f => widget.flow;
  final _field = GlobalKey<ObFieldState>();
  final _mpin = MpinSetter();

  void _to(UpdateStep s) {
    if (s == UpdateStep.pin) _mpin.restart();
    _f.setUpdateStep(s);
  }

  /// ✕: nothing is kept; back to Welcome, after a confirm.
  void _close() => leaveUpdate(context, _f);

  /// Back to the previous numbered step (only steps 3 and 4 have it; step 5
  /// has the new username pinned).
  VoidCallback? get _back => switch (_f.updateStep) {
    UpdateStep.secure => () => _f.go(ObScreen.login),
    UpdateStep.newUsername => () => _f.setUpdateStep(UpdateStep.secure),
    _ => null,
  };

  void _key(String k) {
    HapticFeedback.selectionClick();
    final six = _mpin.key(k);
    setState(() {});
    if (six) Future<void>.delayed(const Duration(milliseconds: 200), _pinEntered);
  }

  void _pinEntered() {
    if (!mounted || _mpin.entry.length != 6) return;
    final out = _mpin.submit();
    if (out != MpinOutcome.confirm && out != MpinOutcome.matched) HapticFeedback.heavyImpact();
    switch (out) {
      case MpinOutcome.confirm:
        _f.setUpdateStep(UpdateStep.pinAgain);
      case MpinOutcome.matched:
        _f.pin = _mpin.pin;
        _f.setUpdateStep(UpdateStep.faceId);
      case MpinOutcome.startOver:
        _f.setUpdateStep(UpdateStep.pin);
      case MpinOutcome.tooEasy || MpinOutcome.mismatch:
    }
    setState(() {});
  }

  void _faceId(bool yes) {
    _f.faceId = yes;
    _f.go(ObScreen.allSet);
  }

  @override
  Widget build(BuildContext context) {
    final step = _f.updateStep;
    final name = _f.ownerName;
    final bar = switch (step) {
      UpdateStep.secure => 2,
      UpdateStep.newUsername => 3,
      _ => 4,
    };
    final pins = <Widget>[
      if (step.index > UpdateStep.newUsername.index)
        PinnedCard(
          key: const ValueKey('u-user'),
          label: 'New username',
          leading: pinGlyph(PNGlyph.atSign),
          value: _f.newUsername,
          onEdit: () => _to(UpdateStep.newUsername),
        ),
      if (step == UpdateStep.faceId)
        PinnedCard(
          key: const ValueKey('u-pin'),
          label: 'New mPIN',
          leading: pinGlyph(PNGlyph.lock),
          value: '••••••',
          onEdit: () => _to(UpdateStep.pin),
        ),
    ];
    final List<Widget> body;
    final Widget dock;
    switch (step) {
      case UpdateStep.secure:
        body = [
          FlowQuestion(
            key: const ValueKey('secure'),
            title: 'Thanks, $name. Let’s secure your account',
            subtitle: 'To meet new security standards, you’ll set a new username and mPIN. This only happens once.',
          ),
          const SizedBox(height: 20),
          const ReadyCards([
            (
              glyph: PNGlyph.atSign,
              color: Color(0xFFB4EC98),
              title: 'A new username',
              line: 'You’ll log in with it from now on',
            ),
            (
              glyph: PNGlyph.lock,
              color: Color(0xFFFFB3C7),
              title: 'A new 6-digit mPIN',
              line: 'For logging in and confirming payments',
            ),
            (
              glyph: PNGlyph.checkCircle,
              color: Color(0xFF9ED8FF),
              title: 'Same account, same balance',
              line: 'Nothing about your money changes',
            ),
          ]),
        ];
        dock = ObDock(primary: 'Set them up', onPrimary: () => _to(UpdateStep.newUsername));
      case UpdateStep.newUsername:
        final suggestions = usernameSuggestions(name);
        body = [
          const FlowQuestion(
            key: ValueKey('new-username'),
            title: 'Pick your new username',
            subtitle: 'You’ll log in with it from now on. 8 to 20 letters or numbers.',
          ),
          if (suggestions.isNotEmpty) ...[
            const ObLabel('Suggestions · tap one'),
            SpringIn(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in suggestions) FlowChip(label: s, onTap: () => _field.currentState?.fill(s)),
                ],
              ),
            ),
          ],
        ];
        dock = ObField(
          key: _field,
          hint: 'Or type your own username',
          initial: _f.newUsername,
          formatters: [
            FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9.]')),
            LengthLimitingTextInputFormatter(20),
          ],
          valid: validUsername,
          note: (v) => v.isNotEmpty && !validUsername(v) ? '8–20 letters or numbers' : null,
          onSubmit: (v) {
            _f.newUsername = v;
            _to(UpdateStep.pin);
          },
        );
      case UpdateStep.pin || UpdateStep.pinAgain:
        final again = step == UpdateStep.pinAgain;
        body = [
          FlowQuestion(
            key: ValueKey(('pin', step)),
            title: again ? 'Enter it once more' : 'Set a new 6-digit mPIN',
            subtitle: again
                ? 'Just to be sure you’ll remember it.'
                : 'You’ll use it to log in and to confirm payments. Avoid 123456 or your birthday.',
          ),
        ];
        dock = MpinPad(
          key: ValueKey(('pad', step)),
          length: _mpin.entry.length,
          message: _mpin.message,
          bad: _mpin.bad,
          shakes: _mpin.shakes,
          onKey: _key,
          below: again ? PNTextButton(label: 'Set a different mPIN', onTap: () => _to(UpdateStep.pin)) : null,
        );
      case UpdateStep.faceId:
        body = faceIdOffer(title: 'Log in with Face ID next time?');
        dock = ObDock(
          primary: 'Use Face ID',
          onPrimary: () => _faceId(true),
          secondary: 'Not now',
          onSecondary: () => _faceId(false),
        );
    }
    return Column(
      children: [
        FlowHeader(
          title: 'Update your',
          accent: ' login',
          // The Face ID offer's way out is "Not now".
          onClose: step == UpdateStep.faceId ? null : _close,
          onBack: _back,
        ),
        Expanded(
          child: ObConversation(
            stepKey: step,
            top: StepBar(current: bar, done: {for (var k = 0; k < bar; k++) k}, titles: updateSteps),
            dock: dock,
            children: [...pinsThen(pins), ...body],
          ),
        ),
      ],
    );
  }
}

/// "You're all set, Mariah", then Home by itself.
class AllSetView extends StatefulWidget {
  const AllSetView({super.key, required this.flow});
  final Onboarding flow;

  @override
  State<AllSetView> createState() => _AllSetViewState();
}

class _AllSetViewState extends State<AllSetView> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(milliseconds: 1800), widget.flow.loggedIn);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(26, 170, 26, 16),
      child: SpringIn(
        child: Column(
          children: [
            const ObCheck(),
            const SizedBox(height: 24),
            ObBigTitle('You’re all set,', widget.flow.ownerName),
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Log in with '),
                  TextSpan(
                    text: widget.flow.newUsername,
                    style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w600),
                  ),
                  const TextSpan(text: ' and your new mPIN from now on. Taking you to Home…'),
                ],
              ),
              textAlign: TextAlign.center,
              style: PNTypography.body.copyWith(color: c.textSecondary, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// A remembered phone, laid out like the Welcome screen: the logo, "Good
/// evening, / Mariah", then Log in (Face ID, Touch ID, or the mPIN sheet),
/// Scan & pay, and on biometric phones "Use mPIN instead". Biometrics start
/// on a tap, never by themselves. [onScanPay]: the check, the scanner, then
/// paying (its own route).
class ReturningView extends StatefulWidget {
  const ReturningView({super.key, required this.flow, required this.onLogoHold, required this.onScanPay});
  final Onboarding flow;
  final VoidCallback onLogoHold;
  final Future<void> Function() onScanPay;

  @override
  State<ReturningView> createState() => _ReturningViewState();
}

class _ReturningViewState extends State<ReturningView> {
  Onboarding get flow => widget.flow;

  /// One thing at a time: a second tap while a check, the sheet or Scan &
  /// pay is up does nothing (two checks would leave one stranded).
  bool _busy = false;

  Future<void> _once(Future<void> Function() run) async {
    if (_busy) return;
    _busy = true;
    try {
      await run();
    } finally {
      if (mounted) _busy = false;
    }
  }

  Future<void> _biometric(BuildContext context) => _once(() async {
    final ok = await showBiometricCheck(context, touch: flow.owner == PhoneOwner.touch);
    if (ok == true && context.mounted) flow.loggedIn();
  });

  /// The mPIN as the same sheet Scan & pay and payments use, marked for
  /// logging in. Closing it (a tap outside) leaves the greeting as it was.
  Future<void> _pin(BuildContext context) => _once(() async {
    final ok = await showMpinCheck(context, line: 'To log in', glyph: PNGlyph.logIn);
    if (ok == true && context.mounted) flow.loggedIn();
  });

  @override
  Widget build(BuildContext context) {
    final bio = flow.owner.biometric;
    return Stack(
      children: [
        ObMoment(
          top: ObLogo(width: 96, onHold: widget.onLogoHold),
          gap: 26,
          topGap: 130,
          title: '${greetingFor(flow.today)},',
          accent: flow.ownerName,
          text: 'Log in, or scan a shop’s QR to pay.',
          dock: Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (bio == null)
                  ObPrimaryButton(
                    label: 'Log in with mPIN',
                    // How you log in, like Face ID's and Touch ID's (a lock read as "locked").
                    icon: PNGlyph.keypad,
                    onTap: () => _pin(context),
                  )
                else
                  ObPrimaryButton(
                    label: 'Log in with $bio',
                    icon: flow.owner == PhoneOwner.touch ? PNGlyph.fingerprint : PNGlyph.scanFace,
                    onTap: () => _biometric(context),
                  ),
                const SizedBox(height: 10),
                PNButton.secondary(
                  label: 'Scan & pay',
                  icon: PNGlyph.qrCode,
                  size: PNButtonSize.lg,
                  expand: true,
                  onPressed: () => _once(widget.onScanPay),
                ),
                if (bio != null) PNTextButton(label: 'Use mPIN instead', onTap: () => _pin(context)),
              ],
            ),
          ),
        ),
        Positioned(
          top: 8,
          right: PNSpace.edge,
          child: LanguageSwitch(flow: flow),
        ),
      ],
    );
  }
}

/// The other language, at the top right ("বাংলা" or "English").
class LanguageSwitch extends StatelessWidget {
  const LanguageSwitch({super.key, required this.flow});
  final Onboarding flow;

  @override
  Widget build(BuildContext context) {
    final label = flow.bangla ? 'English' : 'বাংলা';
    return PNPressable(
      onTap: () {
        flow.bangla = !flow.bangla;
        flow.changed();
        showPNToast(context, flow.bangla ? 'বাংলা · the app switches language' : 'English');
      },
      scale: .95,
      semanticLabel: label,
      child: PNNativeGlass(
        height: 36,
        interactive: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Center(
            widthFactor: 1,
            child: Text(label, style: PNTypography.caption1Semi.copyWith(color: context.pn.colors.textPrimary)),
          ),
        ),
      ),
    );
  }
}

/// Face ID or Touch ID, simulated for the demo: the glyph, then a check.
Future<bool?> showBiometricCheck(BuildContext context, {required bool touch}) => showGeneralDialog<bool>(
  context: context,
  barrierDismissible: false,
  barrierColor: Colors.black.withValues(alpha: .4),
  transitionDuration: PNMotion.base,
  pageBuilder: (ctx, a, _) => FadeTransition(opacity: a, child: _BiometricCheck(touch: touch)),
);

class _BiometricCheck extends StatefulWidget {
  const _BiometricCheck({required this.touch});
  final bool touch;

  @override
  State<_BiometricCheck> createState() => _BiometricCheckState();
}

class _BiometricCheckState extends State<_BiometricCheck> {
  bool _ok = false;
  final _timers = <Timer>[];

  @override
  void initState() {
    super.initState();
    _timers
      ..add(Timer(const Duration(milliseconds: 900), () => mounted ? setState(() => _ok = true) : null))
      ..add(
        Timer(const Duration(milliseconds: 1400), () {
          // Only while this check is on top (Android Back may have closed it).
          if (mounted) popIfCurrent(context, true);
        }),
      );
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final name = widget.touch ? 'Touch ID' : 'Face ID';
    return Center(
      child: Material(
        type: MaterialType.transparency,
        child: PNGlass(
          width: 170,
          radius: BorderRadius.circular(PNRadius.xl),
          color: c.menuFill,
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: PNMotion.fast,
                child: PNIcon(
                  _ok ? PNGlyph.check : (widget.touch ? PNGlyph.fingerprint : PNGlyph.scanFace),
                  key: ValueKey(_ok),
                  size: 48,
                  color: _ok ? c.accentWord : c.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Text(_ok ? 'Done' : name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Same account. New way in.": an old-app customer's "I already have an
/// account". Returns 'tour', 'skip', or null when closed.
Future<String?> showUpdateIntro(BuildContext context) => showGlassSheet<String>(
  context,
  builder: (ctx) {
    final c = ctx.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Align(alignment: Alignment.centerLeft, child: PillTag('Your existing account')),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Same account.\n'),
              TextSpan(
                text: 'New way in.',
                style: TextStyle(color: c.accentWord),
              ),
            ],
          ),
          style: PNTypography.greeting.copyWith(color: c.textPrimary, fontSize: 26, height: 1.2),
        ),
        const SizedBox(height: 8),
        Text(
          '${Brand.app} has been updated. It’s the same app and the same account, with a new, safer way to log in. '
          'Setting it up takes about a minute.',
          style: PNTypography.body.copyWith(color: c.textSecondary, height: 1.5),
        ),
        const SizedBox(height: 18),
        ObPrimaryButton(label: 'Show me how', onTap: () => Navigator.of(ctx).pop('tour')),
        PNTextButton(label: 'Skip, I’ll go straight in', onTap: () => Navigator.of(ctx).pop('skip')),
      ],
    );
  },
);

/// A small green pill ("Your existing account").
class PillTag extends StatelessWidget {
  const PillTag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final g = context.pn.colors.accentWord;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: g.withValues(alpha: .14),
        border: Border.all(color: g.withValues(alpha: .45)),
      ),
      child: Text(text, style: PNTypography.caption2Medium.copyWith(color: g)),
    );
  }
}

/// "Demo · Who is this phone's owner?": the case to try, Home at one of its
/// stages, or restarting onboarding. Returns the owner, a [DemoHome], or
/// 'restart'.
Future<Object?> showDemoSheet(BuildContext context, {required PhoneOwner current}) => showGlassSheet<Object>(
  context,
  builder: (ctx) {
    final c = ctx.pn.colors;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: sheetMaxHeight(ctx)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('Demo', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0x80F5A524)),
                  ),
                  child: Text(
                    'Demo only',
                    style: PNTypography.caption3Semi.copyWith(color: const Color(0xFFF5C26B), fontSize: 10),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Who is this phone’s owner? Then replay from the Welcome screen.',
              style: PNTypography.caption1.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 12),
            ChoiceList<PhoneOwner>(
              items: [for (final o in PhoneOwner.values) (value: o, title: o.label, line: o.line, tag: null)],
              current: current,
              onPick: (o) => Navigator.of(ctx).pop(o),
            ),
            const ObLabel('Show Home as'),
            ChoiceList<DemoHome>(
              items: [for (final h in DemoHome.values) (value: h, title: h.label, line: null, tag: null)],
              onPick: (h) => Navigator.of(ctx).pop(h),
            ),
            // The demo switches (Home registers them while it's up).
            const DemoExamples(),
            const SizedBox(height: 8),
            PNTextButton(label: 'Restart onboarding instead', onTap: () => Navigator.of(ctx).pop('restart')),
          ],
        ),
      ),
    );
  },
);
