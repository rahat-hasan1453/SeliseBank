import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../bills/otp_sheet.dart' show showOtpSheet;
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../feedback/feedback_screen.dart' show copyId;
import '../transfer/done_step.dart' show ResultBrandRow;
import '../transfer/flow_ui.dart';
import '../transfer/pin_sheet.dart' show showPinSheet;
import '../transfer/transfer_keypad.dart' show SlideToSend;
import 'loan_data.dart';
import 'loan_detail_screen.dart';
import 'loan_ui.dart';
import '../../brand/brand_config.dart';

/// Opens Add Money with [amount] filled in.
typedef AddMoneyFor = void Function(int amount);

/// Where the Loan screen opens: the hub, "Which invoice?" with the partner
/// pinned, or the review of [invoice].
enum LoanStart { hub, invoice }

/// Mock: how long "Getting your loan" takes.
const loanProcessing = Duration(seconds: 2);

/// Opens Loan over Home.
Future<void> openLoan(
  BuildContext context, {
  required LoanBook book,
  required AddMoneyFor addMoney,
  LoanStart start = LoanStart.hub,
  String? invoice,
}) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    transitionDuration: PNMotion.sheetIn,
    reverseTransitionDuration: PNMotion.base,
    pageBuilder: (_, a, _) => SlideTransition(
      position: Tween(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
      child: LoanScreen(book: book, addMoney: addMoney, start: start, invoice: invoice),
    ),
  ),
);

/// A loan's detail, pushed sideways.
Future<void> openLoanDetail(
  BuildContext context, {
  required LoanBook book,
  required Loan loan,
  required AddMoneyFor addMoney,
}) => Navigator.of(context).push(
  CupertinoPageRoute<void>(
    builder: (_) => LoanDetailScreen(book: book, loan: loan, addMoney: addMoney),
  ),
);

/// Loan. The hub (what's owed, each partner's limit, the loans), then Get a
/// loan one question at a time: the partner (skipped, and pinned, while only
/// one can lend), "Which invoice?" (one; a tap goes straight to the review),
/// the review, Slide → PIN + OTP, "Getting your loan", "Supplier paid".
class LoanScreen extends StatefulWidget {
  const LoanScreen({super.key, required this.book, required this.addMoney, this.start = LoanStart.hub, this.invoice});

  final LoanBook book;
  final AddMoneyFor addMoney;
  final LoanStart start;
  final String? invoice;

  @override
  State<LoanScreen> createState() => _LoanScreenState();
}

enum _Step { hub, partner, invoice, review, processing, done }

class _LoanScreenState extends State<LoanScreen> {
  late bool _borrowing = widget.start == LoanStart.invoice || widget.invoice != null;
  LoanPartner? _partner;
  late Invoice? _invoice = widget.invoice == null ? null : widget.book.invoice(widget.invoice!);
  bool _agreed = false;
  bool _processing = false;
  Loan? _taken;
  var _repaidTab = false;

  LoanBook get _book => widget.book;
  DateTime get _today => _book.now;

  @override
  void initState() {
    super.initState();
    // Opening Loan shows the limit: the customer is set up.
    WidgetsBinding.instance.addPostFrameCallback((_) => _book.markSetUp());
  }

  /// The partner: the one picked, or the only one that can lend.
  LoanPartner? get _lender => _partner ?? (_book.eligible.length == 1 ? _book.eligible.single : null);

  _Step get _step {
    if (_taken != null) return _Step.done;
    if (_processing) return _Step.processing;
    if (!_borrowing) return _Step.hub;
    if (_lender == null) return _Step.partner;
    if (_invoice == null) return _Step.invoice;
    return _Step.review;
  }

  void _set(VoidCallback f) => setState(f);

  void _getLoan() => _set(() {
    _borrowing = true;
    _partner = null;
    _invoice = null;
    _agreed = false;
  });

  void _home() => _set(() {
    _borrowing = false;
    _invoice = null;
    _taken = null;
    _agreed = false;
    _repaidTab = false;
  });

  void _back() => switch (_step) {
    _Step.review => _set(() {
      _invoice = null;
      _agreed = false;
    }),
    _Step.invoice when _partner != null => _set(() => _partner = null),
    _ => _home(),
  };

