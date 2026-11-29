import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../bills/otp_sheet.dart';
import '../business/business_mode.dart' show businessData, businessTheme, setBusinessDemo;
import '../business/business_ui.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../login/login_screens.dart' show LoginGreeting;
import '../nominees/nominee_data.dart' show nomineeBook;
import '../onboarding/capture_screens.dart' show openFaceCheckFor;
import '../onboarding/nominee_list.dart';
import '../onboarding/nominee_sheet.dart';
import '../onboarding/onboarding_data.dart' show MpinSetter, MpinOutcome, showMobile, firstName, showDate;
import '../onboarding/onboarding_ui.dart';
import '../settings/settings_data.dart' show SettingsProfile;
import '../settings/settings_screen.dart' show showMyQr;
import '../upgrade/upgrade_data.dart' show ProofFile;
import '../transfer/flow_ui.dart';
import '../upgrade/upgrade_screen.dart' show pickProof, ProofPicker, UploadButton, ProofFileRow;
import 'sme_data.dart';
import '../../brand/brand_config.dart';

/// Opens Business (SME) over Home: it rises from the bottom. Before the
/// business account is open it's the opening (intro, steps, review); once
/// open, the SME mPIN, and then [onEnter] takes over (business mode).
/// From business Settings, [start] is Change or Forgot SME mPIN and a new
/// mPIN closes the app again.
Future<void> openSme(
  BuildContext context, {
  required Sme sme,
  required SettingsProfile profile,
  ProofPicker? pick,
  VoidCallback? onEnter,
  SmePage? start,
}) {
  sme
    ..page = start ?? sme.startPage
    ..fromSettings = start != null
    ..forward = true
    ..enter = onEnter;
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      transitionDuration: PNMotion.sheetIn,
      reverseTransitionDuration: PNMotion.base,
      pageBuilder: (_, a, _) => SlideTransition(
        position: Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
        child: SmeLook(
          sme: sme,
          child: ObPage(
            child: SmeApp(sme: sme, profile: profile, pick: pick),
          ),
        ),
      ),
    ),
  );
}

/// Once the business account is open, the SME mPIN pages are the way into
/// business: they already wear the business look.
class SmeLook extends StatelessWidget {
  const SmeLook({super.key, required this.sme, required this.child});
  final Sme sme;
  final Widget child;

  static const _business = {SmePage.unlock, SmePage.reset, SmePage.changeCurrent, SmePage.newPin};

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: sme,
    builder: (context, child) {
      final business = sme.isOpen && _business.contains(sme.page);
      if (!business) return child!;
      final colorful = context.pn.colors.liquidIcons;
      return Theme(
        data: businessTheme(colorful: colorful),
        child: child!,
      );
    },
    child: child,
  );
}

class SmeApp extends StatelessWidget {
  const SmeApp({super.key, required this.sme, required this.profile, this.pick});
  final Sme sme;
  final SettingsProfile profile;
  final ProofPicker? pick;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: sme,
    builder: (context, _) {
      final key = ValueKey(('sme', sme.page, sme.purpose));
      return AnimatedSwitcher(
        duration: PNMotion.base,
        // Pages inside the app slide in from the right (back: from the left).
        transitionBuilder: (child, a) {
          final dx = sme.forward ? 1.0 : -1.0;
          final incoming = child.key == key;
          return SlideTransition(
            position: Tween(
              begin: incoming ? Offset(dx, 0) : Offset(-dx * .3, 0),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
            child: FadeTransition(opacity: a, child: child),
          );
        },
        child: KeyedSubtree(key: key, child: _page(context)),
      );
    },
  );

  Widget _page(BuildContext context) {
    final s = sme;
    return switch (s.page) {
      SmePage.intro => _Intro(sme: s),
      SmePage.register => _Register(sme: s, profile: profile),
      SmePage.unlock => _Unlock(sme: s),
      SmePage.reset => _Reset(sme: s, profile: profile),
      SmePage.changeCurrent => _Unlock(sme: s, changing: true),
      SmePage.newPin => _NewPin(sme: s),
      SmePage.ready => _Ready(sme: s),
      SmePage.home => _Home(sme: s, profile: profile),
      SmePage.documents => _Documents(sme: s, pick: pick),
      SmePage.details => _Details(sme: s),
      SmePage.face => _Face(sme: s, profile: profile),
      SmePage.nominees => _Nominees(sme: s, profile: profile),
      SmePage.review => _Review(sme: s, profile: profile),
      SmePage.opened => _Opened(sme: s),
      SmePage.checking => _Checking(sme: s),
    };
  }
}

void _closeApp(BuildContext context) => Navigator.of(context).maybePop();

FlowHeader _header(
  BuildContext context,
  Sme sme, {
  VoidCallback? onBack,
  VoidCallback? onClose,
  bool demo = false,
  bool close = true,
  String accent = ' SME',
}) => FlowHeader(
  title: 'Business',
  accent: accent,
  // A page opened in place has only ‹ (never two ways to close).
  onClose: close ? onClose ?? () => _closeApp(context) : null,
  onBack: onBack,
  onTitleHold: demo ? () => _showSmeDemo(context, sme) : null,
);

