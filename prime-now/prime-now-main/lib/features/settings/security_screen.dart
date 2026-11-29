import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import '../../design_system/design_system.dart';
import '../bills/otp_sheet.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../onboarding/onboarding_data.dart' show MpinOutcome, MpinSetter, validUsername;
import '../onboarding/onboarding_ui.dart';
import '../transfer/flow_ui.dart';
import 'settings_data.dart';
import 'settings_screen.dart' show SettingsGroup, SettingsInnerPage, SettingsRow;
import '../../brand/brand_config.dart';

/// Settings → Login and Security: Change mPIN and Reset username (each one
/// stacking conversation: who you are, the new credential, a code), and Face
/// ID / Touch ID instead of the mPIN (the mPIN, then the phone's own check).

/// What the phone's own Face ID / Touch ID check came back with.
enum BioOutcome { ok, failed, notEnrolled, permission, cancelled }

/// The phone's own check, through local_auth. Tests give their own.
typedef BioCheck = Future<BioOutcome> Function(Biometric b);

Future<BioOutcome> osBiometricCheck(Biometric b) async {
  try {
    final ok = await LocalAuthentication().authenticate(
      localizedReason: 'Turn on ${b.label} to log in',
      biometricOnly: true,
    );
    return ok ? BioOutcome.ok : BioOutcome.failed;
  } on LocalAuthException catch (e) {
    return switch (e.code) {
      LocalAuthExceptionCode.noBiometricsEnrolled || LocalAuthExceptionCode.noCredentialsSet => BioOutcome.notEnrolled,
      // iOS reports Face ID turned off for the app as unavailable.
      LocalAuthExceptionCode.noBiometricHardware ||
      LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable => BioOutcome.permission,
      LocalAuthExceptionCode.userCanceled ||
      LocalAuthExceptionCode.systemCanceled ||
      LocalAuthExceptionCode.userRequestedFallback => BioOutcome.cancelled,
      _ => BioOutcome.failed,
    };
  } on Exception {
    return BioOutcome.failed;
  }
}

/// The demo's mock: this mPIN is never the right one.
const wrongMpin = '000000';

PNGlyph bioGlyph(Biometric b) => b == Biometric.face ? PNGlyph.scanFace : PNGlyph.fingerprint;

/// "Login and Security": the mPIN and username you log in with, and Face ID /
/// Touch ID instead of the mPIN (both rows always; one the phone doesn't
/// have is dimmed). Press and hold the title for the demo.
class SecurityPage extends StatelessWidget {
  const SecurityPage({super.key, required this.settings, this.bioCheck = osBiometricCheck});
  final SettingsState settings;
  final BioCheck bioCheck;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (context, _) => SettingsInnerPage(
      title: 'Login and',
      accent: ' Security',
      onTitleHold: () => showSecurityDemo(context, settings),
      children: [
        SettingsGroup(
          label: 'Log in with',
          rows: [
            SettingsRow(
              glyph: PNGlyph.key,
              title: 'Change mPIN',
              line: 'The 6-digit PIN you log in with',
              onTap: () => openCredentialFlow(context, settings, CredentialKind.mpin),
            ),
            SettingsRow(
              glyph: PNGlyph.atSign,
              title: 'Reset username',
              line: 'You log in as ${settings.username}',
              onTap: () => openCredentialFlow(context, settings, CredentialKind.username),
            ),
          ],
        ),
        SettingsGroup(
          label: 'Instead of your mPIN',
          rows: [
            for (final b in Biometric.values)
              SettingsRow(
                glyph: bioGlyph(b),
                title: b.label,
                line: !settings.hardware.has(b)
                    ? 'Not available on this phone'
                    : settings.isOn(b)
                    ? 'On · log in without your mPIN'
                    : 'Off',
                disabled: !settings.hardware.has(b),
                switchValue: settings.isOn(b),
                onSwitch: (_) => toggleBiometric(context, settings, b, bioCheck: bioCheck),
              ),
          ],
        ),
      ],
    ),
  );
}

// ── Face ID / Touch ID ──

