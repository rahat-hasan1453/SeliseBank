import 'package:flutter/material.dart';

import 'app_scope.dart';
import 'design_system/design_system.dart';
import 'brand/feature_flags.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/home/home_skeleton.dart';
import 'features/home/home_frost.dart';
import 'features/home/home_hybrid.dart';
import 'features/onboarding/onboarding_flow.dart';
import 'features/onboarding/welcome_login.dart';
import 'features/splash/app_splash.dart';
import 'gallery/gallery_app.dart';
import 'gallery/widget_lab.dart';
import 'brand/brand_config.dart';

class PrimeNowApp extends StatefulWidget {
  /// Dark is the default Prime NOW theme.
  const PrimeNowApp({
    super.key,
    this.themeMode = ThemeMode.dark,
    this.onboarding = true,
    this.splash = false,
    this.welcome = false,
  });

  final ThemeMode themeMode;

  /// Starts on the onboarding demo's Welcome screen, which ends on Home.
  /// False opens Home directly (tests).
  final bool onboarding;

  /// Plays the launch animation ([AppSplash]) before the first screen. Off
  /// by default so tests and the demo build open straight in.
  final bool splash;

  /// Opens the frost Home behind Welcome (the pillar landing and its login
  /// page): Log In goes in. Off by default so tests open Home directly.
  final bool welcome;

  @override
  State<PrimeNowApp> createState() => _PrimeNowAppState();
}

class _PrimeNowAppState extends State<PrimeNowApp> {
  late final _settings = AppSettings(themeMode: widget.themeMode)
    ..apply()
    ..load();

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      settings: _settings,
      child: ListenableBuilder(
        listenable: _settings,
        builder: (context, _) => MaterialApp(
          title: Brand.app,
          // Animations: below Full the decorative loops stand still (they
          // follow disableAnimations); Off also zeroes every PNMotion time.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: MediaQuery.of(context).disableAnimations || !PNMotion.decorative),
            child: child!,
          ),
          debugShowCheckedModeBanner: false,
          // Colorful (the light slot) is Transparent with coloured app glyphs.
          theme: PNTheme.colorful(skin: _settings.skin),
          darkTheme: PNTheme.dark(skin: _settings.skin),
          // The app is dark only (the frost Home); the light themes stay in
          // the code for the gallery and the older Homes.
          themeMode: ThemeMode.dark,
          // Switching Transparent ⇄ Colorful cross-fades the colours.
          themeAnimationDuration: const Duration(milliseconds: 450),
          themeAnimationCurve: Curves.easeInOut,
          initialRoute: switch (Uri.base.fragment) {
            '/gallery' => '/gallery',
            '/widget-lab' => '/widget-lab',
            _ => '/',
          },
          onGenerateRoute: (s) => switch (s.name) {
            '/gallery' => MaterialPageRoute<void>(settings: s, builder: (_) => const GalleryApp()),
            '/widget-lab' => MaterialPageRoute<void>(settings: s, builder: (_) => const WidgetLab()),
            _ => RootRoute<void>(
              settings: s,
              builder: (_) {
                final home = FeatureFlags.layout == AppLayout.frost
                    ? (widget.welcome ? WelcomeGate(
                        home: (intro, pending, resume) =>
                            HomeFrost(intro: intro, pending: pending, resume: resume),
                      ) : const HomeFrost())
                    : FeatureFlags.layout == AppLayout.skeleton
                    ? const HomeSkeleton()
                    : FeatureFlags.layout == AppLayout.hybrid
                    ? const HomeHybrid()
                    : widget.onboarding
                    ? const OnboardingFlow()
                    : const DashboardScreen();
                return widget.splash ? AppSplash(child: home) : home;
              },
            ),
          },
        ),
      ),
    );
  }
}

/// The app's first screen, which can't be popped. A stray extra pop anywhere
/// (a double tap on a sheet's button, a timer firing after its sheet left)
/// then does nothing, instead of removing the last route and leaving a black
/// screen.
class RootRoute<T> extends MaterialPageRoute<T> {
  RootRoute({required super.builder, super.settings});

  @override
  RoutePopDisposition get popDisposition => RoutePopDisposition.doNotPop;

  // Refusing the pop is the point, so the base class (which completes the
  // route) isn't called.
  @override
  // ignore: must_call_super
  bool didPop(T? result) => false;
}
