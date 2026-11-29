import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../bills/otp_sheet.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton;
import '../transfer/done_step.dart';
import '../transfer/flow_ui.dart';
import '../transfer/transfer_flow.dart' show receiptDateTime;
import '../transfer/transfer_keypad.dart';
import 'advance_data.dart';
import '../business/business_mode.dart' show inBusiness;
import '../../brand/brand_config.dart';

/// The sample customer's book, kept for the session so an advance taken or
/// repaid is still there when NOW Advance is opened again.
final AdvanceBook personalAdvanceBook = MockAdvanceBook.sample();

/// The business's advances: none, and no fixed deposits to borrow against yet.
final AdvanceBook businessAdvanceBook = MockAdvanceBook();

/// The advances of the mode the app is in.
AdvanceBook get sampleAdvanceBook => inBusiness ? businessAdvanceBook : personalAdvanceBook;

enum _View { home, detail, apply, pay, done }

enum _ApplyStep { fd, amount, plan, review }

/// What the success page reports.
typedef _Receipt = ({bool got, Advance advance, int amount, String covers, String reference, DateTime at});

/// NOW Advance, full screen: the overview (what can be borrowed, active and
/// repaid advances), getting an advance and paying one in the conversational
/// style of the other flows, an advance's details, and the success page.
class AdvanceScreen extends StatefulWidget {
  const AdvanceScreen({super.key, this.book, this.fromName = 'Mariah Khatun', this.fromAccount = '290122309621'});

  /// Defaults to the sample customer's.
  final AdvanceBook? book;

  /// The customer's one account: an advance lands there and is repaid from it.
  final String fromName;
  final String fromAccount;

  @override
  State<AdvanceScreen> createState() => _AdvanceScreenState();
}

class _AdvanceScreenState extends State<AdvanceScreen> {
  late final AdvanceBook _book = widget.book ?? sampleAdvanceBook;
  _View _view = _View.home;

  /// The advance whose details are open, or being paid.
  Advance? _advance;

  // Getting an advance: the answers so far, and the question that is up.
  _ApplyStep _step = _ApplyStep.fd;
  FixedDeposit? _fd;
  int? _amount;
  int? _months;

  // Paying: the choice (none on arrival), and whether it is being reviewed.
  PayKind? _option;
  bool _reviewing = false;

  _Receipt? _receipt;

  void _go(_View v) => setState(() => _view = v);

  /// Close or Back: one level up, leaving NOW Advance from the overview.
  void _leave() {
    switch (_view) {
      case _View.home:
        Navigator.of(context).maybePop();
      case _View.pay:
        _go(_View.detail);
      case _View.detail || _View.apply || _View.done:
        _go(_View.home);
    }
  }

  void _openAdvance(Advance a) => setState(() {
    _advance = a;
    _view = _View.detail;
  });

  // ── Getting an advance ──

  void _startApply() => setState(() {
    _fd = null;
    _amount = null;
    _months = null;
    _step = _ApplyStep.fd;
    _view = _View.apply;
  });

  AdvancePlan? get _plan => _fd == null || _amount == null || _months == null
      ? null
      : _book.plansFor(_fd!, _amount!).where((p) => p.months == _months).firstOrNull;

  /// The first question still unanswered (or whose answer no longer fits).
  _ApplyStep get _nextStep => _amount == null || _amount! > _book.maxFor(_fd!)
      ? _ApplyStep.amount
      : !(_plan?.available ?? false)
      ? _ApplyStep.plan
      : _ApplyStep.review;

  void _pickFd(FixedDeposit fd) {
    HapticFeedback.selectionClick();
    setState(() {
      _fd = fd;
      if (!(_plan?.available ?? false)) _months = null;
      _step = _nextStep;
    });
  }

  void _setAmount(int v) => setState(() {
    _amount = v;
    if (!(_plan?.available ?? false)) _months = null;
    _step = _nextStep;
  });

  void _pickPlan(AdvancePlan p) {
    HapticFeedback.selectionClick();
    setState(() {
      _months = p.months;
      _step = _ApplyStep.review;
    });
  }

  String _reference() => 'NA${26286000 + math.Random().nextInt(999)}';

  /// No PIN or code to take an advance.
  void _take() {
    HapticFeedback.heavyImpact();
    final a = _book.take(_fd!, _amount!, _months!);
    setState(() {
      _receipt = (got: true, advance: a, amount: a.amount, covers: '', reference: _reference(), at: DateTime.now());
      _view = _View.done;
    });
  }

  // ── Paying ──

  void _startPay() {
    final options = _book.payOptions(_advance!);
    setState(() {
      // With one choice there is nothing to ask.
      _option = options.length == 1 ? options.single.kind : null;
      _reviewing = options.length == 1;
      _view = _View.pay;
    });
  }