/// The switch doesn't flip on its own: the mPIN first, then (turning on) the
/// phone's own check. Errors say what to do.
Future<void> toggleBiometric(
  BuildContext context,
  SettingsState settings,
  Biometric b, {
  BioCheck bioCheck = osBiometricCheck,
}) async {
  // One change at a time: a tap while the phone's check is up does nothing.
  if (_toggling[settings] == true) return;
  _toggling[settings] = true;
  bool again;
  try {
    again = await _toggle(context, settings, b, bioCheck);
  } finally {
    _toggling[settings] = false;
  }
  if (again && context.mounted) await toggleBiometric(context, settings, b, bioCheck: bioCheck);
}

/// A change in progress, per settings.
final _toggling = Expando<bool>();

/// One attempt. True: "Try again" was tapped.
Future<bool> _toggle(BuildContext context, SettingsState settings, Biometric b, BioCheck bioCheck) async {
  final turningOn = !settings.isOn(b);
  final ok = await showMpinCheck(context, line: 'To turn ${turningOn ? 'on' : 'off'} ${b.label}', glyph: bioGlyph(b));
  if (ok != true || !context.mounted) return false;
  if (!turningOn) {
    settings.setOn(b, false);
    showPNToast(context, '${b.label} is off');
    return false;
  }
  final outcome = settings.notEnrolled
      ? BioOutcome.notEnrolled
      : settings.permissionOff
      ? BioOutcome.permission
      : settings.failRecognise
      ? BioOutcome.failed
      : await bioCheck(b);
  // Each demo failure shows once, then switches itself off.
  settings.setDemo(recognise: false, enrolled: false, permission: false);
  if (!context.mounted) return false;
  switch (outcome) {
    case BioOutcome.ok:
      HapticFeedback.mediumImpact();
      settings.setOn(b, true);
      showPNToast(context, '${b.label} is on');
    case BioOutcome.cancelled:
      break;
    case BioOutcome.failed:
      final again = await showPNAlert(
        context,
        icon: PNGlyph.alertCircle,
        title: '${b.label} setup didn’t work',
        message: b == Biometric.face
            ? 'Your face wasn’t recognised. Try again in good light.'
            : 'Your fingerprint wasn’t recognised. Try again.',
        confirmLabel: 'Try again',
        cancelLabel: 'Not now',
        stacked: true,
      );
      return again == true;
    case BioOutcome.notEnrolled || BioOutcome.permission:
      final enrol = outcome == BioOutcome.notEnrolled;
      final open = await showPNAlert(
        context,
        icon: PNGlyph.alertCircle,
        iconColor: flowAmber,
        title: enrol ? 'Set up ${b.label} on your phone first' : 'Allow ${Brand.app} to use ${b.label}',
        message: enrol
            ? 'Then come back and turn it on here.'
            : 'It’s turned off for ${Brand.app} in your phone’s Settings.',
        confirmLabel: 'Open phone Settings',
        cancelLabel: 'Not now',
        stacked: true,
      );
      if (open == true && context.mounted) showPNToast(context, 'Opens ${Brand.app} in the phone’s Settings');
  }
  return false;
}

/// "Enter your mPIN" in a sheet, with onboarding's pad. True once it's right
/// (mock: any six digits but [wrongMpin]). The same sheet everywhere; what
/// it's for shows at a glance as [glyph] on a solid [color] disc (log in:
/// lilac; Scan & pay: green) and in words as [line] ("To log in").
Future<bool?> showMpinCheck(
  BuildContext context, {
  required String line,
  required PNGlyph glyph,
  Color color = PNPalette.lilac,
  // Family passes its darker backdrop; everyone else keeps the default.
  double scrimAlpha = .38,
}) => showGlassSheet<bool>(
  context,
  scrimAlpha: scrimAlpha,
  builder: (_) => _MpinCheck(line: line, glyph: glyph, color: color),
);

class _MpinCheck extends StatefulWidget {
  const _MpinCheck({required this.line, required this.glyph, required this.color});
  final String line;
  final PNGlyph glyph;
  final Color color;

  @override
  State<_MpinCheck> createState() => _MpinCheckState();
}

class _MpinCheckState extends State<_MpinCheck> {
  String _entry = '';
  String? _error;
  int _shakes = 0;

