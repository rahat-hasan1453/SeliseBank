import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton, showGlassSheet;
import '../nominees/nominee_data.dart' show nomineeBook;
import '../nominees/nominee_screen.dart' show openNomineeManagement;
import '../transactions/data/money_flow_history.dart' show flowIn;
import '../transfer/done_step.dart';
import '../transfer/flow_ui.dart';
import '../transfer/pin_sheet.dart';
import '../transfer/transfer_flow.dart' show receiptDateTime;
import '../transfer/transfer_keypad.dart';
import 'holding_row.dart';
import 'my_savings_screen.dart' show SavingsFrom;
import 'savings_close_screen.dart';
import 'savings_data.dart';
import 'savings_open_screen.dart' show SavingsCalcCard, pickFdPayout, pickFdRenewal;
import 'savings_products.dart';
import '../../brand/brand_config.dart';

/// One savings: what's in and its rate, progress and what it'll be at the
/// end; close today vs maturity; the next debit (DPS) or the interest (FD);
/// the facts; the last payments; Certificate · Close early. A matured one is
/// credited to the account automatically: nothing to do.
class SavingsDetailScreen extends StatefulWidget {
  const SavingsDetailScreen({
    super.key,
    required this.holding,
    required this.book,
    required this.from,
    this.startPay = false,
  });

  final SavingsHolding holding;
  final SavingsBook book;
  final SavingsFrom from;

  /// Opened on the pay step (the widget's Pay now).
  final bool startPay;

  @override
  State<SavingsDetailScreen> createState() => _SavingsDetailScreenState();
}

enum _Done { paid }

class _SavingsDetailScreenState extends State<SavingsDetailScreen> {
  late final SavingsHolding _h = widget.holding;
  late bool _paying = widget.startPay && _canPay;

  /// Flexi: the amount being paid; Fixed DPS pays one instalment.
  late int _amount = _h.monthly ?? 0;
  bool _keypad = false;

  /// After Slide → PIN: what happened, and the amount.
  _Done? _done;
  double _doneAmount = 0;
  DateTime? _doneAt;

  SavingsBook get _book => widget.book;

  /// "Sumaiya Akter (Sister)", or "Salma Akter and 1 more".
  String _nomineeLine(SavingsHolding h) {
    final account = nomineeBook.accounts(_book).where((a) => a.id == h.id).firstOrNull;
    if (account == null) return 'Add';
    final set = nomineeBook.setFor(account);
    if (set.isEmpty) return 'Add';
    final first = nomineeBook.people[set.first.person]!;
    return set.length == 1 ? '${first.name} (${first.relation})' : '${first.name} and ${set.length - 1} more';
  }

  DateTime get _today => _book.today;
  HoldingStatus get _status => _book.status(_h);
  bool get _canPay => !_h.isFd && _status.isRunning;

  // ── Pay now ──

  int get _payAmount => _h.isFlexi ? _amount : _h.monthly! + (_status == HoldingStatus.overdue ? dpsLateFee : 0);

  void _key(String k) => setState(() {
    final s = k == '⌫'
        ? (_amount ~/ 10).toString()
        : k == '00'
        ? '${_amount}00'
        : '$_amount$k';
    _amount = (int.tryParse(s) ?? 0).clamp(0, 9999999);
  });

  Future<void> _pay() async {
    final amount = _payAmount;
    final ok = await showPinSheet(context, amount: amount, verb: 'pay');
    if (ok != true || !mounted) return;
    HapticFeedback.heavyImpact();
    _book.pay(_h, _h.isFlexi ? amount.toDouble() : _h.monthly!.toDouble());
    setState(() {
      _paying = false;
      _keypad = false;
      _done = _Done.paid;
      _doneAmount = amount.toDouble();
      _doneAt = DateTime.now();
    });
  }

  /// Close early: a full page (FD can take out part of it).
  Future<void> _closeEarly() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SavingsCloseScreen(holding: _h, book: _book, from: widget.from),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _editPayout() async {
    final v = await pickFdPayout(
      context,
      amount: _h.saved.round(),
      days: _h.days,
      from: _h.opened,
      selected: _h.payout,
    );
    if (v != null && v != _h.payout) _book.setPayout(_h, v);
  }

