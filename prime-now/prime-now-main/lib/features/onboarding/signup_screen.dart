import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../bills/otp_sheet.dart';
import '../transfer/flow_ui.dart';
import 'onboarding_data.dart';
import 'onboarding_ui.dart';

/// "Create your login": what to call them, the mobile number (with a code),
/// a username, a 6-digit mPIN twice, and Face ID. Each answer pins as its
/// own card; tapping one reopens that question (no Back: the pinned cards
/// are the way back). ✕ leaves, after a confirm.
class SignupView extends StatefulWidget {
  const SignupView({super.key, required this.flow});
  final Onboarding flow;

  @override
  State<SignupView> createState() => _SignupViewState();
}

class _SignupViewState extends State<SignupView> {
  Onboarding get _f => widget.flow;
  final _field = GlobalKey<ObFieldState>();

  /// Setting the mPIN, twice.
  final _mpin = MpinSetter();

  void _goTo(SignStep s) {
    setState(() {
      if (s == SignStep.pin) _mpin.restart();
    });
    _f.signStep = s;
    _f.changed();
  }

  void _next() => _goTo(SignStep.values[_f.signStep.index + 1]);

  /// ✕: nothing typed is kept; back to Welcome.
  Future<void> _leave() async {
    final yes = await showPNAlert(
      context,
      title: 'Leave sign-up?',
      message: 'What you’ve entered won’t be saved.',
      confirmLabel: 'Leave',
      destructive: true,
    );
    if (yes != true || !mounted) return;
    _mpin.restart();
    _f.restart();
  }

  Future<void> _sendCode(String digits) async {
    _f.phone = digits;
    final ok = await showOtpSheet(context, to: showMobile(digits));
    if (ok == true && mounted) _next();
  }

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
        _f.signStep = SignStep.pinAgain;
        _f.changed();
      case MpinOutcome.matched:
        _f.pin = _mpin.pin;
        _next();
      case MpinOutcome.startOver:
        _f.signStep = SignStep.pin;
        _f.changed();
      case MpinOutcome.tooEasy || MpinOutcome.mismatch:
    }
    setState(() {});
  }

  void _differentPin() => _goTo(SignStep.pin);

  void _faceId(bool yes) {
    _f.faceId = yes;
    _f.go(ObScreen.hello);
  }

  @override
  Widget build(BuildContext context) {
    final step = _f.signStep;
    final k = step.index;
    final pins = <Widget>[
      if (k > 0)
        PinnedCard(
          key: const ValueKey('p-name'),
          label: 'Name',
          leading: pinGlyph(PNGlyph.user),
          value: _f.callName,
          onEdit: () => _goTo(SignStep.name),
        ),
      if (k > 1)
        PinnedCard(
          key: const ValueKey('p-phone'),
          label: 'Mobile number',
          leading: pinGlyph(PNGlyph.phone),
          value: showMobile(_f.phone),
          confirmed: 'Verified',
          onEdit: () => _goTo(SignStep.phone),
        ),
      if (k > 2)
        PinnedCard(
          key: const ValueKey('p-user'),
          label: 'Username',
          leading: pinGlyph(PNGlyph.atSign),
          value: _f.username,
          onEdit: () => _goTo(SignStep.username),
        ),
      if (k > 4)
        PinnedCard(
          key: const ValueKey('p-pin'),
          label: 'mPIN',
          leading: pinGlyph(PNGlyph.lock),
          value: '••••••',
          onEdit: () => _goTo(SignStep.pin),
        ),
    ];
    final first = firstName(_f.callName.isEmpty ? 'there' : _f.callName);
    final (title, sub) = switch (step) {
      SignStep.name => (
        'What should we call you?',
        'This is how we’ll greet you. Your legal name comes from your NID later.',
      ),
      SignStep.phone => (
        'Nice to meet you, $first. What’s your mobile number?',
        'We’ll text a code to check it’s yours.',
      ),
      SignStep.username => ('Pick a username', 'You’ll log in with it. 8 to 20 letters or numbers.'),
      SignStep.pin => (
        'Set a 6-digit mPIN',
        'You’ll use it to log in and to confirm payments. Avoid 123456 or your birthday.',
      ),
      SignStep.pinAgain => ('Enter it once more', 'Just to be sure you’ll remember it.'),
      SignStep.faceId => (
        'Log in with Face ID?',
        'Faster than your mPIN, and only your face opens it. You can change this in Settings.',
      ),
    };
    final suggestions = usernameSuggestions(_f.callName);
    return Column(
      children: [
        FlowHeader(title: 'Create your', accent: ' login', onClose: _leave),
        Expanded(
          child: ObConversation(
            stepKey: step,
            dock: switch (step) {
              SignStep.name => ObField(
                key: const ValueKey('name-field'),
                hint: 'Your name',
                initial: _f.callName,
                capitalization: TextCapitalization.words,
                valid: (v) => v.trim().length > 1,
                onSubmit: (v) {
                  _f.callName = v;
                  _next();
                },
              ),
              SignStep.phone => ObField(
                key: const ValueKey('phone-field'),
                hint: '01XXX XXXXXX',
                initial: _f.phone,
                button: 'Send code',
                keyboard: TextInputType.phone,
                formatters: const [DigitsFormatter(11)],
                valid: validMobile,
                onSubmit: _sendCode,
              ),
              SignStep.username => ObField(
                key: _field,
                hint: 'Or type your own username',
                initial: _f.username,
                formatters: [
                  FilteringTextInputFormatter.allow(RegExp('[a-zA-Z0-9.]')),
                  LengthLimitingTextInputFormatter(20),
                ],
                valid: validUsername,
                note: (v) => v.isNotEmpty && !validUsername(v) ? '8–20 letters or numbers' : null,
                onSubmit: (v) {
                  _f.username = v;
                  _next();
                },
              ),
              SignStep.pin || SignStep.pinAgain => _pinPanel(context),
              SignStep.faceId => ObDock(
                primary: 'Use Face ID',
                onPrimary: () => _faceId(true),
                secondary: 'Not now',
                onSecondary: () => _faceId(false),
              ),
            },
            children: [
              ...pinsThen(pins),
              FlowQuestion(key: ValueKey(('q', step)), title: title, subtitle: sub),
              if (step == SignStep.username && suggestions.isNotEmpty) ...[
                const ObLabel('Suggestions · tap one'),
                SpringIn(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in suggestions)
                        FlowChip(label: s, onTap: () => _field.currentState?.fill(s)),
                    ],
                  ),
                ),
              ],
              if (step == SignStep.faceId) ...[
                const SizedBox(height: 16),
                const InfoLines([
                  (PNGlyph.scanFace, 'Opens the app in a glance'),
                  (PNGlyph.lock, 'Your mPIN still works as a backup'),
                ]),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _pinPanel(BuildContext context) => MpinPad(
    key: ValueKey(('pin', _f.signStep)),
    length: _mpin.entry.length,
    message: _mpin.message,
    bad: _mpin.bad,
    shakes: _mpin.shakes,
    onKey: _key,
    below: _f.signStep == SignStep.pinAgain
        ? PNTextButton(label: 'Set a different mPIN', onTap: _differentPin)
        : null,
  );
}
