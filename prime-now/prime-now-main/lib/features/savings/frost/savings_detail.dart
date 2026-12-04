import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import '../../transfer/frost/frost_verify_sheet.dart';
import '../savings_data.dart';
import '../savings_products.dart';
import 'savings_calc.dart';
import 'savings_copy.dart';
import 'savings_widgets.dart';
import '../../history/frost_history_data.dart';
import '../../history/frost_ledger.dart';

/// One plan: what it is worth today and at the end, how far along it is, its
/// settings (tap Change to edit an FD's interest) and, for a DPS, payments.
class FrostSavingsDetailPage extends StatelessWidget {
  const FrostSavingsDetailPage({super.key, required this.id, this.book});

  final String id;
  final SavingsBook? book;

  SavingsBook get _book => book ?? savingsBook;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _book,
      builder: (context, _) {
        final h = _book.byId(id);
        if (h == null) return const Scaffold(backgroundColor: PNFrost.canvas);
        final today = _book.today;
        final st = h.statusOn(today);
        final running = st.isRunning;
        final color = svColor(h.product);
        final (label, sc) = svStatus(st);
        final q = running ? h.closeQuote(today) : null;
        final earned = SvCalc.earnedOf(h, today);
        final totalInt = SvCalc.totalInterestOf(h);
        final atEnd = SvCalc.maturityOf(h);
        final nominee = h.nominee;
        return FrostFlowShell(
          title: planName(h),
          onLeading: () => Navigator.of(context).pop(),
          cta: !h.isFd && running
              ? FrostCta(label: SvCopy.payInstalment, onTap: () => showPayInstalmentSheet(context, h, _book))
              : null,
          child: ListView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            children: [
              Row(
                children: [
                  Text(
                    '${planTail(h)} · ${pct(h.rate)} p.a.${h.purpose == null ? '' : ' · ${h.purpose}'}',
                    style: PNFrost.style(13, FontWeight.w500, color: PNFrost.textSoft),
                  ),
                  const Spacer(),
                  SvBadge(label, sc),
                ],
              ),
              if (st == HoldingStatus.due || st == HoldingStatus.overdue) ...[
                const SizedBox(height: 12),
                FrostCard(
                  tint: st == HoldingStatus.overdue ? svBad : svWarn,
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    st == HoldingStatus.overdue ? SvCopy.overdueNote : SvCopy.dueNote,
                    style: PNFrost.style(13.5, FontWeight.w500, color: PNFrost.textSoft, height: 1.35),
                  ),
                ),
              ],
              if (st == HoldingStatus.matured || st == HoldingStatus.closed) ...[
                const SizedBox(height: 12),
                FrostCard(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    st == HoldingStatus.matured ? SvCopy.maturedNote : SvCopy.closedNote,
                    style: PNFrost.style(13.5, FontWeight.w500, color: PNFrost.textSoft, height: 1.35),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  gradient: RadialGradient(center: const Alignment(1, -1), radius: 1.3, colors: [color.withValues(alpha: 0.25), Colors.transparent]),
                ),
                child: FrostCard(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _hero(
                          running ? SvCopy.closeToday : (st == HoldingStatus.matured ? 'Paid out' : 'Closed on'),
                          running ? tk(q!.receive) : (st == HoldingStatus.matured ? tk(atEnd) : shortDate(h.closedOn ?? today)),
                        ),
                      ),
                      Expanded(child: _hero(h.isFd && h.payout == Payout.nonCumulative ? 'Deposit back at maturity' : SvCopy.atMaturity, tk(atEnd))),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FrostCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(SvCopy.interestEarned, style: PNFrost.style(13, FontWeight.w500, color: PNFrost.textSoft)),
                        const Spacer(),
                        Text('${tk(earned)} of ${tk(totalInt)}', style: PNFrost.style(13.5, FontWeight.w700)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SvBar(h.progressOn(today), color: color, height: 8),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(shortDate(h.opened), style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
                        Text(
                          running ? SvCopy.daysToGo(h.daysLeftOn(today)) : '',
                          style: PNFrost.style(12, FontWeight.w600, color: PNFrost.textSoft),
                        ),
                        Text(shortDate(h.maturity), style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
                      ],
                    ),
                  ],
                ),
              ),
              if (running) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (h.isFd) ...[
                      Expanded(child: _glass(SvCopy.edit, () => showEditPayoutSheet(context, h, _book))),
                      const SizedBox(width: 10),
                    ],
                    Expanded(child: _glass(SvCopy.closePlan, () => svPush<void>(context, FrostSavingsClosePage(id: h.id, book: book)))),
                  ],
                ),
              ],
              const SizedBox(height: 18),
              SvKv(
                h.isFd
                    ? [
                        ('Deposit', tk(h.saved)),
                        ('Interest paid', h.payout == Payout.cumulative ? 'At the end' : 'Every quarter'),
                        ('Renew at maturity', h.renewal == Renewal.none ? 'No' : 'Yes'),
                        ('Money goes to', 'Account ••${h.debitFrom}'),
                        if (nominee != null) ('Nominee', '${nominee.name} (${nominee.relation})'),
                      ]
                    : [
                        ('Instalment', tk(h.monthly!)),
                        ('Pay on', 'The ${ordinal(h.debitDay ?? h.opened.day)} of each month'),
                        ('Taken from', 'Account ••${h.debitFrom}'),
                        ('Payments', '${h.paid} of ${h.total}'),
                        if (h.target != null) ('Goal', tk(h.target!)),
                        if (nominee != null) ('Nominee', '${nominee.name} (${nominee.relation})'),
                      ],
              ),
              if (!h.isFd) ...[
                const SizedBox(height: 20),
                Text(SvCopy.history, style: PNFrost.style(16, FontWeight.w700)),
                const SizedBox(height: 10),
                if (running && h.nextDue != null)
                  FrostOption(
                    title: '${SvCopy.upcoming} · ${shortDate(h.nextDue!)}',
                    sub: 'Taken automatically',
                    trailing: Text(tk(h.monthly!), style: PNFrost.style(14, FontWeight.w700)),
                  ),
                if (running && h.nextDue != null) const SizedBox(height: 8),
                if (h.historyOn(today).isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(SvCopy.noHistory, style: PNFrost.style(13.5, FontWeight.w400, color: PNFrost.textMuted)),
                  ),
                for (final p in h.historyOn(today).take(6)) ...[
                  FrostOption(
                    title: shortDate(p.date),
                    sub: 'Paid',
                    leading: const Icon(Icons.check_circle_rounded, size: 22, color: svGood),
                    trailing: Text(tk(p.amount), style: PNFrost.style(14, FontWeight.w700)),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _hero(String l, String v) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(l, style: PNFrost.style(12.5, FontWeight.w500, color: PNFrost.textMuted)),
      const SizedBox(height: 4),
      Text(v, style: PNFrost.style(26, FontWeight.w700)),
    ],
  );

  Widget _glass(String label, VoidCallback onTap) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0x12FFFFFF),
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Text(label, style: PNFrost.style(14, FontWeight.w600)),
    ),
  );
}

