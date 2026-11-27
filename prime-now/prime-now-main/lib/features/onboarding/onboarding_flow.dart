import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../account/account_state.dart';
import '../dashboard/dashboard_screen.dart';
import '../dashboard/data/home_data_state.dart' as dash;
import '../login/how_it_works.dart';
import '../login/login_screens.dart';
import '../login/scan_pay.dart' show startScanPay;
import '../nominees/nominee_data.dart';
import '../settings/settings_data.dart';
import '../upgrade/upgrade_data.dart';
import 'card_order_screen.dart';
import 'onboarding_data.dart';
import 'onboarding_ui.dart';
import 'opening_screen.dart';
import 'signup_screen.dart';
import '../dashboard/data/latest_release.dart' show latestAccount;
import '../../brand/brand_config.dart';

/// Everything before Home. Behind "Get started": the login, Home at stage 0,
/// opening the account, Home at stage 1, ordering the card, then the real
/// Home. Behind "I already have an account": logging in, as a customer new to
/// this phone or an old-app customer updating how they log in; a remembered
/// phone opens on its greeting. One [Onboarding] holds it all. Press and hold
/// the logo (Welcome, the greeting, any Home) for the Demo sheet.
class OnboardingFlow extends StatefulWidget {
  const OnboardingFlow({super.key, this.flow});

  /// Given by tests; otherwise a fresh one.
  final Onboarding? flow;

  @override
  State<OnboardingFlow> createState() => _OnboardingFlowState();
}

class _OnboardingFlowState extends State<OnboardingFlow> {
  late final Onboarding _f = widget.flow ?? Onboarding();

  /// Home's account, in the name of whoever is logged in. A new one after a
  /// demo restart (Simplified again).
  AccountState? _account;
  int _accountRun = -1;

  /// Replaced accounts. The Home leaving still listens to its account while
  /// it fades out, so they're disposed with this flow, not when replaced.
  final _retired = <AccountState>[];

  AccountState _accountFor(String name) {
    if (_account?.name != name || _accountRun != _f.run) {
      if (_account case final old?) _retired.add(old);
      _account = _f.demoHome == DemoHome.latest
          // Latest release: Mariah, as in Returning, on a Regular account.
          ? latestAccount
          : AccountState(name: name);
      _accountRun = _f.run;
    }
    return _account!;
  }

  /// Nominee Management starts from the nominees added when opening the
  /// account (on the Transaction Account), again after each demo replay.
  String? _nomineeSeed;

  void _seedNominees() {
    final seed = '${_f.run}|${[for (final n in _f.nominees) '${n.name}:${n.share}'].join(',')}';
    if (seed == _nomineeSeed) return;
    _nomineeSeed = seed;
    // Latest release (marketing) has every photo; the rest start as old-app.
    nomineeBook.reset(
      kase: _f.demoHome == DemoHome.latest ? NomineeCase.photosAdded : NomineeCase.oldApp,
      onboarding: [..._f.nominees],
    );
  }

  /// What My Profile changed, for this demo run: the next Home's Settings
  /// starts from it (logging out and in, opening the account).
  _ProfileEdits? _profileEdits;

  SettingsProfile get _settingsProfile {
    final p = _settingsProfileFromFlow;
    final e = _profileEdits;
    if (e == null || e.run != _f.run) return p;
    return SettingsProfile(
      stage: p.stage,
      callName: e.callName ?? p.callName,
      phone: p.phone,
      openingDone: p.openingDone,
      openingNext: p.openingNext,
      name: e.name ?? p.name,
      address: e.address ?? p.address,
      username: p.username,
      biometric: p.biometric,
      biometricOn: p.biometricOn,
      nominees: p.nominees,
      dob: p.dob,
      marital: p.marital,
      permanentAddress: p.permanentAddress,
      email: e.email == null ? p.email : e.email!.value,
      photo: e.photo == null ? p.photo : e.photo!.value,
      tfn: e.tfn == null ? p.tfn : e.tfn!.value,
    );
  }