  /// The ring fills and the card turns purple for a moment, then on to review.
  void _pickOption(PayOption o) {
    HapticFeedback.selectionClick();
    setState(() => _option = o.kind);
    Future<void>.delayed(const Duration(milliseconds: 260), () {
      if (mounted && _view == _View.pay && _option == o.kind) setState(() => _reviewing = true);
    });
  }

  Future<void> _pay(PayOption o) async {
    final ok = await showOtpSheet(context);
    if (ok != true || !mounted) return;
    HapticFeedback.heavyImpact();
    final a = _advance!;
    final (amount, covers) = (o.amount, o.covers);
    _book.pay(a, o);
    setState(() {
      _receipt = (got: false, advance: a, amount: amount, covers: covers, reference: _reference(), at: DateTime.now());
      _view = _View.done;
    });
  }

  // ── Layout ──

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PopScope(
      canPop: _view == _View.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: c.canvas,
        body: Stack(
          children: [
            const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
            SafeArea(
              bottom: false,
              child: ListenableBuilder(
                listenable: _book,
                builder: (context, _) => Column(
                  children: [
                    _Header(back: _view == _View.detail, onTap: _leave),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: PNMotion.fast,
                        child: KeyedSubtree(
                          key: ValueKey(_view),
                          child: switch (_view) {
                            _View.home => _home(context),
                            _View.detail => _detail(context),
                            _View.apply => _apply(context),
                            _View.pay => _paying(context),
                            _View.done => _done(context),
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _pad = EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16);

  // ── Overview ──

  Widget _home(BuildContext context) {
    final b = _book;
    if (b.deposits.isEmpty) {
      return _Empty(
        title: 'An advance needs a fixed deposit',
        text:
            'NOW Advance lends against a fixed deposit you hold with ${Brand.bank}. '
            'Open one, and you can borrow up to ${advanceTaka(b.limit)} here.',
      );
    }
    final (active, repaid) = (b.active, b.repaid);
    final note = b.available <= 0
        ? 'You’ve used your full ${advanceTaka(b.limit)} limit. Repay an advance in full to borrow again; '
              'paying part of one doesn’t free it.'
        : !b.hasFreeDeposit
        ? 'Each of your fixed deposits is already backing an advance. Repay one in full to use it again.'
        : null;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: _pad,
            child: _Stretch([
              _Hero(available: b.available, taken: b.taken, limit: b.limit),
              if (active.isEmpty)
                const _Empty(
                  top: 38,
                  title: 'No advances yet',
                  text:
                      'Borrow against a fixed deposit and repay in one, two or three monthly payments. '
                      'Your deposit stays invested.',
                )
              else ...[
                const _Label('Active'),
                for (final a in active)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _AdvanceCard(advance: a, onTap: () => _openAdvance(a)),
                  ),
              ],
              if (repaid.isNotEmpty) ...[
                const _Label('Repaid'),
                for (final a in repaid) _RepaidRow(advance: a, today: b.today, onTap: () => _openAdvance(a)),
              ],
            ]),
          ),
        ),
        note != null ? _DockNote(note) : _DockButton(label: 'Get an advance', onTap: _startApply),
      ],
    );
  }

  // ── An advance's details ──

  Widget _detail(BuildContext context) {
    final c = context.pn.colors;
    final a = _advance!;
    final next = a.next;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: _pad,
            child: _Stretch([
              Center(
                child: Text(
                  advanceTaka(a.amount),
                  style: PNTypography.amountXL.copyWith(
                    color: c.textPrimary,
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Taken on ${advanceDate(a.takenOn)}',
                    style: PNTypography.caption1.copyWith(color: c.textSecondary),
                  ),
                  const SizedBox(width: 8),
                  _Tag.of(a),
                ],
              ),
              if (a.isOverdue) ...[
                const SizedBox(height: 12),
                _Notice(
                  '${advanceTaka(a.overdueSum)} is overdue. '
                  '${next != null ? 'It will be collected with your ${advanceDay(next.due)} auto-debit unless you pay '
                            'it sooner.' : 'There is no auto-debit left to collect it, so it needs paying by hand.'} '
                  'Your fixed deposit stays locked until it’s paid.',
                ),
              ],
              const SizedBox(height: 14),
              _Segments(a),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(child: _Figure(advanceTaka(a.paid), ' paid')),
                  _Figure(advanceTaka(a.left), ' left'),
                ],
              ),
              const _Label('Payments'),
              for (final p in a.payments) _PaymentRow(payment: p, last: p == a.payments.last),
              const _Label('The advance'),
              _Group([
                ('Interest (${AdvanceBook.rateLabel})', advanceTaka(a.interest), false),
                if (a.fees > 0) ('Late fees (${AdvanceBook.feeLabel} each)', advanceTaka(a.fees), true),
                ('Total to repay', advanceTaka(a.total + a.fees), false),
                ('Auto-debit', '${ordinal(a.debitDay)} of each month', false),
              ]),
              const _Label('Backed by'),
              _Group([
                ('Fixed deposit', a.fd.label, false),
                ('Matures', advanceDate(a.fd.maturity), false),
                if (!a.closed) ('Amount held', advanceTaka(a.held), false),
                a.closed ? ('Status', 'Released', false) : ('Until repaid', 'Locked, still earning', false),
              ]),
              if (!a.closed)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    'The amount held goes down each time you repay.',
                    style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                  ),
                ),
            ]),
          ),
        ),
        // One way to pay: no button on each instalment.
        if (!a.closed) _DockButton(label: 'Make a payment', onTap: _startPay),
      ],
    );
  }

  // ── Getting an advance ──

  Widget _apply(BuildContext context) {
    final b = _book;
    final step = _step;
    void edit(_ApplyStep s) => setState(() => _step = s);
    final plan = _plan;
    final cards = <Widget>[
      if (_fd != null && step != _ApplyStep.fd)
        PinnedCard(
          key: const ValueKey('fd'),
          label: 'Backed by',
          leading: const _FdPlate(size: 38),
          value: _fd!.label,
          detail: '${advanceTaka(_fd!.balance)} · matures ${advanceDate(_fd!.maturity)}',
          onEdit: () => edit(_ApplyStep.fd),
        ),
      if (_amount != null && step != _ApplyStep.amount)
        PinnedCard(
          key: const ValueKey('amount'),
          label: 'Amount',
          leading: const GlyphAvatar(PNGlyph.send),
          value: advanceTaka(_amount!),
          onEdit: () => edit(_ApplyStep.amount),
        ),
      if (plan != null && step != _ApplyStep.plan)
        PinnedCard(
          key: const ValueKey('plan'),
          label: 'Pay back over',
          leading: const GlyphAvatar(PNGlyph.calendar),
          value: plan.name,
          detail: plan.months == 1
              ? '${advanceTaka(plan.total)} on ${advanceDay(plan.ends)}'
              : '${advanceTaka(plan.instalment)} a month',
          onEdit: () => edit(_ApplyStep.plan),
        ),
    ];
    final (q, sub) = switch (step) {
      _ApplyStep.fd => (
        'Which fixed deposit backs it?',
        'It stays invested and keeps earning. It’s locked until the advance is repaid, and never spent.',
      ),
      _ApplyStep.amount => ('How much?', null),
      _ApplyStep.plan => (
        'Pay it back over?',
        'Interest is a flat ${AdvanceBook.rateLabel}, ${advanceTaka(b.interestOn(_amount!))}, whichever you choose. '
            'Payments are auto-debited on the ${ordinal(b.today.day)}.',
      ),
      _ApplyStep.review => ('Ready to borrow', 'Check everything above. Tap any card to change it.'),
    };
    final panel = switch (step) {
      _ApplyStep.amount => _amountPanel(),
      _ApplyStep.review => _borrowPanel(context),
      _ => null,
    };
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: _pad,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: 8), child: card),
                const SizedBox(height: 14),
                FlowQuestion(key: ValueKey(step), title: q, subtitle: sub),
                const SizedBox(height: 16),
                if (step == _ApplyStep.fd)
                  for (final fd in b.deposits)
                    _Pill(
                      title: fd.label,
                      line: '${advanceTaka(fd.balance)} · matures ${advanceDate(fd.maturity)}',
                      selected: fd.number == _fd?.number,
                      unavailable: b.blockOn(fd)?.reason,
                      onTap: () => _pickFd(fd),
                    ),
                if (step == _ApplyStep.plan)
                  for (final p in b.plansFor(_fd!, _amount!))
                    _Pill(
                      title: p.name,
                      line: _planLine(p),
                      trailing: p.months == 1 ? advanceTaka(p.total) : '${advanceTaka(p.instalment)} × ${p.months}',
                      selected: p.months == _months,
                      unavailable: p.blocked,
                      reasonBelow: true,
                      onTap: () => _pickPlan(p),
                    ),
              ],
            ),
          ),
        ),
        if (panel != null) FlowPanel(child: panel),
      ],
    );
  }

  String _planLine(AdvancePlan p) => p.months == 1
      ? 'One payment on ${advanceDay(p.ends)}'
      : p.even
      ? '${advanceTaka(p.instalment)} a month, ending ${advanceDate(p.ends)}'
      : '${advanceTaka(p.instalment)} a month, ${advanceTaka(p.lastInstalment)} the last, '
            'ending ${advanceDate(p.ends)}';

  Widget _amountPanel() {
    final max = _book.maxFor(_fd!);
    return AmountEntry(
      key: const ValueKey('amount-entry'),
      balance: 0,
      initial: _amount,
      quick: [
        for (final v in const [5000, 10000])
          if (v < max) (advanceTaka(v), v),
        ('Max ${advanceTaka(max)}', max),
      ],
      line: (v) => v > max
          ? (text: 'That’s more than the ${advanceTaka(max)} you can borrow', warn: true)
          : (text: 'You can borrow up to ${advanceTaka(max)}', warn: false),
      onContinue: _setAmount,
    );
  }

  Widget _borrowPanel(BuildContext context) {
    final c = context.pn.colors;
    final b = _book;
    final amount = _amount!;
    return Column(
      key: const ValueKey('borrow'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PanelRow('Interest (${AdvanceBook.rateLabel})', advanceTaka(b.interestOn(amount))),
        _PanelRow('Total to repay', advanceTaka(amount + b.interestOn(amount))),
        _PanelRow('First auto-debit', advanceDate(b.firstDebit)),
        const SizedBox(height: 8),
        FlowWarning(
          'Miss a payment and a ${advanceTaka(b.lateFeeOn(amount))} late fee (${AdvanceBook.feeLabel}) '
          'is added each time.',
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text('You get', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            ),
            Text(advanceTaka(amount), style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24)),
          ],
        ),
        const SizedBox(height: 12),
        SlideToSend(label: 'Slide to get advance', onComplete: _take),
      ],
    );
  }

  // ── Paying ──

  Widget _paying(BuildContext context) {
    final c = context.pn.colors;
    final a = _advance!;
    final options = _book.payOptions(a);
    final chosen = options.where((o) => o.kind == _option).firstOrNull;
    final reviewing = _reviewing && chosen != null;
    final only = options.length == 1;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: _pad,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PinnedCard(
                  key: const ValueKey('towards'),
                  label: 'Paying towards',
                  leading: const PNGlassIcon(size: 38, child: PNAppGlyph(PNApp.nowadvance, size: 38)),
                  value: '${advanceTaka(a.amount)} advance',
                  detail: '${a.fd.label} · ${advanceTaka(a.left)} left',
                  onEdit: null,
                ),
                if (reviewing) ...[
                  const SizedBox(height: 8),
                  PinnedCard(
                    key: const ValueKey('paying'),
                    label: 'Paying',
                    leading: const GlyphAvatar(PNGlyph.send),
                    value: chosen.title,
                    detail: chosen.summary,
                    // The earlier choice is still selected when the question reopens.
                    onEdit: only ? null : () => setState(() => _reviewing = false),
                  ),
                ],
                const SizedBox(height: 22),
                if (reviewing)
                  const FlowQuestion(
                    key: ValueKey('ready'),
                    title: 'Ready to pay',
                    subtitle: 'Check everything above. Tap any card to change it.',
                  )
                else ...[
                  const FlowQuestion(key: ValueKey('what'), title: 'What do you want to pay?'),
                  const SizedBox(height: 16),
                  for (final o in options)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _OptionCard(option: o, selected: o.kind == _option, onTap: () => _pickOption(o)),
                    ),
                ],
              ],
            ),
          ),
        ),
        if (reviewing)
          FlowPanel(
            child: Column(
              key: const ValueKey('pay'),
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The breakdown was on the option; with one option it was never seen.
                if (only)
                  for (final (label, value) in chosen.lines) _PanelRow(label, advanceTaka(value)),
                const _PanelRow('From', '$kBrandApp Transaction Account'),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: Text('Total', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                    ),
                    Text(
                      advanceTaka(chosen.amount),
                      style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SlideToSend(label: 'Slide to pay', onComplete: () => _pay(chosen)),
              ],
            ),
          ),
      ],
    );
  }

  // ── Done ──

  Widget _done(BuildContext context) {
    final r = _receipt!;
    final a = r.advance;
    final account = SuccessPage.account(name: widget.fromName, number: widget.fromAccount);
    final SuccessParty advance = (
      avatar: const _FdPlate(size: 40),
      title: 'NOW Advance · ${advanceTaka(a.amount)}',
      detail: 'Backed by ${a.fd.label}',
    );
    final (from, to) = r.got ? (advance, account) : (account, advance);
    final first = a.payments.first;
    return SuccessPage(
      key: ValueKey(r.reference),
      title: r.got ? 'Advance received' : 'Payment successful',
      amount: r.amount,
      status: r.got
          ? 'In your account now'
          : a.closed
          ? 'Advance repaid in full'
          : 'Paid just now',
      from: from,
      toAvatar: to.avatar,
      toTitle: to.title,
      toDetail: to.detail,
      details: [
        if (r.got) ...[
          successDetail(
            'Repayment',
            a.months == 1
                ? '${advanceTaka(a.total)} once'
                : first.amount == a.payments.last.amount
                ? '${advanceTaka(first.amount)} × ${a.months} months'
                : '${advanceTaka(first.amount)} × ${a.months - 1}, then ${advanceTaka(a.payments.last.amount)}',
          ),
          successDetail('First auto-debit', advanceDate(first.due)),
          successDetail('Total to repay', advanceTaka(a.total)),
        ] else ...[
          successDetail('Covers', r.covers),
          a.closed
              ? successDetail('Fixed deposit', '${a.fd.label} released')
              : successDetail('Left to repay', advanceTaka(a.left)),
        ],
        successDetail('Transaction ID', r.reference, copy: true),
        successDetail('Date & time', receiptDateTime(r.at)),
      ],
      // Favourites and scheduling don't apply to a loan.
      action: (icon: PNGlyph.fileText, label: 'View advance', onTap: () => _openAdvance(a)),
      // Back to the advance, or to the overview once it is repaid.
      onDone: () => r.got || a.closed ? _go(_View.home) : _openAdvance(a),
      shareName: '${Brand.app} Advance ${r.reference}',
      shareText: 'NOW Advance · Transaction ID ${r.reference}',
    );
  }
}