/// Change an FD's interest payout and renewal, showing the effect first.
Future<void> showEditPayoutSheet(BuildContext context, SavingsHolding h, SavingsBook book) {
  var atEnd = h.payout == Payout.cumulative;
  var renew = h.renewal != Renewal.none;
  final was = h.payout == Payout.cumulative;
  final months = SvCalc.monthsOf(h);
  return showSvSheet<void>(
    context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final now = SvCalc.fdMaturity(h.saved, months, atEnd: was, r: h.rate);
        final after = SvCalc.fdMaturity(h.saved, months, atEnd: atEnd, r: h.rate);
        return SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(SvCopy.editPayoutTitle, style: PNFrost.style(20, FontWeight.w700)),
              const SizedBox(height: 14),
              SvRadio(title: SvCopy.payoutEnd, sub: SvCopy.payoutEndSub, on: atEnd, onTap: () => set(() => atEnd = true)),
              const SizedBox(height: 10),
              SvRadio(
                title: SvCopy.payoutQuarter,
                sub: '${SvCopy.payoutQuarterSub} About ${tk(SvCalc.fdQuarterly(h.saved, r: h.rate))} a quarter.',
                on: !atEnd,
                onTap: () => set(() => atEnd = false),
              ),
              const SizedBox(height: 10),
              FrostToggleRow(title: SvCopy.renewTitle, sub: SvCopy.renewSub, value: renew, onChanged: (v) => set(() => renew = v)),
              const SizedBox(height: 14),
              SvKv([(SvCopy.editNow, tk(now)), (SvCopy.editAfter, tk(after))]),
              const SizedBox(height: 10),
              Text(SvCopy.editNote, style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted)),
              const SizedBox(height: 16),
              FrostCta(
                label: SvCopy.editConfirm,
                onTap: () {
                  book.setPayout(h, atEnd ? Payout.cumulative : Payout.nonCumulative);
                  book.setRenewal(h, !renew ? Renewal.none : (atEnd ? Renewal.withInterest : Renewal.principal));
                  Navigator.of(ctx).pop();
                  showPNToast(context, SvCopy.editDone);
                },
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// Pay a DPS instalment now (with the late fee when it is overdue).
Future<void> showPayInstalmentSheet(BuildContext context, SavingsHolding h, SavingsBook book) {
  var account = frostAccounts.first;
  final late = h.statusOn(book.today) == HoldingStatus.overdue;
  final total = h.monthly! + (late ? dpsLateFee : 0);
  return showSvSheet<void>(
    context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, set) => SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(SvCopy.payTitle, style: PNFrost.style(20, FontWeight.w700)),
            const SizedBox(height: 4),
            Text('DPS ${planTail(h)}', style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft)),
            const SizedBox(height: 16),
            SvKv([
              ('Instalment', tk(h.monthly!)),
              if (late) ('Late fee', tk(dpsLateFee)),
              ('You pay', tk(total)),
            ]),
            const SizedBox(height: 12),
            SvAccountRow(account: account, need: total, label: 'Pay from', onPick: (a) => set(() => account = a)),
            const SizedBox(height: 16),
            FrostCta(
              label: SvCopy.confirmPay(tk(total)),
              enabled: account.balance >= total,
              onTap: () async {
                final ok = await showFrostVerifySheet(ctx, verb: 'pay');
                if (ok != true || !ctx.mounted) return;
                book.pay(h, h.monthly!.toDouble());
                FrostLedger.instance.pay(
                  account: account.no,
                  title: 'DPS instalment',
                  sub: late ? 'DPS ${planTail(h)} · with late fee' : 'DPS ${planTail(h)} · monthly',
                  amount: total.round(),
                  type: HType.dps,
                );
                Navigator.of(ctx).pop();
                if (context.mounted) showPNToast(context, SvCopy.payDone);
              },
            ),
          ],
        ),
      ),
    ),
  );
}