  void _key(String k) {
    HapticFeedback.selectionClick();
    setState(() {
      _error = null;
      if (k == '⌫') {
        if (_entry.isNotEmpty) _entry = _entry.substring(0, _entry.length - 1);
      } else if (_entry.length < 6) {
        _entry += k;
      }
    });
    if (_entry.length == 6) {
      Future<void>.delayed(const Duration(milliseconds: 180), () {
        if (!mounted || _entry.length != 6) return;
        if (_entry == wrongMpin) {
          HapticFeedback.heavyImpact();
          setState(() {
            _entry = '';
            _error = 'That’s not your mPIN. Try again.';
            _shakes++;
          });
          return;
        }
        // Once, and only while this sheet is on top: extra keys or a dismiss
        // during the pause must not close the screen behind it.
        popIfCurrent(context, true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // What this mPIN is for, before reading: a solid disc, ink glyph.
        ExcludeSemantics(
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color),
            child: Center(child: PNIcon(widget.glyph, size: 22, color: PNPalette.ink, stroke: 2.2)),
          ),
        ),
        const SizedBox(height: 12),
        Text('Enter your mPIN', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 4),
        Text(widget.line, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        const SizedBox(height: 14),
        MpinPad(
          bare: true,
          length: _entry.length,
          message: _error ?? '${_entry.length} of 6 digits',
          bad: _error != null,
          shakes: _shakes,
          onKey: _key,
          below: PNTextButton(label: 'Forgot mPIN?', onTap: () => showPNToast(context, 'Coming soon')),
        ),
      ],
    );
  }
}

// ── Change mPIN / Reset username ──

enum CredentialKind { mpin, username }

/// One stacking conversation (✕ only): the intro, who you are, the new
/// mPIN or username, the code, then done.
Future<void> openCredentialFlow(BuildContext context, SettingsState settings, CredentialKind kind) =>
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => ObPage(
          child: CredentialFlow(settings: settings, kind: kind),
        ),
      ),
    );

/// The identity questions, from the bank's record.
enum IdQuestion { nominee, dob, account, card }

enum _Step { intro, nominee, dob, account, card, checking, current, newPin, confirmPin, username, code }

/// "Sumaiya Akter": letters, spaces, . ' - only.
class NameFormatter extends TextInputFormatter {
  const NameFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var t = newValue.text.replaceAll(RegExp(r"[^A-Za-z .'\-]"), '').replaceAll(RegExp(r'\s{2,}'), ' ');
    if (t.length > 40) t = t.substring(0, 40);
    return TextEditingValue(
      text: t,
      selection: TextSelection.collapsed(offset: t.length),
    );
  }
}

/// "MM / YY" as it's typed.
class ExpiryFormatter extends TextInputFormatter {
  const ExpiryFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = newValue.text.replaceAll(RegExp(r'\D'), '');
    // Deleting the " / " deletes the digit before it.
    if (oldValue.text.endsWith(' / ') && newValue.text.length < oldValue.text.length) d = d.substring(0, 1);
    if (d.length > 4) d = d.substring(0, 4);
    final out = d.length > 2 ? '${d.substring(0, 2)} / ${d.substring(2)}' : d;
    return TextEditingValue(
      text: out,
      selection: TextSelection.collapsed(offset: out.length),
    );
  }
}

/// A first and last name.
bool validFullName(String v) => v.trim().split(' ').where((w) => w.isNotEmpty).length >= 2;

/// "15 03 2001": a real date, and 18 or older on [today].
bool validDobOn(String v, DateTime today) {
  final m = RegExp(r'^(\d{2}) (\d{2}) (\d{4})$').firstMatch(v);
  if (m == null) return false;
  final d = int.parse(m[1]!), mo = int.parse(m[2]!), y = int.parse(m[3]!);
  final t = DateTime(y, mo, d);
  if (t.day != d || t.month != mo || y <= 1900) return false;
  return !DateTime(y + 18, mo, d).isAfter(today);
}