  /// Settings shows the NID's name (Mariah Khatun or Rafiq Uddin), or for a
  /// straight login the record's; the login made here; this phone's
  /// biometric; the nominees added when opening the account.
  SettingsProfile get _settingsProfileFromFlow {
    final username = [_f.newUsername, _f.username, _f.loginUsername].firstWhere((u) => u.isNotEmpty, orElse: () => '');
    return SettingsProfile(
      stage: _f.stage != HomeStage.zero
          ? SettingsStage.open
          : _f.resuming
          ? SettingsStage.opening
          : SettingsStage.noAccount,
      callName: _f.callName.isEmpty ? 'Mariah' : firstName(_f.callName),
      phone: _f.phone.isEmpty ? '01712290902' : _f.phone,
      openingDone: _f.done.length,
      openingNext: openingSteps[(_f.stoppedAt ?? 0).clamp(0, openingSteps.length - 1)].title,
      name: _f.fullName,
      address: _f.livesAt.isEmpty ? const SettingsProfile().address : _f.livesAt,
      // My Profile: the NID's date of birth and permanent address, the
      // marital status answered; the demo email is Mariah's, and her photo
      // once the account is open (before it, initials).
      dob: _f.nid?.dob ?? const SettingsProfile().dob,
      marital: _f.marital ?? const SettingsProfile().marital,
      permanentAddress: _f.permanent ?? _f.nid?.permanent ?? const SettingsProfile().permanentAddress,
      email: _f.persona == Persona.fresh ? null : const SettingsProfile().email,
      photo: _f.persona == Persona.fresh || _f.stage == HomeStage.zero ? null : sampleProfilePhoto,
      username: username.isEmpty ? 'mariah.k' : username,
      biometric: _f.owner.biometric ?? 'Face ID',
      biometricOn: _f.faceId ?? true,
      nominees: _f.nominees.isEmpty
          ? const SettingsProfile().nominees
          : [for (final n in _f.nominees) (n.name, n.share)],
    );
  }

  /// The upgrade follows onboarding: a new customer (Rafiq) answers
  /// everything; an existing one (Mariah, or anyone logging in) has the
  /// bank's record. Occupation and present address come from onboarding.
  UpgradeProfile get _upgradeProfile {
    final fresh = _f.persona == Persona.fresh;
    final address = _f.livesAt;
    return UpgradeProfile(
      kase: fresh ? UpgradeCase.fresh : UpgradeCase.existing,
      occupation: _f.occupation ?? sampleNids[Persona.existing]!.occupation,
      address: address.isEmpty ? sampleNids[Persona.existing]!.permanent : address,
    );
  }

  @override
  void dispose() {
    _account?.dispose();
    for (final a in _retired) {
      a.dispose();
    }
    if (widget.flow == null) _f.dispose();
    super.dispose();
  }

  /// The logo held: who this phone's owner is, or restart onboarding.
  Future<void> _demo() async {
    final r = await showDemoSheet(context, current: _f.owner);
    if (!mounted) return;
    if (r is PhoneOwner) {
      _f.pickOwner(r);
      showPNToast(context, 'This phone: ${r.label}');
    } else if (r is DemoHome) {
      _f.showHome(r);
    } else if (r == 'restart') {
      _f.restart();
      showPNToast(context, 'Demo restarted');
    }
  }

  /// "I already have an account": what this phone's owner needs.
  void _haveAccount() {
    switch (_f.owner) {
      case PhoneOwner.migrate:
        _updateIntro();
      case PhoneOwner.fresh:
        _f.go(ObScreen.login);
      default:
        _f.go(ObScreen.returning);
    }
  }

  Future<void> _updateIntro() async {
    final r = await showUpdateIntro(context);
    if (!mounted) return;
    if (r == 'tour') {
      _f.tourFromHelp = false;
      _f.go(ObScreen.tour);
    } else if (r == 'skip') {
      _f.go(ObScreen.login);
    }
  }

  void _tourBack() {
    if (_f.tourFromHelp) return _f.go(ObScreen.login);
    _f.go(ObScreen.welcome);
    _updateIntro();
  }

