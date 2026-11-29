import 'package:flutter/cupertino.dart';

import '../../design_system/design_system.dart';
import '../account/account_state.dart';
import '../bills/otp_sheet.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../onboarding/onboarding_ui.dart';
import '../savings/savings_data.dart';
import '../settings/settings_data.dart';
import '../settings/settings_screen.dart' show SettingsGroup, SettingsInnerPage, SettingsRow;
import 'certificate_flow.dart';
import 'services_data.dart';
import 'services_ui.dart';
import 'tax_return_flow.dart';
import '../../brand/brand_config.dart';

/// "Account Services" (App Settings): monthly interest (off only), the four
/// certificates and the tax return upload. Only once the account is open:
/// reached without one, it closes back to Settings.
class AccountServicesPage extends StatefulWidget {
  const AccountServicesPage({
    super.key,
    required this.settings,
    required this.account,
    this.onOpenSavings,
    this.services,
    this.book,
  });

  final SettingsState settings;
  final AccountState account;
  final VoidCallback? onOpenSavings;

  /// Null: the app's [accountServices] and [savingsBook] (tests give their own).
  final AccountServices? services;
  final SavingsBook? book;

  @override
  State<AccountServicesPage> createState() => _AccountServicesPageState();
}

class _AccountServicesPageState extends State<AccountServicesPage> {
  AccountServices get _s => widget.services ?? accountServices;
  SavingsBook get _book => widget.book ?? savingsBook;
  SettingsProfile get _p => widget.settings.profile;

  @override
  void initState() {
    super.initState();
    // Stage guard: nothing here exists before the account is open.
    if (!_p.hasAccount) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).maybePop();
      });
    }
  }

  List<ServiceAccount> get _accounts =>
      _s.accounts(transactionNo: widget.account.accountNo, transactionBalance: widget.account.balance, book: _book);

  bool get _hasDeposit => _accounts.any((a) => a.deposit);

  void _certificate(Cert c) {
    if (c == Cert.scheme && !_hasDeposit) {
      _noDeposit();
      return;
    }
    openCertificate(context, cert: c, services: _s, accounts: _accounts, name: _p.name, address: _p.address);
  }

  // ── Monthly interest ──

  void _interest() => _s.interestOn ? _stopInterest() : _interestOff();

  Future<void> _stopInterest() async {
    final stop = await showGlassSheet<bool>(
      context,
      builder: (ctx) {
        final c = ctx.pn.colors;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Stop monthly interest?', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
            const SizedBox(height: 6),
            Text(
              'Your Transaction Account stops earning interest from today. Interest already paid stays in your '
              'account.',
              style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            InfoLines([
              (
                PNGlyph.lock,
                'You can’t turn it back on in the app. To restart it, visit a branch or call ${Brand.hotline}.',
              ),
              (PNGlyph.shield, 'We’ll send a code to ${_p.maskedPhone} to confirm it’s you.'),
            ]),
            const SizedBox(height: 10),
            ObPrimaryButton(label: 'Stop interest', onTap: () => Navigator.of(ctx).pop(true)),
            PNTextButton(label: 'Keep earning interest', onTap: () => Navigator.of(ctx).pop(false)),
          ],
        );
      },
    );
    if (stop != true || !mounted) return;
    final ok = await showOtpSheet(context, to: _p.maskedPhone);
    if (ok != true || !mounted) return;
    _s.stopInterest();
    showPNToast(context, 'Monthly interest is off');
  }

  Future<void> _interestOff() => showGlassSheet<void>(
    context,
    builder: (ctx) {
      final c = ctx.pn.colors;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Monthly interest is off', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
          const SizedBox(height: 6),
          Text(
            'Since ${dayLabel(_s.interestOffSince ?? _s.now)}. Your Transaction Account doesn’t earn interest.',
            style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 16),
          const InfoLines([(PNGlyph.bank, 'To turn it back on, visit any $kBrandBank branch or call $kBrandHotline.')]),
          const SizedBox(height: 10),
          PNButton.secondary(label: 'Got it', expand: true, onPressed: () => Navigator.of(ctx).pop()),
        ],
      );
    },
  );

  // ── Scheme without an FD or DPS ──

  Future<void> _noDeposit() => showGlassSheet<void>(
    context,
    builder: (ctx) {
      final c = ctx.pn.colors;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('No FD or DPS yet', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
          const SizedBox(height: 6),
          Text(
            'A scheme certificate is for a Fixed Deposit or DPS. Open one in My Savings and its certificate will be '
            'here.',
            style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 18),
          ObPrimaryButton(
            label: 'Open a savings',
            onTap: () {
              Navigator.of(ctx).pop();
              widget.onOpenSavings?.call();
            },
          ),
          PNTextButton(label: 'Not now', onTap: () => Navigator.of(ctx).pop()),
        ],
      );
    },
  );

  // ── Rows ──

  String get _returnLine => switch (_s.returnStatus) {
    ReturnStatus.none => 'Your proof of submission for this year',
    ReturnStatus.checking => '${_s.returnYear} · being checked',
    ReturnStatus.onFile => '${_s.returnYear} · on file',
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_s, _book, widget.account]),
    builder: (context, _) => SettingsInnerPage(
      title: 'Account',
      accent: ' Services',
      onTitleHold: () => _showServicesDemo(context, _s, firstName: _p.callName),
      children: [
        SettingsGroup(
          label: 'Interest',
          rows: [
            SettingsRow(
              glyph: PNGlyph.percent,
              title: 'Monthly interest',
              line: _s.interestOn
                  ? 'Paid into your Transaction Account every month'
                  : 'Off since ${dayLabel(_s.interestOffSince ?? _s.now)} · turn it on again at a branch',
              switchValue: _s.interestOn,
              switchDimmed: !_s.interestOn,
              // The switch never flips here: on, it asks first; off, it explains.
              onSwitch: (_) => _interest(),
              onTap: _s.interestOn ? null : _interestOff,
            ),
          ],
        ),
        SettingsGroup(
          label: 'Certificates',
          rows: [
            for (final c in Cert.values)
              SettingsRow(
                glyph: PNGlyph.award,
                title: '${c.title} certificate',
                line: c == Cert.scheme && !_hasDeposit ? 'You don’t have an FD or DPS yet' : c.line,
                onTap: () => _certificate(c),
              ),
          ],
        ),
        SettingsGroup(
          label: 'Tax',
          rows: [
            SettingsRow(
              glyph: PNGlyph.upload,
              title: 'Upload tax return',
              line: _returnLine,
              tag: _s.returnStatus == ReturnStatus.checking ? const _CheckingTag() : null,
              onTap: () => openTaxReturn(context, services: _s),
            ),
          ],
        ),
        const ServiceNote('Certificates are free and ready in seconds, as a PDF you can share or save.'),
      ],
    ),
  );
}