  Future<void> _confirm() async {
    final inv = _invoice!;
    final ok = await showPinSheet(context, amount: inv.amount.round(), verb: 'borrow');
    if (ok != true || !mounted) return;
    // Loans always ask for the one-time code (the live app: 6 digits, 2:00).
    final otp = await showOtpSheet(context, resendAfter: const Duration(minutes: 2));
    if (otp != true || !mounted) return;
    HapticFeedback.heavyImpact();
    _set(() => _processing = true);
    await Future<void>.delayed(loanProcessing);
    if (!mounted) return;
    final l = _book.take(inv, partner: _lender!);
    _set(() {
      _processing = false;
      _taken = l;
    });
  }

  Future<void> _readTerms() => showGlassSheet<void>(
    context,
    builder: (ctx) {
      final c = ctx.pn.colors;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PNAccentTitle('Loan', ' terms', large: true),
          const SizedBox(height: 12),
          Text(
            'The bank pays your supplier the invoice amount. You repay the amount and the lending cost on the '
            'repayment date, automatically from your ${Brand.app} account. If there isn’t enough in the account, '
            'the loan is overdue and a late fee may apply.',
            style: PNTypography.body.copyWith(color: c.textPrimary, height: 1.4),
          ),
          const SizedBox(height: 10),
          Text('MOCK: the bank’s terms go here.', style: PNTypography.caption2.copyWith(color: c.textSecondary)),
          const SizedBox(height: 16),
          PNButton(label: 'Close', expand: true, onPressed: () => Navigator.of(ctx).pop()),
          const SizedBox(height: 8),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Scaffold(
      backgroundColor: c.canvas,
      body: Stack(
        children: [
          const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
          SafeArea(
            bottom: false,
            child: ListenableBuilder(
              listenable: _book,
              builder: (context, _) {
                final step = _step;
                final panel = _panel(context, step);
                final flow = step == _Step.invoice || step == _Step.review || step == _Step.partner;
                return Column(
                  children: [
                    FlowHeader(
                      title: flow ? 'Get' : 'Loan',
                      accent: flow ? ' a loan' : '',
                      onClose: step == _Step.processing ? null : () => Navigator.of(context).maybePop(),
                      onBack: flow ? _back : null,
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        key: ValueKey('scroll-$step'),
                        padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
                        child: switch (step) {
                          _Step.hub => _hub(context),
                          _Step.processing => _processingView(context),
                          _Step.done => _done(context),
                          _ => _conversation(context, step),
                        },
                      ),
                    ),
                    if (panel != null) FlowPanel(child: panel),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ── Hub ──

  Widget _hub(BuildContext context) {
    final c = context.pn.colors;
    final active = _book.active;
    final repaid = _book.repaid;
    final list = _repaidTab ? repaid : active;
    final next = _book.nextDue ?? active.firstOrNull;
    final muted = PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (active.isNotEmpty) ...[
          Text('You owe in total', style: muted),
          const SizedBox(height: 2),
          Text(pnTaka(_book.owed), style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 32)),
          Text(
            '${active.length} active loan${active.length == 1 ? '' : 's'}'
            '${next == null ? '' : ' · next due ${loanDate(next.due)}'}',
            style: muted,
          ),
        ] else ...[
          Text('You owe nothing', style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 28)),
          const SizedBox(height: 2),
          Text(
            repaid.isEmpty ? 'Pay your suppliers now, repay in ${LoanConfig.termDays} days.' : 'All loans repaid',
            style: muted,
          ),
        ],
        const SizedBox(height: 16),
        for (final p in _book.partners) ...[
          _PartnerCard(book: _book, partner: p, onGetLoan: _getLoan),
          const SizedBox(height: 10),
        ],
        if (!_book.canBorrow) ...[
          LoanNote(LoanConfig.pausedNote, color: c.dangerText, glyph: PNGlyph.alertCircle),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 6),
        PNSegmented<bool>(
          value: _repaidTab,
          onChanged: (v) => _set(() => _repaidTab = v),
          items: [
            (value: false, label: 'Active · ${active.length}', icon: null),
            (value: true, label: 'Repaid · ${repaid.length}', icon: null),
          ],
        ),
        const SizedBox(height: 12),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(
              children: [
                PNIcon(PNGlyph.fileText, size: 28, color: c.textSecondary),
                const SizedBox(height: 10),
                Text(
                  _repaidTab ? 'Nothing repaid yet' : 'No active loans',
                  style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  _repaidTab ? 'Loans show here once repaid.' : 'Pick an invoice and we pay your supplier.',
                  style: muted,
                ),
              ],
            ),
          )
        else
          for (final l in list) ...[
            LoanRow(
              loan: l,
              book: _book,
              onTap: () => openLoanDetail(context, book: _book, loan: l, addMoney: widget.addMoney),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }

  // ── Get a loan ──

  List<Widget> _pinned(_Step step) {
    final p = _lender;
    return [
      if (p != null)
        PinnedCard(
          key: const ValueKey('partner'),
          label: 'Partner',
          leading: PartnerPlate(p, size: 38),
          value: '${p.name} · ${taka(_book.available(p))} available',
          onEdit: _book.eligible.length > 1 ? () => _set(() => _partner = null) : null,
        ),
      if (_invoice case final i? when step == _Step.review)
        PinnedCard(
          key: const ValueKey('invoice'),
          label: 'Invoice',
          leading: const GlyphAvatar(PNGlyph.fileText),
          value: '${i.no} · ${taka(i.amount)}',
          onEdit: () => _set(() {
            _invoice = null;
            _agreed = false;
          }),
        ),
    ];
  }

  Widget _conversation(BuildContext context, _Step step) {
    final (q, sub) = switch (step) {
      _Step.partner => ('Which partner?', 'Each partner has its own limit.'),
      _Step.invoice => ('Which invoice?', 'Pick one. We pay the supplier directly.'),
      _ => ('Ready to get your loan', null),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final w in _pinned(step)) ...[w, const SizedBox(height: 8)],
        const SizedBox(height: 8),
        FlowQuestion(key: ValueKey(step), title: q, subtitle: sub),
        const SizedBox(height: 14),
        switch (step) {
          _Step.partner => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final p in _book.eligible) ...[
                _PartnerCard(book: _book, partner: p, onGetLoan: () => _set(() => _partner = p)),
                const SizedBox(height: 8),
              ],
            ],
          ),
          _Step.invoice => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final i in _book.invoices) ...[
                InvoiceRow(invoice: i, fits: _book.fits(i, _lender!), onTap: () => _set(() => _invoice = i)),
                const SizedBox(height: 8),
              ],
            ],
          ),
          _ => _review(context),
        },
      ],
    );
  }