// ───────────────────────────── Pieces ─────────────────────────────

const _ok = Color(0xFF7BE05A);
const _red = Color(0xFFFF6B6F);

Color _bad(BuildContext context) => context.pn.isDark ? const Color(0xFFFF9A9D) : context.pn.colors.danger;

/// Close (or Back, on an advance's details) and the two-tone title.
class _Header extends StatelessWidget {
  const _Header({required this.back, required this.onTap});
  final bool back;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 8),
    child: SizedBox(
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: GlassCircleButton(
              icon: back ? PNGlyph.chevronLeft : PNGlyph.close,
              label: back ? 'Back' : 'Close',
              size: 44,
              onTap: onTap,
            ),
          ),
          const PNAccentTitle('NOW', ' Advance', large: true, onHero: true),
        ],
      ),
    ),
  );
}

/// A page's content, top to bottom at full width.
class _Stretch extends StatelessWidget {
  const _Stretch(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
}

/// Uppercase tracked section label ("ACTIVE").
class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Semantics(
      header: true,
      child: Text(
        text.toUpperCase(),
        style: PNTypography.caption2Medium.copyWith(
          color: context.pn.colors.textSecondary,
          fontSize: 11.5,
          letterSpacing: 1.2,
        ),
      ),
    ),
  );
}