/// ✕ on an opening step: back to the business home; nothing is lost.
VoidCallback _toHome(BuildContext context, Sme sme) => () {
  sme.go(SmePage.home, back: true);
  showPNToast(context, 'Saved. Continue any time.');
};

String _tk(double v) => pnTaka(v, decimals: false).replaceFirst(' ', '');

class _Fine extends StatelessWidget {
  const _Fine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 10, 4, 0),
    child: Text(text, style: PNTypography.caption2.copyWith(color: context.pn.colors.textSecondary)),
  );
}

/// The app's flow glass (Settings, choice lists, read-outs): white at 11%
/// with a 22% rim on the dark hero.
BoxDecoration _glass(BuildContext context, {double radius = 20}) {
  final dark = context.pn.colors.isDark;
  return BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    color: Colors.white.withValues(alpha: dark ? .11 : .55),
    border: Border.all(color: Colors.white.withValues(alpha: dark ? .22 : .7)),
  );
}

/// Rows in one glass card, hairlines between them.
class _Group extends StatelessWidget {
  const _Group(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _glass(context),
      child: Column(
        children: [
          for (final (i, r) in children.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
            r,
          ],
        ],
      ),
    );
  }
}

/// A Settings-style icon tile.
Widget _tile(BuildContext context, PNGlyph g) {
  final c = context.pn.colors;
  return Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: c.textPrimary.withValues(alpha: .1)),
    child: Center(child: PNIcon(g, size: 18, color: c.textPrimary)),
  );
}

/// One row: a leading avatar or tile, the title and the status line.
class _Row extends StatelessWidget {
  const _Row({required this.leading, required this.title, this.line, this.onTap});
  final Widget leading;
  final String title;
  final String? line;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                if (line != null) ...[
                  const SizedBox(height: 3),
                  Text(line!, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          onTap == null ? const SizedBox() : _chevron(context),
        ],
      ),
    );
    return onTap == null ? row : PNPressable(onTap: onTap, scale: .99, semanticLabel: title, child: row);
  }
}

Widget _chevron(BuildContext context) => PNIcon(PNGlyph.chevronRight, size: 18, color: context.pn.colors.textSecondary);

// ── 1 · Intro (no business yet) ──

class _Intro extends StatelessWidget {
  const _Intro({required this.sme});
  final Sme sme;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    Widget benefit(PNGlyph g, String title, String line) => _Row(leading: _tile(context, g), title: title, line: line);
    Widget step(int n, String title, String line) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: .35)),
            ),
            child: Center(
              child: Text('$n', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 12)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14)),
                Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
    return Column(
      children: [
        _header(context, sme, demo: true),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(PNSpace.edge, 12, PNSpace.edge, 20),
            child: SpringIn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: PNGlassIcon(
                      size: 72,
                      liquid: PNLiquidColor.amber,
                      child: const PNAppGlyph(PNApp.business, size: 64),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: 'Open your '),
                        TextSpan(
                          text: 'SME space',
                          style: TextStyle(color: c.accentWord),
                        ),
                      ],
                    ),
                    style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 28, height: 1.15),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Bank for your small business in the same app, kept apart from your personal money.',
                    style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 14),
                  ),
                  const SizedBox(height: 20),
                  _Group([
                    benefit(PNGlyph.briefcase, 'A business account', 'Its own balance, separate from yours'),
                    benefit(PNGlyph.qrCode, 'Merchant QR', 'Customers scan it to pay your business'),
                    benefit(PNGlyph.exchange, 'One tap away', 'Switch between personal and business'),
                  ]),
                  const ObLabel('How it works'),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                    decoration: _glass(context),
                    child: Column(
                      children: [
                        step(1, 'Set up its login', 'A code to your mobile, then an SME mPIN'),
                        step(2, 'Open its account', 'Documents, details, face check, nominees · about 5 minutes'),
                        step(3, 'Get paid', 'Share the Merchant QR'),
                      ],
                    ),
                  ),
                  const _Fine('Have the BIN certificate, trade licence and business TIN ready.'),
                ],
              ),
            ),
          ),
        ),
        ObDock(primary: 'Create SME access', onPrimary: sme.startRegister),
      ],
    );
  }
}

// ── 8 / 11 · Set up SME access ──

class _Register extends StatelessWidget {
  const _Register({required this.sme, required this.profile});
  final Sme sme;
  final SettingsProfile profile;

  Future<void> _sendCode(BuildContext context) async {
    final ok = await showOtpSheet(context, to: showMobile(profile.phone));
    if (ok != true) return;
    sme
      ..purpose = PinPurpose.register
      ..go(SmePage.newPin);
  }