  Widget _review(BuildContext context) {
    final c = context.pn.colors;
    final i = _invoice!;
    final p = _lender!;
    final due = DateTime(_today.year, _today.month, _today.day).add(const Duration(days: LoanConfig.termDays));
    final cost = lendingCost(i.amount);
    final rate = '${(LoanConfig.annualRate * 100).round()}% a year, ${LoanConfig.termDays} days';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LoanGlass(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            children: [
              LoanKv('Invoice', '${i.item} · ${i.no}'),
              LoanKv('Paid to', i.supplier),
              LoanKv('Loan amount', taka(i.amount, decimals: true)),
              LoanKv('Lending cost · $rate', taka(cost, decimals: true)),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Divider(height: 1, color: c.textPrimary.withValues(alpha: .14)),
              ),
              LoanKv('You repay on ${loanDate(due)}', taka(i.amount + cost, decimals: true), strong: true),
            ],
          ),
        ),
        const SizedBox(height: 10),
        LoanGlass(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            children: [
              const LoanKv('Auto-repaid from', '$kBrandApp $repayAccount'),
              LoanKv('${p.name} limit after', taka(_book.available(p) - i.amount)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        const LoanNote('Keep enough in $repayAccount on the due date. Cost may change if repayment is late.'),
        const SizedBox(height: 12),
        _Terms(agreed: _agreed, onChanged: (v) => _set(() => _agreed = v), onRead: _readTerms),
      ],
    );
  }

  Widget? _panel(BuildContext context, _Step step) {
    final c = context.pn.colors;
    switch (step) {
      case _Step.review:
        if (!_agreed) {
          return Column(
            key: const ValueKey('locked'),
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Agree to the loan terms to continue',
                style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
              ),
              const SizedBox(height: 8),
              IgnorePointer(
                child: Opacity(
                  opacity: .4,
                  child: SlideToSend(label: 'Slide to get loan', onComplete: () {}),
                ),
              ),
            ],
          );
        }
        return SlideToSend(key: const ValueKey('slide'), label: 'Slide to get loan', onComplete: _confirm);
      case _Step.done:
        return Column(
          key: const ValueKey('done'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: LoanPill(
                    label: 'Share',
                    glyph: PNGlyph.share,
                    height: 46,
                    onTap: () => showPNToast(context, 'Opens the share sheet'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: LoanPill(
                    label: 'Receipt',
                    glyph: PNGlyph.fileText,
                    height: 46,
                    onTap: () => showPNToast(context, 'Receipt coming soon'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            PNButton(label: 'Done', expand: true, onPressed: _home),
          ],
        );
      default:
        return null;
    }
  }

  // ── Getting your loan, Supplier paid ──

  Widget _processingView(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 120),
      child: Column(
        children: [
          SizedBox.square(dimension: 44, child: CircularProgressIndicator(strokeWidth: 3, color: c.textPrimary)),
          const SizedBox(height: 20),
          Text('Getting your loan', style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 24)),
          const SizedBox(height: 8),
          Text(
            'This can take up to 20 seconds.\nPlease stay on this screen.',
            textAlign: TextAlign.center,
            style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 14, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _done(BuildContext context) {
    final c = context.pn.colors;
    final l = _taken!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 28),
        Center(
          child: Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFB9E894)),
            child: const Center(child: PNIcon(PNGlyph.check, size: 32, color: PNPalette.ink, stroke: 3)),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Supplier paid',
          textAlign: TextAlign.center,
          style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 24),
        ),
        const SizedBox(height: 4),
        Text(
          '${taka(l.amount)} sent to ${l.invoice.supplier}',
          textAlign: TextAlign.center,
          style: PNTypography.body.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 20),
        LoanGlass(
          padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
          child: Column(
            children: [
              // The receipt header, as on every result; the rows' right inset.
              const Padding(padding: EdgeInsets.only(right: 6), child: ResultBrandRow()),
              Padding(padding: const EdgeInsets.only(right: 6), child: LoanKv('Invoice', l.invoice.no)),
              LoanKv('Loan ID', l.id, trailing: CopyButton(l.id)),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: LoanKv('You repay on ${loanDate(l.due)}', taka(l.repay, decimals: true)),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: LoanKv('${l.partner.name} limit now', taka(_book.available(l.partner))),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        LoanNote(
          'Repays automatically on ${loanDate(l.due)} from $repayAccount. '
          'We’ll remind you ${LoanConfig.remindDays} days before.',
        ),
      ],
    );
  }
}

