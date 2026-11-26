import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../nominees/nominee_screen.dart' show openNomineeManagement;
import '../onboarding/onboarding_ui.dart' show ReadOut;
import '../settings/settings_data.dart';
import '../settings/settings_screen.dart';
import '../sme/sme_data.dart';
import '../sme/sme_screen.dart' show openSme;
import 'business_mode.dart';

/// Business Security: the SME mPIN that opens the business (mPIN only: no
/// Face ID or Touch ID for business for now). No username: the login is
/// shared with personal.
class BusinessSecurityPage extends StatelessWidget {
  const BusinessSecurityPage({super.key, required this.settings});
  final SettingsState settings;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: smeBook,
    builder: (context, _) {
      return SettingsInnerPage(
        title: 'Business',
        accent: ' Security',
        children: [
          SettingsGroup(
            label: 'Open the business with',
            rows: [
              SettingsRow(
                glyph: PNGlyph.key,
                title: 'Change SME mPIN',
                line: 'The 6-digit PIN for $businessName',
                onTap: () => openSme(context, sme: smeBook, profile: settings.profile, start: SmePage.changeCurrent),
              ),
              SettingsRow(
                glyph: PNGlyph.lock,
                title: 'Forgot SME mPIN',
                line: 'Set a new one with a code to your mobile',
                onTap: () => openSme(context, sme: smeBook, profile: settings.profile, start: SmePage.reset),
              ),
            ],
          ),
        ],
      );
    },
  );
}

/// Business profile: what opening the business collected, by group.
class BusinessProfilePage extends StatelessWidget {
  const BusinessProfilePage({super.key, required this.settings});
  final SettingsState settings;

  static String _masked(String? tin) {
    if (tin == null || tin.length < 4) return '—';
    return '•••• •••• ${tin.substring(tin.length - 4)}';
  }

  /// A row's details, as opening the business collected them.
  void _show(BuildContext context, String title, List<(String, String)> rows) => showGlassSheet<void>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: PNTypography.titleL.copyWith(color: ctx.pn.colors.textPrimary)),
        const SizedBox(height: 14),
        ReadOut(rows),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final b = smeBook.current!;
    final tin = _masked(b.tin);
    final kind = b.type ?? '—';
    final address = b.address ?? '—';
    return SettingsInnerPage(
      title: 'Business',
      accent: ' Profile',
      children: [
        SettingsGroup(
          label: 'Business',
          rows: [
            SettingsRow(
              glyph: PNGlyph.briefcase,
              title: 'Name',
              line: b.name,
              onTap: () => _show(context, 'Name', [('Business name', b.name), ('As on', 'Trade licence')]),
            ),
            SettingsRow(
              glyph: PNGlyph.layers,
              title: 'Kind of business',
              line: kind,
              onTap: () => _show(context, 'Kind of business', [
                ('Kind', kind),
                ('People working', b.staff ?? '—'),
              ]),
            ),
            SettingsRow(
              glyph: PNGlyph.mapPin,
              title: 'Address',
              line: address,
              onTap: () => _show(context, 'Address', [('Business address', address)]),
            ),
          ],
        ),
        SettingsGroup(
          label: 'Registration',
          rows: [
            SettingsRow(
              glyph: PNGlyph.fileText,
              title: 'Business TIN',
              line: tin,
              onTap: () => _show(context, 'Business TIN', [('TIN', tin)]),
            ),
            SettingsRow(
              glyph: PNGlyph.fileText,
              title: 'Trade licence',
              line: 'Valid until 30 Jun 2027',
              onTap: () => _show(context, 'Trade licence', [
                ('File', b.licence?.name ?? '—'),
                ('Valid until', '30 Jun 2027'),
              ]),
            ),
            SettingsRow(
              glyph: PNGlyph.fileText,
              title: 'BIN certificate',
              line: b.bin?.name ?? '—',
              onTap: () => _show(context, 'BIN certificate', [('File', b.bin?.name ?? '—')]),
            ),
          ],
        ),
        SettingsGroup(
          label: 'People',
          rows: [
            SettingsRow(
              glyph: PNGlyph.user,
              title: 'Owner',
              line: '${settings.profile.name} · your personal profile',
              onTap: () => _show(context, 'Owner', [
                ('Name', settings.profile.name),
                ('Mobile', settings.profile.maskedPhone),
              ]),
            ),
            SettingsRow(
              glyph: PNGlyph.users,
              title: 'Nominees',
              line: b.sameNominees == false
                  ? '${b.nominees.length} ${b.nominees.length == 1 ? 'nominee' : 'nominees'}'
                  : 'The same as your personal account',
              onTap: () => openNomineeManagement(context, hasAccount: true),
            ),
          ],
        ),
      ],
    );
  }
}
