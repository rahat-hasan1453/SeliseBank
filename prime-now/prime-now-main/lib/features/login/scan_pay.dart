import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../account/account_state.dart';
import '../bills/otp_sheet.dart';
import '../onboarding/onboarding_data.dart';
import '../settings/security_screen.dart' show showMpinCheck;
import '../transfer/done_step.dart';
import '../transfer/flow_ui.dart';
import '../transfer/qr_scanner.dart';
import '../transfer/transfer_data.dart';
import '../transfer/transfer_flow.dart' show receiptDateTime, transactionId;
import '../transfer/transfer_keypad.dart' show SlideToSend;
import 'login_screens.dart' show showBiometricCheck;
import '../../brand/brand_config.dart';

/// Scan & pay from the remembered-phone greeting: the check first (Face ID,
/// Touch ID, or the mPIN sheet on an mPIN-only phone), then the scanner, then
/// paying the shop. Paying logs them in; ✕ anywhere goes back to the greeting.

/// Pays the shop. Null: paid; otherwise why it didn't go through. Tests give
/// their own.
typedef ShopPayment = Future<String?> Function(int amount);

Future<String?> _mockPay(int amount) async {
  await Future<void>.delayed(const Duration(milliseconds: 1200));
  return null;
}

/// The debug build's sample: a Bangla QR (EMVCo) for a shop, no amount.
const sampleShopQr =
    '0002010102112620011610239000090902305204581253030505802BD5912THAI EMERALD6005DHAKA63048C4A';

/// From the greeting's Scan & pay. [onLoggedIn]: Go to Home after paying.
Future<void> startScanPay(
  BuildContext context, {
  required Onboarding flow,
  required AccountState account,
  required VoidCallback onLoggedIn,
  ShopPayment pay = _mockPay,
}) async {
  // The check is the login itself, before the scanner.
  final bio = flow.owner.biometric;
  final ok = bio == null
      ? await showMpinCheck(context, line: 'To scan and pay', glyph: PNGlyph.qrCode, color: PNPalette.neon)
      : await showBiometricCheck(context, touch: flow.owner == PhoneOwner.touch);
  if (ok != true || !context.mounted) return;
  final q = await showQrScanner(context, title: 'Scan & Pay', manual: false, sample: sampleShopQr);
  if (q == null || !context.mounted) return;
  final paid = await Navigator.of(context).push<bool>(
    PageRouteBuilder<bool>(
      transitionDuration: PNMotion.sheetIn,
      reverseTransitionDuration: PNMotion.base,
      pageBuilder: (_, a, _) => SlideTransition(
        position: Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
        child: ScanPayView(shop: q, name: flow.fullName, account: account, pay: pay),
      ),
    ),
  );
  // Go to Home: the check above was the login.
  if (paid == true) onLoggedIn();
}

enum _Step { amount, review, paying, done }

/// "Scan & Pay": the shop and the account pinned and locked, How much?, then
/// Ready to pay with the total and Slide to pay, the code, and the receipt.
/// Pops true from Go to Home; null from ✕ or Close.
class ScanPayView extends StatefulWidget {
  const ScanPayView({super.key, required this.shop, required this.name, required this.account, this.pay = _mockPay});
  final QrPayee shop;

  /// The customer's full name, for the receipt.
  final String name;
  final AccountState account;
  final ShopPayment pay;

  @override
  State<ScanPayView> createState() => _ScanPayViewState();
}

class _ScanPayViewState extends State<ScanPayView> {
  late int? _amount = (widget.shop.amount ?? 0) > 0 ? widget.shop.amount : null;
  late _Step _step = _amount == null ? _Step.amount : _Step.review;
  String? _failed;
  bool _favorite = false;
  String _reference = '';
  DateTime? _paidAt;

  /// The shop's name from the QR (tag 59), in title case; its number when
  /// the QR has none.
  String get _shop {
    final n = widget.shop.name?.trim() ?? '';
    if (n.isEmpty) return group4(widget.shop.account);
    return n.split(RegExp(r'\s+')).map(titleWord).join(' ');
  }

  /// "Merchant · 1023 9000 0909 0230"; just "Merchant" when the number is
  /// already the name (a QR without one).
  String get _merchant =>
      (widget.shop.name?.trim() ?? '').isEmpty ? 'Merchant' : 'Merchant · ${group4(widget.shop.account)}';

  String _taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');

  void _setAmount(int v) => setState(() {
    _amount = v;
    _step = _Step.review;
  });

  Future<void> _slid() async {
    // Always the bank's code; the check before the scanner was the login.
    final code = await showOtpSheet(context);
    if (code != true || !mounted) return;
    setState(() => _step = _Step.paying);
    final why = await widget.pay(_amount!);
    if (!mounted) return;
    _paidAt = DateTime.now();
    _reference = transactionId(_paidAt!, Random());
    if (why == null) {
      HapticFeedback.heavyImpact();
      widget.account.debit(_amount!.toDouble());
    } else {
      HapticFeedback.heavyImpact();
    }
    setState(() {
      _failed = why;
      _step = _Step.done;
    });
  }