/// A centred message where there is nothing to list.
class _Empty extends StatelessWidget {
  const _Empty({required this.title, required this.text, this.top = 46});
  final String title;
  final String text;
  final double top;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(22, top, 22, 0),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: PNTypography.titleL.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}

/// "Available to borrow": the amount, and how much of the limit is taken.
class _Hero extends StatelessWidget {
  const _Hero({required this.available, required this.taken, required this.limit});
  final int available;
  final int taken;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final small = PNTypography.caption1.copyWith(color: c.textSecondary);
    return Semantics(
      label:
          'Available to borrow ${advanceTaka(available)}. ${advanceTaka(taken)} taken of ${advanceTaka(limit)} limit',
      excludeSemantics: true,
      child: Column(
        children: [
          const SizedBox(height: 6),
          Text('Available to borrow', style: PNTypography.label.copyWith(color: c.textSecondary)),
          const SizedBox(height: 2),
          Text(advanceTaka(available), style: PNTypography.amountXL.copyWith(color: c.textPrimary, fontSize: 40)),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 6,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: c.textPrimary.withValues(alpha: .12)),
                  FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: limit == 0 ? 0 : (taken / limit).clamp(0, 1).toDouble(),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        // Amber once the limit is used.
                        color: taken >= limit ? flowAmber : _ok,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(child: _Figure(advanceTaka(taken), ' taken')),
              Text('of ${advanceTaka(limit)} limit', style: small),
            ],
          ),
        ],
      ),
    );
  }
}