/// "03 / 28" with a month from 01 to 12.
bool validExpiry(String v) {
  final m = RegExp(r'^(\d{2}) / (\d{2})$').firstMatch(v);
  if (m == null) return false;
  final mo = int.parse(m[1]!);
  return mo >= 1 && mo <= 12;
}

/// 8 to 20 characters.
bool usernameLength(String v) => v.length >= 8 && v.length <= 20;

/// Letters, numbers and dots only: sign-up's rule ([validUsername]), so a
/// username is the same thing wherever it's made.
bool usernameChars(String v) => RegExp(r'^[A-Za-z0-9.]*$').hasMatch(v);

class CredentialFlow extends StatefulWidget {
  const CredentialFlow({super.key, required this.settings, required this.kind, this.clock});
  final SettingsState settings;
  final CredentialKind kind;

  /// "Today" for the 18+ check; tests fix it.
  final DateTime Function()? clock;

  @override
  State<CredentialFlow> createState() => _CredentialFlowState();
}

class _CredentialFlowState extends State<CredentialFlow> {
  SettingsState get _s => widget.settings;
  bool get _mpin => widget.kind == CredentialKind.mpin;

  bool _started = false;
  final Map<IdQuestion, String> _answers = {};

  /// A pin being changed: its old answer fills the field.
  final Map<IdQuestion, String> _redo = {};
  bool _idOk = false;
  bool _currentOk = false;

  /// The new mPIN, set twice, exactly as at sign-up.
  final _setter = MpinSetter();
  bool _newDone = false;

  /// Typing the current mPIN, and the one that was checked.
  String _current = '';
  String _checkedPin = '';
  String? _currentError;
  int _currentShakes = 0;

  String? _username;
  String _typed = '';
  Timer? _checkTimer;

  // The card question is the bank's choice: it's fixed once the flow starts.
  late final CardQuestion _card = _s.cardQuestion;

  List<IdQuestion> get _questions => [
    IdQuestion.nominee,
    IdQuestion.dob,
    IdQuestion.account,
    if (_card != CardQuestion.none) IdQuestion.card,
  ];

  _Step get _step {
    if (!_started) return _Step.intro;
    for (final q in _questions) {
      if (_answers[q] == null) return _Step.values.byName(q.name);
    }
    if (!_idOk) return _Step.checking;
    if (_mpin) {
      if (!_currentOk) return _Step.current;
      if (!_newDone) return _setter.confirming ? _Step.confirmPin : _Step.newPin;
    } else if (_username == null) {
      return _Step.username;
    }
    return _Step.code;
  }

  @override
  void dispose() {
    _checkTimer?.cancel();
    super.dispose();
  }

  void _go(VoidCallback change) {
    setState(change);
    final step = _step;
    if (step == _Step.checking) _check();
    if (step == _Step.code) WidgetsBinding.instance.addPostFrameCallback((_) => _code());
  }

  /// "Checking your answers…", then one locked Identity pin, or the alert.
  void _check() {
    _checkTimer?.cancel();
    _checkTimer = Timer(const Duration(milliseconds: 900), () async {
      if (!mounted) return;
      if (_s.failIdentity) {
        _s.setDemo(identity: false);
        HapticFeedback.heavyImpact();
        // The alert first, over the spinner: the answers clear (and the
        // first question's field, with its keyboard, comes back) only after.
        final retry = await showPNAlert(
          context,
          icon: PNGlyph.alertCircle,
          title: 'We couldn’t confirm it’s you',
          message: 'Some answers didn’t match our records. Check them and try again.',
          confirmLabel: 'Try again',
          cancelLabel: 'Contact support',
          stacked: true,
        );
        if (!mounted) return;
        setState(() {
          _answers.clear();
          _redo.clear();
        });
        if (retry == false) showPNToast(context, 'Opens Contact support');
        return;
      }
      _go(() => _idOk = true);
    });
  }