  @override
  Widget build(BuildContext context) {
    final step = sme.regStep;
    return Column(
      children: [
        _header(context, sme, onClose: sme.toStart),
        Expanded(
          child: ObConversation(
            stepKey: ('register', step),
            dock: switch (step) {
              RegStep.name => ObField(
                key: const ValueKey('sme-name'),
                hint: 'Business name',
                initial: sme.newName,
                capitalization: TextCapitalization.words,
                valid: (v) => v.trim().length > 1,
                onSubmit: (v) {
                  sme
                    ..newName = v.trim()
                    ..regStep = RegStep.code
                    ..changed();
                },
              ),
              RegStep.code => ObDock(primary: 'Send code', onPrimary: () => _sendCode(context)),
            },
            children: [
              ...pinsThen([
                if (step == RegStep.code)
                  PinnedCard(
                    key: const ValueKey('p-sme-name'),
                    label: 'Business',
                    leading: pinGlyph(PNGlyph.briefcase),
                    value: sme.newName,
                    onEdit: () => sme
                      ..regStep = RegStep.name
                      ..changed(),
                  ),
              ]),
              switch (step) {
                RegStep.name => const FlowQuestion(
                  key: ValueKey('q-sme-name'),
                  title: 'What’s the business called?',
                  subtitle: 'As it’s written on the trade licence.',
                ),
                RegStep.code => FlowQuestion(
                  key: const ValueKey('q-sme-code'),
                  title: 'Confirm it’s you',
                  subtitle: 'We’ll text a code to ${showMobile(profile.phone)}, the mobile on your personal account.',
                ),
              },
            ],
          ),
        ),
      ],
    );
  }
}

// ── 9 / 10 · A new SME mPIN (registering, Forgot, Change) ──

class _NewPin extends StatefulWidget {
  const _NewPin({required this.sme});
  final Sme sme;

  @override
  State<_NewPin> createState() => _NewPinState();
}

class _NewPinState extends State<_NewPin> {
  final _mpin = MpinSetter();
  Sme get _s => widget.sme;

  void _key(String k) {
    HapticFeedback.selectionClick();
    final six = _mpin.key(k);
    setState(() {});
    if (six) Future<void>.delayed(const Duration(milliseconds: 200), _entered);
  }

  void _entered() {
    if (!mounted || _mpin.entry.length != 6) return;
    final out = _mpin.submit();
    if (out != MpinOutcome.confirm && out != MpinOutcome.matched) HapticFeedback.heavyImpact();
    if (out == MpinOutcome.matched) {
      final p = _s.purpose;
      final message = switch (p) {
        PinPurpose.reset => 'SME mPIN reset',
        PinPurpose.change => 'SME mPIN changed',
        PinPurpose.register => null,
      };
      // From business Settings: back there.
      if (_s.fromSettings && p != PinPurpose.register) {
        _closeApp(context);
      } else {
        _s.pinSet();
      }
      if (message != null) showPNToast(context, message);
      return;
    }
    setState(() {});
  }

  void _leave() => switch (_s.purpose) {
    PinPurpose.register => _s.toStart(),
    _ when _s.fromSettings => _closeApp(context),
    // Forgot came from the locked screen: back there, never into the business.
    PinPurpose.reset || PinPurpose.change => _s.go(SmePage.unlock, back: true),
  };

  @override
  Widget build(BuildContext context) {
    final again = _mpin.confirming;
    final name = _s.purpose == PinPurpose.register ? _s.newName : _s.current!.name;
    final (title, line) = switch ((_s.purpose, again)) {
      (_, true) => ('Type it again', 'The same 6 digits, to be sure.'),
      (PinPurpose.register, _) => (
        'Create an SME mPIN',
        '6 digits to open $name. Use one that’s different from your personal mPIN.',
      ),
      (PinPurpose.reset, _) => ('Set a new SME mPIN', '6 digits to open $name from now on.'),
      (PinPurpose.change, _) => ('Choose a new SME mPIN', '6 digits to open $name from now on.'),
    };
    return Column(
      children: [
        _header(context, _s, onClose: _leave),
        Expanded(
          child: ObConversation(
            stepKey: ('pin', again),
            dock: MpinPad(
              key: ValueKey(('sme-pin', again)),
              length: _mpin.entry.length,
              message: _mpin.message,
              bad: _mpin.bad,
              shakes: _mpin.shakes,
              onKey: _key,
              below: again ? PNTextButton(label: 'Set a different mPIN', onTap: () => setState(_mpin.restart)) : null,
            ),
            children: [
              const SizedBox(height: 14),
              FlowQuestion(key: ValueKey(('q-pin', again)), title: title, subtitle: line),
            ],
          ),
        ),
      ],
    );
  }
}

// ── SME access is ready ──

class _Ready extends StatelessWidget {
  const _Ready({required this.sme});
  final Sme sme;

  @override
  Widget build(BuildContext context) => ObMoment(
    top: const ObCheck(),
    title: 'SME access',
    accent: 'is ready',
    text: '${sme.current!.name} has its own login now. Next, open its business account. It takes about 5 minutes.',
    button: 'Open business account',
    onButton: () => sme.openStep(sme.current!.next),
    secondary: 'Later',
    onSecondary: () => sme.go(SmePage.home),
  );
}

// ── 4 · Unlock (and 13 · the current mPIN, for Change) ──

class _Unlock extends StatefulWidget {
  const _Unlock({required this.sme, this.changing = false});
  final Sme sme;
  final bool changing;

  @override
  State<_Unlock> createState() => _UnlockState();
}

class _UnlockState extends State<_Unlock> {
  String _entry = '';
  String? _message;
  int _shakes = 0;
  int _misses = 0;
  bool _done = false;
  Sme get _s => widget.sme;