/// A figure in full strength with its word muted: "৳8,090 paid".
class _Figure extends StatelessWidget {
  const _Figure(this.figure, this.word);
  final String figure;
  final String word;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: figure,
            style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w600),
          ),
          TextSpan(text: word),
        ],
      ),
      style: PNTypography.caption1.copyWith(color: c.textSecondary),
    );
  }
}

enum _Tone { ok, bad, next, quiet }

/// A small italic status tag: On track, Overdue, Due next, Upcoming, Paid, Repaid.
class _Tag extends StatelessWidget {
  const _Tag(this.label, this.tone);

  /// An advance's state.
  factory _Tag.of(Advance a) => a.closed
      ? const _Tag('Repaid', _Tone.quiet)
      : a.isOverdue
      ? const _Tag('Overdue', _Tone.bad)
      : const _Tag('On track', _Tone.ok);

  /// A payment's state.
  factory _Tag.payment(Instalment p) => switch (p.status) {
    InstalmentStatus.paid => const _Tag('Paid', _Tone.ok),
    InstalmentStatus.overdue => const _Tag('Overdue', _Tone.bad),
    InstalmentStatus.dueNext => const _Tag('Due next', _Tone.next),
    InstalmentStatus.upcoming => const _Tag('Upcoming', _Tone.quiet),
  };