  Future<void> _editRenewal() async {
    final v = await pickFdRenewal(context, _h.renewal);
    if (v != null && v != _h.renewal) _book.setRenewal(_h, v);
  }

  Future<void> _editNominee() async {
    await openNomineeManagement(context, accountId: _h.id, savings: _book);
    if (mounted) setState(() {});
  }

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
              builder: (context, _) => _done != null
                  ? _success(context)
                  : Column(
                      children: [
                        _header(),
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(PNSpace.edge, 4, PNSpace.edge, 24),
                            children: _body(context),
                          ),
                        ),
                        ?_panel(context),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() => Padding(
    padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 8),
    child: SizedBox(
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: GlassCircleButton(
              icon: PNGlyph.chevronLeft,
              label: 'Back',
              size: 44,
              onTap: () => _paying ? setState(() => _paying = false) : Navigator.of(context).maybePop(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 56),
            // The plan type only: the full title (with its scheme number) was cut off.
            child: PNAccentTitle(_h.product.name, '', large: true, onHero: true),
          ),
        ],
      ),
    ),
  );

  String get _progressLabel {
    final s = _status;
    if (s == HoldingStatus.matured) return 'Matured ${shortDate(_h.maturity)}';
    if (s == HoldingStatus.closed) return 'Closed';
    if (_h.isFlexi) return '${(_h.progressOn(_today) * 100).round()}% of ${savingsTaka(_h.target!)}';
    if (!_h.isFd) return '${_h.paid} of ${_h.total} paid';
    final gone = (_h.months * _h.progressOn(_today)).floor();
    return '$gone of ${_h.months} months';
  }

  List<Widget> _body(BuildContext context) {
    final c = context.pn.colors;
    final h = _h;
    final s = _status;
    final history = h.historyOn(_today);
    return [
      const SizedBox(height: 8),
      Text(
        savingsTaka(h.saved),
        textAlign: TextAlign.center,
        style: PNTypography.amountXL.copyWith(color: c.textPrimary, fontSize: 40, fontWeight: FontWeight.w700),
      ),
      Text(
        'saved · ${savingsRate(h.rate)} a year',
        textAlign: TextAlign.center,
        style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 14),
      ),
      Text(
        'Scheme ${h.id}',
        textAlign: TextAlign.center,
        style: PNTypography.caption2.copyWith(color: c.textSecondary),
      ),
      if (h.purpose != null)
        Text(
          'For ${h.purpose}',
          textAlign: TextAlign.center,
          style: PNTypography.caption2.copyWith(color: c.textSecondary),
        ),
      const SizedBox(height: 18),
      ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: LinearProgressIndicator(
          value: h.progressOn(_today),
          minHeight: 8,
          color: flowIn,
          backgroundColor: Colors.white.withValues(alpha: c.isDark ? .12 : .5),
        ),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          Expanded(
            child: Text(
              _progressLabel,
              style: PNTypography.caption1Semi.copyWith(
                color: s == HoldingStatus.matured ? c.accentWord : c.textSecondary,
              ),
            ),
          ),
          Text(
            s.isRunning ? '${savingsTaka(h.atEnd)} at end' : '${savingsTaka(h.atEnd)} credited to ••${h.debitFrom}',
            style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
          ),
        ],
      ),
      const SizedBox(height: 20),
      if (s.isRunning) ...[_CloseVsMaturity(holding: h, today: _today), const SizedBox(height: 12)],
      if (_canPay && !_paying && h.autoDebit && h.nextDue != null) ...[
        _NextPayment(holding: h, today: _today),
        const SizedBox(height: 12),
      ],
      if (h.isFlexi && _canPay && !_paying) ...[
        if (!h.autoDebit) ...[_AnyTimeNote(holding: h), const SizedBox(height: 10)],
        PNButton(label: 'Pay now', expand: true, onPressed: _startPay),
        const SizedBox(height: 12),
      ],
      if (h.isFd && s.isRunning) ...[_Payouts(holding: h, today: _today), const SizedBox(height: 12)],
      if (s.isRunning) ...[SavingsCalcCard(plan: h.plan, taxOnly: true), const SizedBox(height: 12)],
      _Card(
        children: [
          _Fact('Scheme number', h.id),
          if (h.purpose != null) _Fact('Purpose', h.purpose!),
          _Fact('Opened', shortDate(h.opened)),
          _Fact(s == HoldingStatus.matured ? 'Matured' : 'Matures', shortDate(h.maturity)),
          if (h.isFlexi)
            _Fact(
              'Auto debit',
              h.autoDebit && h.nextDue != null ? 'On · ${ordinal(h.nextDue!.day)} of each month' : 'Off',
            ),
          if (h.monthly != null)
            _Fact(h.isFlexi && !h.autoDebit ? 'First deposit' : 'Monthly', savingsTaka(h.monthly!)),
          _Fact('Interest so far', '+${savingsTaka(h.interestSoFar)}', color: c.accentWord),
          // FD: interest and auto-renew can be changed while it runs.
          _Fact('Interest', h.isFd ? h.payout.label : 'At maturity', onTap: h.isFd && s.isRunning ? _editPayout : null),
          if (h.isFd) _Fact('Auto-renew', h.renewal.label, onTap: s.isRunning ? _editRenewal : null),
          // Its nominees, from Nominee Management (it opens on this one).
          _Fact(
            'Nominee',
            _nomineeLine(h),
            onTap: () async {
              await openNomineeManagement(context, accountId: h.id, savings: _book);
              if (mounted) setState(() {});
            },
            last: true,
          ),
        ],
      ),
      if (history.isNotEmpty) ...[
        const SizedBox(height: 12),
        _History(
          title: h.isFd ? 'Payouts' : 'Payments',
          items: history,
          onSeeAll: () => showGlassSheet<void>(
            context,
            builder: (_) => _HistorySheet(title: h.isFd ? 'Payouts' : 'Payments', items: history),
          ),
        ),
      ],
      if (s.isRunning) ...[
        const SizedBox(height: 22),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _QuietLink('Close early', _closeEarly),
            Text('·', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            _QuietLink('Edit nominee', _editNominee),
          ],
        ),
      ],
    ];
  }

  void _startPay() => setState(() {
    _paying = true;
    _amount = _h.monthly ?? 0;
    _keypad = false;
  });

  Widget? _panel(BuildContext context) {
    final c = context.pn.colors;
    if (!_paying) return null;
    final last4 = widget.from.account.substring(widget.from.account.length - 4);
    final muted = PNTypography.caption1.copyWith(color: c.textSecondary);
    final ok = _payAmount > 0 && _payAmount <= widget.from.balance;
    return FlowPanel(
      child: Column(
        key: const ValueKey('pay'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text('From ${Brand.app} ••$last4', style: muted)),
              Text('Available ${savingsTaka(widget.from.balance)}', style: muted),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  _h.isFlexi ? 'Add to ${_h.title}' : 'Instalment ${_h.paid + 1} of ${_h.total}',
                  style: muted,
                ),
              ),
              Text(savingsTaka(_payAmount), style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24)),
            ],
          ),
          if (_status == HoldingStatus.overdue)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Includes the ${savingsTaka(dpsLateFee)} late fee',
                style: PNTypography.caption2.copyWith(color: savingsAmber),
              ),
            ),
          if (_h.isFlexi) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final v in {_h.monthly!, 5000, 10000})
                  FlowChip(
                    label: savingsTaka(v),
                    primary: _amount == v && !_keypad,
                    onTap: () => setState(() {
                      _amount = v;
                      _keypad = false;
                    }),
                  ),
                FlowChip(
                  label: 'Other',
                  primary: _keypad,
                  onTap: () => setState(() {
                    _keypad = true;
                    _amount = 0;
                  }),
                ),
              ],
            ),
            if (_keypad) ...[const SizedBox(height: 8), TransferKeypad(onKey: _key, keyHeight: 44)],
          ],
          if (_payAmount > widget.from.balance)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'That’s more than your available balance.',
                style: PNTypography.caption2.copyWith(color: savingsAmber),
              ),
            ),
          const SizedBox(height: 12),
          if (ok)
            SlideToSend(label: 'Slide to pay', onComplete: _pay)
          else
            Opacity(
              opacity: .5,
              child: IgnorePointer(
                child: SlideToSend(label: 'Slide to pay', onComplete: () {}),
              ),
            ),
        ],
      ),
    );
  }

  Widget _success(BuildContext context) {
    final h = _h;
    final last4 = h.id.length >= 4 ? h.id.substring(h.id.length - 4) : h.id;
    return SuccessPage(
      key: ValueKey(_done),
      title: h.isFlexi ? 'Added to ${h.title}' : 'Instalment paid',
      amount: _doneAmount,
      status: h.isFlexi
          ? '${savingsTaka(h.saved)} of ${savingsTaka(h.target!)} saved'
          : '${h.paid} of ${h.total} paid · ${savingsTaka(h.saved)} saved',
      fromName: widget.from.name,
      fromAccount: widget.from.account,
      toAvatar: SavingsAvatar(h.product, size: 40),
      toTitle: h.title,
      toDetail: '${h.product.name} · ${savingsRate(h.rate)} a year',
      details: [
        if (h.nextDue != null) successDetail('Next instalment', shortDate(h.nextDue!)),
        successDetail('Date & time', receiptDateTime(_doneAt ?? DateTime.now())),
      ],
      onDone: () => setState(() => _done = null),
      shareName: '${Brand.app} ${h.product.name} $last4',
      shareText: 'Paid ${savingsTaka(_doneAmount)} to ${h.title}',
    );
  }
}

