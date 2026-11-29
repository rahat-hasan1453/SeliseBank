import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../dashboard/data/home_controller.dart' show TileSize;
import 'loan_data.dart';
import 'loan_ui.dart';

/// What the Loan widget asks Home to open. Null: the hub.
abstract final class LoanAction {
  /// "Which invoice?" with the partner pinned.
  static const getLoan = 'Get a loan';

  /// The hub (not set up yet).
  static const seeLimit = 'See my limit';

  /// "Invoice:{no}": its review.
  static String invoice(String no) => 'Invoice:$no';

  /// "AddMoney:{taka}": Add Money with the shortfall filled in.
  static String addMoney(int amount) => 'AddMoney:$amount';

  /// "Loan:{id}": its detail.
  static String loan(String id) => 'Loan:$id';
}

/// Hishabee Loan on Home: what needs the customer first.
/// - S and M, the first that applies: a loan overdue (Add money); one due
///   soon the balance doesn't cover (Add ৳X); the limit (Get a loan); not
///   set up yet (See my limit).
/// - L: the limit and what's owed, every active loan with its date and chip,
///   Add money and Get a loan; with nothing owed, the top invoices ready to
///   finance.
/// Amounts show (the limit isn't a balance). Colour on chips and text only.
class LoanWidget extends StatelessWidget {
  const LoanWidget({super.key, required this.size, required this.book, required this.open});