  void _again() => setState(() {
    _failed = null;
    _step = _Step.review;
  });

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final paid = _step == _Step.done && _failed == null;
    // Once paid, any way out of the receipt (Android Back too) is Go to Home:
    // the money left, and the check before the scanner was the login.
    return PopScope<bool>(
      // While paying there's no way out (no ✕, no Back): the money may be
      // moving. Once paid, Back is Go to Home.
      canPop: !paid && _step != _Step.paying,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && paid) popIfCurrent(context, true);
      },
      child: _page(context, c),
    );
  }

  Widget _page(BuildContext context, PNColors c) {
    return Scaffold(
      backgroundColor: c.canvas,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
          SafeArea(
            bottom: false,
            child: _step == _Step.done
                ? _receipt(context)
                : Column(
                    children: [
                      FlowHeader(
                        title: 'Scan &',
                        accent: ' Pay',
                        // Nothing paid yet: no confirmation.
                        onClose: _step == _Step.paying ? null : () => Navigator.of(context).maybePop(),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
                          child: _conversation(context),
                        ),
                      ),
                      if (_step == _Step.amount)
                        FlowPanel(
                          child: AmountEntry(
                            key: const ValueKey('amount'),
                            balance: widget.account.balance,
                            initial: _amount,
                            quick: const [],
                            issue: (v) => v > widget.account.balance
                                ? (message: 'More than your available balance.', action: null, onAction: null)
                                : null,
                            onContinue: _setAmount,
                          ),
                        )
                      else if (_step == _Step.review)
                        FlowPanel(child: _review(context)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _conversation(BuildContext context) {
    final c = context.pn.colors;
    final cards = [
      PinnedCard(
        key: const ValueKey('to'),
        label: 'To',
        leading: const GlyphAvatar(PNGlyph.store),
        value: _shop,
        detail: _merchant,
        onEdit: null,
        locked: true,
      ),
      PinnedCard(
        key: const ValueKey('from'),
        label: 'From',
        leading: const GlyphAvatar(PNGlyph.bank),
        value: '${Brand.app} Transaction Account ••${widget.account.last4}',
        onEdit: null,
        locked: true,
      ),
      if (_amount != null && _step != _Step.amount)
        PinnedCard(
          key: const ValueKey('amount'),
          label: 'Amount',
          leading: const GlyphAvatar(PNGlyph.send),
          value: _taka(_amount!),
          // Re-asked; a dynamic QR's amount came from the shop and stays.
          onEdit: _step == _Step.review && (widget.shop.amount ?? 0) <= 0
              ? () => setState(() => _step = _Step.amount)
              : null,
          locked: (widget.shop.amount ?? 0) > 0,
        ),
    ];
    final (title, sub) = switch (_step) {
      _Step.amount => ('How much?', null),
      _Step.review =>
        _amount! > widget.account.balance && (widget.shop.amount ?? 0) > 0
            // The shop set the amount: nothing here can change it.
            ? ('Ready to pay', 'The shop set this amount. Close to cancel, or add money first.')
            : ('Ready to pay', 'Check everything above. Tap any card to change it.'),
      _Step.paying => ('Paying $_shop…', null),
      _Step.done => ('', null),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: 8), child: card),
        const SizedBox(height: 14),
        FlowQuestion(key: ValueKey(_step), title: title, subtitle: sub),
        if (_step == _Step.paying) ...[
          const SizedBox(height: 40),
          Center(
            child: Semantics(
              label: 'Paying',
              child: SizedBox.square(
                dimension: 30,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: c.accentWord),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// "Total" and Slide to pay. No fee line, as the app's other QR payments.
  /// A QR's own amount (it skipped How much?) over the balance says so here,
  /// and there's no slide.
  Widget _review(BuildContext context) {
    final c = context.pn.colors;
    final over = _amount! > widget.account.balance;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (over)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FlowWarning('More than your available balance.'),
          ),
        Row(
          children: [
            Expanded(
              child: Text('Total', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            ),
            Text(_taka(_amount!), style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24)),
          ],
        ),
        const SizedBox(height: 12),
        if (!over) SlideToSend(label: 'Slide to pay', onComplete: _slid),
      ],
    );
  }

  Widget _receipt(BuildContext context) {
    final failed = _failed != null;
    final when = successDetail('Date & time', receiptDateTime(_paidAt ?? DateTime.now()));
    return SuccessPage(
      key: ValueKey((_reference, failed)),
      mark: failed ? ResultMark.failure : ResultMark.success,
      title: failed ? 'Payment didn’t go through' : 'Payment successful',
      feedbackFeature: failed ? null : 'Scan & Pay',
      amount: _amount!,
      status: failed ? 'Nothing left your account' : 'Paid just now',
      from: SuccessPage.account(name: widget.name, number: widget.account.accountNo),
      toAvatar: const GlyphAvatar(PNGlyph.store),
      toTitle: _shop,
      toDetail: _merchant,
      // Pay this shop again: a favourite.
      inFavorites: _favorite,
      onFavorite: failed
          ? null
          : () {
              setState(() => _favorite = !_favorite);
              showPNToast(context, _favorite ? '$_shop added to favorites' : '$_shop removed from favorites');
            },
      details: [
        if (failed) successDetail('What happened', _failed!),
        successDetail(failed ? 'Reference' : 'Transaction ID', _reference, copy: true),
        when,
      ],
      share: !failed,
      shareName: '${Brand.app} payment $_reference',
      shareText: '${Brand.app} · Paid ${_taka(_amount!)} to $_shop · Transaction ID $_reference',
      doneLabel: failed ? 'Try again' : 'Go to Home',
      secondary: failed ? (label: 'Close', onTap: () => popIfCurrent<bool>(context)) : null,
      onDone: failed ? _again : () => popIfCurrent(context, true),
    );
  }
}