  final String label;
  final _Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final (fg, tint) = switch (tone) {
      _Tone.ok => (c.accentWord, c.accentWord),
      _Tone.bad => (_bad(context), _red),
      _Tone.next => (c.isDark ? const Color(0xFFD9CCFF) : c.link, const Color(0xFFB399FB)),
      _Tone.quiet => (c.textSecondary, c.textSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: tone == _Tone.quiet ? .06 : .14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tint.withValues(alpha: tone == _Tone.quiet ? .3 : .55)),
      ),
      child: Text(label, style: PNTypography.chip.copyWith(color: fg)),
    );
  }
}

/// One bar per payment: green for what's paid, red for what's overdue, so a
/// part-collected payment shows both.
class _Segments extends StatelessWidget {
  const _Segments(this.advance);
  final Advance advance;

  @override
  Widget build(BuildContext context) {
    final track = context.pn.colors.textPrimary.withValues(alpha: .14);
    return Row(
      children: [
        for (final p in advance.payments) ...[
          if (p.n > 1) const SizedBox(width: 4),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: 6,
                child: LayoutBuilder(
                  builder: (context, box) {
                    final paid = (p.paid / (p.amount + p.fee)).clamp(0, 1) * box.maxWidth;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(width: paid, color: _ok),
                        Expanded(child: ColoredBox(color: p.isOverdue ? _red : track)),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// An active advance on the overview.
class _AdvanceCard extends StatelessWidget {
  const _AdvanceCard({required this.advance, required this.onTap});
  final Advance advance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final a = advance;
    final next = a.next;
    final small = PNTypography.caption1.copyWith(color: c.textSecondary);
    final strong = PNTypography.caption1Semi.copyWith(color: c.textPrimary, letterSpacing: 0);
    final payments = '${a.months} ${a.months == 1 ? 'payment' : 'payments'}';
    return PNPressable(
      onTap: onTap,
      scale: .97,
      semanticLabel: [
        '${advanceTaka(a.amount)} advance',
        '${a.fd.label}, $payments',
        a.isOverdue ? 'Overdue' : 'On track',
        next != null
            ? 'Next auto-debit ${advanceDay(next.due)}, ${advanceTaka(a.nextDebit)}'
            : 'No auto-debit left, ${advanceTaka(a.overdueSum)}',
        if (a.isOverdue) '${advanceTaka(a.overdueSum)} overdue',
      ].join(', '),
      child: PNGlass(
        radius: BorderRadius.circular(20),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(advanceTaka(a.amount), style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 17)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${a.fd.label} · $payments',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.caption2.copyWith(color: c.textSecondary),
                  ),
                ),
                _Tag.of(a),
              ],
            ),
            const SizedBox(height: 10),
            _Segments(a),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: next != null
                      ? Text.rich(
                          TextSpan(
                            children: [
                              const TextSpan(text: 'Next auto-debit '),
                              TextSpan(text: advanceDay(next.due), style: strong),
                            ],
                          ),
                          style: small,
                        )
                      : Text('No auto-debit left', style: small),
                ),
                Text(advanceTaka(next != null ? a.nextDebit : a.overdueSum), style: strong),
              ],
            ),
            if (a.isOverdue)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${advanceTaka(a.overdueSum)} overdue${next != null ? ', included above' : ''}',
                  style: PNTypography.caption1Semi.copyWith(color: _bad(context), letterSpacing: 0),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A repaid advance: a simple row that opens the same details page.
class _RepaidRow extends StatelessWidget {
  const _RepaidRow({required this.advance, required this.today, required this.onTap});
  final Advance advance;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final a = advance;
    final line = '${a.fd.label} · repaid ${advanceDate(a.closedOn ?? today)}';
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '${advanceTaka(a.amount)} advance, $line',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.accentWord.withValues(alpha: .18),
                border: Border.all(color: c.accentWord.withValues(alpha: .5)),
              ),
              child: Center(child: PNIcon(PNGlyph.check, size: 16, color: c.accentWord)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(advanceTaka(a.amount), style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                  Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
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

/// The purple button docked at the bottom.
class _DockButton extends StatelessWidget {
  const _DockButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(10, 8, 10, MediaQuery.paddingOf(context).bottom + 8),
    child: PNPressable(
      onTap: onTap,
      scale: .97,
      semanticLabel: label,
      child: PNNativeGlass(
        height: 54,
        radius: 27,
        tint: context.pn.colors.accent.withAlpha(0xD9),
        interactive: true,
        child: Center(
          child: Text(label, style: PNTypography.bodySemi.copyWith(color: Colors.white)),
        ),
      ),
    ),
  );
}

/// In the button's place when no advance can be taken, saying why.
class _DockNote extends StatelessWidget {
  const _DockNote(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(24, 8, 24, MediaQuery.paddingOf(context).bottom + 12),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: PNTypography.caption1.copyWith(color: context.pn.colors.textSecondary),
    ),
  );
}

/// The red notice on an overdue advance.
class _Notice extends StatelessWidget {
  const _Notice(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final fg = _bad(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: _red.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _red.withValues(alpha: .5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: PNIcon(PNGlyph.alertCircle, size: 16, color: fg),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: PNTypography.caption1.copyWith(color: fg, height: 1.4)),
          ),
        ],
      ),
    );
  }
}