  Future<void> _code() async {
    if (!mounted || _step != _Step.code) return;
    final ok = await showOtpSheet(context, to: _s.profile.maskedPhone);
    if (ok != true || !mounted) return;
    if (!_mpin) _s.setUsername(_username!);
    // Mock: the backend logs out every other phone; this one stays in.
    final on = [
      for (final b in _s.available)
        if (_s.isOn(b)) b.label,
    ];
    final stays = on.isEmpty ? '' : ' ${on.join(' and ')} stays on.';
    Navigator.of(context).pushReplacement(
      CupertinoPageRoute<void>(
        builder: (ctx) => ObPage(
          child: ObMoment(
            top: const ObCheck(),
            title: _mpin ? 'mPIN' : 'Username',
            accent: 'updated',
            text: _mpin
                ? 'Use your new mPIN next time you log in.$stays'
                : 'Next time, log in as ${_s.username}.$stays',
            extra: const InfoLines([
              (PNGlyph.shield, 'You stay logged in on this phone. Any other phone is logged out.'),
            ]),
            button: 'Done',
            onButton: () => Navigator.of(ctx).pop(),
          ),
        ),
      ),
    );
  }

  void _editAnswer(IdQuestion q) => setState(() {
    _redo[q] = _answers.remove(q)!;
  });

  // ── The current mPIN ──

  void _currentKey(String k) {
    HapticFeedback.selectionClick();
    setState(() {
      _currentError = null;
      if (k == '⌫') {
        if (_current.isNotEmpty) _current = _current.substring(0, _current.length - 1);
      } else if (_current.length < 6) {
        _current += k;
      }
    });
    if (_current.length == 6) Future<void>.delayed(const Duration(milliseconds: 200), _currentEntered);
  }

  void _currentEntered() {
    if (!mounted || _current.length != 6) return;
    if (_current == wrongMpin) {
      HapticFeedback.heavyImpact();
      setState(() {
        _current = '';
        _currentError = 'That’s not your current mPIN.';
        _currentShakes++;
      });
      return;
    }
    _go(() {
      _checkedPin = _current;
      _current = '';
      _currentOk = true;
    });
  }

  // ── The new mPIN (onboarding's MpinSetter) ──

  void _newKey(String k) {
    HapticFeedback.selectionClick();
    final six = _setter.key(k);
    setState(() {});
    if (six) Future<void>.delayed(const Duration(milliseconds: 200), _newEntered);
  }

  void _newEntered() {
    if (!mounted || _setter.entry.length != 6) return;
    // A new mPIN, not the current one again.
    if (!_setter.confirming && _setter.entry == _checkedPin) {
      HapticFeedback.heavyImpact();
      setState(() {
        _setter
          ..entry = ''
          ..message = 'That’s your current mPIN. Choose a new one.'
          ..bad = true
          ..shakes += 1;
      });
      return;
    }
    final out = _setter.submit();
    if (out != MpinOutcome.confirm && out != MpinOutcome.matched) HapticFeedback.heavyImpact();
    if (out == MpinOutcome.matched) {
      _go(() => _newDone = true);
    } else {
      setState(() {});
    }
  }

  void _differentPin() => setState(_setter.restart);

  /// ✕: straight out from the intro; once started, it asks (as onboarding's
  /// flows do), since nothing entered is kept.
  Future<void> _close() async {
    if (_started) {
      final leave = await showPNAlert(
        context,
        title: _mpin ? 'Stop changing your mPIN?' : 'Stop resetting your username?',
        message: 'What you’ve entered won’t be saved. Your current one stays.',
        cancelLabel: 'Keep going',
        confirmLabel: 'Leave',
        destructive: true,
      );
      if (leave != true || !mounted) return;
    }
    if (mounted) Navigator.of(context).maybePop();
  }

  void _editNewPin() => setState(() {
    _setter.restart();
    _newDone = false;
  });

  // ── Building ──

  static const _labels = {
    IdQuestion.nominee: 'Nominee',
    IdQuestion.dob: 'Date of birth',
    IdQuestion.account: 'Account number',
  };

  static const _glyphs = {
    IdQuestion.nominee: PNGlyph.user,
    IdQuestion.dob: PNGlyph.calendarBlank,
    IdQuestion.account: PNGlyph.bank,
    IdQuestion.card: PNGlyph.card,
  };

  String _label(IdQuestion q) => _labels[q] ?? (_card == CardQuestion.pin ? 'Card PIN' : 'Card expiry');

