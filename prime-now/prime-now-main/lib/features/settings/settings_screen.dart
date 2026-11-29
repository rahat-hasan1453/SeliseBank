import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_scope.dart';
import '../../design_system/design_system.dart';
import '../account/account_state.dart';
import '../account/my_qr_card.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../dashboard/widgets/onboarding_header.dart' show OpeningSteps;
import '../nominees/nominee_data.dart';
import '../nominees/nominee_screen.dart' show PhotoNeededTag, openNomineeManagement;
import '../onboarding/onboarding_ui.dart';
import '../savings/savings_data.dart' show savingsBook;
import '../services/services_screen.dart' show AccountServicesPage;
import '../transfer/flow_ui.dart';
import 'profile_screen.dart';
import 'settings_data.dart';
import 'security_screen.dart';
import '../business/business_mode.dart' show businessLast4, businessName, inBusiness;
import '../business/business_settings.dart';
import '../business/business_ui.dart' show BusinessSeal;
import '../../brand/brand_config.dart';

export 'security_screen.dart' show SecurityPage;

/// Opens Settings over Home as a full page; ✕ closes it.
Future<void> openSettings(
  BuildContext context, {
  required AccountState account,
  required SettingsState settings,
  required VoidCallback onAccountDetails,
  required VoidCallback onLogout,
  VoidCallback? onOpenAccount,
  VoidCallback? onResume,
  VoidCallback? onOpenSavings,
}) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    transitionDuration: PNMotion.sheetIn,
    reverseTransitionDuration: PNMotion.base,
    pageBuilder: (_, a, _) => SlideTransition(
      position: Tween(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
      child: SettingsView(
        account: account,
        settings: settings,
        onAccountDetails: onAccountDetails,
        onLogout: onLogout,
        onOpenAccount: onOpenAccount,
        onResume: onResume,
        onOpenSavings: onOpenSavings,
      ),
    ),
  ),
);

/// The app's look: Transparent (dark glass) or Colorful (light).
/// The Theme row: the current theme, and a tap opens the Theme sheet
/// (Transparent or Colorful, styled like the Language sheet). Preferences and
/// the Home Customize sheet both use it, so there's one look.
class ThemeRow extends StatelessWidget {
  const ThemeRow({super.key});

  @override
  Widget build(BuildContext context) => SettingsRow(
    glyph: PNGlyph.palette,
    title: 'Theme',
    value: _themeOf(context).label,
    onTap: () => _choose<AppTheme>(
      context,
      title: 'Theme',
      items: [
        (value: AppTheme.transparent, title: 'Transparent', line: 'Clear glass app icons', tag: null),
        (value: AppTheme.colorful, title: 'Colorful', line: 'The same glass, with app icons in colour', tag: null),
      ],
      current: _themeOf(context),
      onPick: (t) => AppScope.maybeOf(context)?.appTheme = t,
    ),
  );
}

AppTheme _themeOf(BuildContext context) => AppScope.maybeOf(context)?.appTheme ?? AppTheme.transparent;

/// "App Settings": who you are, then your account, this app, help, and log out.
class SettingsView extends StatelessWidget {
  const SettingsView({
    super.key,
    required this.account,
    required this.settings,
    required this.onAccountDetails,
    required this.onLogout,
    this.onOpenAccount,
    this.onResume,
    this.onOpenSavings,
  });

  final AccountState account;
  final SettingsState settings;

  /// The My Account sheet (the same one as Home's).
  final VoidCallback onAccountDetails;

  /// After the confirm: back to the login.
  final VoidCallback onLogout;

  /// Before the account: open it (stage 0) or resume opening (stage 0.x).
  final VoidCallback? onOpenAccount;
  final VoidCallback? onResume;

  /// My Savings (Account Services' "Open a savings").
  final VoidCallback? onOpenSavings;

  /// Closes Settings, then goes on into account opening.
  void _closeThen(BuildContext context, VoidCallback? then) {
    Navigator.of(context).pop();
    then?.call();
  }

