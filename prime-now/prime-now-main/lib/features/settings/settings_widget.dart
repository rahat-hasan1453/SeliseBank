import 'package:flutter/material.dart';

import '../../app_scope.dart';
import '../../design_system/design_system.dart';
import '../account/account_state.dart';
import '../dashboard/data/home_controller.dart' show TileSize;
import '../dashboard/widgets/onboarding_header.dart' show OpeningSteps;
import '../nominees/nominee_data.dart' show nomineeBook;
import 'settings_data.dart';
import 'settings_screen.dart' show transactionNominees;

/// What the Settings widget asks Home to open: the page, one of its inner
/// pages, or one of its two buttons.
abstract final class SettingsAction {
  static const accountDetails = 'Account details';
  static const nominees = 'Nominees';
  static const security = 'Security';
  static const preferences = 'Preferences';
  static const help = 'Help and legal';
  static const profile = 'My profile';
  static const qr = 'My QR';
  static const openAccount = 'Open your account';
  static const resume = 'Finish opening';
}

/// What the S widget shows: the first that applies.
enum SettingsNudge { openAccount, finishOpening, faceId, nominee, allSet }

/// [nominees]: the Transaction Account's (default: the profile's).
SettingsNudge settingsNudge(SettingsState s, {List<(String, int)>? nominees}) {
  final p = s.profile;
  return switch (p.stage) {
    SettingsStage.noAccount => SettingsNudge.openAccount,
    SettingsStage.opening => SettingsNudge.finishOpening,
    SettingsStage.open when !s.biometricOn && s.available.isNotEmpty => SettingsNudge.faceId,
    SettingsStage.open when (nominees ?? p.nominees).isEmpty => SettingsNudge.nominee,
    SettingsStage.open => SettingsNudge.allSet,
  };
}

/// "4:30 PM, 13 Oct" from the profile's "4:30 PM, 13 Oct 2026".
String shortLastLogin(String s) => s.replaceFirst(RegExp(r' \d{4}$'), '');

/// Settings on Home, from the same profile and status lines as the App
/// Settings page, so the two never disagree; it follows every change made
/// there. S: the one thing worth doing (finish opening, Face ID, a nominee)
/// or All set. M: the page's header with My profile and My QR. L: that,
/// then Account details, Nominees, Security and Preferences. Log out,
/// Account services and switches stay on the page.
class SettingsWidget extends StatelessWidget {
  const SettingsWidget({
    super.key,
    required this.size,
    required this.settings,
    required this.account,
    required this.open,
  });

  final TileSize size;
  final SettingsState settings;
  final AccountState account;

