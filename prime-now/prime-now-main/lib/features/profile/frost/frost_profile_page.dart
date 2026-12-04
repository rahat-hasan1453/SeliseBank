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
/// app's own frost look: the photo and name centred, two icon tiles for the inner pages,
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
        closes: true,
        onLeading: () => Navigator.of(context).pop(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          children: [
            // Who you are, centred.
            Center(child: FrostAvatar(photo: s.photo, initials: s.initials, size: 112)),
            const SizedBox(height: 14),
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
            const SizedBox(height: 22),
            // The two inner pages: icon over label.
            Row(
              children: [
                Expanded(
                  child: _Tile(
                    icon: HugeIcons.strokeRoundedUser,
                    tint: const Color(0xFF9DB8FF),
                    title: 'My profile',
                    onTap: () => FrostMyProfilePage.open(context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Tile(
                    icon: HugeIcons.strokeRoundedQrCode,
                    tint: const Color(0xFF6FD6C4),
                    title: 'My QR',
                    // Back to Home, which opens Scan & Pay on its My QR tab.
                    onTap: () => Navigator.of(context).pop(true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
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
              tint: const Color(0xFFFF8A8A),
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

/// One of the two inner-page tiles: a tinted icon over its label.
class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.tint, required this.title, required this.onTap});

  final List<List<dynamic>> icon;
  final Color tint;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: title,
    child: FrostCard(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(shape: BoxShape.circle, color: tint.withValues(alpha: .14)),
            child: Center(child: HugeIcon(icon: icon, size: 22, color: tint)),
          ),
          const SizedBox(height: 10),
          Text(title, style: PNFrost.style(14.5, FontWeight.w600)),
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