  List<Widget> _pins() {
    final step = _step;
    // Pins rise in like onboarding's: no violet landing.
    Widget land(Object key, Widget pin) => KeyedSubtree(key: ValueKey(key), child: pin);
    return pinsThen([
      if (_idOk)
        land(
          'identity',
          PinnedCard(
            label: 'Identity',
            leading: pinGlyph(PNGlyph.shield),
            value: 'Confirmed',
            confirmed: '${_questions.length} answers matched our records',
            onEdit: null,
            locked: true,
          ),
        )
      else
        for (final q in _questions)
          if (_answers[q] != null && step.name != q.name)
            land(
              q,
              PinnedCard(
                label: _label(q),
                leading: pinGlyph(_glyphs[q]!),
                value: q == IdQuestion.card && _card == CardQuestion.pin ? '••••' : _answers[q]!,
                onEdit: () => _editAnswer(q),
              ),
            ),
      if (_currentOk && step != _Step.current)
        land(
          'current',
          PinnedCard(
            label: 'Current mPIN',
            leading: pinGlyph(PNGlyph.lock),
            value: '••••••',
            confirmed: 'Checked',
            onEdit: null,
            locked: true,
          ),
        ),
      if (_newDone && step != _Step.newPin && step != _Step.confirmPin)
        land(
          'new',
          PinnedCard(label: 'New mPIN', leading: pinGlyph(PNGlyph.lock), value: '••••••', onEdit: _editNewPin),
        ),
      if (_username != null && step != _Step.username)
        land(
          'username',
          PinnedCard(
            label: 'New username',
            leading: pinGlyph(PNGlyph.atSign),
            value: _username!,
            onEdit: () => setState(() {
              _typed = _username!;
              _username = null;
            }),
          ),
        ),
    ]);
  }

  (String, String?) get _question => switch (_step) {
    _Step.nominee => ('What’s your nominee’s full name?', 'As written on their NID.'),
    _Step.dob => ('Your date of birth?', 'As on your NID.'),
    _Step.account => ('Your account number?', 'Your 13-digit ${Brand.bank} account number.'),
    _Step.card when _card == CardQuestion.pin => ('Your debit card’s PIN?', 'The 4 digits you use at ATMs and shops.'),
    _Step.card => ('Your debit card’s expiry date?', 'As printed on the front of the card.'),
    _Step.checking => ('Checking your answers…', null),
    _Step.current => ('Enter your current mPIN', 'The 6-digit mPIN you log in with now.'),
    _Step.newPin => (
      'Set a 6-digit mPIN',
      'You’ll use it to log in and to confirm payments. Avoid 123456 or your birthday.',
    ),
    _Step.confirmPin => ('Enter it once more', 'Just to be sure you’ll remember it.'),
    _Step.username => ('Choose a new username', 'You’ll use it every time you log in.'),
    _Step.code => ('Enter the code we text you', 'Sent by SMS to ${_s.profile.maskedPhone}.'),
    _Step.intro => ('', null),
  };