/// Close a plan early: what you give up and what reaches your account.
class FrostSavingsClosePage extends StatefulWidget {
  const FrostSavingsClosePage({super.key, required this.id, this.book});

  final String id;
  final SavingsBook? book;

  @override
  State<FrostSavingsClosePage> createState() => _FrostSavingsClosePageState();
}

class _FrostSavingsClosePageState extends State<FrostSavingsClosePage> {
  bool _agree = false;
  CloseQuote? _closed;
  SavingsHolding? _h;

  SavingsBook get _book => widget.book ?? savingsBook;

  Future<void> _close(SavingsHolding h) async {
    final q = h.closeQuote(_book.today);
    final ok = await showFrostVerifySheet(context, verb: 'close');
    if (ok != true || !mounted) return;
    _book.closeEarly(h, q.withdraw);
    // What the plan pays out lands in its account.
    FrostLedger.instance.receive(
      account: h.debitFrom,
      title: h.isFd ? 'FDR closed' : 'DPS closed',
      sub: '${planName(h)} ${planTail(h)} · closed early',
      amount: q.receive.round(),
      type: h.isFd ? HType.fdr : HType.dps,
    );
    setState(() {
      _closed = q;
      _h = h;
    });
  }

  @override
  Widget build(BuildContext context) {
    final done = _closed;
    final doneH = _h;
    if (done != null && doneH != null) {
      return FrostDoneScreen(
        title: SvCopy.closedTitle,
        sub: SvCopy.closedSub(tk(done.receive), 'Account ••${doneH.debitFrom}'),
        rows: [
          ('Plan', '${planName(doneH)} ${planTail(doneH)}'),
          ('Principal', tk(done.withdraw)),
          ('Interest', tk(done.interest)),
          ('Tax on interest', '−${tk(done.tax)}'),
          ('You received', tk(done.receive)),
          ('Closed on', shortDate(_book.today)),
        ],
        doneLabel: SvCopy.backToPlans,
        onDone: () => Navigator.of(context)
          ..pop()
          ..pop(),
      );
    }
    final h = _book.byId(widget.id);
    if (h == null) return const Scaffold(backgroundColor: PNFrost.canvas);
    final q = h.closeQuote(_book.today);
    final give = SvCalc.totalInterestOf(h) - q.interest;
    return FrostFlowShell(
      title: h.isFd ? SvCopy.closeFdTitle : SvCopy.closeDpsTitle,
      onLeading: () => Navigator.of(context).pop(),
      cta: FrostCta(label: SvCopy.closeConfirm, enabled: _agree, onTap: () => _close(h)),
      child: ListView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
        children: [
          FrostWarn(SvCopy.closeWarn(tk(give < 0 ? 0 : give))),
          const SizedBox(height: 18),
          Text("You'll receive", style: PNFrost.style(13, FontWeight.w500, color: PNFrost.textMuted)),
          const SizedBox(height: 2),
          Text(tk(q.receive), style: PNFrost.style(38, FontWeight.w700)),
          const SizedBox(height: 2),
          Text('Into Account ••${h.debitFrom}', style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft)),
          const SizedBox(height: 18),
          SvKv([
            ('Early closure rate', '${pct(q.rate)} p.a.'),
            (h.isFd ? 'Principal' : 'Your instalments', tk(q.withdraw)),
            ('Interest earned', tk(q.interest)),
            ('Tax on interest', '−${tk(q.tax)}'),
            ('You receive', tk(q.receive)),
          ]),
          const SizedBox(height: 18),
          SvCheck(label: SvCopy.closeAgree, on: _agree, onTap: () => setState(() => _agree = !_agree)),
        ],
      ),
    );
  }
}