/// A product's line glyph on glass (FD lock, DPS calendar, Flexi flag).
class SavingsAvatar extends StatelessWidget {
  const SavingsAvatar(this.product, {super.key, this.size = 38});
  final SavingsProduct product;
  final double size;

  static const _flag = '<path d="M4 15s1-1 4-1 5 2 8 2 4-1 4-1V3s-1 1-4 1-5-2-8-2-4 1-4 1z"/><path d="M4 22v-7"/>';

  @override
  Widget build(BuildContext context) => PNGlassIcon(
    size: size,
    child: PNGlyphMark(
      svgBody: switch (product) {
        SavingsProduct.fd => PNGlyph.lock.body,
        SavingsProduct.dps => PNGlyph.calendar.body,
        SavingsProduct.flexi => _flag,
      },
      size: size * .47,
    ),
  );
}

/// A glass card holding rows.
class _Card extends StatelessWidget {
  const _Card({required this.children, this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 4)});
  final List<Widget> children;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white.withValues(alpha: dark ? .2 : .6)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? [Colors.white.withValues(alpha: .15), Colors.white.withValues(alpha: .08)]
              : [Colors.white.withValues(alpha: .75), Colors.white.withValues(alpha: .55)],
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value, {this.color, this.onTap, this.last = false});
  final String label;
  final String value;
  final Color? color;
  final VoidCallback? onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final row = Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom: BorderSide(color: Colors.white.withValues(alpha: c.isDark ? .08 : .4)),
              ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 14)),
          ),
          Text(value, style: PNTypography.bodySemi.copyWith(color: color ?? c.textPrimary)),
          if (onTap != null) ...[
            const SizedBox(width: 4),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ],
      ),
    );
    return onTap == null ? row : PNPressable(onTap: onTap, scale: .98, semanticLabel: '$label: $value', child: row);
  }
}