  Widget _intro() {
    final c = context.pn.colors;
    final n = _questions.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SpringIn(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: _mpin ? 'New mPIN in ' : 'New username in '),
                TextSpan(
                  text: 'three steps',
                  style: TextStyle(color: c.accentWord),
                ),
              ],
            ),
            style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24, height: 1.2),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Your mPIN and username are how you log in, so we check it’s really you first.',
          style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 18),
        ReadyCards([
          (
            glyph: PNGlyph.shield,
            color: const Color(0xFF9ED8FF),
            title: 'Answer $n questions',
            line: 'About you and your account, from your ${Brand.bank} record',
          ),
          _mpin
              ? (
                  glyph: PNGlyph.key,
                  color: const Color(0xFFB9A7FF),
                  title: 'Choose your new mPIN',
                  line: 'After you enter the current one',
                )
              : (
                  glyph: PNGlyph.atSign,
                  color: const Color(0xFFB9A7FF),
                  title: 'Choose your new username',
                  line: '8 to 20 characters',
                ),
          (
            glyph: PNGlyph.lock,
            color: const Color(0xFF9EE6C4),
            title: 'Enter the code we text you',
            line: 'Sent to ${_s.profile.maskedPhone}',
          ),
        ]),
      ],
    );
  }

  /// The username's two rules: grey until typed, then green or red.
  Widget _rules() {
    final c = context.pn.colors;
    Widget rule(String text, bool ok) {
      final tone = _typed.isEmpty
          ? c.textSecondary
          : ok
          ? c.accentWord
          : c.danger;
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Semantics(
          label:
              '$text, ${_typed.isEmpty
                  ? 'not typed yet'
                  : ok
                  ? 'met'
                  : 'not met'}',
          excludeSemantics: true,
          child: Row(
            children: [
              PNIcon(ok || _typed.isEmpty ? PNGlyph.check : PNGlyph.close, size: 16, color: tone),
              const SizedBox(width: 10),
              Expanded(
                child: Text(text, style: PNTypography.body.copyWith(color: tone, fontSize: 13.5)),
              ),
            ],
          ),
        ),
      );
    }

    return SpringIn(
      child: Column(
        children: [
          rule('8 to 20 characters', usernameLength(_typed)),
          rule('Letters, numbers and dots only', usernameChars(_typed)),
        ],
      ),
    );
  }

  Widget? _dock() {
    final step = _step;
    switch (step) {
      case _Step.intro:
        return ObDock(primary: 'Start', onPrimary: () => _go(() => _started = true));
      case _Step.nominee || _Step.dob || _Step.account || _Step.card:
        final q = IdQuestion.values.byName(step.name);
        final today = (widget.clock ?? DateTime.now)();
        final pin = q == IdQuestion.card && _card == CardQuestion.pin;
        return ObField(
          key: ValueKey(('q', q, _redo[q])),
          hint: switch (q) {
            IdQuestion.nominee => 'As on their NID',
            IdQuestion.dob => 'DD MM YYYY',
            IdQuestion.account => '13 digits',
            IdQuestion.card => pin ? '4 digits' : 'MM / YY',
          },
          initial: _redo[q] ?? '',
          keyboard: q == IdQuestion.nominee ? TextInputType.name : TextInputType.number,
          capitalization: q == IdQuestion.nominee ? TextCapitalization.words : TextCapitalization.none,
          obscure: pin,
          formatters: switch (q) {
            IdQuestion.nominee => const [NameFormatter()],
            IdQuestion.dob => const [DobFormatter()],
            IdQuestion.account => const [DigitsFormatter(13)],
            IdQuestion.card => pin ? const [DigitsFormatter(4)] : const [ExpiryFormatter()],
          },
          valid: switch (q) {
            IdQuestion.nominee => validFullName,
            IdQuestion.dob => (v) => validDobOn(v, today),
            IdQuestion.account => (v) => v.length == 13,
            IdQuestion.card => pin ? (v) => v.length == 4 : validExpiry,
          },
          note: switch (q) {
            IdQuestion.nominee => (v) => v.trim().isNotEmpty && !validFullName(v) ? 'Their first and last name' : null,
            IdQuestion.dob => (v) => v.length == 10 && !validDobOn(v, today) ? 'Check the date' : null,
            IdQuestion.card when !pin => (v) => v.length == 7 && !validExpiry(v) ? 'The month is 01 to 12' : null,
            _ => null,
          },
          onSubmit: (v) => _go(() {
            _answers[q] = v;
            _redo.remove(q);
          }),
        );
      case _Step.checking:
        return null;
      case _Step.current:
        return MpinPad(
          key: const ValueKey('current'),
          length: _current.length,
          message: _currentError ?? '${_current.length} of 6 digits',
          bad: _currentError != null,
          shakes: _currentShakes,
          onKey: _currentKey,
        );
      case _Step.newPin || _Step.confirmPin:
        return MpinPad(
          key: ValueKey(('pin', step)),
          length: _setter.entry.length,
          message: _setter.message ?? '${_setter.entry.length} of 6 digits',
          bad: _setter.bad,
          shakes: _setter.shakes,
          onKey: _newKey,
          below: step == _Step.confirmPin ? PNTextButton(label: 'Set a different mPIN', onTap: _differentPin) : null,
        );
      case _Step.username:
        final now = _s.username;
        return ObField(
          key: const ValueKey('username'),
          hint: 'e.g. mariah.khatun',
          initial: _typed,
          formatters: [LengthLimitingTextInputFormatter(30)],
          onChanged: (v) => setState(() => _typed = v),
          valid: (v) => validUsername(v) && v != now,
          note: (v) => v == now ? 'That’s your username now. Choose a new one.' : null,
          onSubmit: (v) => _go(() => _username = v),
        );
      case _Step.code:
        return ObDock(primary: 'Enter the code', onPrimary: _code);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final step = _step;
    final (title, sub) = _question;
    return Column(
      children: [
        FlowHeader(title: _mpin ? 'Change' : 'Reset', accent: _mpin ? ' mPIN' : ' Username', onClose: _close),
        Expanded(
          child: ObConversation(
            stepKey: step,
            dock: _dock(),
            children: step == _Step.intro
                ? [const SizedBox(height: 8), _intro()]
                : [
                    ..._pins(),
                    FlowQuestion(key: ValueKey(('q', step)), title: title, subtitle: sub),
                    if (step == _Step.checking)
                      Padding(
                        padding: const EdgeInsets.only(top: 40),
                        child: Center(
                          child: Semantics(
                            label: 'Checking your answers',
                            child: SizedBox.square(
                              dimension: 34,
                              child: CircularProgressIndicator(strokeWidth: 3, color: c.accentWord),
                            ),
                          ),
                        ),
                      ),
                    if (step == _Step.username) ...[const SizedBox(height: 16), _rules()],
                  ],
          ),
        ),
      ],
    );
  }
}