/// One payment on the timeline: its number (or ✓) on the line, its state and
/// amount, and what happened or will.
class _PaymentRow extends StatelessWidget {
  const _PaymentRow({required this.payment, required this.last});
  final Instalment payment;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final p = payment;
    final small = PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5, height: 1.5);
    final lines = switch (p.status) {
      InstalmentStatus.paid => [(p.fee > 0 ? 'Included a ${advanceTaka(p.fee)} late fee' : 'Paid in full', false)],
      InstalmentStatus.overdue => [
        (
          p.paid > 0
              ? '${advanceTaka(p.paid)} collected on ${advanceDay(p.due)}'
              : 'Auto-debit on ${advanceDay(p.due)} didn’t go through',
          false,
        ),
        ('${advanceTaka(p.unpaid)} unpaid + ${advanceTaka(p.fee)} late fee', true),
      ],
      _ => [('Auto-debit on ${advanceDate(p.due)}', false)],
    };
    final amount = advanceTaka(p.isPaid ? p.amount + p.fee : p.owed);
    final (dot, ink) = switch (p.status) {
      InstalmentStatus.paid => (_ok, PNPalette.ink),
      InstalmentStatus.overdue => (_red, PNPalette.ink),
      InstalmentStatus.dueNext => (context.pn.colors.accent, Colors.white),
      InstalmentStatus.upcoming => (c.textPrimary.withValues(alpha: .1), c.textPrimary),
    };
    return Semantics(
      label: ['Payment ${p.n}', _Tag.payment(p).label, amount, for (final l in lines) l.$1].join(', '),
      excludeSemantics: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 22,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: dot,
                      border: p.status == InstalmentStatus.upcoming
                          ? Border.all(color: c.textPrimary.withValues(alpha: .24))
                          : null,
                    ),
                    child: p.isPaid
                        ? const PNIcon(PNGlyph.check, size: 12, color: PNPalette.ink, stroke: 3)
                        : Text('${p.n}', style: PNTypography.caption2Medium.copyWith(color: ink, height: 1)),
                  ),
                  if (!last) Expanded(child: Container(width: 1.5, color: c.textPrimary.withValues(alpha: .2))),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text('Payment ${p.n}', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                        const SizedBox(width: 8),
                        _Tag.payment(p),
                        const Spacer(),
                        Text(amount, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                      ],
                    ),
                    for (final (text, bad) in lines)
                      Text(text, style: bad ? small.copyWith(color: _bad(context)) : small),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Label and value lines on glass, divided. A true third field draws the value red.
class _Group extends StatelessWidget {
  const _Group(this.rows);
  final List<(String, String, bool)> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNGlass(
      radius: BorderRadius.circular(20),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: [
          for (final (i, (label, value, bad)) in rows.indexed)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                border: i == 0 ? null : Border(top: BorderSide(color: c.textPrimary.withValues(alpha: .1))),
              ),
              child: Semantics(
                label: '$label: $value',
                excludeSemantics: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        value,
                        textAlign: TextAlign.right,
                        style: PNTypography.caption1Semi.copyWith(
                          color: bad ? _bad(context) : c.textPrimary,
                          fontSize: 13,
                          letterSpacing: 0,
                        ),
                      ),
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

/// A label and its value on the bottom panel.
class _PanelRow extends StatelessWidget {
  const _PanelRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
          ),
          const SizedBox(width: 12),
          Text(value, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, letterSpacing: 0)),
        ],
      ),
    );
  }
}

