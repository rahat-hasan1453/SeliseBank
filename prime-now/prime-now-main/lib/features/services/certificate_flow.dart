import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../onboarding/onboarding_ui.dart';
import '../transfer/flow_ui.dart';
import 'services_data.dart';
import 'services_ui.dart';

/// Opens a certificate's conversation full screen; ✕ goes back to Account
/// Services.
Future<void> openCertificate(
  BuildContext context, {
  required Cert cert,
  required AccountServices services,
  required List<ServiceAccount> accounts,
  required String name,
  required String address,
}) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    transitionDuration: PNMotion.sheetIn,
    reverseTransitionDuration: PNMotion.base,
    pageBuilder: (_, a, _) => SlideTransition(
      position: Tween(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
      child: ObPage(
        child: CertificateFlow(cert: cert, services: services, accounts: accounts, name: name, address: address),
      ),
    ),
  ),
);

/// What the conversation is asking.
enum _Q { account, year, counted, ready }

/// One certificate, one question at a time, and the result on the same
/// page: Tax (account, year), Balance (account), Solvency (which accounts
/// count, added into one amount), Scheme (which FD or DPS). A question with
/// one possible answer is skipped and its pin locked.
class CertificateFlow extends StatefulWidget {
  const CertificateFlow({
    super.key,
    required this.cert,
    required this.services,
    required this.accounts,
    required this.name,
    required this.address,
    this.preparing = const Duration(seconds: 1),
  });

  final Cert cert;
  final AccountServices services;

  /// Every account a certificate can be about.
  final List<ServiceAccount> accounts;
  final String name;
  final String address;

  /// How long "Preparing your certificate…" shows (mock).
  final Duration preparing;

  @override
  State<CertificateFlow> createState() => _CertificateFlowState();
}

class _CertificateFlowState extends State<CertificateFlow> {
  late final List<ServiceAccount> _choices = widget.cert == Cert.scheme
      ? widget.accounts.where((a) => a.deposit).toList()
      : widget.accounts;
  late final _years = financialYears(widget.services.now);

  ServiceAccount? _account;
  FinancialYear? _year;

  /// Solvency: the accounts counted (all, to begin with).
  late final Set<String> _counted = {for (final a in _choices) a.id};
  bool _countedDone = false;

  /// The pin that just landed (it animates; the others don't).
  String? _landed;

  /// The result: preparing, then the certificate.
  Certificate? _certificate;
  bool _preparing = false;
  Timer? _timer;

  bool get _onlyOne => _choices.length == 1;

