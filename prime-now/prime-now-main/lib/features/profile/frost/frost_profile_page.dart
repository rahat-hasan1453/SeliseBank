import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import '../../settings/settings_data.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import 'frost_my_profile_page.dart';
import 'frost_profile_widgets.dart';

/// Profile, from the photo at the top of Home.
///
/// Content follows the PrimeNOW UX Figma ("Profile Flow" → Settings): who
/// you are, My Profile and My QR, then Security, Account settings,
/// Language and Help, and Log out with the last login. The layout is the
/// app's own frost look: the photo centred between View profile and My QR over sparkles,
/// and the settings in one glass card. Figma's Theme row is left out: the
/// app is dark only.
class FrostProfilePage extends StatelessWidget {
  const FrostProfilePage({super.key});

  /// Resolves to true when the user picked My QR: the caller then shows
  /// Scan & Pay on its My QR tab.
  static Future<bool?> open(BuildContext context) => Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<bool>(
      transitionDuration: const Duration(milliseconds: 380),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, _, _) => const FrostProfilePage(),
      transitionsBuilder: (_, a, _, child) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: c,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, .04), end: Offset.zero).animate(c),
            child: child,
          ),
        );
      },
    ),
  );

  Future<void> _logout(BuildContext context) async {
    final ok = await showPNAlert(
      context,
      title: 'Log out?',
      message: 'You will need your mPIN to log back in.',
      confirmLabel: 'Log out',
      destructive: true,
    );
    if (ok != true || !context.mounted) return;
    Navigator.of(context).pop();
    showPNToast(context, 'Logged out (demo)');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: frostProfile,
    builder: (context, _) {
      final s = frostProfile;
      void soon(String what) => showPNToast(context, '$what · coming soon');
      return FrostFlowShell(
        title: '',
        backdrop: const _SparkleBackdrop(),
        onLeading: () => Navigator.of(context).pop(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          children: [
            // Who you are: the photo between View profile and My QR.
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _SideButton(
                  icon: HugeIcons.strokeRoundedUser,
                  label: 'View profile',
                  onTap: () => FrostMyProfilePage.open(context),
                ),
                const SizedBox(width: 26),
                FrostAvatar(photo: s.photo, initials: s.initials, size: 120),
                const SizedBox(width: 26),
                _SideButton(
                  icon: HugeIcons.strokeRoundedQrCode,
                  label: 'My QR',
                  // Back to Home, which opens Scan & Pay on its My QR tab.
                  onTap: () => Navigator.of(context).pop(true),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(s.displayName, textAlign: TextAlign.center, style: PNFrost.style(22, FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              '@${s.username}',
              textAlign: TextAlign.center,
              style: PNFrost.style(14, FontWeight.w600, color: const Color(0xFF9DB8FF)),
            ),
            const SizedBox(height: 4),
            Text(
              'Customer ID ${s.profile.customerId}',
              textAlign: TextAlign.center,
              style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted),
            ),
            const SizedBox(height: 28),
            const FrostLabel('Settings'),
            const SizedBox(height: 8),
            FrostGroup(
              children: [
                FrostSettingRow(
                  icon: HugeIcons.strokeRoundedShield01,
                  title: 'Security',
                  sub: s.securityLine,
                  onTap: () => soon('Security'),
                ),
                FrostSettingRow(
                  icon: HugeIcons.strokeRoundedSettings02,
                  title: 'Account settings',
                  sub: 'Limits, statements and notifications',
                  onTap: () => soon('Account settings'),
                ),
                FrostSettingRow(
                  icon: HugeIcons.strokeRoundedGlobe02,
                  title: 'Language',
                  trailing: _LanguageSwitch(value: s.language, onPick: s.setLanguage),
                ),
                FrostSettingRow(
                  icon: HugeIcons.strokeRoundedHelpCircle,
                  title: 'Help',
                  sub: 'FAQ, call us, chat',
                  onTap: () => soon('Help'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FrostCard(
              padding: EdgeInsets.zero,
              child: FrostSettingRow(
                icon: HugeIcons.strokeRoundedLogout03,
                title: 'Log out',
                sub: 'Last login ${s.profile.lastLogin}',
                tint: const Color(0xFFFF9A9A),
                trailing: const SizedBox.shrink(),
                onTap: () => _logout(context),
              ),
            ),
            const SizedBox(height: 18),
            Center(
              child: Text(appVersion, style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
            ),
          ],
        ),
      );
    },
  );
}

/// A glass circle beside the photo (View profile, My QR).
class _SideButton extends StatelessWidget {
  const _SideButton({required this.icon, required this.label, required this.onTap});

  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0x3DFFFFFF),
      ),
      child: Center(child: HugeIcon(icon: icon, size: 24, color: PNFrost.text)),
    ),
  );
}

/// The top of the page: a light blue glow with blurred blue glass objects,
/// placed, sized and tilted like the reference header's sparkles.
class _SparkleBackdrop extends StatelessWidget {
  const _SparkleBackdrop();

  // (asset, centre x as a share of width, top, width, tilt in degrees, blur)
  static const _bits = [
    ('bank', .37, 0.0, 118.0, -14.0, 3.5),
    ('safe', .88, -22.0, 78.0, 16.0, 3.5),
    ('money_bag', .70, 92.0, 58.0, 12.0, 1.8),
  ];

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF4A6FAE), Color(0xFF1A2C55), PNFrost.canvas],
        stops: [0.0, 0.5, 1.0],
      ),
    ),
    child: LayoutBuilder(
      builder: (context, box) => Stack(
        clipBehavior: Clip.none,
        children: [
          // The two soft dots on the left of the reference.
          for (final (fx, top, d, blur) in const [(.11, 84.0, 16.0, 4.0), (.20, 112.0, 26.0, 9.0)])
            Positioned(
              left: box.maxWidth * fx - d / 2,
              top: top,
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: Container(
                  width: d,
                  height: d,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xB32F5FC8)),
                ),
              ),
            ),
          for (final (name, fx, top, width, tilt, blur) in _bits)
            Positioned(
              left: box.maxWidth * fx - width / 2,
              top: top,
              width: width,
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                child: Transform.rotate(
                  angle: tilt * 3.14159 / 180,
                  child: Image.asset('assets/profile_frost/$name.png'),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// EN | বাং, the picked one in white.
class _LanguageSwitch extends StatelessWidget {
  const _LanguageSwitch({required this.value, required this.onPick});

  final SettingsLanguage value;
  final ValueChanged<SettingsLanguage> onPick;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: const Color(0x14FFFFFF),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0x1FFFFFFF)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (l, label) in [(SettingsLanguage.english, 'EN'), (SettingsLanguage.bangla, 'বাং')])
          PNPressable(
            onTap: () => onPick(l),
            semanticLabel: l.label,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 44,
              height: 30,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: l == value ? PNFrost.text : Colors.transparent,
                borderRadius: BorderRadius.circular(15),
              ),
              child: Text(
                label,
                style: PNFrost.style(13, FontWeight.w700, color: l == value ? const Color(0xFF0B1230) : PNFrost.textSoft),
              ),
            ),
          ),
      ],
    ),
  );
}
