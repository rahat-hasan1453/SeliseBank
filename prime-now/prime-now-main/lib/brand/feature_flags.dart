import '../design_system/components/pn_app_icon.dart';

/// Which Home the app opens.
enum AppLayout {
  /// The Home skeleton: a top bar, a folding account block, a rail of apps and
  /// placeholder sections. The starting point for the new Home.
  skeleton,

  /// The Home built so far: onboarding, the card pocket, widgets and the Dock.
  legacy,

  /// The Hybrid Home: glass Account / Loan / Deposit tabs, swipeable account
  /// cards with a spending line, quick actions, the card wallet and recent
  /// transactions, on the moving background with the floating tab bar.
  hybrid,

  /// The dark Home (Figma Homepage 270:28718): a navy hero over moving light,
  /// then a dark sheet of frosted cards.
  frost,
}

/// How Home is navigated.
enum HomeNavStyle {
  /// The floating tab bar with a More button (see [MoreMenuStyle]).
  tabBar,

  /// No tab bar: every app is an icon on a slim rail on the right edge.
  rail,
}

/// How the nav bar's More button shows the apps.
enum MoreMenuStyle {
  /// A wheel on the right edge that turns (drag) and snaps.
  wheel,

  /// The tab capsule grows into a panel of app tiles.
  grid,
}

/// Home's background (both the skeleton and the tab-bar Home).
enum HomeBackground {
  /// The skin's own canvas (dark).
  off,

  /// Light: pastel colours swirling like marbled liquid, with glass cards.
  liquid,

  /// Light: the brand's colours drifting as a mesh gradient, with glass cards.
  mesh,

  /// Light: one ribbon of the brand's colour folding across the top, with
  /// glass cards.
  silk,
}

/// Which apps this build offers. Apps that are off stay in the code but don't
/// show on Home, in App NOW or in Add Widget.
///
/// The generic banking app starts with the core money flows; a bank that
/// wants more (Savings, Loan…) turns them on here.
abstract final class FeatureFlags {
  /// The pitch build: Dashboard, Transfer, Bill Payment, Add Money, Recharge
  /// and Scan & Pay, plus what they need around them.
  static const core = {
    PNApp.transfer,
    PNApp.pay,
    PNApp.topup,
    PNApp.addmoney,
    PNApp.scan,
    PNApp.myQr,
    PNApp.transactions,
    PNApp.settings,
    PNApp.appnow,
  };

  /// Every app: what Prime NOW ships. Tests of the hidden features use this.
  static final all = PNApp.values.toSet();

  /// The apps in effect.
  static Set<PNApp> enabled = core;

  static bool on(PNApp app) => enabled.contains(app);

  /// The Home the app opens.
  static AppLayout layout = AppLayout.frost;

  /// The Home navigation in effect (legacy Home only).
  static HomeNavStyle homeNav = HomeNavStyle.tabBar;

  /// The More menu in effect (tab bar only).
  static MoreMenuStyle moreMenu = MoreMenuStyle.grid;

  /// Home's background.
  static HomeBackground homeBackground = HomeBackground.liquid;
}