  @override
  void initState() {
    super.initState();
    // One possible answer: skip the question, pin it locked.
    if (_onlyOne) {
      _account = _choices.single;
      _countedDone = true;
    }
    _maybeFinish();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  _Q get _next {
    switch (widget.cert) {
      case Cert.solvency:
        return _countedDone ? _Q.ready : _Q.counted;
      case Cert.tax:
        if (_account == null) return _Q.account;
        return _year == null ? _Q.year : _Q.ready;
      case Cert.balance || Cert.scheme:
        return _account == null ? _Q.account : _Q.ready;
    }
  }

  List<ServiceAccount> get _countedAccounts => _choices.where((a) => _counted.contains(a.id)).toList();

  /// Every question answered: prepare the certificate (mock: a second).
  void _maybeFinish() {
    if (_next != _Q.ready) return;
    _timer?.cancel();
    _certificate = null;
    _preparing = true;
    _timer = Timer(widget.preparing, () {
      if (!mounted) return;
      setState(() {
        _preparing = false;
        _certificate = makeCertificate(
          widget.cert,
          s: widget.services,
          name: widget.name,
          address: widget.address,
          accounts: widget.cert == Cert.solvency ? _countedAccounts : [_account!],
          year: _year,
        );
      });
    });
  }

  void _answer(String pin, VoidCallback f) => setState(() {
    f();
    _landed = pin;
    _maybeFinish();
  });

  /// A pin tapped: ask it again; what came after it is worked out again.
  void _reask(_Q q) => setState(() {
    _timer?.cancel();
    _certificate = null;
    _preparing = false;
    _landed = null;
    switch (q) {
      case _Q.account:
        _account = null;
        _year = null;
      case _Q.year:
        _year = null;
      case _Q.counted:
        _countedDone = false;
      case _Q.ready:
        break;
    }
  });

  String get _accountLabel => widget.cert == Cert.scheme ? 'Deposit' : 'Account';

  List<Widget> _pins() {
    Widget pin(String id, PNGlyph g, String label, String value, {String? detail, _Q? reask}) => Padding(
      key: ValueKey(('pin', id)),
      padding: const EdgeInsets.only(bottom: 6),
      child: LandingPin(
        landed: _landed == id,
        child: PinnedCard(
          label: label,
          leading: pinGlyph(g),
          value: value,
          detail: reask == null ? onlyOne : detail,
          locked: reask == null,
          onEdit: reask == null ? null : () => _reask(reask),
        ),
      ),
    );
    final counted = _countedAccounts;
    return [
      if (widget.cert != Cert.solvency && _account != null)
        pin('account', PNGlyph.bank, _accountLabel, _account!.short, reask: _onlyOne ? null : _Q.account),
      if (widget.cert == Cert.solvency && _countedDone)
        pin(
          'counted',
          PNGlyph.bank,
          'Counted',
          counted.length == 1
              ? counted.single.title
              : '${counted.length} accounts · ${tk(counted.fold<double>(0, (t, a) => t + a.balance))}',
          reask: _onlyOne ? null : _Q.counted,
        ),
      if (_year != null)
        pin('year', PNGlyph.calendar, 'Financial year', _year!.label, detail: _year!.range, reask: _Q.year),
    ];
  }

  Choice<ServiceAccount> _accountChoice(ServiceAccount a) => (value: a, title: a.title, line: a.line, tag: null);

  List<Widget> _question() => switch (_next) {
    _Q.account => [
      PickQuestion<ServiceAccount>(
        key: const ValueKey('q-account'),
        title: widget.cert == Cert.scheme ? 'Which FD or DPS?' : 'Which account?',
        subtitle: widget.cert == Cert.tax ? 'Each account has its own tax certificate.' : null,
        items: [for (final a in _choices) _accountChoice(a)],
        onPick: (a) => _answer('account', () => _account = a),
      ),
    ],
    _Q.year => [
      PickQuestion<FinancialYear>(
        key: const ValueKey('q-year'),
        title: 'Which financial year?',
        subtitle: 'Bangladesh’s tax year runs July to June.',
        items: [for (final y in _years) (value: y, title: y.label, line: y.range, tag: null)],
        onPick: (y) => _answer('year', () => _year = y),
      ),
    ],
    _Q.counted => [
      const FlowQuestion(
        key: ValueKey('q-counted'),
        title: 'Which accounts should count?',
        subtitle: 'We add them up into one amount on one certificate. Embassies look at the total.',
      ),
      const SizedBox(height: 14),
      _CountedList(
        accounts: _choices,
        counted: _counted,
        onToggle: (id) => setState(() => _counted.contains(id) ? _counted.remove(id) : _counted.add(id)),
      ),
    ],
    _Q.ready => _result(),
  };

  List<Widget> _result() {
    final c = _certificate;
    if (_preparing || c == null) {
      return const [
        FlowQuestion(key: ValueKey('q-preparing'), title: 'Preparing your certificate…'),
        SizedBox(height: 14),
        PaperPlaceholder(),
      ];
    }
    return [
      const FlowQuestion(key: ValueKey('q-ready'), title: 'Your certificate is ready'),
      const SizedBox(height: 14),
      ReadOut(c.facts),
      const SizedBox(height: 12),
      SpringIn(
        child: PNPressable(
          onTap: () => openCertificateViewer(context, c),
          scale: .99,
          semanticLabel: 'Your ${widget.cert.title.toLowerCase()} certificate. Open it full size',
          child: CertificatePaper(certificate: c, onExpand: () => openCertificateViewer(context, c)),
        ),
      ),
      if (c.hasQr) const ServiceNote('It carries a QR code embassies can scan to check it.', glyph: PNGlyph.qrCode),
    ];
  }

  Widget? get _dock {
    if (_next == _Q.counted) {
      final total = _countedAccounts.fold<double>(0, (t, a) => t + a.balance);
      final c = context.pn.colors;
      return Padding(
        padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('Total', style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
                const Spacer(),
                Text(tk(total), style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 20)),
              ],
            ),
            const SizedBox(height: 10),
            ObPrimaryButton(
              label: 'Continue',
              onTap: _counted.isEmpty ? null : () => _answer('counted', () => _countedDone = true),
            ),
          ],
        ),
      );
    }
    final c = _certificate;
    if (_next == _Q.ready && c != null) return CertificateDock(certificate: c);
    return null;
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FlowHeader(title: widget.cert.title, accent: ' Certificate', onClose: () => Navigator.of(context).maybePop()),
      Expanded(
        child: ObConversation(
          stepKey: (_next, _preparing, _certificate != null),
          dock: _dock,
          children: [..._pins(), const SizedBox(height: 8), ..._question()],
        ),
      ),
    ],
  );
}

/// Solvency: every account with its balance and a square tick box (all
/// ticked to begin with). A tap toggles it.
class _CountedList extends StatelessWidget {
  const _CountedList({required this.accounts, required this.counted, required this.onToggle});
  final List<ServiceAccount> accounts;
  final Set<String> counted;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return SpringIn(
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.white.withValues(alpha: c.isDark ? .11 : .5),
          border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
        ),
        child: Column(
          children: [
            for (final (i, a) in accounts.indexed) ...[
              if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
              PNPressable(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onToggle(a.id);
                },
                scale: .99,
                semanticLabel:
                    '${a.title}, ${a.line}, ${tk(a.balance)}, ${counted.contains(a.id) ? 'counted' : 'not counted'}',
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(a.title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                            Text(
                              a.line,
                              style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        tk(a.balance),
                        style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13.5),
                      ),
                      const SizedBox(width: 12),
                      _TickBox(on: counted.contains(a.id)),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TickBox extends StatelessWidget {
  const _TickBox({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return AnimatedContainer(
      duration: PNMotion.fast,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        color: on ? c.accentWord : Colors.transparent,
        border: Border.all(color: on ? c.accentWord : c.textPrimary.withValues(alpha: .45), width: 2),
      ),
      child: on ? const Center(child: PNIcon(PNGlyph.check, size: 14, color: PNPalette.ink, stroke: 3)) : null,
    );
  }
}