/// "FD" on a white disc: a fixed deposit.
class _FdPlate extends StatelessWidget {
  const _FdPlate({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
    child: Text(
      'FD',
      style: PNTypography.caption3Semi.copyWith(color: PNPalette.ink, fontSize: size * .27),
    ),
  );
}

/// A tap-to-choose pill: purple when it is the current answer. An
/// [unavailable] one stays listed, faded, with the reason.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.title,
    required this.line,
    required this.onTap,
    this.trailing,
    this.selected = false,
    this.unavailable,
    this.reasonBelow = false,
  });
  final String title;
  final String line;
  final String? trailing;
  final bool selected;
  final String? unavailable;

  /// The reason replaces [line] (a sentence) instead of sitting at the end (two words).
  final bool reasonBelow;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final off = unavailable != null;
    final on = selected && !off;
    final pill = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: on ? context.pn.colors.accent.withAlpha(0xD9) : Colors.white.withValues(alpha: c.isDark ? .08 : .55),
        border: Border.all(
          color: on ? Colors.white.withValues(alpha: .35) : Colors.white.withValues(alpha: c.isDark ? .16 : .7),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: PNTypography.caption1Semi.copyWith(
                    color: on ? Colors.white : c.textPrimary,
                    fontSize: 14,
                    letterSpacing: 0,
                  ),
                ),
                Text(
                  off && reasonBelow ? unavailable! : line,
                  style: PNTypography.caption2.copyWith(
                    color: on ? Colors.white.withValues(alpha: .85) : c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          if (off && !reasonBelow)
            Text(unavailable!, style: PNTypography.caption2Medium.copyWith(color: c.textPrimary))
          else if (!off && trailing != null)
            Text(
              trailing!,
              style: PNTypography.bodySemi.copyWith(color: on ? Colors.white : c.textPrimary, fontSize: 15),
            )
          else if (!off)
            PNIcon(PNGlyph.chevronRight, size: 16, color: on ? Colors.white : c.textSecondary),
        ],
      ),
    );
    final spoken = [title, line, ?trailing, if (off) 'Unavailable: $unavailable', if (on) 'selected'].join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: off
          ? Semantics(
              label: spoken,
              excludeSemantics: true,
              child: Opacity(opacity: .45, child: pill),
            )
          : PNPressable(onTap: onTap, scale: .97, semanticLabel: spoken, child: pill),
    );
  }
}

/// One answer to "What do you want to pay?": a selection ring, the name and
/// total, then how the total is made up.
class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.option, required this.selected, required this.onTap});
  final PayOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final o = option;
    final lines = o.lines;
    final fg = selected ? Colors.white : c.textPrimary;
    final muted = selected ? Colors.white.withValues(alpha: .9) : c.textSecondary;
    final small = PNTypography.caption1.copyWith(color: muted, height: 1.7);
    return PNPressable(
      onTap: onTap,
      scale: .97,
      semanticLabel: [
        o.title,
        advanceTaka(o.amount),
        for (final (label, value) in lines) '$label ${advanceTaka(value)}',
        ?o.note,
        if (selected) 'selected',
      ].join(', '),
      child: AnimatedContainer(
        duration: PNMotion.fast,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: selected
              ? context.pn.colors.accent.withAlpha(0xD9)
              : Colors.white.withValues(alpha: c.isDark ? .13 : .55),
          border: Border.all(color: Colors.white.withValues(alpha: selected ? .35 : (c.isDark ? .24 : .7))),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AnimatedContainer(
                  duration: PNMotion.fast,
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? Colors.white : Colors.transparent,
                    border: Border.all(color: selected ? Colors.white : c.textSecondary, width: 1.5),
                  ),
                  child: selected
                      ? Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: context.pn.colors.accent),
                        )
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(o.title, style: PNTypography.bodySemi.copyWith(color: fg, fontSize: 15)),
                ),
                Text(advanceTaka(o.amount), style: PNTypography.bodySemi.copyWith(color: fg, fontSize: 15)),
              ],
            ),
            // Under the name, clear of the ring.
            Padding(
              padding: const EdgeInsets.only(left: 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (lines.isNotEmpty) ...[
                    Container(
                      height: 1,
                      margin: const EdgeInsets.only(top: 8, bottom: 6),
                      color: fg.withValues(alpha: .12),
                    ),
                    for (final (label, value) in lines)
                      Row(
                        children: [
                          Expanded(child: Text(label, style: small)),
                          const SizedBox(width: 12),
                          Text(advanceTaka(value), style: small),
                        ],
                      ),
                  ],
                  if (o.note != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(o.note!, style: small.copyWith(fontSize: 11.5, height: 1.4)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