  final TileSize size;
  final LoanBook book;
  final void Function([String? action]) open;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: book,
    builder: (context, _) => switch (size) {
      TileSize.s || TileSize.icon => _small(context),
      TileSize.m => _medium(context),
      TileSize.l => _large(context),
    },
  );

  DateTime get _today => book.now;
  double get _available => book.available(hishabee);

  TextStyle _muted(BuildContext context) =>
      PNTypography.caption2Medium.copyWith(color: context.pn.colors.textSecondary);
  TextStyle _big(BuildContext context, [double size = 22]) =>
      PNTypography.title.copyWith(color: context.pn.colors.textPrimary, fontSize: size, height: 1.15);

  /// The most the account is short of, across the loans that need it now.
  int get _shortfall {
    final due = [...book.overdue, ?book.dueSoonShort];
    return due.isEmpty ? 0 : due.map(book.shortfall).reduce((a, b) => a > b ? a : b);
  }

  void _addMoney() => open(_shortfall > 0 ? LoanAction.addMoney(_shortfall) : null);

  // ── S ──

  Widget _small(BuildContext context) {
    final c = context.pn.colors;
    final muted = _muted(context);
    Widget card({Widget? chip, required List<Widget> body}) => PNCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 14),
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [const PartnerPlate(hishabee, size: 34), const Spacer(), ?chip],
          ),
          const Spacer(),
          ...body,
        ],
      ),
    );
    switch (book.card) {
      case LoanCard.overdue:
        final l = book.overdue.first;
        return card(
          chip: const LoanChip('Overdue', tone: LoanTone.red),
          body: [
            Text('${shortInvoice(l.invoice.no)} · ${l.late(_today)}', maxLines: 1, style: muted),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(takaExact(l.repay), style: _big(context)),
            ),
            const SizedBox(height: 6),
            LoanPill(label: 'Add money', light: true, height: 30, onTap: _addMoney),
          ],
        );
      case LoanCard.dueSoonShort:
        final l = book.dueSoonShort!;
        final d = l.daysLeft(_today);
        return card(
          chip: LoanChip(d == 0 ? 'Today' : '$d day${d == 1 ? '' : 's'}', tone: LoanTone.amber),
          body: [
            Text('Auto-repays ${loanDate(l.due)}', maxLines: 1, style: muted),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(takaExact(l.repay), style: _big(context)),
            ),
            const SizedBox(height: 2),
            Text(
              'Add ${taka(book.shortfall(l))} to $repayAccount',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption2Medium.copyWith(color: c.amberText),
            ),
          ],
        );
      case LoanCard.standard:
        final next = book.nextDue;
        return card(
          body: [
            Text('Available', style: muted),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(taka(_available), style: _big(context)),
            ),
            const SizedBox(height: 6),
            LimitBar(used: book.used(hishabee), limit: hishabee.limit, height: 6),
            const SizedBox(height: 6),
            Text(next == null ? 'Nothing to repay' : 'Next repay ${loanDate(next.due)}', maxLines: 1, style: muted),
          ],
        );
      case LoanCard.notSetUp:
        return card(
          body: [
            const PNAccentTitle('Hishabee', ' Loan'),
            const SizedBox(height: 2),
            Text('Pay suppliers now, repay later', maxLines: 2, style: muted),
            const SizedBox(height: 8),
            LoanPill(label: LoanAction.seeLimit, light: true, height: 30, onTap: () => open(LoanAction.seeLimit)),
          ],
        );
    }
  }

  // ── M ──

  Widget _medium(BuildContext context) {
    final c = context.pn.colors;
    final muted = _muted(context);
    Widget card(List<Widget> children) => PNCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 14, 14),
      onTap: open,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
    Widget head(Widget title, String line, [Widget? chip]) => Row(
      children: [
        const PartnerPlate(hishabee, size: 36),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title,
              Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
            ],
          ),
        ),
        ?chip,
      ],
    );
    Text strong(String s) => Text(s, maxLines: 1, overflow: TextOverflow.ellipsis, style: _big(context, 17));
    switch (book.card) {
      case LoanCard.overdue:
        final l = book.overdue.first;
        return card([
          head(
            strong('${takaExact(l.repay)} overdue'),
            '${shortInvoice(l.invoice.no)} · was due ${loanDate(l.due)}',
            LoanChip(l.late(_today), tone: LoanTone.red),
          ),
          const Spacer(),
          Text(
            'We’ll repay it as soon as $repayAccount has enough. New loans are paused.',
            maxLines: 2,
            style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12),
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: Text('Late fee may apply', style: PNTypography.caption2Medium.copyWith(color: c.dangerText)),
              ),
              LoanPill(label: 'Add money', light: true, height: 36, onTap: _addMoney),
            ],
          ),
        ]);
      case LoanCard.dueSoonShort:
        final l = book.dueSoonShort!;
        final d = l.daysLeft(_today);
        return card([
          head(
            strong('${takaExact(l.repay)} on ${loanDate(l.due)}'),
            '${shortInvoice(l.invoice.no)} · auto-repays from $repayAccount',
            LoanChip(d == 0 ? 'Today' : '$d day${d == 1 ? '' : 's'}', tone: LoanTone.amber),
          ),
          const Spacer(),
          Text(
            'Your balance is ${taka(book.balance)}. Add ${taka(book.shortfall(l))} before ${loanDate(l.due)}.',
            maxLines: 2,
            style: PNTypography.caption2Medium.copyWith(color: c.amberText, fontSize: 12),
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(child: Text('${taka(_available)} available', style: muted)),
              LoanPill(label: 'Add money', light: true, height: 36, onTap: _addMoney),
            ],
          ),
        ]);
      case LoanCard.standard:
        final active = book.active;
        final next = book.nextDue;
        final ready = book.ready.length;
        return card([
          head(
            const PNAccentTitle('Hishabee', ' Loan'),
            active.isEmpty
                ? (book.repaid.isEmpty ? 'No loans yet' : 'Nothing owed · all loans repaid')
                : '${active.length} active${next == null ? '' : ' · next repay ${loanDate(next.due)}'}',
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(child: Text('Used ${taka(book.used(hishabee))}', style: muted)),
              Text('${taka(_available)} available', style: PNTypography.caption2Medium.copyWith(color: c.accentWord)),
            ],
          ),
          const SizedBox(height: 5),
          LimitBar(used: book.used(hishabee), limit: hishabee.limit, height: 6),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: Text(
                  ready == 0 ? 'No invoices to finance' : '$ready invoice${ready == 1 ? '' : 's'} ready to finance',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.caption2Medium.copyWith(color: c.textPrimary),
                ),
              ),
              LoanPill(
                label: LoanAction.getLoan,
                light: true,
                height: 36,
                onTap: book.canBorrow ? () => open(LoanAction.getLoan) : null,
              ),
            ],
          ),
        ]);
      case LoanCard.notSetUp:
        return card([
          head(const PNAccentTitle('Hishabee', ' Loan'), 'Supplier invoices'),
          const Spacer(),
          Text(
            'Pay your suppliers now, repay in ${LoanConfig.termDays} days. We pay them directly.',
            maxLines: 2,
            style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12),
          ),
          const Spacer(),
          Align(
            alignment: Alignment.centerRight,
            child: LoanPill(
              label: LoanAction.seeLimit,
              light: true,
              height: 36,
              onTap: () => open(LoanAction.seeLimit),
            ),
          ),
        ]);
    }
  }

  // ── L ──

  Widget _large(BuildContext context) {
    final c = context.pn.colors;
    final muted = _muted(context);
    final active = book.active;
    final setUp = book.setUp;
    return PNCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const PartnerPlate(hishabee, size: 32),
              const SizedBox(width: 10),
              const Expanded(child: PNAccentTitle('Hishabee', ' Loan')),
              PNPressable(
                onTap: open,
                scale: .95,
                semanticLabel: 'See all',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text('See all ›', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!setUp)
            ..._pitch(context)
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Available', style: muted),
                      Text(taka(_available), style: _big(context, 24)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('You owe', style: muted),
                    Text(taka(book.owed), style: _big(context, 17)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            LimitBar(used: book.used(hishabee), limit: hishabee.limit, height: 6),
            const SizedBox(height: 5),
            Text('Limit ${taka(hishabee.limit)}', style: muted),
            const SizedBox(height: 12),
            if (active.isNotEmpty) ...[
              Text('Coming up', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
              for (final l in active.take(3))
                _UpcomingRow(loan: l, today: _today, onTap: () => open(LoanAction.loan(l.id))),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: LoanPill(label: 'Add money', height: 38, onTap: _addMoney),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: LoanPill(
                      label: LoanAction.getLoan,
                      light: true,
                      height: 38,
                      onTap: book.canBorrow ? () => open(LoanAction.getLoan) : null,
                    ),
                  ),
                ],
              ),
            ] else ...[
              Text('Ready to finance', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
              for (final i in ([...book.ready]..sort((a, b) => b.amount.compareTo(a.amount))).take(2))
                _ReadyRow(invoice: i, onTap: () => open(LoanAction.invoice(i.no))),
              const Spacer(),
              if (book.repaid.isNotEmpty)
                Row(
                  children: [
                    PNIcon(PNGlyph.checkCircle, size: 15, color: c.accentWord),
                    const SizedBox(width: 6),
                    Text('All loans repaid · ${book.repaid.length} on time', style: muted),
                  ],
                ),
            ],
          ],
        ],
      ),
    );
  }

  /// Not set up: what it is, how it works, See my limit.
  List<Widget> _pitch(BuildContext context) {
    final c = context.pn.colors;
    return [
      Text('Pay suppliers now, repay later', style: _big(context, 20)),
      const SizedBox(height: 12),
      for (final (n, s) in [
        (1, 'Pick an unpaid invoice from Hishabee'),
        (2, 'We pay your supplier directly'),
        (3, 'Repay in ${LoanConfig.termDays} days, automatically'),
      ]) ...[
        Row(
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(shape: BoxShape.circle, color: c.textPrimary.withValues(alpha: .12)),
              child: Text('$n', style: PNTypography.caption2Medium.copyWith(color: c.textPrimary)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(s, style: PNTypography.caption1.copyWith(color: c.textPrimary, fontSize: 14)),
            ),
          ],
        ),
        const SizedBox(height: 10),
      ],
      const Spacer(),
      LoanPill(label: LoanAction.seeLimit, light: true, height: 42, onTap: () => open(LoanAction.seeLimit)),
    ];
  }
}