  void _logout() {
    _f.logOut();
    showPNToast(context, 'Logged out. This phone remembers ${_f.ownerName}.');
  }

  Future<void> _startOver() async {
    final yes = await showPNAlert(
      context,
      title: 'Start over?',
      message: 'Everything you’ve done so far to open your account will be cleared.',
      confirmLabel: 'Start over',
      destructive: true,
    );
    if (yes == true && mounted) _f.startOver();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _f,
    builder: (context, _) => AnimatedSwitcher(
      duration: PNMotion.base,
      child: _f.screen == ObScreen.home ? _home() : ObPage(key: const ValueKey('onboarding'), child: _screen()),
    ),
  );

  /// The app's Home at the customer's stage: before the account (Open an
  /// account), left part-way (Resume), then from stage 1 the normal Home
  /// with the card's spot (the dashed "Get your free debit card" until it's
  /// ordered) and Get started; a customer who logs in sees the full Home.
  Widget _home() {
    _seedNominees();
    final preview = _f.homePreview;
    final onboarding = preview != null || _f.stage == HomeStage.two
        ? dash.OnboardingStage.none
        : _f.stage == HomeStage.one
        ? dash.OnboardingStage.orderCard
        : _f.resuming
        ? dash.OnboardingStage.resume
        : dash.OnboardingStage.openAccount;
    final stage = preview ?? dash.HomeStage.day1;
    return DashboardScreen(
      // A demo replay (even of the same stage) is a new Home with a new account.
      key: ValueKey(('home', stage, onboarding, _f.fullName, _f.done.length, _f.run)),
      account: _accountFor(_f.fullName),
      stage: stage,
      onboarding: onboarding,
      devPreview: false,
      upgradeProfile: _upgradeProfile,
      settingsProfile: _settingsProfile,
      // Set quietly: Home stays as it is; the login reads them next time.
      // The greeting offers what this phone now has on (or the mPIN).
      onBiometric: (b) {
        _f.faceId = b != null;
        _f.owner = switch (b) {
          Biometric.face => PhoneOwner.face,
          Biometric.touch => PhoneOwner.touch,
          null => PhoneOwner.pin,
        };
      },
      onUsername: (u) => _f.newUsername = u,
      onProfile: (s) => (_profileEdits?.run == _f.run ? _profileEdits! : _profileEdits = _ProfileEdits(_f.run))
          .take(s),
      onLogoHold: _demo,
      onLogout: _logout,
      onOpenAccount: _f.openAccount,
      onResume: _f.resume,
      onStartOver: _startOver,
      onOrderCard: _f.orderCard,
      configure: (d) {
        d
          ..resumeDone = _f.done.length
          ..resumeNext = openingSteps[(_f.stoppedAt ?? 0).clamp(0, openingSteps.length - 1)].title;
        if (preview == dash.HomeStage.returning || preview == dash.HomeStage.latest) return;
        d
          ..identityVerified = _f.stage != HomeStage.zero
          ..faceIdOn = _f.faceId == true
          // Get started asks for Face ID only if it was off at sign-up.
          ..faceIdTask = _f.faceId != true;
        if (_f.stage == HomeStage.two && !d.hasCard) d.orderCard(_f.today, virtual: _f.activation == Activation.now);
      },
    );
  }