// ── Demo ──

/// Press and hold "Login and Security": what this phone has, the card
/// question, and the next attempt that fails.
Future<void> showSecurityDemo(BuildContext context, SettingsState s) => showGlassSheet<void>(
  context,
  tall: true,
  builder: (ctx) => ListenableBuilder(
    listenable: s,
    builder: (ctx, _) {
      final c = ctx.pn.colors;
      Widget toggle(String label, String line, bool value, ValueChanged<bool> on) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                  Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            CupertinoSwitch(value: value, activeTrackColor: c.accentWord, onChanged: on),
          ],
        ),
      );
      return ListView(
        padding: EdgeInsets.zero,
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
          const ObLabel('This phone has'),
          ChoiceList<PhoneBiometrics>(
            items: [for (final h in PhoneBiometrics.values) (value: h, title: h.label, line: h.line, tag: null)],
            current: s.hardware,
            onPick: s.setHardware,
          ),
          const ObLabel('Card question the bank asks'),
          ChoiceList<CardQuestion>(
            items: [for (final q in CardQuestion.values) (value: q, title: q.label, line: q.line, tag: null)],
            current: s.cardQuestion,
            onPick: s.setCardQuestion,
          ),
          const ObLabel('Show an error screen'),
          Text(
            'Everything works in the demo, so its error screens never show. Turn one on, close this, then do what '
            'it says: you’ll see that error once, and the switch turns itself off.',
            style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
          ),
          SettingsGroup(
            rows: [
              toggle(
                'Answers don’t match the bank’s record',
                'Next time you answer the questions in Change mPIN or Reset username',
                s.failIdentity,
                (v) => s.setDemo(identity: v),
              ),
              toggle(
                'Face or fingerprint not recognised',
                'Next time you turn on Face ID or Touch ID',
                s.failRecognise,
                (v) => s.setDemo(recognise: v),
              ),
              toggle(
                'Not set up on the phone',
                'Next time you turn on Face ID or Touch ID',
                s.notEnrolled,
                (v) => s.setDemo(enrolled: v),
              ),
              toggle(
                'Turned off for ${Brand.app} in phone Settings',
                'Next time you turn on Face ID or Touch ID',
                s.permissionOff,
                (v) => s.setDemo(permission: v),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Also in the demo: the mPIN 000000 is always wrong; the texted code 000000 is wrong and 111111 has '
            'expired (three wrong codes in a row is too many).',
            style: PNTypography.caption2.copyWith(color: c.textSecondary),
          ),
        ],
      );
    },
  ),
);