/// Copies [id].
class CopyButton extends StatelessWidget {
  const CopyButton(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: () => copyId(context, id),
    scale: .9,
    semanticLabel: 'Copy $id',
    child: Padding(
      padding: const EdgeInsets.only(left: 6),
      child: PNIcon(PNGlyph.copy, size: 15, color: context.pn.colors.textSecondary),
    ),
  );
}

/// A partner: its plate, line and limit, and Get a loan. One not yet live is
/// dimmed with "Soon".
class _PartnerCard extends StatelessWidget {
  const _PartnerCard({required this.book, required this.partner, required this.onGetLoan});
  final LoanBook book;
  final LoanPartner partner;
  final VoidCallback onGetLoan;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final p = partner;
    final head = Row(
      children: [
        PartnerPlate(p),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p.name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
              Text(p.line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12)),
            ],
          ),
        ),
        if (!p.live) const LoanChip('Soon'),
      ],
    );
    if (!p.live) {
      return Opacity(
        opacity: .5,
        child: Semantics(
          label: '${p.name}, coming soon',
          excludeSemantics: true,
          child: LoanGlass(child: head),
        ),
      );
    }
    final used = book.used(p);
    final muted = PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12);
    return LoanGlass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          head,
          const SizedBox(height: 14),
          LimitBar(used: used, limit: p.limit),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: Text('Used ${taka(used)}', style: muted)),
              Text(
                '${taka(book.available(p))} available',
                style: PNTypography.caption1Semi.copyWith(color: c.accentWord, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LoanPill(label: 'Get a loan', light: true, height: 44, onTap: book.canBorrow ? onGetLoan : null),
        ],
      ),
    );
  }
}

