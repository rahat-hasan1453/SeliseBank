import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';
import '../../bills/frost/frost_bill_page.dart';
import '../../card/frost/frost_card_data.dart';
import '../../card/frost/frost_card_details_page.dart';
import '../../card/frost/frost_card_widgets.dart';
import '../../history/frost_history_data.dart';
import '../../history/frost_history_page.dart';
import '../../history/frost_ledger.dart';
import '../../profile/frost/frost_my_qr_page.dart';
import '../../profile/frost/frost_profile_widgets.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import '../../transfer/frost/frost_transfer_money.dart' as tm;
import '../../transfer/frost/frost_transfer_page.dart';
import 'frost_account_data.dart';

/// Account details, from the account chip on Home's balance.
///
/// Content follows the PrimeNOW UX Figma ("My Account"): the account and
/// its balance, quick actions, the account's facts, the card on it and a
/// spending summary. The layout is the app's own frost look: one hero card
/// (number, balance with the eye, what's held), Card details' round
/// actions, the facts in a two-column glass card, and a ring chart.
class FrostAccountDetailsPage extends StatefulWidget {
  const FrostAccountDetailsPage({super.key, required this.account, this.hidden = false});

  final FrostAccount account;

  /// Home's eye: the balance starts hidden if Home's was.
  final bool hidden;

  static Future<void> open(BuildContext context, {int index = 0, bool hidden = false}) =>
      Navigator.of(context, rootNavigator: true).push(
        CupertinoPageRoute<void>(
          builder: (_) => FrostAccountDetailsPage(
            account: frostAccounts[index.clamp(0, frostAccounts.length - 1)],
            hidden: hidden,
          ),
        ),
      );

  @override
  State<FrostAccountDetailsPage> createState() => _FrostAccountDetailsPageState();
}

class _FrostAccountDetailsPageState extends State<FrostAccountDetailsPage> {
  late bool _hidden = widget.hidden;
  var _yearly = false;

  FrostAccount get _a => widget.account;