/// DPS with auto debit: the next payment and where it.s taken from.
class _NextPayment extends StatelessWidget {
  const _NextPayment({required this.holding, required this.today});
  final SavingsHolding holding;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final h = holding;
    final s = h.statusOn(today);
    final days = daysUntil(today, h.nextDue!);
    final note = switch (s) {
      HoldingStatus.overdue => 'Overdue · ${savingsTaka(dpsLateFee)} late fee',
      HoldingStatus.due => 'Due ${inDays(days)}',
      _ => null,
    };
    return _Card(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Next payment', style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
            ),
            if (note != null) Text(note, style: PNTypography.caption1Semi.copyWith(color: savingsAmber)),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(savingsTaka(h.monthly!), style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 26)),
            const Spacer(),
            Text(shortDate(h.nextDue!), style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          'Auto-debit from ••${h.debitFrom}',
          style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12),
        ),
      ],
    );
  }
}

/// Closing today against waiting: what each pays, before tax, and the days
/// left to maturity.
class _CloseVsMaturity extends StatelessWidget {
  const _CloseVsMaturity({required this.holding, required this.today});
  final SavingsHolding holding;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final h = holding;
    final left = h.daysLeftOn(today);
    final close = h.closeValueOn(today);
    final end = h.atEnd;
    Widget side(String label, double v, {bool accent = false}) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              savingsTaka(v),
              style: PNTypography.amountL.copyWith(color: accent ? c.accentWord : c.textPrimary, fontSize: 22),
            ),
          ),
        ],
      ),
    );
    return _Card(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Close today vs maturity', style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
            ),
            Text(
              left == 1 ? '1 day left' : '$left days left',
              style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            side('If you close today', close),
            const SizedBox(width: 12),
            side('At maturity · ${shortDate(h.maturity)}', end, accent: true),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          end > close
              ? 'Waiting ${left == 1 ? '1 day' : '$left days'} earns ${savingsTaka(end - close)} more. '
                    'Before tax; closing early is an estimate.'
              : 'Before tax; closing early is an estimate.',
          style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12),
        ),
      ],
    );
  }
}