  void _key(String k) {
    if (_done) return;
    HapticFeedback.selectionClick();
    setState(() {
      _message = null;
      if (k == '⌫') {
        if (_entry.isNotEmpty) _entry = _entry.substring(0, _entry.length - 1);
      } else if (_entry.length < 6) {
        _entry += k;
      }
    });
    if (_entry.length == 6) {
      _done = true;
      Future<void>.delayed(const Duration(milliseconds: 200), _entered);
    }
  }

  void _entered() {
    if (!mounted) return;
    // Any six digits work in the demo, unless the Demo sheet says otherwise.
    if (_s.wrongPinNext) {
      _s.wrongPinNext = false;
      HapticFeedback.heavyImpact();
      _misses++;
      setState(() {
        _entry = '';
        _done = false;
        _shakes++;
        _message = 'Wrong SME mPIN. ${3 - _misses} ${3 - _misses == 1 ? 'try' : 'tries'} left.';
      });
      return;
    }
    if (widget.changing) {
      _s
        ..purpose = PinPurpose.change
        ..go(SmePage.newPin);
    } else {
      _s.enter?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = _s.current!;
    final c = context.pn.colors;
    return Column(
      children: [
        widget.changing
            ? _header(
                context,
                _s,
                onBack: () => _s.fromSettings ? _closeApp(context) : _s.go(SmePage.unlock, back: true),
                close: false,
              )
            // The way into business: "Business", ✕ back to the personal Home.
            : _header(context, _s, demo: true, accent: ''),
        Expanded(
          child: ObConversation(
            stepKey: ('unlock', widget.changing),
            dock: MpinPad(
              length: _entry.length,
              message: _message,
              bad: _message != null,
              shakes: _shakes,
              onKey: _key,
              below: widget.changing
                  ? null
                  : PNTextButton(label: 'Forgot SME mPIN?', onTap: () => _s.go(SmePage.reset)),
            ),
            children: [
              const SizedBox(height: 14),
              if (widget.changing)
                const FlowQuestion(title: 'Enter your current SME mPIN', subtitle: 'Then you’ll choose a new one.')
              else ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: BusinessSeal(size: 72, name: b.name),
                ),
                const SizedBox(height: 18),
                LoginGreeting(first: 'Unlock', name: b.name),
                const SizedBox(height: 6),
                Text(
                  'Enter your 6-digit SME mPIN.',
                  style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

// ── 12 / 21 · Forgot SME mPIN ──

class _Reset extends StatelessWidget {
  const _Reset({required this.sme, required this.profile});
  final Sme sme;
  final SettingsProfile profile;

  Future<void> _send(BuildContext context) async {
    final ok = await showOtpSheet(context, to: showMobile(profile.phone));
    if (ok != true) return;
    sme
      ..purpose = PinPurpose.reset
      ..go(SmePage.newPin);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      _header(
        context,
        sme,
        onBack: () => sme.fromSettings ? _closeApp(context) : sme.go(SmePage.unlock, back: true),
        close: false,
      ),
      Expanded(
        child: ObConversation(
          stepKey: 'reset',
          dock: ObDock(primary: 'Send code', onPrimary: () => _send(context)),
          children: [
            const SizedBox(height: 14),
            FlowQuestion(
              title: 'Reset the SME mPIN',
              subtitle:
                  'We’ll text a code to ${showMobile(profile.phone)}. Then you set a new SME mPIN for ${sme.current!.name}.',
            ),
          ],
        ),
      ),
    ],
  );
}

// ── 2 / 20 · Finish opening (and waiting for the bank) ──

class _Home extends StatelessWidget {
  const _Home({required this.sme, required this.profile});
  final Sme sme;
  final SettingsProfile profile;

  /// What's been filled in and the SME mPIN are deleted.
  Future<void> _cancel(BuildContext context) async {
    final b = sme.current!;
    final yes = await showPNAlert(
      context,
      title: 'Cancel this application?',
      message: 'What you’ve filled in for ${b.name} and its SME mPIN are deleted. You can start again any time.',
      confirmLabel: 'Cancel application',
      cancelLabel: 'Keep it',
      destructive: true,
    );
    if (yes != true || !context.mounted) return;
    sme.cancel();
    showPNToast(context, 'Application cancelled');
  }

  @override
  Widget build(BuildContext context) {
    final b = sme.current!;
    final c = context.pn.colors;
    final opening = b.status == SmeStatus.opening;
    return Column(
      children: [
        _header(context, sme, demo: true),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(PNSpace.edge, 14, PNSpace.edge, 24),
            child: SpringIn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // One business only: the name is a heading, not a switcher.
                  Row(
                    children: [
                      PNAvatar(initials: b.initials, size: 52),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              b.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24, height: 1.2),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Owner · ${profile.name}',
                              style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  ...switch (b.status) {
                    SmeStatus.review => _review(context, b),
                    _ => _opening(context, b),
                  },
                  if (opening) ...[
                    const SizedBox(height: 10),
                    Center(
                      child: PNTextButton(
                        label: 'Cancel this application',
                        color: c.danger,
                        onTap: () => _cancel(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (opening)
          ObDock(
            primary: b.done.isEmpty ? 'Start opening' : 'Continue: ${b.next.title}',
            onPrimary: () => sme.openStep(b.next),
          ),
      ],
    );
  }

  /// 2 / 20: the five steps, what's done and what's next.
  List<Widget> _opening(BuildContext context, SmeBusiness b) {
    final c = context.pn.colors;
    final next = b.next;
    return [
      Text(
        b.done.isEmpty ? 'Open the business account' : 'Finish opening the account',
        style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 17),
      ),
      const SizedBox(height: 4),
      Text(
        b.done.isEmpty
            ? 'Five short steps, about 5 minutes. You can stop and come back any time.'
            : '${b.done.length} of 5 done. You can stop and come back any time.',
        style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
      ),
      const SizedBox(height: 14),
      _Group([
        for (final s in SmeStep.values)
          Opacity(
            opacity: b.done.contains(s) || s == next ? 1 : .5,
            child: _Row(
              leading: _StepMark(index: s.index, done: b.done.contains(s)),
              title: s.title,
              line: b.done.contains(s)
                  ? 'Done'
                  : s == next
                  ? 'Next · ${s.line}'
                  : s.line,
              onTap: b.done.contains(s) || s == next ? () => sme.openStep(s) : null,
            ),
          ),
      ]),
    ];
  }

  /// After 19: waiting for the bank.
  List<Widget> _review(BuildContext context, SmeBusiness b) {
    final c = context.pn.colors;
    return [
      Container(
        decoration: _glass(context),
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tile(context, PNGlyph.clock),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Under review', style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                  const SizedBox(height: 4),
                  Text(
                    '${Brand.bank} is checking the business before opening its account. Someone will call you within 3 working days, and may visit the business address.',
                    style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      ReadOut([('Submitted', showDate(b.submitted ?? DateTime.now())), ('Account', 'SME Current Account')]),
    ];
  }
}

/// A step's mark: its number, or a green tick once done.
class _StepMark extends StatelessWidget {
  const _StepMark({required this.index, required this.done});
  final int index;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: done ? const Color(0xFFB9E894) : c.textPrimary.withValues(alpha: .1),
        border: done ? null : Border.all(color: c.textPrimary.withValues(alpha: .25)),
      ),
      child: Center(
        child: done
            ? const PNIcon(PNGlyph.check, size: 16, color: PNPalette.ink, stroke: 3)
            : Text('${index + 1}', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
      ),
    );
  }
}

// ── The opening steps ──

/// A step's frame: ‹ to the step before, ✕ to the business home, the step
/// bar, the question, its content and dock.
class _StepPage extends StatelessWidget {
  const _StepPage({required this.sme, required this.step, required this.stepKey, required this.children, this.dock});
  final Sme sme;
  final SmeStep step;
  final Object stepKey;
  final List<Widget> children;
  final Widget? dock;

  @override
  Widget build(BuildContext context) {
    final b = sme.current!;
    return Column(
      children: [
        // While submitting, nowhere to go until the bank answers.
        _header(
          context,
          sme,
          onBack: sme.submitting ? null : () => sme.stepBack(step),
          onClose: _toHome(context, sme),
          close: !sme.submitting,
        ),
        Expanded(
          child: ObConversation(
            stepKey: stepKey,
            top: StepBar(current: step.index, done: {for (final s in b.done) s.index}, titles: smeStepTitles),
            dock: dock,
            children: children,
          ),
        ),
      ],
    );
  }
}

// 14 · Documents

class _Documents extends StatelessWidget {
  const _Documents({required this.sme, this.pick});
  final Sme sme;
  final ProofPicker? pick;

  @override
  Widget build(BuildContext context) {
    final b = sme.current!;
    Future<void> upload(bool bin) async {
      final file = await pickProof(
        context,
        photoName: bin ? 'BIN certificate photo' : 'Trade licence photo',
        pick: pick,
      );
      if (file == null) return;
      HapticFeedback.lightImpact();
      if (bin) {
        b.bin = file;
      } else {
        b.licence = file;
      }
      sme.changed();
    }

    return _StepPage(
      sme: sme,
      step: SmeStep.documents,
      stepKey: 'documents',
      dock: ObDock(
        primary: 'Continue',
        onPrimary: b.bin != null && b.licence != null ? () => sme.complete(SmeStep.documents) : null,
      ),
      children: [
        const SizedBox(height: 14),
        const FlowQuestion(title: 'Upload the business documents', subtitle: 'Clear photos or PDFs, up to 5 MB each.'),
        const SizedBox(height: 14),
        _DocCard(
          title: 'BIN certificate',
          hint: 'Business Identification Number, from the VAT registration',
          file: b.bin,
          onUpload: () => upload(true),
          onRemove: () {
            b.bin = null;
            sme.changed();
          },
        ),
        const SizedBox(height: 10),
        _DocCard(
          title: 'Trade licence',
          hint: 'From the city corporation or municipality, valid this year',
          file: b.licence,
          onUpload: () => upload(false),
          onRemove: () {
            b.licence = null;
            sme.changed();
          },
        ),
      ],
    );
  }
}

class _DocCard extends StatelessWidget {
  const _DocCard({
    required this.title,
    required this.hint,
    required this.file,
    required this.onUpload,
    required this.onRemove,
  });
  final String title;
  final String hint;
  final ProofFile? file;
  final VoidCallback onUpload;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      decoration: _glass(context, radius: 22),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
          const SizedBox(height: 2),
          Text(hint, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5)),
          const SizedBox(height: 12),
          file == null
              ? UploadButton(label: 'Upload ${title.toLowerCase()}', onTap: onUpload)
              : ProofFileRow(file: file!, onRemove: onRemove),
        ],
      ),
    );
  }
}

// 15 · Business details

class _Details extends StatelessWidget {
  const _Details({required this.sme});
  final Sme sme;

  @override
  Widget build(BuildContext context) {
    final b = sme.current!;
    final sub = sme.detailSub;
    ObField amount(DetailSub s, double? initial, void Function(double) set, {bool zero = false}) => ObField(
      key: ValueKey(('sme-field', s)),
      hint: 'Amount in ৳',
      initial: initial == null ? '' : initial.toStringAsFixed(0),
      keyboard: TextInputType.number,
      formatters: const [DigitsFormatter(12)],
      valid: (v) => v.isNotEmpty && (zero || double.parse(v) > 0),
      note: (v) => v.isEmpty ? null : _tk(double.parse(v)),
      onSubmit: (v) {
        set(double.parse(v));
        sme.answered();
      },
    );

    return _StepPage(
      sme: sme,
      step: SmeStep.details,
      stepKey: ('details', sub),
      dock: switch (sub) {
        DetailSub.name => ObField(
          key: const ValueKey('sme-rename'),
          hint: 'Business name',
          initial: b.name,
          capitalization: TextCapitalization.words,
          valid: (v) => v.trim().length > 1,
          onSubmit: (v) {
            b.name = v.trim();
            sme.answered();
          },
        ),
        DetailSub.tin => ObField(
          key: const ValueKey('sme-tin'),
          hint: '12-digit TIN',
          initial: b.tin ?? '',
          keyboard: TextInputType.number,
          formatters: const [DigitsFormatter(12)],
          valid: (v) => v.length == 12,
          note: (v) => v.isEmpty || v.length == 12 ? null : '${12 - v.length} more digits',
          onSubmit: (v) {
            b.tin = v;
            sme.answered();
          },
        ),
        DetailSub.turnover => amount(sub, b.turnover, (v) => b.turnover = v),
        DetailSub.income => amount(sub, b.income, (v) => b.income = v),
        DetailSub.assets => amount(sub, b.assets, (v) => b.assets = v, zero: true),
        DetailSub.check => ObDock(primary: 'Continue', onPrimary: () => sme.complete(SmeStep.details)),
        _ => null,
      },
      children: [
        ...pinsThen(_pins(b, sub)),
        ...switch (sub) {
          DetailSub.name => [
            const FlowQuestion(
              key: ValueKey('q-rename'),
              title: 'What’s the business called?',
              subtitle: 'As it’s written on the trade licence.',
            ),
          ],
          DetailSub.type => [
            const FlowQuestion(key: ValueKey('q-type'), title: 'What kind of business is it?'),
            const SizedBox(height: 14),
            ChoiceList<String>(
              items: [for (final t in smeBusinessTypes) choice(t)],
              current: b.type,
              onPick: (t) {
                b.type = t;
                sme.answered();
              },
            ),
          ],
          DetailSub.tin => [
            const FlowQuestion(
              key: ValueKey('q-tin'),
              title: 'What’s the business TIN?',
              subtitle: 'The 12-digit Taxpayer Identification Number on its e-TIN certificate.',
            ),
          ],
          DetailSub.turnover => [
            const FlowQuestion(
              key: ValueKey('q-turnover'),
              title: 'Annual turnover?',
              subtitle: 'Roughly, the total sales in the last 12 months.',
            ),
          ],
          DetailSub.income => [
            const FlowQuestion(
              key: ValueKey('q-income'),
              title: 'Monthly income from it?',
              subtitle: 'What the business earns you in a usual month, roughly.',
            ),
          ],
          DetailSub.staff => [
            const FlowQuestion(
              key: ValueKey('q-staff'),
              title: 'How many people work there?',
              subtitle: 'Including you.',
            ),
            const SizedBox(height: 14),
            ChoiceList<String>(
              items: [for (final t in smeStaffBands) choice(t)],
              current: b.staff,
              onPick: (t) {
                b.staff = t;
                sme.answered();
              },
            ),
          ],
          DetailSub.assets => [
            const FlowQuestion(
              key: ValueKey('q-assets'),
              title: 'Value of fixed assets?',
              subtitle: 'Machines, furniture, vehicles and property the business owns. Type 0 if none.',
            ),
          ],
          DetailSub.check => [
            const FlowQuestion(
              key: ValueKey('q-check'),
              title: 'All correct?',
              subtitle: 'Tap any answer to change it.',
            ),
          ],
        },
      ],
    );
  }

  List<Widget> _pins(SmeBusiness b, DetailSub sub) {
    PinnedCard pin(DetailSub s, PNGlyph g, String label, String value) => PinnedCard(
      key: ValueKey(('sme-pin', s)),
      label: label,
      leading: pinGlyph(g),
      value: value,
      onEdit: () => sme.editDetail(s),
    );
    return [
      if (sub != DetailSub.name)
        PinnedCard(
          key: const ValueKey('sme-pin-name'),
          label: 'Business name',
          leading: pinGlyph(PNGlyph.briefcase),
          value: b.name,
          onEdit: () => sme.editDetail(DetailSub.name),
        ),
      if (b.type != null && sub != DetailSub.type) pin(DetailSub.type, PNGlyph.store, 'Kind of business', b.type!),
      if (b.tin != null && sub != DetailSub.tin) pin(DetailSub.tin, PNGlyph.hash, 'TIN', b.tin!),
      if (b.turnover != null && sub != DetailSub.turnover)
        pin(DetailSub.turnover, PNGlyph.calendar, 'Annual turnover', _tk(b.turnover!)),
      if (b.income != null && sub != DetailSub.income)
        pin(DetailSub.income, PNGlyph.arrowDownLeft, 'Monthly income', _tk(b.income!)),
      if (b.staff != null && sub != DetailSub.staff) pin(DetailSub.staff, PNGlyph.users, 'People working', b.staff!),
      if (b.assets != null && sub != DetailSub.assets)
        pin(DetailSub.assets, PNGlyph.layers, 'Fixed assets', _tk(b.assets!)),
    ];
  }
}

// 16 · Face check

class _Face extends StatelessWidget {
  const _Face({required this.sme, required this.profile});
  final Sme sme;
  final SettingsProfile profile;

  Future<void> _check(BuildContext context) async {
    final initials = profile.name.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join();
    final ok = await openFaceCheckFor(context, initials: initials);
    if (ok == true) sme.complete(SmeStep.face);
  }

  @override
  Widget build(BuildContext context) => _StepPage(
    sme: sme,
    step: SmeStep.face,
    stepKey: 'face',
    dock: ObDock(primary: 'Start face check', onPrimary: () => _check(context)),
    children: const [
      SizedBox(height: 14),
      FlowQuestion(
        title: 'Check it’s you',
        subtitle:
            '$kBrandBank needs a fresh face check for a business account, even though your personal account has one. It takes a few seconds.',
      ),
      SizedBox(height: 16),
      InfoLines([
        (PNGlyph.sun, 'Find good light'),
        (PNGlyph.glasses, 'Take off glasses, caps and masks'),
        (PNGlyph.scanFace, 'Keep your face inside the circle'),
      ]),
    ],
  );
}

// 17 · Nominees

class _Nominees extends StatelessWidget {
  const _Nominees({required this.sme, required this.profile});
  final Sme sme;
  final SettingsProfile profile;

  Future<void> _add(BuildContext context) async {
    final b = sme.current!;
    final r = await showNomineeSheet(context, number: b.nominees.length + 1, today: DateTime.now());
    if (r?.nominee case final n?) sme.addNominee(n);
  }

  Future<void> _edit(BuildContext context, int i) async {
    final b = sme.current!;
    final r = await showNomineeSheet(
      context,
      number: i + 1,
      today: DateTime.now(),
      editing: b.nominees[i],
      others: b.nominees.length - 1,
    );
    if (r == null) return;
    if (r.removed) {
      b.nominees.removeAt(i);
    } else if (r.nominee case final n?) {
      n.share = b.nominees[i].share;
      b.nominees[i] = n;
    }
    sme.changed();
  }

  @override
  Widget build(BuildContext context) {
    final b = sme.current!;
    final personal = nomineeBook.personal;
    final split = [for (final (n, s) in personal) '${firstName(n.name)} $s%'].join(' · ');
    final total = b.nominees.fold(0, (t, n) => t + n.share);
    final ready = b.sameNominees == true || (b.sameNominees == false && b.nominees.isNotEmpty && total == 100);
    return _StepPage(
      sme: sme,
      step: SmeStep.nominees,
      stepKey: ('nominees', b.sameNominees),
      dock: ObDock(primary: 'Continue', onPrimary: ready ? () => sme.complete(SmeStep.nominees) : null),
      children: [
        const SizedBox(height: 14),
        const FlowQuestion(
          title: 'Who are the nominees?',
          subtitle: 'They receive the money in this account if something happens to you.',
        ),
        const ObLabel('Account owner'),
        ReadOut([('Name', profile.name), ('Mobile', showMobile(profile.phone))]),
        const ObLabel('Nominees'),
        ChoiceList<bool>(
          items: [
            (value: true, title: 'Same as my personal account', line: personal.isEmpty ? null : split, tag: null),
            (value: false, title: 'Choose different nominees', line: 'Add one or more people', tag: null),
          ],
          current: b.sameNominees,
          onPick: (same) => sme.setSameNominees(same, const []),
        ),
        if (b.sameNominees == false) ...[
          const SizedBox(height: 14),
          if (b.nominees.isNotEmpty)
            NomineeShareList(
              items: [for (final n in b.nominees) (person: n, share: n.share)],
              onEdit: (i) => _edit(context, i),
              onNudge: (i, by) {
                final n = b.nominees[i];
                n.share = (n.share + by).clamp(5, 100);
                sme.changed();
              },
              onSplit: () {
                shareNominees(b);
                sme.changed();
              },
            ),
          const SizedBox(height: 8),
          UploadButton(label: 'Add a nominee', icon: PNGlyph.plus, onTap: () => _add(context)),
        ],
      ],
    );
  }
}

void shareNominees(SmeBusiness b) {
  if (b.nominees.isEmpty) return;
  final each = 100 ~/ b.nominees.length, extra = 100 - each * b.nominees.length;
  for (final (i, n) in b.nominees.indexed) {
    n.share = each + (i < extra ? 1 : 0);
  }
}

// 18 · Check and open

class _Review extends StatelessWidget {
  const _Review({required this.sme, required this.profile});
  final Sme sme;
  final SettingsProfile profile;

  @override
  Widget build(BuildContext context) {
    final b = sme.current!;
    final nominees = b.sameNominees == true
        ? [for (final (n, s) in nomineeBook.personal) (n.name, '$s%')]
        : [for (final n in b.nominees) (n.name, '${n.share}%')];
    return _StepPage(
      sme: sme,
      step: SmeStep.open,
      stepKey: 'review',
      dock: ObDock(
        primary: sme.submitting ? 'Opening the account…' : 'Open business account',
        onPrimary: sme.submitting ? null : sme.submit,
      ),
      children: [
        const SizedBox(height: 14),
        FlowQuestion(
          title: 'Check and open',
          subtitle: '${Brand.bank} opens an SME Current Account for ${b.name}, in your name.',
        ),
        const ObLabel('Business'),
        ReadOut([
          ('Name', b.name),
          ('Kind', b.type ?? '—'),
          ('TIN', b.tin ?? '—'),
          ('Annual turnover', b.turnover == null ? '—' : _tk(b.turnover!)),
          ('Monthly income', b.income == null ? '—' : _tk(b.income!)),
          ('People working', b.staff ?? '—'),
          ('Fixed assets', b.assets == null ? '—' : _tk(b.assets!)),
        ]),
        const ObLabel('Documents'),
        ReadOut([('BIN certificate', b.bin?.name ?? '—'), ('Trade licence', b.licence?.name ?? '—')]),
        const ObLabel('Owner and nominees'),
        ReadOut([('Owner', profile.name), ...nominees]),
        const _Fine('By opening the account, you agree to $kBrandBank’s terms for SME accounts.'),
      ],
    );
  }
}

// ── Outcomes ──

class _Opened extends StatelessWidget {
  const _Opened({required this.sme});
  final Sme sme;

  @override
  Widget build(BuildContext context) {
    final b = sme.current!;
    return ObMoment(
      topGap: 80,
      top: const ObCheck(),
      title: 'Business account',
      accent: 'is open',
      text: '${b.name} can now get paid with its Merchant QR.',
      extra: ReadOut([('Account', 'SME Current Account'), ('Account number', b.accountNo ?? ''), ('Business', b.name)]),
      button: 'Go to business home',
      onButton: () {
        // A business that has just opened: nothing in or out yet.
        businessData.active = false;
        sme.enter?.call();
      },
      secondary: 'Show Merchant QR',
      onSecondary: () => showMyQr(context, name: b.name, last4: b.last4, merchant: true),
    );
  }
}

/// 19: a high-risk application waits for the bank's check (CPV).
class _Checking extends StatelessWidget {
  const _Checking({required this.sme});
  final Sme sme;

  @override
  Widget build(BuildContext context) => ObMoment(
    top: Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .14)),
      child: const Center(child: PNIcon(PNGlyph.clock, size: 30, color: Colors.white)),
    ),
    title: 'We’re checking',
    accent: 'your business',
    text:
        '${Brand.bank} needs to confirm a few details before opening the account. Someone will call you within 3 working days, and may visit the business address.',
    button: 'Done',
    onButton: () => sme.go(SmePage.home),
  );
}

// ── Demo ──

Future<void> _showSmeDemo(BuildContext context, Sme sme) => showGlassSheet<void>(
  context,
  builder: (ctx) {
    final c = ctx.pn.colors;
    Widget toggle(String title, String line, bool value, ValueChanged<bool> set) => MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                  Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
                ],
              ),
            ),
            CupertinoSwitch(value: value, activeTrackColor: c.accentWord, onChanged: set),
          ],
        ),
      ),
    );
    return ListenableBuilder(
      listenable: sme,
      builder: (ctx, _) {
        final review = sme.current?.status == SmeStatus.review ? sme.current : null;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Demo', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
            const SizedBox(height: 4),
            Text('Start with', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            const SizedBox(height: 12),
            ChoiceList<SmeDemo>(
              items: [for (final d in SmeDemo.values) (value: d, title: d.label, line: d.line, tag: null)],
              current: sme.demo,
              onPick: (d) {
                setBusinessDemo(d, sme: sme);
                Navigator.of(ctx).pop();
              },
            ),
            toggle(
              'Next application needs review',
              'Open account ends at “We’re checking your business”',
              sme.reviewNext,
              (v) => sme
                ..reviewNext = v
                ..changed(),
            ),
            toggle(
              'Next SME mPIN is wrong',
              'Shows the wrong-mPIN message once',
              sme.wrongPinNext,
              (v) => sme
                ..wrongPinNext = v
                ..changed(),
            ),
            if (review != null) ...[
              const SizedBox(height: 14),
              PNButton(
                label: 'Bank approves ${review.name}',
                onPressed: () {
                  sme.approve(review);
                  Navigator.of(ctx).pop();
                },
                expand: true,
              ),
            ],
          ],
        );
      },
    );
  },
);