  void _books() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    FrostLedger.instance.addListener(_books);
  }

  @override
  void dispose() {
    FrostLedger.instance.removeListener(_books);
    super.dispose();
  }

  /// This account as the transfer and history flows know it.
  tm.FrostAccount get _asSource => tm.frostAccounts.firstWhere((x) => x.no == _a.last4);

  List<FrostTxn> get _recent => allHistory().where((t) => t.accountNo == _a.last4).toList()
    ..sort((x, y) => y.date.compareTo(x.date));

  void _history() => FrostHistoryPage.open(context, account: _asSource);

  /// Transfer: where the money goes, as a sheet over this page. The pick
  /// opens that flow with this account already as "Send from".
  void _transfer() => showFrostSheet<void>(
    context,
    (c) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Transfer', style: PNFrost.style(18, FontWeight.w700)),
        const SizedBox(height: 4),
        Text('From ${_a.name} ••${_a.last4}', style: PNFrost.style(13, FontWeight.w500, color: PNFrost.textMuted)),
        const SizedBox(height: 14),
        for (final (icon, title, sub, mode, flowTitle) in [
          (
            HugeIcons.strokeRoundedArrowDataTransferHorizontal,
            'Own accounts',
            'Between your own accounts and cards',
            FrostTransferMode.ownAccounts,
            'Own accounts',
          ),
          (
            HugeIcons.strokeRoundedBank,
            '$kBrandBankShort accounts',
            'To anyone who banks with $kBrandBankShort',
            FrostTransferMode.own,
            '$kBrandBankShort accounts',
          ),
          (
            HugeIcons.strokeRoundedBuilding03,
            'Other banks',
            'NPSB, BEFTN or RTGS',
            FrostTransferMode.otherBank,
            'Other banks',
          ),
          (
            HugeIcons.strokeRoundedWallet01,
            'MFS wallets',
            'bKash, Nagad, Rocket and more',
            FrostTransferMode.wallet,
            'MFS wallets',
          ),
        ]) ...[
          FrostOption(
            title: title,
            sub: sub,
            leading: Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x14FFFFFF)),
              child: Center(
                child: HugeIcon(icon: icon, size: 20, color: PNFrost.text),
              ),
            ),
            onTap: () {
              Navigator.pop(c);
              FrostTransferPage.open(context, title: flowTitle, mode: mode, from: _asSource);
            },
          ),
          const SizedBox(height: 8),
        ],
      ],
    ),
  );

  void _copy(String what, String value) {
    Clipboard.setData(ClipboardData(text: value));
    showPNToast(context, '$what copied');
  }

  void _soon(String what) => showPNToast(context, '$what · coming soon');

  void _more() => showFrostSheet<void>(
    context,
    (c) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('More', style: PNFrost.style(18, FontWeight.w700)),
        const SizedBox(height: 12),
        for (final (icon, title, sub) in [
          (HugeIcons.strokeRoundedCertificate01, 'Certificate', 'Balance or tax certificate, as a PDF'),
          (HugeIcons.strokeRoundedCheckmarkBadge02, 'Positive pay', 'Confirm a cheque before it is cashed'),
        ]) ...[
          FrostOption(
            title: title,
            sub: sub,
            leading: HugeIcon(icon: icon, size: 22, color: PNFrost.text),
            onTap: () {
              Navigator.pop(c);
              _soon(title);
            },
          ),
          const SizedBox(height: 8),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final a = _a;
    final card = a.card == null ? null : FrostCardStore.instance.cards[a.card!];
    return FrostFlowShell(
      title: 'Account details',
      onLeading: () => Navigator.of(context).pop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
        children: [
          _Hero(
            account: a,
            hidden: _hidden,
            onToggle: () => setState(() => _hidden = !_hidden),
            onCopy: () => _copy('Account number', a.number),
            onQr: () => FrostMyQrPage.open(context, account: (name: a.name, last4: a.last4)),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              FrostRoundAction(
                icon: HugeIcons.strokeRoundedArrowDataTransferHorizontal,
                label: 'Transfer',
                onTap: _transfer,
              ),
              FrostRoundAction(
                icon: HugeIcons.strokeRoundedInvoice01,
                label: 'Pay bill',
                onTap: () => FrostBillPage.open(context),
              ),
              FrostRoundAction(
                icon: HugeIcons.strokeRoundedFile02,
                label: 'Statement',
                onTap: () => _soon('Statement'),
              ),
              FrostRoundAction(icon: HugeIcons.strokeRoundedMoreHorizontal, label: 'More', onTap: _more),
            ],
          ),
          const SizedBox(height: 24),
          const FrostLabel('Account info'),
          const SizedBox(height: 8),
          FrostCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Kv('Account holder', a.holder),
                const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: frostHairline),
                Row(
                  children: [
                    Expanded(child: _Kv('Mode of operation', a.mode)),
                    Expanded(
                      child: _Kv(
                        'Status',
                        a.status,
                        value: Align(alignment: Alignment.centerLeft, child: FrostCardStatusChip(FrostCardStatus.active)),
                      ),
                    ),
                  ],
                ),
                const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: frostHairline),
                Row(
                  children: [
                    Expanded(child: _Kv('Opening date', a.opened)),
                    Expanded(child: _Kv('Branch', a.branch)),
                  ],
                ),
                const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: frostHairline),
                Row(
                  children: [
                    Expanded(
                      child: _Kv('Routing number', a.routing, onCopy: () => _copy('Routing number', a.routing)),
                    ),
                    Expanded(
                      child: _Kv('SWIFT code', a.swift, onCopy: () => _copy('SWIFT code', a.swift)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (card != null) ...[
            const SizedBox(height: 24),
            const FrostLabel('Card on this account'),
            const SizedBox(height: 8),
            FrostOption(
              title: card.title,
              sub: '${card.network} · •••• ${card.last4}',
              leading: FrostMiniCard(look: card.look),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FrostCardStatusChip(card.status),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded, size: 20, color: PNFrost.textMuted),
                ],
              ),
              onTap: () => FrostCardDetailsPage.open(context, initial: a.card!),
            ),
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              const FrostLabel('Spending summary'),
              const Spacer(),
              _PeriodSwitch(yearly: _yearly, onPick: (v) => setState(() => _yearly = v)),
            ],
          ),
          const SizedBox(height: 10),
          _Spending(flow: _yearly ? a.yearly : a.monthly),
          const SizedBox(height: 24),
          _Recent(
            rows: _recent.take(3).toList(),
            onAll: _history,
            onRow: (t) => FrostHistoryPage.openTxn(context, t, account: _asSource),
          ),
        ],
      ),
    );
  }
}

/// The account, its number and balance in one glass card with a blue light.
class _Hero extends StatelessWidget {
  const _Hero({
    required this.account,
    required this.hidden,
    required this.onToggle,
    required this.onCopy,
    required this.onQr,
  });