  /// Opens the page (null) or a [SettingsAction].
  final void Function([String? action]) open;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([settings, account, nomineeBook]),
    builder: (context, _) => switch (size) {
      TileSize.s || TileSize.icon => _small(context),
      TileSize.m => _Card(onTap: open, child: _header(context, buttons: true)),
      TileSize.l => _large(context),
    },
  );

  SettingsProfile get _p => settings.profile;

  // ── S ──

  Widget _small(BuildContext context) {
    final c = context.pn.colors;
    final nudge = settingsNudge(settings, nominees: transactionNominees(account));
    final title = PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15);
    final line = PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5);
    switch (nudge) {
      case SettingsNudge.openAccount || SettingsNudge.finishOpening:
        final finishing = nudge == SettingsNudge.finishOpening;
        return _Card(
          onTap: () => open(finishing ? SettingsAction.resume : SettingsAction.openAccount),
          label: finishing ? 'Finish opening, ${_p.openingDone} of 6 steps' : 'Open your account',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Avatar(initials: _p.initials, size: 40, ring: false),
              const Spacer(),
              Text(finishing ? 'Finish opening' : 'Open your account', style: title),
              const SizedBox(height: 8),
              OpeningSteps(done: _p.openingDone, total: 6, width: null),
              const SizedBox(height: 6),
              Text(finishing ? '${_p.openingDone} of 6 steps' : 'About 5 minutes', style: line),
            ],
          ),
        );
      case SettingsNudge.faceId || SettingsNudge.nominee:
        final face = nudge == SettingsNudge.faceId;
        // The phone's own biometric (Face ID first).
        final bio = settings.available.isEmpty ? Biometric.face : settings.available.first;
        final glyph = face ? (bio == Biometric.touch ? PNGlyph.fingerprint : PNGlyph.scanFace) : PNGlyph.users;
        final t = face ? 'Turn on ${bio.label}' : 'Add a nominee';
        final l = face ? 'Faster, safer login' : 'Protect your savings';
        return _Card(
          onTap: () => open(face ? SettingsAction.security : SettingsAction.nominees),
          edge: _amber,
          label: '$t. $l',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _GlyphCell(glyph, color: _amber),
              const Spacer(),
              Text(t, style: title),
              const SizedBox(height: 2),
              Text(l, style: line),
            ],
          ),
        );
      case SettingsNudge.allSet:
        return _Card(
          onTap: open,
          label: 'Settings. Last login ${shortLastLogin(_p.lastLogin)}. All set',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Avatar(initials: _p.initials, size: 40, ring: true),
              const Spacer(),
              Text('Last login', style: line),
              Text(shortLastLogin(_p.lastLogin), style: title),
              const SizedBox(height: 6),
              Row(
                children: [
                  PNIcon(PNGlyph.shield, size: 15, color: c.accentWord),
                  const SizedBox(width: 5),
                  Text('All set', style: PNTypography.caption1Semi.copyWith(color: c.accentWord)),
                ],
              ),
            ],
          ),
        );
    }
  }

  // ── M / L header ──

  Widget _header(BuildContext context, {required bool buttons, bool seeAll = false}) {
    final c = context.pn.colors;
    final has = _p.hasAccount;
    final row = PNPressable(
      onTap: open,
      scale: .98,
      semanticLabel: 'App Settings',
      child: Row(
        children: [
          _Avatar(initials: _p.initials, size: 40, ring: has),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  has ? _p.name : 'Hi, ${_p.callName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                ),
                Text(
                  has
                      ? '${account.simplified ? 'Simplified' : 'Regular'} account · ••${account.last4}'
                      : _p.maskedPhone,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (seeAll)
            Text('See all ›', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary))
          else
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'App '),
                  TextSpan(
                    text: 'Settings',
                    style: TextStyle(color: c.accentWord),
                  ),
                  const TextSpan(text: ' ›'),
                ],
              ),
              style: PNTypography.caption1Semi.copyWith(color: c.textSecondary),
            ),
        ],
      ),
    );
    if (!buttons) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        const Spacer(),
        if (has)
          Row(
            children: [
              Expanded(
                child: _Pill(glyph: PNGlyph.user, label: 'My profile', onTap: () => open(SettingsAction.profile)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Pill(glyph: PNGlyph.qrCode, label: 'My QR', onTap: () => open(SettingsAction.qr)),
              ),
            ],
          )
        else
          _Pill(
            glyph: PNGlyph.arrowRight,
            label: _p.stage == SettingsStage.opening ? 'Finish opening · ${_p.openingDone} of 6' : 'Open your account',
            onTap: () => open(_p.stage == SettingsStage.opening ? SettingsAction.resume : SettingsAction.openAccount),
          ),
      ],
    );
  }

  // ── L ──

  Widget _large(BuildContext context) {
    final p = _p;
    final theme = (AppScope.maybeOf(context)?.appTheme ?? AppTheme.transparent).label;
    final skin = (AppScope.maybeOf(context)?.skin ?? PNSkin.purple).label;
    final rows = p.hasAccount
        ? [
            _Row(
              glyph: PNGlyph.bank,
              title: 'Account details',
              line: '••${account.last4} · number, branch and limits',
              onTap: () => open(SettingsAction.accountDetails),
            ),
            _Row(
              glyph: PNGlyph.users,
              title: 'Nominees',
              line: nomineesLine(transactionNominees(account)),
              onTap: () => open(SettingsAction.nominees),
            ),
            _Row(
              glyph: PNGlyph.shield,
              title: 'Security',
              line: settings.securityLine,
              onTap: () => open(SettingsAction.security),
            ),
            _Row(
              glyph: PNGlyph.sliders,
              title: 'Preferences',
              line: settings.preferencesLine(theme, skin),
              onTap: () => open(SettingsAction.preferences),
            ),
          ]
        : [
            if (p.stage == SettingsStage.opening)
              _Row(
                glyph: PNGlyph.arrowRight,
                title: 'Finish opening your account',
                middle: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: OpeningSteps(done: p.openingDone, total: 6, width: null),
                ),
                line: '${p.openingDone} of 6 done · Next: ${p.openingNext}',
                onTap: () => open(SettingsAction.resume),
              )
            else
              _Row(
                glyph: PNGlyph.plus,
                title: 'Open your account',
                line: 'About 5 minutes · your NID and a selfie',
                onTap: () => open(SettingsAction.openAccount),
              ),
            _Row(
              glyph: PNGlyph.sliders,
              title: 'Preferences',
              line: settings.preferencesLine(theme, skin),
              onTap: () => open(SettingsAction.preferences),
            ),
            _Row(
              glyph: PNGlyph.helpCircle,
              title: 'Help and legal',
              line: 'FAQ, security tips, policies',
              onTap: () => open(SettingsAction.help),
            ),
          ];
    return _Card(
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 108, child: _header(context, buttons: true, seeAll: true)),
          const SizedBox(height: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: rows,
            ),
          ),
        ],
      ),
    );
  }
}