/// Flexi without auto debit: deposit any amount, any time.
class _AnyTimeNote extends StatelessWidget {
  const _AnyTimeNote({required this.holding});
  final SavingsHolding holding;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return _Card(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      children: [
        Text('Auto debit is off', style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
        const SizedBox(height: 4),
        Text(
          'Deposit any amount, any time, until ${shortDate(holding.maturity)}. No fixed monthly amount, no late fee.',
          style: PNTypography.body.copyWith(color: c.textPrimary),
        ),
      ],
    );
  }
}

/// FD: how its interest works (Non-Cumulative or Cumulative), paid at maturity.
class _Payouts extends StatelessWidget {
  const _Payouts({required this.holding, required this.today});
  final SavingsHolding holding;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final h = holding;
    return _Card(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      children: [
        Text('Interest', style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
        const SizedBox(height: 6),
        Text(h.payout.label, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
        const SizedBox(height: 2),
        Text(
          '${h.payout.line}. With your deposit on ${shortDate(h.maturity)}.',
          style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12),
        ),
      ],
    );
  }
}

class _History extends StatelessWidget {
  const _History({required this.title, required this.items, required this.onSeeAll});
  final String title;
  final List<({DateTime date, double amount})> items;
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return _Card(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(title, style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
            ),
            PNPressable(
              onTap: onSeeAll,
              scale: .95,
              semanticLabel: 'See all ${title.toLowerCase()}',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text('See all ›', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
              ),
            ),
          ],
        ),
        for (final (i, e) in items.take(2).indexed)
          _Fact(shortDate(e.date), savingsTaka(e.amount), last: i == 1 || i == items.length - 1),
      ],
    );
  }
}

class _HistorySheet extends StatelessWidget {
  const _HistorySheet({required this.title, required this.items});
  final String title;
  final List<({DateTime date, double amount})> items;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(title, style: PNTypography.titleL.copyWith(color: context.pn.colors.textPrimary)),
      ),
      ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .5),
        child: ListView(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          children: [
            for (final (i, e) in items.indexed)
              _Fact(shortDate(e.date), savingsTaka(e.amount), last: i == items.length - 1),
          ],
        ),
      ),
    ],
  );
}

class _QuietLink extends StatelessWidget {
  const _QuietLink(this.label, this.onTap);
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .95,
      semanticLabel: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Text(label, style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
      ),
    );
  }
}
