import 'package:flutter/material.dart';

import 'app.dart';
import 'brand/feature_flags.dart';
import 'design_system/design_system.dart';

/// The demo build: all three Home navigation versions in one app, picked on a
/// first screen. The small "Versions" tag at the very bottom of the screen comes back here.
///
///     flutter run -t lib/main_demo.dart
///     flutter build web --release -t lib/main_demo.dart
void main() => runApp(const DemoApp());

enum DemoVersion {
  frost(
    title: 'Frost (dark Home)',
    note: 'The navy hero over moving light, then a dark sheet of frosted cards.',
  ),
  hybrid(
    title: 'Hybrid (new Home)',
    note: 'Glass account cards with spending, quick actions, the card wallet and recent transactions.',
  ),
  grid(title: 'Tab bar + grid menu', note: 'The tab bar; More opens a panel of apps that grows out of it.'),
  wheel(title: 'Tab bar + wheel menu', note: 'The tab bar; More opens a wheel on the right edge. Drag to turn it.'),
  rail(
    title: 'Rail (skeleton)',
    note: 'No tab bar. Every app is on a slim rail; the account block folds as you scroll.',
  );

  const DemoVersion({required this.title, required this.note});

  final String title;
  final String note;

  /// Set the flags this version needs, before its app starts.
  void apply() {
    switch (this) {
      case DemoVersion.grid:
        FeatureFlags.layout = AppLayout.legacy;
        FeatureFlags.homeNav = HomeNavStyle.tabBar;
        FeatureFlags.moreMenu = MoreMenuStyle.grid;
      case DemoVersion.wheel:
        FeatureFlags.layout = AppLayout.legacy;
        FeatureFlags.homeNav = HomeNavStyle.tabBar;
        FeatureFlags.moreMenu = MoreMenuStyle.wheel;
      case DemoVersion.rail:
        FeatureFlags.layout = AppLayout.skeleton;
      case DemoVersion.hybrid:
        FeatureFlags.layout = AppLayout.hybrid;
      case DemoVersion.frost:
        FeatureFlags.layout = AppLayout.frost;
    }
  }
}

class DemoApp extends StatefulWidget {
  const DemoApp({super.key});

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> {
  DemoVersion? _version;

  void _pick(DemoVersion? v) {
    v?.apply();
    setState(() => _version = v);
  }

  @override
  Widget build(BuildContext context) {
    final v = _version;
    if (v == null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: PNTheme.dark(),
        home: _Picker(
          onPick: _pick,
          background: FeatureFlags.homeBackground,
          onBackground: (b) => setState(() => FeatureFlags.homeBackground = b),
        ),
      );
    }
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          // A new key per version, so each starts fresh.
          PrimeNowApp(key: ValueKey(v), onboarding: false),
          Positioned(
            bottom: 2,
            left: 0,
            right: 0,
            child: Center(child: _VersionsTag(onTap: () => _pick(null))),
          ),
        ],
      ),
    );
  }
}

/// A small tag at the bottom centre that goes back to the picker. It sits in the
/// strip below the tab bar (and the rail), where nothing else is.
class _VersionsTag extends StatelessWidget {
  const _VersionsTag({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Semantics(
        button: true,
        label: 'Versions',
        child: Container(
          width: 120,
          height: 22,
          alignment: Alignment.center,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(color: const Color(0x66000000), borderRadius: BorderRadius.circular(10)),
            child: const Text(
              'Versions',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 10,
                height: 1.3,
                color: Color(0xCCFFFFFF),
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Picker extends StatelessWidget {
  const _Picker({required this.onPick, required this.background, required this.onBackground});

  final ValueChanged<DemoVersion> onPick;

  /// Home's background, for every version.
  final HomeBackground background;
  final ValueChanged<HomeBackground> onBackground;

  static const _backgrounds = {
    HomeBackground.liquid: 'Liquid',
    HomeBackground.mesh: 'Mesh',
    HomeBackground.silk: 'Silk',
    HomeBackground.off: 'Off',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Scaffold(
      backgroundColor: c.canvas,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Home navigation',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: c.textPrimary),
                ),
                const SizedBox(height: 6),
                Text(
                  'Pick a version to try. The small "Versions" tag at the very bottom of the screen brings you back here.',
                  style: TextStyle(fontSize: 13, height: 1.5, color: c.textSecondary),
                ),
                const SizedBox(height: 24),
                for (final v in DemoVersion.values) ...[
                  _VersionCard(version: v, onTap: () => onPick(v)),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 12),
                Text(
                  'Home background',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.textPrimary),
                ),
                const SizedBox(height: 4),
                Text(
                  'Light, slowly moving colour under glass cards. Off keeps the dark canvas.',
                  style: TextStyle(fontSize: 12, height: 1.4, color: c.textSecondary),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in _backgrounds.entries)
                      PNPressable(
                        onTap: () => onBackground(e.key),
                        scale: .96,
                        semanticLabel: 'Background ${e.value}',
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                          decoration: BoxDecoration(
                            color: e.key == background ? c.textPrimary : c.panelFill,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: c.divider),
                          ),
                          child: Text(
                            e.value,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: e.key == background ? c.canvas : c.textPrimary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VersionCard extends StatelessWidget {
  const _VersionCard({required this.version, required this.onTap});

  final DemoVersion version;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: version.title,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.panelFill,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: c.divider),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.panelFill,
                border: Border.all(color: c.divider),
              ),
              child: Text(
                '${version.index + 1}',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.textPrimary),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    version.title,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.textPrimary),
                  ),
                  const SizedBox(height: 4),
                  Text(version.note, style: TextStyle(fontSize: 12, height: 1.4, color: c.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