/// A loan in the hub: amount · invoice, the chip, and how it repays.
class LoanRow extends StatelessWidget {
  const LoanRow({super.key, required this.loan, required this.book, required this.onTap});
  final Loan loan;
  final LoanBook book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final l = loan;
    final today = book.now;
    final status = l.status(today);
    final short = book.shortfall(l);
    final (line, color) = switch (status) {
      LoanStatus.overdue when short > 0 => ('Add ${taka(short)} to $repayAccount to repay', c.dangerText),
      LoanStatus.overdue => ('Repays as soon as $repayAccount has enough', c.dangerText),
      LoanStatus.repaid => (
        '${l.partner.name} · repaid ${takaExact(l.repay)} on ${loanDate(l.repaidOn!)}',
        c.textSecondary,
      ),
      _ => ('${l.partner.name} · auto-repays ${takaExact(l.repay)} on ${loanDate(l.due)}', c.textSecondary),
    };
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '${taka(l.amount)}, ${l.invoice.no}, ${l.chip(today)}. $line',
      child: LoanGlass(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: pnTaka(l.amount, decimals: false)),
                        TextSpan(
                          text: '  ·  ${shortInvoice(l.invoice.no)}',
                          style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 17),
                  ),
                ),
                LoanStatusChip(l, today: today),
                const SizedBox(width: 4),
                PNIcon(PNGlyph.chevronRight, size: 15, color: c.textSecondary),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption2.copyWith(color: color, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

/// An invoice to pick: the item, "number · supplier", the amount. Over the
/// limit: dimmed, "over your limit", not tappable.
class InvoiceRow extends StatelessWidget {
  const InvoiceRow({super.key, required this.invoice, required this.onTap, this.fits = true});
  final Invoice invoice;
  final VoidCallback onTap;
  final bool fits;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final i = invoice;
    final line = '${i.no} · ${fits ? i.supplier : 'over your limit'}';
    final row = LoanGlass(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          const GlyphAvatar(PNGlyph.fileText),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(i.item, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                Text(
                  line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(taka(i.amount), style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
          if (fits) ...[const SizedBox(width: 6), PNIcon(PNGlyph.chevronRight, size: 15, color: c.textSecondary)],
        ],
      ),
    );
    if (!fits) {
      return Opacity(
        opacity: .45,
        child: Semantics(label: '${i.item}, ${taka(i.amount)}, $line', excludeSemantics: true, child: row),
      );
    }
    return PNPressable(onTap: onTap, scale: .98, semanticLabel: '${i.item}, ${taka(i.amount)}, $line', child: row);
  }
}

/// "I agree to the loan terms · Read".
class _Terms extends StatelessWidget {
  const _Terms({required this.agreed, required this.onChanged, required this.onRead});
  final bool agreed;
  final ValueChanged<bool> onChanged;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Row(
      children: [
        Expanded(
          child: PNPressable(
            onTap: () => onChanged(!agreed),
            scale: .98,
            semanticLabel: 'I agree to the loan terms, ${agreed ? 'checked' : 'not checked'}',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: PNMotion.fast,
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(7),
                      color: agreed ? c.accentWord : Colors.transparent,
                      border: Border.all(color: agreed ? c.accentWord : c.textSecondary, width: 1.5),
                    ),
                    child: agreed
                        ? const Center(child: PNIcon(PNGlyph.check, size: 14, color: PNPalette.ink, stroke: 3))
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text('I agree to the loan terms', style: PNTypography.body.copyWith(color: c.textPrimary)),
                  ),
                ],
              ),
            ),
          ),
        ),
        PNPressable(
          onTap: onRead,
          semanticLabel: 'Read the loan terms',
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Text('Read', style: PNTypography.caption1Semi.copyWith(color: c.accentWord, fontSize: 14)),
          ),
        ),
      ],
    );
  }
}