  final FrostAccount account;
  final bool hidden;
  final VoidCallback onToggle;
  final VoidCallback onCopy;
  final VoidCallback onQr;

  @override
  Widget build(BuildContext context) {
    final a = account;
    Widget round(List<List<dynamic>> icon, String label, VoidCallback onTap) => PNPressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0x14FFFFFF),
          border: Border.all(color: const Color(0x26FFFFFF)),
        ),
        child: Center(child: HugeIcon(icon: icon, size: 18, color: PNFrost.text)),
      ),
    );
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0x33FFFFFF)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x553D6BF2), Color(0x220B1224), Color(0x332A8C8C)],
          stops: [0, .55, 1],
        ),
      ),
      padding: const EdgeInsets.fromLTRB(18, 16, 14, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(a.name, style: PNFrost.style(16, FontWeight.w700)),
              if (a.primary) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0x339DB8FF), borderRadius: BorderRadius.circular(10)),
                  child: Text('Primary', style: PNFrost.style(11, FontWeight.w700, color: const Color(0xFFDCE4FF))),
                ),
              ],
              const Spacer(),
              round(HugeIcons.strokeRoundedQrCode, 'Account QR', onQr),
            ],
          ),
          const SizedBox(height: 2),
          PNPressable(
            onTap: onCopy,
            semanticLabel: 'Copy account number',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(a.grouped, style: PNFrost.style(15, FontWeight.w600, color: PNFrost.textSoft, tracking: 1)),
                  const SizedBox(width: 8),
                  const HugeIcon(icon: HugeIcons.strokeRoundedCopy01, size: 15, color: PNFrost.textMuted),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text('Available balance', style: PNFrost.style(12.5, FontWeight.w500, color: PNFrost.textMuted)),
          const SizedBox(height: 2),
          Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    hidden ? '৳ ••••••' : pnTaka(a.balance),
                    style: PNFrost.style(32, FontWeight.w700, tracking: -.3),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              PNPressable(
                onTap: onToggle,
                semanticLabel: hidden ? 'Show balance' : 'Hide balance',
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: HugeIcon(
                    icon: hidden ? HugeIcons.strokeRoundedViewOff : HugeIcons.strokeRoundedView,
                    size: 20,
                    color: PNFrost.textSoft,
                  ),
                ),
              ),
            ],
          ),
          if (a.holding > 0) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: const Color(0x1F000000), borderRadius: BorderRadius.circular(12)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const HugeIcon(icon: HugeIcons.strokeRoundedSquareLock02, size: 14, color: PNFrost.textSoft),
                  const SizedBox(width: 6),
                  Text(
                    'On hold  ${hidden ? '৳ ••••' : pnTaka(a.holding)}',
                    style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textSoft),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A label with its value (or [value] widget) under it, and a copy button.
class _Kv extends StatelessWidget {
  const _Kv(this.label, this.text, {this.value, this.onCopy});

  final String label;
  final String text;
  final Widget? value;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
        const SizedBox(height: 4),
        value ??
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: Text(text, style: PNFrost.style(15, FontWeight.w600))),
                if (onCopy != null) ...[
                  const SizedBox(width: 6),
                  const HugeIcon(icon: HugeIcons.strokeRoundedCopy01, size: 14, color: PNFrost.textMuted),
                ],
              ],
            ),
      ],
    );
    return onCopy == null ? body : PNPressable(onTap: onCopy, semanticLabel: 'Copy $label', child: body);
  }
}

/// Monthly | Yearly.
class _PeriodSwitch extends StatelessWidget {
  const _PeriodSwitch({required this.yearly, required this.onPick});

  final bool yearly;
  final ValueChanged<bool> onPick;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: const Color(0x14FFFFFF),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0x1FFFFFFF)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (v, label) in [(false, 'Monthly'), (true, 'Yearly')])
          PNPressable(
            onTap: () => onPick(v),
            semanticLabel: label,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 26,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: v == yearly ? PNFrost.text : Colors.transparent,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Text(
                label,
                style: PNFrost.style(12, FontWeight.w700, color: v == yearly ? const Color(0xFF0B1230) : PNFrost.textSoft),
              ),
            ),
          ),
      ],
    ),
  );
}

const _depositColor = Color(0xFF7BE89A);
const _expenseColor = Color(0xFFFF9EC7);