  Widget _screen() => AnimatedSwitcher(
    duration: PNMotion.base,
    child: KeyedSubtree(
      key: ValueKey(_f.screen),
      child: switch (_f.screen) {
        ObScreen.welcome => _Welcome(flow: _f, onLogoHold: _demo, onHaveAccount: _haveAccount),
        ObScreen.signup => SignupView(flow: _f),
        ObScreen.hello => _Hello(flow: _f),
        ObScreen.home => const SizedBox.shrink(),
        ObScreen.intro => OpeningIntro(flow: _f),
        ObScreen.opening => OpeningView(flow: _f),
        ObScreen.opened => _Opened(flow: _f),
        ObScreen.card => CardOrderView(flow: _f),
        ObScreen.cardDone => CardOnItsWay(flow: _f),
        ObScreen.login => LoginUsernameView(
          flow: _f,
          onClose: () =>
              _f.owner == PhoneOwner.migrate ? leaveUpdate(context, _f) : _f.pickOwner(PhoneOwner.fresh),
          onHelp: () {
            _f.tourFromHelp = true;
            _f.go(ObScreen.tour);
          },
        ),
        ObScreen.checking => CheckingView(flow: _f),
        ObScreen.loginPin => LoginPinView(flow: _f),
        ObScreen.loginFaceId => LoginFaceIdView(flow: _f),
        ObScreen.tour => HowItWorksView(
          name: _f.ownerName,
          onBack: _tourBack,
          onStart: () => _f.go(ObScreen.login),
        ),
        ObScreen.update => UpdateLoginView(flow: _f),
        ObScreen.allSet => AllSetView(flow: _f),
        ObScreen.returning => ReturningView(
          flow: _f,
          onLogoHold: _demo,
          // Paying from the greeting logs in; Home shows the same account.
          onScanPay: () => startScanPay(context, flow: _f, account: _accountFor(_f.fullName), onLoggedIn: _f.loggedIn),
        ),
      },
    ),
  );
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.flow, required this.onLogoHold, required this.onHaveAccount});
  final Onboarding flow;
  final VoidCallback onLogoHold;
  final VoidCallback onHaveAccount;

  @override
  Widget build(BuildContext context) => ObMoment(
    top: ObLogo(width: 96, onHold: onLogoHold),
    gap: 26,
    title: 'Welcome to',
    accent: '${Brand.app}',
    text: 'Banking that moves with you.',
    button: 'Get started',
    onButton: () {
      flow.signStep = SignStep.name;
      flow.go(ObScreen.signup);
    },
    secondary: 'I already have an account',
    onSecondary: onHaveAccount,
    topGap: 130,
  );
}

/// "Hi Mariah! You're in."
class _Hello extends StatelessWidget {
  const _Hello({required this.flow});
  final Onboarding flow;

  @override
  Widget build(BuildContext context) => ObMoment(
    top: const ObCheck(),
    title: 'Hi ${flow.greetName}!',
    accent: 'You’re in.',
    text: 'You’re a ${Brand.app} member. Look around, then open an account when you’re ready to send, pay or save.',
    button: 'Go to Home',
    onButton: () {
      flow.stage = HomeStage.zero;
      flow.go(ObScreen.home);
    },
  );
}

/// "Congratulations, Mariah! Your account is ready."
class _Opened extends StatelessWidget {
  const _Opened({required this.flow});
  final Onboarding flow;

  @override
  Widget build(BuildContext context) {
    final n = flow.nominees;
    return ObMoment(
      topGap: 80,
      top: const ObCheck(),
      title: 'Congratulations,',
      accent: '${flow.greetName}!',
      text: 'Your account is ready.',
      extra: ReadOut([
        ('Account', Onboarding.accountType),
        ('Account number', Onboarding.accountNumber),
        (n.length > 1 ? 'Nominees' : 'Nominee', [for (final x in n) '${firstName(x.name)} ${x.share}%'].join(', ')),
      ]),
      button: 'Go to Home',
      onButton: () => flow.go(ObScreen.home),
    );
  }
}

/// Only what My Profile actually changed (a name edited before the account
/// mustn't hide the NID's name after it). Null: untouched.
class _ProfileEdits {
  _ProfileEdits(this.run);
  final int run;
  String? name;
  String? callName;
  String? address;
  ({String? value})? email;
  ({ImageProvider? value})? photo;
  ({String? value})? tfn;

  void take(SettingsState s) {
    final o = s.profile;
    if (s.name != o.name) name = s.name;
    if (s.callName != o.callName) callName = s.callName;
    if (s.address != o.address) address = s.address;
    if (s.email != o.email) email = (value: s.email);
    if (s.photo != o.photo) photo = (value: s.photo);
    if (s.tfn != o.tfn) tfn = (value: s.tfn);
  }
}
