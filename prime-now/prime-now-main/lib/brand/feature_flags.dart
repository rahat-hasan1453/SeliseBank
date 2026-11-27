import '../design_system/components/pn_app_icon.dart';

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
}