  /// The Transaction Account's nominees; a red tag while photos are missing.
  /// (The Settings widget shows the same line, from [transactionNominees].)
  Widget _nomineesRow(BuildContext context) {
    final book = nomineeBook;
    syncTransactionAccount(account);
    final accounts = book.accounts(savingsBook);
    final txn = book.setFor(accounts.first);
    final missing = book.missingPhotos(accounts).length;
    return SettingsRow(
      glyph: PNGlyph.users,
      title: 'Nominees',
      line: nomineesLine([for (final s in txn) (book.people[s.person]!.name, s.share)]),
      // Business nominees can't be saved without their photos: never a tag there.
      footer: missing == 0 || inBusiness
          ? null
          : PhotoNeededTag(missing == 1 ? '1 photo needed' : '$missing photos needed'),
      onTap: () => openNomineeManagement(context, hasAccount: settings.profile.hasAccount),
    );
  }

  /// "YOUR ACCOUNT": the account's rows once it's open; before, one row back
  /// into opening it.
  List<Widget> _accountRows(BuildContext context) {
    final p = settings.profile;
    return switch (p.stage) {
      SettingsStage.noAccount => [
        SettingsRow(
          glyph: PNGlyph.plus,
          title: 'Open your account',
          line: 'About 5 minutes · your NID and a selfie',
          onTap: () => _closeThen(context, onOpenAccount),
        ),
      ],
      SettingsStage.opening => [
        SettingsRow(
          glyph: PNGlyph.arrowRight,
          title: 'Finish opening your account',
          middle: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: OpeningSteps(done: p.openingDone, total: 6, width: null),
          ),
          line: '${p.openingDone} of 6 done · Next: ${p.openingNext}',
          onTap: () => _closeThen(context, onResume),
        ),
      ],
      SettingsStage.open => [
        SettingsRow(
          glyph: PNGlyph.bank,
          title: 'Account details',
          line: '•• ${account.last4} · number, branch and limits',
          onTap: onAccountDetails,
        ),
        _nomineesRow(context),
        SettingsRow(
          glyph: PNGlyph.fileText,
          title: 'Account services',
          line: 'Certificates, monthly interest, tax return',
          onTap: () =>
              _inner(context, AccountServicesPage(settings: settings, account: account, onOpenSavings: onOpenSavings)),
        ),
        SettingsRow(
          glyph: PNGlyph.store,
          title: 'Merchant management',
          line: 'Merchants linked to your account',
          onTap: () {},
        ),
      ],
    };
  }

  void _inner(BuildContext context, Widget page) =>
      Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => ObPage(child: page)));

  Future<void> _logout(BuildContext context) async {
    final ok = await showPNAlert(
      context,
      title: 'Log out of ${Brand.app}?',
      message: 'You’ll need ${settings.profile.biometric} or your mPIN to get back in.',
      confirmLabel: 'Log out',
    );
    if (ok != true || !context.mounted) return;
    Navigator.of(context).pop();
    onLogout();
  }

  @override
  Widget build(BuildContext context) {
    final p = settings.profile;
    return ObPage(
      child: Column(
        children: [
          // Business shows itself in the seal and name below: no chip here.
          FlowHeader(
            title: 'App',
            accent: ' Settings',
            onClose: () => Navigator.of(context).maybePop(),
            business: false,
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: Listenable.merge([settings, account, nomineeBook]),
              builder: (context, _) => ListView(
                key: const PageStorageKey('settings'),
                padding: EdgeInsets.fromLTRB(PNSpace.edge, 12, PNSpace.edge, MediaQuery.paddingOf(context).bottom + 24),
                children: [
                  _ProfileBlock(
                    settings: settings,
                    account: account,
                    onProfile: () => inBusiness
                        ? _inner(context, BusinessProfilePage(settings: settings))
                        : openMyProfile(
                            context,
                            settings: settings,
                            // Into account opening: My Profile and Settings both close.
                            onOpenAccount: () {
                              Navigator.of(context).pop();
                              _closeThen(context, onOpenAccount);
                            },
                            onResume: () {
                              Navigator.of(context).pop();
                              _closeThen(context, onResume);
                            },
                          ),
                    onQr: () => inBusiness
                        ? showMyQr(context, name: businessName, last4: businessLast4, merchant: true)
                        : showMyQr(context, name: settings.name, last4: account.last4, data: account.payLink()),
                  ),
                  SettingsGroup(label: 'Your account', rows: _accountRows(context)),
                  SettingsGroup(
                    label: 'This app',
                    rows: [
                      if (inBusiness)
                        SettingsRow(
                          glyph: PNGlyph.shield,
                          title: 'Security',
                          line: 'SME mPIN',
                          onTap: () => _inner(context, BusinessSecurityPage(settings: settings)),
                        )
                      else
                        SettingsRow(
                          glyph: PNGlyph.shield,
                          title: 'Security',
                          line: settings.securityLine,
                          onTap: () => _inner(context, SecurityPage(settings: settings)),
                        ),
                      SettingsRow(
                        glyph: PNGlyph.sliders,
                        title: 'Preferences',
                        // Business has one look: no skin in its line.
                        line: inBusiness
                            ? settings.preferencesLine(_themeOf(context).label, null)
                            : settings.preferencesLine(
                                _themeOf(context).label,
                                (AppScope.maybeOf(context)?.skin ?? PNSkin.purple).label,
                              ),
                        onTap: () => _inner(context, PreferencesPage(settings: settings)),
                      ),
                    ],
                  ),
                  SettingsGroup(
                    rows: [
                      SettingsRow(
                        glyph: PNGlyph.helpCircle,
                        title: 'Help and legal',
                        line: 'FAQ, security tips, policies',
                        onTap: () => _inner(context, const HelpPage()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),
                  Center(child: _LogoutButton(onTap: () => _logout(context))),
                  const SizedBox(height: 14),
                  _Muted('Last login ${p.lastLogin}'),
                  const SizedBox(height: 2),
                  const _Muted(appVersion),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Avatar with its green ring, name, tier · account, then My profile and My QR.
class _ProfileBlock extends StatelessWidget {
  const _ProfileBlock({required this.settings, required this.account, required this.onProfile, required this.onQr});
  final SettingsState settings;
  final AccountState account;
  final VoidCallback onProfile;
  final VoidCallback onQr;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final profile = settings.profile;
    final business = inBusiness;
    return Column(
      children: [
        if (business)
          const BusinessSeal(size: 76)
        else
          ProfileAvatar(size: 76, gap: 3, photo: settings.photo, initials: settings.initials),
        const SizedBox(height: 10),
        Text(
          business ? businessName : settings.displayName.toUpperCase(),
          textAlign: TextAlign.center,
          style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 22, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 2),
        Text(
          business
              ? 'SME account · •• $businessLast4 · Owner ${profile.name}'
              : profile.hasAccount
              ? '${account.simplified ? 'Simplified' : 'Regular'} account · •• ${account.last4}'
              : 'No account yet · ${profile.maskedPhone}',
          style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _PillButton(
                glyph: business ? PNGlyph.briefcase : PNGlyph.user,
                label: business ? 'Business profile' : 'My profile',
                onTap: onProfile,
              ),
            ),
            // There's no QR to share before the account is open.
            if (profile.hasAccount) ...[
              const SizedBox(width: 10),
              Expanded(
                child: _PillButton(glyph: PNGlyph.qrCode, label: business ? 'Merchant QR' : 'My QR', onTap: onQr),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// A glass pill with a glyph and a label.
class _PillButton extends StatelessWidget {
  const _PillButton({required this.glyph, required this.label, required this.onTap});
  final PNGlyph glyph;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .97,
      semanticLabel: label,
      child: Container(
        height: 46,
        decoration: _glass(c, radius: 23),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PNIcon(glyph, size: 17, color: c.textPrimary),
            const SizedBox(width: 8),
            Text(label, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

/// The clear glass of Settings' cards and pills (drawn by Flutter: native
/// glass doesn't belong in a scrolling list).
BoxDecoration _glass(PNColors c, {double radius = 20}) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  color: Colors.white.withValues(alpha: c.isDark ? .11 : .55),
  border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
);

/// An inset glass card of rows, with an optional uppercase label above it.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, this.label, required this.rows});
  final String? label;
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (label != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                label!.toUpperCase(),
                style: PNTypography.caption2Medium.copyWith(color: c.textSecondary, letterSpacing: 1.2),
              ),
            ),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: _glass(c),
            child: Column(
              children: [
                for (final (i, r) in rows.indexed) ...[
                  if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
                  r,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What a row ends with.
enum _End { chevron, external }

/// One Settings row: a 34pt icon tile, the title with a one-line status
/// under it, and a chevron (or ↗ for a website, a value, or a switch). The
/// whole row is the target, except on switch rows, where only the switch
/// flips (so scrolling can't flip it by accident).
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.glyph,
    required this.title,
    this.line,
    this.onTap,
    this.value,
    this.external = false,
    this.switchValue,
    this.onSwitch,
    this.middle,
    this.switchDimmed = false,
    this.tag,
    this.footer,
    this.disabled = false,
  });

  /// Something this phone can't do: dimmed, nothing on the right, no tap.
  final bool disabled;

  final PNGlyph glyph;
  final String title;
  final String? line;
  final VoidCallback? onTap;

  /// On the right, before the chevron ("English").
  final String? value;

  /// Opens a website: ↗ in the chevron's place.
  final bool external;

  /// A switch row: the switch's value, and what flipping it does.
  final bool? switchValue;
  final ValueChanged<bool>? onSwitch;

  /// Between the title and the line (a progress bar).
  final Widget? middle;

  /// The switch drawn faded (a setting the app can't turn back on).
  final bool switchDimmed;

  /// In the chevron's place (a small status tag).
  final Widget? tag;

  /// Under the line (a small red tag).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final end = external ? _End.external : _End.chevron;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: c.textPrimary.withValues(alpha: .1),
            ),
            child: Center(child: PNIcon(glyph, size: 18, color: c.textPrimary)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                ?middle,
                if (line != null)
                  Text(line!, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
                ?footer,
              ],
            ),
          ),
          if (disabled)
            const SizedBox()
          else if (switchValue != null)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Opacity(
                opacity: switchDimmed ? .45 : 1,
                child: CupertinoSwitch(value: switchValue!, activeTrackColor: c.accentWord, onChanged: onSwitch),
              ),
            )
          else if (tag != null)
            Padding(padding: const EdgeInsets.only(left: 8), child: tag)
          else ...[
            if (value != null)
              Padding(
                padding: const EdgeInsets.only(left: 8, right: 6),
                child: Text(value!, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
              ),
            PNIcon(
              end == _End.external ? PNGlyph.externalLink : PNGlyph.chevronRight,
              size: end == _End.external ? 15 : 16,
              color: c.textSecondary,
            ),
          ],
        ],
      ),
    );
    if (disabled) {
      return MergeSemantics(child: Opacity(opacity: .45, child: row));
    }
    // A switch row isn't a button (only the switch flips), unless it has
    // its own [onTap] (a setting that explains itself instead).
    if (switchValue != null && onTap == null) {
      return MergeSemantics(child: row);
    }
    return PNPressable(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick();
              onTap!();
            },
      scale: .99,
      semanticLabel: [title, ?line, ?value].join(', '),
      child: ColoredBox(color: Colors.transparent, child: row),
    );
  }
}

class _LogoutButton extends StatelessWidget {
  const _LogoutButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final danger = context.pn.colors.danger;
    return PNPressable(
      onTap: onTap,
      scale: .96,
      semanticLabel: 'Log out',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PNIcon(PNGlyph.logout, size: 18, color: danger),
            const SizedBox(width: 8),
            Text('Log out', style: PNTypography.bodySemi.copyWith(color: danger, fontSize: 15)),
          ],
        ),
      ),
    );
  }
}

class _Muted extends StatelessWidget {
  const _Muted(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: PNTypography.caption2.copyWith(color: context.pn.colors.textSecondary),
  );
}

/// An info glyph and a line of text, not boxed.
class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 14, 6, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: PNIcon(PNGlyph.info, size: 14, color: c.textSecondary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}

// ── Inner pages ──

/// An inner page: Back (no ✕), the title, and its groups.
class SettingsInnerPage extends StatelessWidget {
  const SettingsInnerPage({
    super.key,
    required this.title,
    required this.accent,
    required this.children,
    this.onTitleHold,
  });
  final String title;
  final String accent;
  final List<Widget> children;

  /// Demo builds: press and hold the title for the page's demo controls.
  final VoidCallback? onTitleHold;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FlowHeader(
        title: title,
        accent: accent,
        onClose: null,
        onBack: () => Navigator.of(context).maybePop(),
        onTitleHold: onTitleHold,
        business: false,
      ),
      Expanded(
        child: ListView(
          // Coming back from a flow opened here keeps the scroll.
          key: PageStorageKey(('inner', title, accent)),
          padding: EdgeInsets.fromLTRB(PNSpace.edge, 0, PNSpace.edge, MediaQuery.paddingOf(context).bottom + 24),
          children: children,
        ),
      ),
    ],
  );
}

/// "App Preferences": notifications, language, then the look: Appearance
/// and Skin as pictures of themselves.
class PreferencesPage extends StatelessWidget {
  const PreferencesPage({super.key, required this.settings});
  final SettingsState settings;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (context, _) => SettingsInnerPage(
      title: 'App',
      accent: ' Preferences',
      children: [
        SettingsGroup(
          rows: [
            SettingsRow(
              glyph: PNGlyph.bell,
              title: 'Notifications',
              line: '${settings.notifications ? 'On' : 'Off'} · change it in your phone’s Settings',
              external: true,
              onTap: () => showPNToast(context, 'Opens ${Brand.app} in your phone’s Settings'),
            ),
            SettingsRow(
              glyph: PNGlyph.globe,
              title: 'Language',
              value: settings.language.label,
              onTap: () => _choose<SettingsLanguage>(
                context,
                title: 'Language',
                items: [for (final l in SettingsLanguage.values) (value: l, title: l.label, line: l.line, tag: null)],
                current: settings.language,
                onPick: settings.setLanguage,
              ),
            ),
            const ThemeRow(),
          ],
        ),
        if (!inBusiness) const SettingsGroup(label: 'Bank', rows: [BrandDiscs()]),
        if (!inBusiness) const SettingsGroup(label: 'Skin', rows: [SkinDiscs()]),
        Builder(
          builder: (context) => SettingsGroup(
            rows: [
              SettingsRow(
                glyph: PNGlyph.layers,
                title: 'Glass style',
                value: (AppScope.maybeOf(context)?.glass ?? GlassLook.tinted).label,
                onTap: () => _inner(context, const GlassStylePage()),
              ),
              SettingsRow(
                glyph: PNGlyph.sparkles,
                title: 'Animations',
                line: 'How much the app moves',
                value: (AppScope.maybeOf(context)?.motion ?? MotionLevel.medium).label,
                onTap: () => _inner(context, const AnimationsPage()),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// A sheet with a title and a radio list; a tap picks and closes.
Future<void> _choose<T>(
  BuildContext context, {
  required String title,
  required List<Choice<T>> items,
  required T current,
  required ValueChanged<T> onPick,
}) => showGlassSheet<void>(
  context,
  builder: (ctx) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: PNTypography.titleL.copyWith(color: ctx.pn.colors.textPrimary)),
      const SizedBox(height: 12),
      ChoiceList<T>(
        items: items,
        current: current,
        onPick: (v) {
          onPick(v);
          Navigator.of(ctx).pop();
        },
      ),
    ],
  ),
);

/// "Help and Legal": each row opens primebank.com.bd.
class HelpPage extends StatelessWidget {
  const HelpPage({super.key});

  @override
  Widget build(BuildContext context) {
    SettingsRow web(PNGlyph g, String title) => SettingsRow(
      glyph: g,
      title: title,
      external: true,
      onTap: () => showPNToast(context, 'Opens $title on primebank.com.bd'),
    );
    return SettingsInnerPage(
      title: 'Help and',
      accent: ' Legal',
      children: [
        SettingsGroup(
          label: 'Learn',
          rows: [
            web(PNGlyph.info, 'About ${Brand.app}'),
            web(PNGlyph.helpCircle, 'FAQ'),
            web(PNGlyph.lightbulb, 'Security tips'),
          ],
        ),
        SettingsGroup(label: 'Legal', rows: [web(PNGlyph.lock, 'Privacy policy'), web(PNGlyph.fileText, 'Disclaimer')]),
        const _Note('These open on primebank.com.bd.'),
      ],
    );
  }
}

// ── My QR ──

/// The receive QR on its own: anyone can scan it to send money.
/// My QR, or the business's Merchant QR ([merchant]): customers scan it to
/// pay the business.
/// [data] is what the code carries (the account's pay link); without it, a
/// placeholder link.
Future<void> showMyQr(
  BuildContext context, {
  required String name,
  required String last4,
  bool merchant = false,
  String? data,
}) => showGlassSheet<void>(
  context,
  builder: (ctx) {
    final c = ctx.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(merchant ? 'Merchant QR' : 'My QR', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 4),
        Text(
          merchant ? 'Customers scan this to pay $name.' : 'Anyone can scan this to send you money.',
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 14),
        MyQrCard(name: name, last4: last4, payload: data),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: PNButton.secondary(
                label: 'Save image',
                expand: true,
                onPressed: () => showPNToast(ctx, 'Save image · coming soon'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PNButton(label: 'Share', expand: true, onPressed: () => showPNToast(ctx, 'Share · coming soon')),
            ),
          ],
        ),
      ],
    );
  },
);

/// The Transaction Account's nominees and shares, as the Nominees row and
/// the Settings widget show them.
List<(String, int)> transactionNominees(AccountState account) {
  final book = nomineeBook;
  syncTransactionAccount(account);
  final txn = book.setFor(book.accounts(savingsBook).first);
  return [for (final s in txn) (book.people[s.person]!.name, s.share)];
}

// ── Marketing (the developed build): skin circles, Glass style, Animations ──

void _inner(BuildContext context, Widget page) =>
    Navigator.of(context).push(CupertinoPageRoute<void>(builder: (_) => ObPage(child: page)));

/// Bank: the sample brands as circles of their own mark, the name under each.
/// Picking one re-brands the whole app (names, logo and colours): the pitch's
/// "this is your bank" moment.
class BrandDiscs extends StatelessWidget {
  const BrandDiscs({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.maybeOf(context);
    final current = settings?.brand ?? Brand.current;
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 11),
      child: Row(
        children: [
          for (final b in BrandConfig.all)
            Expanded(
              child: PNPressable(
                onTap: () {
                  if (settings == null || b == current) return;
                  settings.brand = b;
                  showPNToast(context, 'Now ${b.appName}');
                },
                scale: .96,
                semanticLabel: '${b.appName}${b == current ? ', selected' : ''}',
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: PNMotion.base,
                      width: 51,
                      height: 51,
                      padding: EdgeInsets.all(b == current ? 4 : 4.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: b == current ? Colors.white : Colors.white.withValues(alpha: .16),
                          width: b == current ? 2.5 : 1,
                        ),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [b.markTop, b.markBottom],
                          ),
                        ),
                        child: const Center(child: PNLogoMark(width: 24, color: Colors.white)),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      b.appName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Skin: four circles in the skins' own colours, the name under each; the
/// picked one has a white ring and a tick.
class SkinDiscs extends StatelessWidget {
  const SkinDiscs({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.maybeOf(context);
    final current = settings?.skin ?? PNSkin.purple;
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 11),
      child: Row(
        children: [
          for (final s in PNSkin.values)
            Expanded(
              child: PNPressable(
                // Never disabled (a disabled pressable dims to 40%): without an
                // AppScope (previews) a tap just does nothing.
                onTap: () => settings?.skin = s,
                scale: .96,
                semanticLabel: '${s.label} skin${s == current ? ', selected' : ''}',
                child: Column(
                  children: [
                    AnimatedContainer(
                      duration: PNMotion.base,
                      width: 51,
                      height: 51,
                      padding: EdgeInsets.all(s == current ? 4 : 4.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: s == current ? Colors.white : Colors.white.withValues(alpha: .16),
                          width: s == current ? 2.5 : 1,
                        ),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(shape: BoxShape.circle, gradient: s.colors.swatch),
                        child: s == current
                            ? const Center(child: PNIcon(PNGlyph.check, size: 20, color: Colors.white))
                            : null,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(s.label, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A picture of the setting: the page's own hero, cut into a rounded card.
class _Preview extends StatelessWidget {
  const _Preview({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: SizedBox(
      height: 209,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const OverflowBox(
            alignment: Alignment.topCenter,
            maxHeight: 900,
            maxWidth: 402,
            child: Padding(padding: EdgeInsets.only(top: 0), child: PNHeroBackground()),
          ),
          child,
        ],
      ),
    ),
  );
}

/// A glass list of choices with a green tick on the picked one, and a note.
class _Choices<T> extends StatelessWidget {
  const _Choices({required this.items, required this.current, required this.onPick, required this.note});
  final List<(T, String)> items;
  final T current;
  final ValueChanged<T> onPick;
  final String note;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          rows: [
            for (final (v, label) in items)
              PNPressable(
                onTap: () => onPick(v),
                scale: .99,
                semanticLabel: [label, if (v == current) 'selected'].join(', '),
                child: ColoredBox(
                  color: Colors.transparent,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 18, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            label,
                            style: PNTypography.bodySemi.copyWith(
                              color: c.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                        if (v == current) PNIcon(PNGlyph.check, size: 18, color: c.accentWord),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 14, 6, 0),
          child: Text(note, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5, height: 1.4)),
        ),
      ],
    );
  }
}

/// Glass style: a toolbar over the hero in the picked glass, Clear or Tinted.
class GlassStylePage extends StatelessWidget {
  const GlassStylePage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.maybeOf(context);
    final look = settings?.glass ?? GlassLook.tinted;
    return SettingsInnerPage(
      title: 'Glass style',
      accent: '',
      children: [
        const SizedBox(height: 14),
        _Preview(
          child: Center(
            child: AnimatedContainer(
              duration: PNMotion.base,
              width: 147,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                color: look == GlassLook.tinted
                    ? const Color(0xFF2A1A3E).withValues(alpha: .72)
                    : Colors.white.withValues(alpha: .16),
                border: Border.all(color: Colors.white.withValues(alpha: look == GlassLook.tinted ? .14 : .32)),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  PNIcon(PNGlyph.trash, size: 20, color: Colors.white),
                  PNIcon(PNGlyph.copy, size: 20, color: Colors.white),
                  PNIcon(PNGlyph.upload, size: 20, color: Colors.white),
                ],
              ),
            ),
          ),
        ),
        _Choices<GlassLook>(
          items: [for (final g in GlassLook.values) (g, g.label)],
          current: look,
          onPick: (g) => settings?.glass = g,
          note:
              'Choose how glass looks. Clear is more transparent, showing the content beneath. '
              'Tinted is more solid with more contrast, and smoother on older phones.',
        ),
      ],
    );
  }
}

/// Animations: a card rising over the hero, then Full, Medium or Off.
class AnimationsPage extends StatelessWidget {
  const AnimationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.maybeOf(context);
    final level = settings?.motion ?? MotionLevel.medium;
    return SettingsInnerPage(
      title: 'Animations',
      accent: '',
      children: [
        const SizedBox(height: 14),
        _Preview(child: _RisingCard(level: level)),
        _Choices<MotionLevel>(
          items: [for (final m in MotionLevel.values) (m, m.label)],
          current: level,
          onPick: (m) => settings?.motion = m,
          note:
              'Full plays every animation, including the decorative ones. Medium keeps page and sheet '
              'transitions and drops the rest, which is smoother on older phones. '
              'Off stops motion everywhere in the app.',
        ),
      ],
    );
  }
}

/// The Animations preview: a glass card rises over the hero again and again,
/// at the picked level. Full springs up with a little overshoot, Medium
/// slides plainly, Off stands still in place.
class _RisingCard extends StatefulWidget {
  const _RisingCard({required this.level});
  final MotionLevel level;

  @override
  State<_RisingCard> createState() => _RisingCardState();
}

class _RisingCardState extends State<_RisingCard> with SingleTickerProviderStateMixin {
  // Its own clock: the preview shows each level even while the app is on
  // another one.
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_RisingCard old) {
    super.didUpdateWidget(old);
    if (old.level != widget.level) _sync();
  }

  void _sync() {
    if (widget.level == MotionLevel.off) {
      _c
        ..stop()
        ..value = 1;
    } else {
      _c
        ..value = 0
        ..repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = context.pn.colors.skinColors;
    final full = widget.level == MotionLevel.full;
    // The rise takes the first part of each round, then the card rests.
    final rise = CurvedAnimation(
      parent: _c,
      curve: Interval(0, full ? .4 : .3, curve: full ? PNMotion.spring : Curves.easeOut),
    );
    Widget bar(double w, double a) => Container(
      width: w,
      height: 5,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: a),
        borderRadius: BorderRadius.circular(3),
      ),
    );
    final card = Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        color: Colors.white.withValues(alpha: .18),
        border: Border.all(color: Colors.white.withValues(alpha: .35)),
      ),
      padding: const EdgeInsets.fromLTRB(15, 18, 15, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          bar(95, 1),
          const SizedBox(height: 10),
          bar(63, .8),
          const SizedBox(height: 72),
          Container(
            height: 28,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(colors: [skin.cta, skin.cta, skin.ctaSoft]),
            ),
          ),
        ],
      ),
    );
    return AnimatedBuilder(
      animation: rise,
      builder: (context, child) => Stack(
        children: [
          Positioned(
            left: 67,
            right: 67,
            top: 54 + (1 - rise.value) * 160,
            height: 170,
            child: Opacity(opacity: full ? 1 : rise.value.clamp(0, 1), child: child),
          ),
        ],
      ),
      child: card,
    );
  }
}