/// "৳2,024.66 · RZB007", "Auto-repays 7 Dec", the chip.
class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow({required this.loan, required this.today, required this.onTap});
  final Loan loan;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final l = loan;
    final late = l.status(today) == LoanStatus.overdue;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '${takaExact(l.repay)}, ${l.invoice.no}, ${l.chip(today)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: takaExact(l.repay)),
                        TextSpan(
                          text: ' · ${shortInvoice(l.invoice.no)}',
                          style: TextStyle(color: c.textSecondary, fontWeight: FontWeight.w400),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
                  ),
                  Text(
                    late ? 'Was due ${loanDate(l.due)}' : 'Auto-repays ${loanDate(l.due)}',
                    style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
            LoanChip(switch (l.status(today)) {
              LoanStatus.dueSoon => () {
                final d = l.daysLeft(today);
                return d == 0 ? 'Today' : '$d day${d == 1 ? '' : 's'}';
              }(),
              LoanStatus.overdue => 'Overdue',
              _ => 'Active',
            }, tone: toneOf(l.status(today))),
          ],
        ),
      ),
    );
  }
}

/// An invoice ready to finance; opens its review.
class _ReadyRow extends StatelessWidget {
  const _ReadyRow({required this.invoice, required this.onTap});
  final Invoice invoice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final i = invoice;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '${i.item}, ${taka(i.amount)}, ${i.supplier}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: i.item),
                        TextSpan(
                          text: ' · ${taka(i.amount)}',
                          style: TextStyle(color: c.textSecondary, fontWeight: FontWeight.w400),
                        ),
                      ],
                    ),
                    style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
                  ),
                  Text(i.supplier, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12)),
                ],
              ),
            ),
            PNIcon(PNGlyph.chevronRight, size: 15, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}