const _amber = Color(0xFFF5A524);

class _Card extends StatelessWidget {
  const _Card({required this.child, this.onTap, this.edge, this.label});
  final Widget child;
  final VoidCallback? onTap;
  final Color? edge;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final card = PNCard(padding: const EdgeInsets.fromLTRB(14, 14, 14, 14), onTap: onTap, child: child);
    final framed = edge == null
        ? card
        : DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(PNRadius.card),
              border: Border.all(color: edge!.withValues(alpha: .85), width: 1.5),
            ),
            child: card,
          );
    return label == null ? framed : Semantics(label: label, button: true, child: framed);
  }
}

/// The page's initials avatar; the green ring once the account is open.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.initials, required this.size, required this.ring});
  final String initials;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(ring ? 2 : 0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: ring ? Border.all(color: c.accentWord, width: 1.8) : null,
      ),
      child: Container(
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFF6B8CB)),
        child: Center(
          child: Text(
            initials,
            style: PNTypography.caption1Semi.copyWith(color: PNPalette.ink, fontSize: size * .34),
          ),
        ),
      ),
    );
  }
}

class _GlyphCell extends StatelessWidget {
  const _GlyphCell(this.glyph, {this.color});
  final PNGlyph glyph;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), color: c.textPrimary.withValues(alpha: .1)),
      child: Center(child: PNIcon(glyph, size: 18, color: color ?? c.textPrimary)),
    );
  }
}

/// A glass pill: the page's My profile / My QR.
class _Pill extends StatelessWidget {
  const _Pill({required this.glyph, required this.label, required this.onTap});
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
        height: 40,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.white.withValues(alpha: c.isDark ? .11 : .55),
          border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PNIcon(glyph, size: 16, color: c.textPrimary),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The page's row, compact: icon cell, title, status line, chevron.
class _Row extends StatelessWidget {
  const _Row({required this.glyph, required this.title, required this.line, required this.onTap, this.middle});
  final PNGlyph glyph;
  final String title;
  final String line;
  final VoidCallback onTap;
  final Widget? middle;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '$title, $line',
      child: ColoredBox(
        color: Colors.transparent,
        child: Row(
          children: [
            _GlyphCell(glyph),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14.5)),
                  ?middle,
                  Text(
                    line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}