/// The ring (expense against deposit), the two amounts, and the one-line read.
/// The amounts always show: the eye hides the balance only.
class _Spending extends StatelessWidget {
  const _Spending({required this.flow});

  final FrostFlow flow;

  @override
  Widget build(BuildContext context) {
    final share = flow.deposit == 0 ? 0.0 : (flow.expense / flow.deposit).clamp(0.0, 1.0);
    final pct = (share * 100).round();
    String money(double v) => pnTaka(v, decimals: false);
    Widget legend(Color c, String label, double v) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 4),
          width: 8,
          height: 8,
          decoration: BoxDecoration(shape: BoxShape.circle, color: c),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textMuted)),
            const SizedBox(height: 2),
            Text(money(v), style: PNFrost.style(17, FontWeight.w700)),
          ],
        ),
      ],
    );
    return FrostCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        children: [
          Row(
            children: [
              SizedBox.square(
                dimension: 112,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: share),
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => CustomPaint(
                    painter: _RingPainter(v),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('$pct%', style: PNFrost.style(22, FontWeight.w700)),
                          Text('spent', style: PNFrost.style(11.5, FontWeight.w500, color: PNFrost.textMuted)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    legend(_depositColor, 'Deposit', flow.deposit),
                    const SizedBox(height: 14),
                    legend(_expenseColor, 'Expense', flow.expense),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(color: const Color(0x0FFFFFFF), borderRadius: BorderRadius.circular(12)),
            child: Text.rich(
              TextSpan(
                style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textSoft),
                children: [
                  const TextSpan(text: 'You spent '),
                  TextSpan(text: '$pct%', style: PNFrost.style(12.5, FontWeight.w700)),
                  TextSpan(text: ' of what came in during ${flow.period}.'),
                ],
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

/// The deposit ring with the expense share drawn over it from the top.
class _RingPainter extends CustomPainter {
  const _RingPainter(this.share);

  final double share;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 12.0;
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = _depositColor.withValues(alpha: .85);
    canvas.drawArc(r, 0, math.pi * 2, false, base);
    if (share <= 0) return;
    final spent = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = _expenseColor;
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * share, false, spent);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.share != share;
}

/// The last few transactions on this account, newest first: an arrow badge
/// for the direction, what it was, the amount and when. "View all"
/// opens Transaction history on this account.
class _Recent extends StatelessWidget {
  const _Recent({required this.rows, required this.onAll, required this.onRow});

  final List<FrostTxn> rows;
  final VoidCallback onAll;
  final ValueChanged<FrostTxn> onRow;

  static const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  static String _when(DateTime d) =>
      '${d.day} ${_mon[d.month - 1]} ${d.year}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return FrostCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('Transactions', style: PNFrost.style(17, FontWeight.w700))),
            ],
          ),
          const SizedBox(height: 6),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                'No transactions on this account yet.',
                style: PNFrost.style(13.5, FontWeight.w500, color: PNFrost.textMuted),
              ),
            ),
          for (var i = 0; i < rows.length; i++) ...[if (i > 0) frostHairline, _row(rows[i])],
          frostHairline,
          PNPressable(
            onTap: onAll,
            semanticLabel: 'View all transactions',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('View all', style: PNFrost.style(14, FontWeight.w600)),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded, size: 18, color: PNFrost.text),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(FrostTxn t) {
    final inc = t.incoming;
    final tone = inc ? const Color(0xFF7BE89A) : const Color(0xFFFF8A8A);
    return PNPressable(
      onTap: () => onRow(t),
      semanticLabel: '${t.title}, ${inc ? 'received' : 'sent'} ৳${tm.fmtTaka(t.amount.abs())}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: tone.withValues(alpha: 0.16)),
                    child: Center(
                      child: HugeIcon(
                        icon: inc ? HugeIcons.strokeRoundedArrowDownLeft01 : HugeIcons.strokeRoundedArrowUpRight01,
                        size: 13,
                        color: tone,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PNFrost.style(15, FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text('৳ ${tm.fmtTaka(t.amount.abs())}', style: PNFrost.style(16, FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PNFrost.style(12.5, FontWeight.w500, color: PNFrost.textMuted),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(_when(t.date), style: PNFrost.style(12.5, FontWeight.w500, color: PNFrost.textMuted)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Padding(
              padding: const EdgeInsets.only(top: 22),
              child: const Icon(Icons.chevron_right_rounded, size: 20, color: PNFrost.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}