/// A small amber "Checking" tag.
class _CheckingTag extends StatelessWidget {
  const _CheckingTag();

  @override
  Widget build(BuildContext context) {
    const amber = Color(0xFFF5A524);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: amber.withValues(alpha: .14),
        border: Border.all(color: amber.withValues(alpha: .5)),
      ),
      child: Text('Checking', style: PNTypography.caption3Semi.copyWith(color: amber, fontSize: 10.5)),
    );
  }
}

/// Demo: what the customer holds, whether the bank has their TIN, monthly
/// interest on or already off, and (after an upload) marking it checked.
Future<void> _showServicesDemo(BuildContext context, AccountServices s, {required String firstName}) =>
    showGlassSheet<void>(
      context,
      builder: (ctx) {
        final c = ctx.pn.colors;
        Widget toggle(String title, String line, bool value, ValueChanged<bool> onChanged) => MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                      Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
                    ],
                  ),
                ),
                CupertinoSwitch(value: value, activeTrackColor: c.accentWord, onChanged: onChanged),
              ],
            ),
          ),
        );
        return ListenableBuilder(
          listenable: s,
          builder: (ctx, _) => ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .8),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text('Demo', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0x80F5A524)),
                        ),
                        child: Text(
                          'Demo only',
                          style: PNTypography.caption3Semi.copyWith(color: const Color(0xFFF5C26B), fontSize: 10),
                        ),
                      ),
                    ],
                  ),
                  ObLabel('What does $firstName hold?'),
                  ChoiceList<bool>(
                    items: const [
                      (value: false, title: 'Several accounts', line: 'Transaction Account and My Savings', tag: null),
                      (value: true, title: 'Only the Transaction Account', line: 'No FD or DPS', tag: null),
                    ],
                    current: s.onlyTransaction,
                    onPick: s.setOnlyTransaction,
                  ),
                  toggle(
                    'TIN on file',
                    s.tinOnFile ? 'The upload shows it locked' : 'The upload asks for it first',
                    s.tinOnFile,
                    s.setTinOnFile,
                  ),
                  if (s.returnStatus != ReturnStatus.none)
                    toggle(
                      'Tax return checked',
                      'The bank verified the uploaded slip',
                      s.returnStatus == ReturnStatus.onFile,
                      (v) => v ? s.verifyReturn() : null,
                    ),
                  const ObLabel('Monthly interest'),
                  ChoiceList<bool>(
                    items: const [
                      (value: true, title: 'On', line: 'Try turning it off', tag: null),
                      (
                        value: false,
                        title: 'Already turned off',
                        line: 'See how it explains turning it back on',
                        tag: null,
                      ),
                    ],
                    current: s.interestOn,
                    onPick: (on) => s.setInterestCase(on: on),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
