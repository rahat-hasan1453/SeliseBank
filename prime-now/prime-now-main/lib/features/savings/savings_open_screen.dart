import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../nominees/nominee_data.dart' show nomineeBook;
import '../onboarding/onboarding_data.dart' show nomineeRelations;
import '../services/services_data.dart' show accountServices;
import '../services/tax_return_flow.dart' show openTaxReturn;
import '../transfer/done_step.dart';
import '../transfer/flow_ui.dart';
import '../transfer/pin_sheet.dart';
import '../transfer/transfer_flow.dart' show receiptDateTime;
import '../transfer/transfer_keypad.dart';
import 'savings_data.dart';
import 'savings_flow.dart';
import 'savings_products.dart';
import '../../brand/brand_config.dart';

/// Open a savings plan (FD, Fixed DPS, Flexi DPS), in Transfer's
/// conversational style. The first screen asks what the customer wants to do
/// (three calm rows; "Not sure?" and "Compare all three" under them). Then:
/// - FD: how much, for how long (the return shows under the durations).
/// - Fixed DPS: how much a month, for how long, which day.
/// - Flexi DPS: the goal, how much, by when, the monthly amount (worked out,
///   adjustable), which day.
/// The review is short: what you get, put in plus interest, before tax (with
/// "How it's calculated"), then rows for interest, auto-renew, the account's
/// nominee (applied automatically) and an optional name. Slide to open, PIN,
/// done. Options sit under the question; the bottom panel holds
/// keypads and primary actions.
class SavingsOpenScreen extends StatefulWidget {
  const SavingsOpenScreen({
    super.key,
    this.balance = 86000.35,
    this.fromName = 'Mariah Khatun',
    this.fromAccount = '290122309621',
    this.today,
    this.book,
    this.onView,
    this.nominees = accountNominees,
  });

  final double balance;

  /// The transaction account's nominees; they apply to the new deposit.
  final List<Nominee> nominees;

  /// Where the new savings is added once opened (My Savings, the widget).
  final SavingsBook? book;

  /// The success screen's View deposit (null: a toast).
  final void Function(SavingsHolding)? onView;

  /// The account the money leaves (holder and number).
  final String fromName;
  final String fromAccount;
  final DateTime? today;

  @override
  State<SavingsOpenScreen> createState() => _SavingsOpenScreenState();
}

class _SavingsOpenScreenState extends State<SavingsOpenScreen> {
  late final SavingsFlow _flow = SavingsFlow(balance: widget.balance, today: widget.today, nominees: widget.nominees);
  final _goalName = TextEditingController();

  @override
  void dispose() {
    _flow.dispose();
    _goalName.dispose();
    super.dispose();
  }

  String _taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');
  String _rate(double r) => '${r.toStringAsFixed(2)}%';
  String get _last4 => widget.fromAccount.substring(widget.fromAccount.length - 4);

  Future<void> _open() async {
    final ok = await showPinSheet(context, amount: _flow.payToday, verb: 'deposit');
    if (ok != true || !mounted) return;
    HapticFeedback.heavyImpact();
    _flow.markOpened();
    _holding = holdingFromFlow(_flow);
    widget.book?.add(_holding!);
    // Its nominees: the account's, or the one picked on the review.
    if (widget.book != null) nomineeBook.seedSavings(_holding!.id, _flow.nominees);
  }

  /// The savings just opened.
  SavingsHolding? _holding;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Scaffold(
      backgroundColor: c.canvas,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
          SafeArea(
            bottom: false,
            child: ListenableBuilder(
              listenable: _flow,
              builder: (context, _) {
                final step = _flow.step;
                final panel = _panel(context);
                return Column(
                  children: [
                    FlowHeader(title: 'Open', accent: ' Savings', onClose: () => Navigator.of(context).maybePop()),
                    if (step == SavingsSteps.done)
                      Expanded(child: _success(context))
                    else ...[
                      Expanded(
                        child: SingleChildScrollView(
                          key: ValueKey('scroll-$step'),
                          padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
                          child: _conversation(context),
                        ),
                      ),
                      // A lone Continue docks bare, as My Savings' Open new
                      // savings; steps with a keypad, field or more keep the panel.
                      if (panel != null)
                        step == SavingsSteps.term || step == SavingsSteps.monthly
                            ? Padding(
                                padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
                                child: panel,
                              )
                            : FlowPanel(child: panel),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ── Conversation: pinned answers, the question, its options ──

  /// Each product's steps, in order, as pinned once answered.
  static const _order = {
    SavingsProduct.fd: [SavingsSteps.amount, SavingsSteps.term],
    SavingsProduct.dps: [SavingsSteps.amount, SavingsSteps.term, SavingsSteps.monthly, SavingsSteps.day],
    SavingsProduct.flexi: [
      SavingsSteps.goal,
      SavingsSteps.amount,
      SavingsSteps.term,
      SavingsSteps.autoDebit,
      SavingsSteps.monthly,
      SavingsSteps.day,
    ],
  };

  List<Widget> _cards() {
    final f = _flow;
    final p = f.product;
    final step = f.step;
    if (p == null) {
      return [
        if (f.moneyNow != null && step != SavingsSteps.help1)
          PinnedCard(
            key: const ValueKey('h1'),
            label: 'Money ready now?',
            leading: const _Avatar(_SavingsGlyph.cash),
            value: f.moneyNow! ? 'Yes, all of it' : 'No, I’ll save monthly',
            onEdit: () => f.editHelp(first: true),
          ),
        if (f.flexible != null && step == SavingsSteps.suggestion)
          PinnedCard(
            key: const ValueKey('h2'),
            label: 'Need it before the end?',
            leading: const GlyphAvatar(PNGlyph.clock),
            value: f.flexible! ? 'Maybe, keep it flexible' : 'No, I’ll stick to the plan',
            onEdit: () => f.editHelp(first: false),
          ),
      ];
    }
    final order = _order[p]!;
    final at = step == SavingsSteps.review ? order.length : order.indexOf(step);
    final shown = order.take(at < 0 ? 0 : at).toSet();
    final maturity = f.days == null ? null : maturityFor(f.today, f.days!);
    return [
      PinnedCard(
        key: const ValueKey('product'),
        label: 'Open',
        leading: _Avatar.product(p),
        value: p.name,
        onEdit: f.editProduct,
      ),
      if (shown.contains(SavingsSteps.goal) && f.purpose != null)
        PinnedCard(
          key: const ValueKey('goal'),
          label: 'Purpose',
          leading: const _Avatar(_SavingsGlyph.tag),
          value: f.purpose!,
          onEdit: f.editGoal,
        ),
      if (shown.contains(SavingsSteps.amount) && f.amount != null)
        PinnedCard(
          key: const ValueKey('amount'),
          label: p.amountLabel,
          leading: const _Avatar(_SavingsGlyph.cash),
          value: _taka(f.amount!),
          onEdit: f.editAmount,
        ),
      if (shown.contains(SavingsSteps.term) && maturity != null)
        PinnedCard(
          key: const ValueKey('term'),
          label: f.isFlexi ? 'By' : 'Duration',
          leading: const GlyphAvatar(PNGlyph.clock),
          value: f.isFlexi
              ? monthYear(maturity)
              : f.isFd
              ? '${termLabel(f.days!)} · ${_rate(fdRate(f.days!))} a year'
              : termLabel(f.days!),
          detail: f.isFlexi ? termLabel(f.days!) : 'Matures ${shortDate(maturity)}',
          onEdit: f.editTerm,
        ),
      if (shown.contains(SavingsSteps.autoDebit) && f.autoDebit != null)
        PinnedCard(
          key: const ValueKey('autoDebit'),
          label: 'Auto debit',
          leading: const _Avatar(_SavingsGlyph.calendar),
          value: f.autoDebit! ? 'On' : 'Off',
          detail: f.autoDebit! ? null : 'Deposit any amount, any time',
          onEdit: f.editAutoDebit,
        ),
      if (shown.contains(SavingsSteps.monthly) && f.monthly != null)
        PinnedCard(
          key: const ValueKey('monthly'),
          label: f.isFlexi && f.autoDebit != true ? 'First deposit' : 'Each month',
          leading: const _Avatar(_SavingsGlyph.coins),
          value: f.isFlexi && f.autoDebit != true ? _taka(f.monthly!) : '${_taka(f.monthly!)} / month',
          detail: f.isFlexi ? null : '${_rate(f.plan.rate)} a year',
          onEdit: f.editMonthly,
        ),
      if (shown.contains(SavingsSteps.day) && f.debits && f.debitDay != null)
        PinnedCard(
          key: const ValueKey('day'),
          label: 'Debit day',
          leading: const _Avatar(_SavingsGlyph.calendar),
          value: '${ordinal(f.debitDay!)} of each month',
          onEdit: f.editDebitDay,
        ),
    ];
  }

  Widget _conversation(BuildContext context) {
    final f = _flow;
    final step = f.step;
    final p = f.product;
    final (q, sub) = switch (step) {
      SavingsSteps.hub => ('How do you want to save?', null),
      SavingsSteps.help1 => ('Do you have the money ready now?', 'We’ll suggest the savings type that fits you best.'),
      SavingsSteps.help2 => (
        'Might you need the money before the end?',
        'Some plans give a higher rate if you stay until maturity.',
      ),
      SavingsSteps.suggestion => ('We suggest', null),
      SavingsSteps.goal => ('What’s your purpose?', 'Pick one or type your own.'),
      SavingsSteps.amount => (p!.question, f.isFlexi ? 'For ${f.purpose}. ${p.hint}' : p.hint),
      SavingsSteps.term =>
        f.isFlexi
            ? ('By when?', 'We’ll work out how much to save each month.')
            : f.isDps
            ? ('For how long?', 'We’ll work out the monthly instalment.')
            : ('For how long?', 'The rate depends on how long.'),
      SavingsSteps.autoDebit => (
        'Turn on auto debit?',
        'We can take it from ${Brand.app} ••$_last4 on a day you pick each month.',
      ),
      SavingsSteps.monthly =>
        f.isFlexi && f.autoDebit != true
            ? (
                'Your first deposit',
                'Saving about this each month reaches ${_taka(f.amount!)} by '
                    '${shortDate(maturityFor(f.today, f.days!))}.',
              )
            : (
                f.isDps ? 'Your monthly instalment' : 'Save each month',
                'To reach ${_taka(f.amount!)} by ${shortDate(maturityFor(f.today, f.days!))} '
                    'at ${_rate(f.draftPlan.rate)} a year.',
              ),
      SavingsSteps.day => ('Which day each month?', 'We’ll take ${_taka(f.monthly!)} from ${Brand.app} ••$_last4.'),
      _ => ('Ready to open', 'Tap any card or row to change it.'),
    };
    final cards = _cards();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: 8), child: card),
        if (cards.isNotEmpty) const SizedBox(height: 14),
        FlowQuestion(key: ValueKey(step), title: q, subtitle: sub),
        const SizedBox(height: 16),
        switch (step) {
          SavingsSteps.hub => _hub(),
          SavingsSteps.help1 => _choices([
            ('Yes, all of it', () => f.answerMoneyNow(true)),
            ('No, I’ll save monthly', () => f.answerMoneyNow(false)),
          ]),
          SavingsSteps.help2 => _choices([
            ('Maybe, keep it flexible', () => f.answerFlexible(true)),
            ('No, I’ll stick to the plan', () => f.answerFlexible(false)),
          ]),
          SavingsSteps.suggestion => _SuggestionCard(product: f.suggested, reasons: _reasons(f.suggested)),
          SavingsSteps.goal => _goals(),
          SavingsSteps.term => _terms(context),
          SavingsSteps.autoDebit => _autoDebit(context),
          SavingsSteps.monthly => _monthly(context),
          SavingsSteps.day => _days(context),
          SavingsSteps.review => _review(context),
          _ => const SizedBox(),
        },
      ],
    );
  }

  // ── First screen ──

  Widget _hub() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final p in SavingsProduct.values)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _ProductCard(
            product: p,
            onTap: () => _flow.pick(p),
            onInfo: () => _compare(highlight: p),
          ),
        ),
      const SizedBox(height: 4),
      _Link(label: 'Compare all three ›', onTap: _compare),
      _Link(label: 'Not sure? Answer 2 quick questions', onTap: _flow.startHelp),
    ],
  );

  /// The Compare sheet; [highlight] marks one product's column (its ⓘ).
  void _compare({SavingsProduct? highlight}) =>
      showGlassSheet<void>(context, builder: (_) => _CompareSheet(highlight: highlight));

  List<String> _reasons(SavingsProduct p) => switch (p) {
    SavingsProduct.fd => [
      'You have the full amount today',
      'Highest rate, up to ${_rate(p.highRate)} a year',
      'Over a year, interest can compound every 3 months',
    ],
    SavingsProduct.dps => [
      'We work out a fixed monthly amount from your target',
      'Up to ${_rate(p.highRate)} a year',
      'Good for building a saving habit',
    ],
    SavingsProduct.flexi => [
      'Close it anytime with no charge',
      'We work out the monthly amount from your goal',
      'Good when plans might change',
    ],
  };

  Widget _choices(List<(String, VoidCallback)> options) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (label, onTap) in options)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _Tile(
            selected: false,
            semanticLabel: label,
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(child: _TileText(label, selected: false, left: true)),
                  PNIcon(PNGlyph.chevronRight, size: 18, color: context.pn.colors.textSecondary),
                ],
              ),
            ),
          ),
        ),
    ],
  );

  // ── Flexi: the goal ──

  Widget _goals() => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final g in savingsGoals)
        FlowChip(
          label: g,
          primary: _flow.purpose == g,
          onTap: () {
            HapticFeedback.selectionClick();
            _goalName.clear();
            _flow.setPurpose(g);
          },
        ),
    ],
  );

  // ── Duration ──

  Widget _terms(BuildContext context) {
    final c = context.pn.colors;
    final f = _flow;
    final p = f.product!;
    final m = f.draftDays;
    final pr = f.projection;
    // FD's rate is the tenure's; a DPS rate also depends on the total, so it's
    // worked out from the monthly amount for that tenure.
    double rateOf(int d) => f.isFd ? fdRate(d) : project(p, monthlyFor(p, f.amount!, d, from: f.today), d).rate;
    final bands = termBands(p);
    final on = m == null ? null : bandOf(p, m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Grid(
          columns: 3,
          children: [
            for (final b in bands)
              _Tile(
                minHeight: 58,
                selected: on == b,
                semanticLabel: '${bandLabel(b)}, ${_rate(rateOf(b.from))} a year',
                onTap: () {
                  HapticFeedback.selectionClick();
                  f.chooseTerm(b.from);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(child: _TileText(bandLabel(b), selected: on == b, small: true)),
                    Text(
                      _rate(rateOf(b.from)),
                      style: PNTypography.caption3Semi.copyWith(color: on == b ? Colors.white : c.accentWord),
                    ),
                  ],
                ),
              ),
          ],
        ),
        _TermStepper(
          flow: f,
          detail: m == null
              ? null
              : f.isFlexi
              ? 'Ends ${monthYear(maturityFor(f.today, m))}'
              : _rate(rateOf(m)),
        ),
        if (pr != null) ...[
          const SizedBox(height: 4),
          _GrowthCard(key: const ValueKey('result'), plan: pr),
          const SizedBox(height: 10),
          SavingsCalcCard(plan: pr),
        ],
      ],
    );
  }

  // ── Flexi: auto debit ──

  Widget _autoDebit(BuildContext context) {
    final c = context.pn.colors;
    final f = _flow;
    final end = shortDate(maturityFor(f.today, f.days!));
    Widget option(bool on, String title, String line) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _Tile(
        selected: f.autoDebit == on,
        semanticLabel: '$title. $line',
        onTap: () {
          HapticFeedback.selectionClick();
          f.setAutoDebit(on);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _TileText(title, selected: f.autoDebit == on, left: true),
                    const SizedBox(height: 2),
                    Text(
                      line,
                      style: PNTypography.caption1.copyWith(
                        color: f.autoDebit == on ? Colors.white.withValues(alpha: .85) : c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              PNIcon(PNGlyph.chevronRight, size: 18, color: c.textSecondary),
            ],
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        option(true, 'Yes, turn it on', 'The same amount is taken each month on a day you pick.'),
        option(false, 'No, I’ll deposit myself', 'Put in any amount, any time, until $end.'),
      ],
    );
  }

  // ── The monthly amount ──

  /// Fixed DPS: the worked-out instalment, fixed. Flexi: the worked-out
  /// amount (each month with auto debit, else the first deposit), which can
  /// be typed instead. The amount leads; what it adds up to follows, smaller.
  Widget _monthly(BuildContext context) {
    final c = context.pn.colors;
    final f = _flow;
    final pr = f.draftPlan;
    final value = f.draftMonthly ?? f.suggestedMonthly;
    final firstOnly = f.isFlexi && f.autoDebit != true;
    final end = shortDate(maturityFor(f.today, f.days!));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Column(
            children: [
              FittedBox(
                child: Text(_taka(value), style: PNTypography.amountXL.copyWith(color: c.textPrimary, fontSize: 44)),
              ),
              Text(firstOnly ? 'today' : 'a month', style: PNTypography.body.copyWith(color: c.textSecondary)),
            ],
          ),
        ),
        if (f.isFlexi) ...[
          const SizedBox(height: 4),
          _Link(
            label: 'Enter a different amount',
            onTap: () async {
              final v = await showGlassSheet<int>(
                context,
                builder: (_) => _NumberSheet(
                  title: firstOnly ? 'How much today?' : 'How much each month?',
                  prefix: '৳',
                  initial: value,
                  maxLength: 9,
                  error: (v) => switch (f.monthlyIssue(v)) {
                    'min' => 'At least ${_taka(f.minMonthly)}.',
                    'balance' => 'That’s more than your available balance.',
                    _ => null,
                  },
                ),
              );
              if (v != null) f.setDraftMonthly(v);
            },
          ),
        ],
        const SizedBox(height: 16),
        _MaturityCard(
          // The same headline as Ready to open (before tax); after tax is
          // what's measured against the target.
          amount: _taka(pr.beforeTax),
          line: 'Before tax · ${_rate(pr.rate)} interest',
          status: f.reachesGoal
              ? '✓ ${_taka(pr.net)} after tax reaches your ${_taka(f.amount!)} target'
              : '${_taka(pr.net)} after tax: ${_taka(f.amount! - pr.net)} short of your ${_taka(f.amount!)} target',
          warn: !f.reachesGoal,
          top: firstOnly ? 'Saving this each month, by $end you’d have' : 'At maturity you’ll have',
        ),
        if (firstOnly) ...[
          const SizedBox(height: 12),
          _Note('After this, deposit any amount, any time, until $end. No fixed monthly amount.'),
        ],
        if (f.monthlyTooHigh) ...[
          const SizedBox(height: 12),
          FlowWarning(
            f.isDps
                ? 'The first instalment is more than your available balance. '
                      'Choose a longer duration or a smaller target.'
                : 'That’s more than your available balance. Enter a smaller amount.',
          ),
        ],
      ],
    );
  }

  // ── Debit day ──

  Widget _days(BuildContext context) {
    final c = context.pn.colors;
    final f = _flow;
    final other = f.debitDay != null && !debitDays.contains(f.debitDay);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in debitDays)
              FlowChip(
                label: ordinal(d),
                primary: f.debitDay == d,
                onTap: () {
                  HapticFeedback.selectionClick();
                  f.setDebitDay(d);
                },
              ),
            FlowChip(
              label: other ? 'Other: ${ordinal(f.debitDay!)}' : 'Other…',
              primary: other,
              onTap: () async {
                final d = await showGlassSheet<int>(context, builder: (_) => _DayPickerSheet(selected: f.debitDay));
                if (d != null) f.setDebitDay(d);
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          'Tip: pick a day just after your salary arrives.',
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
      ],
    );
  }

  // ── Review ──

  Widget _review(BuildContext context) {
    final c = context.pn.colors;
    final f = _flow;
    final p = f.product!;
    final pr = f.plan;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Flexi: just the target, the end date and the rate.
        if (f.isFlexi)
          _ResultCard(
            key: const ValueKey('summary'),
            top: 'Your target by ${shortDate(pr.maturity)}',
            amount: _taka(f.amount!),
            bottom: '${_rate(pr.rate)} a year',
          )
        else
          _GrowthCard(key: const ValueKey('summary'), plan: pr),
        const SizedBox(height: 10),
        SavingsCalcCard(plan: pr),
        const SizedBox(height: 10),
        _GlassCard(
          child: Column(
            children: [
              if (f.isFd) ...[
                _ReviewRow(
                  label: 'Interest',
                  value: f.payout.label,
                  onTap: () async {
                    final v = await pickFdPayout(
                      context,
                      amount: f.amount!,
                      days: f.days!,
                      from: f.today,
                      selected: f.payout,
                    );
                    if (v != null) f.setPayout(v);
                  },
                ),
                Divider(height: 1, color: c.divider),
                _ReviewRow(
                  label: 'Auto-renew',
                  value: f.renewal.label,
                  onTap: () async {
                    final v = await pickFdRenewal(context, f.renewal);
                    if (v != null) f.setRenewal(v);
                  },
                ),
              ] else
                _ReviewRow(label: 'At maturity', value: 'Pay to ••$_last4'),
              Divider(height: 1, color: c.divider),
              _NomineeRow(
                nominees: f.nominees,
                own: f.ownNominee,
                onTap: () async {
                  final n = await showGlassSheet<Nominee>(context, builder: (_) => _NomineeSheet(initial: f.nominee));
                  if (n != null) f.setNominee(n);
                },
              ),
              if (!f.isFlexi) ...[
                Divider(height: 1, color: c.divider),
                _PurposeField(initial: f.purpose ?? '', onChanged: f.setPurpose),
              ],
            ],
          ),
        ),
        _Link(
          label: 'Terms and early withdrawal',
          onTap: () => showGlassSheet<void>(context, builder: (_) => _TermsSheet(rules: _rules(p, pr))),
        ),
      ],
    );
  }

  List<(String, String)> _rules(SavingsProduct p, Projection pr) {
    final f = _flow;
    final day = f.debitDay == null ? '' : ordinal(f.debitDay!);
    return switch (p) {
      SavingsProduct.fd => [
        (
          'Need the money early?',
          'You can close it before maturity. Interest is then paid at the bank’s early-closure rate for the time it stayed.',
        ),
        (
          'What happens at maturity?',
          switch (f.renewal) {
            Renewal.none =>
              '${_taka(pr.beforeTax)}, before tax on interest, goes to your ${Brand.app} account on '
                  '${shortDate(pr.maturity)}. We remind you 7 days before.',
            Renewal.principal =>
              'Your ${_taka(f.amount!)} renews for another ${termLabel(pr.days)} at the rate on that day; '
                  'the interest goes to your ${Brand.app} account.',
            Renewal.withInterest =>
              'Principal and interest renew together for another ${termLabel(pr.days)} at the rate on that day.',
          },
        ),
      ],
      SavingsProduct.dps => [
        (
          'Miss a month?',
          'Keep enough in your account on the $day. A missed instalment costs a ${_taka(dpsLateFee)} late fee.',
        ),
        ('Need the money early?', 'You can close it early. Interest is then paid at the bank’s early-closure rate.'),
        (
          'What happens at maturity?',
          '${_taka(pr.beforeTax)}, before tax on interest, goes to your ${Brand.app} account on ${shortDate(pr.maturity)}.',
        ),
      ],
      SavingsProduct.flexi => [
        (
          'Close anytime, no charge',
          'Close it whenever you want. You get everything you put in plus the interest earned so far.',
        ),
        if (f.autoDebit == true)
          ('Miss a month?', 'No charge. Pay what you can the next month.')
        else
          ('When do I deposit?', 'Any amount, any time, until ${shortDate(pr.maturity)}.'),
        (
          'What happens at maturity?',
          '${_taka(pr.beforeTax)}, before tax on interest, goes to your ${Brand.app} account on ${shortDate(pr.maturity)}.',
        ),
      ],
    };
  }

  // ── Bottom panel ──

  Widget? _panel(BuildContext context) {
    final c = context.pn.colors;
    final f = _flow;
    final p = f.product;
    return switch (f.step) {
      SavingsSteps.suggestion => Column(
        key: const ValueKey('suggestion'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PNButton(label: 'Continue with ${f.suggested.name}', expand: true, onPressed: () => f.pick(f.suggested)),
          const SizedBox(height: 8),
          PNButton.secondary(label: 'See all three', expand: true, onPressed: f.editProduct),
        ],
      ),
      SavingsSteps.goal => Column(
        key: const ValueKey('goal'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PNNativeGlass(
            height: 46,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  PNIcon(PNGlyph.edit, size: 16, color: c.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _goalName,
                      maxLength: 30,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      style: PNTypography.body.copyWith(color: c.textPrimary),
                      decoration: InputDecoration.collapsed(
                        hintText: 'Or type it, e.g. Hajj',
                        hintStyle: PNTypography.body.copyWith(color: c.textSecondary),
                      ).copyWith(counterText: ''),
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (v) {
                        if (v.trim().isNotEmpty) f.setPurpose(v);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_goalName.text.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            PNButton(label: 'Continue', expand: true, onPressed: () => f.setPurpose(_goalName.text)),
          ],
        ],
      ),
      SavingsSteps.amount => AmountEntry(
        key: ValueKey('amount-${p!.name}'),
        balance: f.balance,
        initial: f.amount,
        quick: [for (final v in p.quick) (_taka(v), v)],
        issue: (v) => switch (f.amountIssue(v)) {
          'min' => (message: 'The minimum is ${_taka(p.min)}.', action: null, onAction: null),
          'balance' => (message: 'That’s more than your available balance.', action: null, onAction: null),
          _ => null,
        },
        onContinue: f.setAmount,
      ),
      SavingsSteps.term => PNButton(
        key: const ValueKey('term'),
        label: 'Continue',
        expand: true,
        onPressed: f.draftDays == null ? null : f.confirmTerm,
      ),
      SavingsSteps.monthly => PNButton(
        key: const ValueKey('monthly'),
        label: 'Continue',
        expand: true,
        onPressed: f.monthlyTooHigh ? null : f.confirmMonthly,
      ),
      SavingsSteps.review => Column(
        key: const ValueKey('review'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'From ${Brand.app} ••$_last4',
                  style: PNTypography.caption1.copyWith(color: c.textSecondary),
                ),
              ),
              Text('Available ${_taka(f.balance)}', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  f.isFd ? 'Pay today' : (f.isFlexi && f.autoDebit != true ? 'First deposit' : 'First instalment'),
                  style: PNTypography.caption1.copyWith(color: c.textSecondary),
                ),
              ),
              Text(
                f.isFd || (f.isFlexi && f.autoDebit != true) ? _taka(f.payToday) : '${_taka(f.payToday)} today',
                style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SlideToSend(label: 'Slide to open', onComplete: _open),
        ],
      ),
      _ => null,
    };
  }

  // ── Done ──

  Widget _success(BuildContext context) {
    final f = _flow;
    final p = f.product!;
    final pr = f.plan;
    final account = f.accountNo!;
    return SuccessPage(
      key: ValueKey(account),
      title: '${p.name} opened',
      feedbackFeature: 'Open savings',
      amount: f.payToday,
      amountText: f.debits ? '${_taka(f.payToday)}/month' : null,
      status: f.isFlexi
          ? 'Your ${_taka(f.amount!)} target by ${shortDate(pr.maturity)}'
          : 'You get ${_taka(pr.beforeTax)} on ${shortDate(pr.maturity)}, before tax',
      fromName: widget.fromName,
      fromAccount: widget.fromAccount,
      toAvatar: _Avatar.product(p, size: 40),
      toTitle: p.name,
      toDetail: account,
      details: [
        successDetail('Scheme number', account, copy: true),
        if (f.purpose != null) successDetail('Purpose', f.purpose!),
        successDetail('Rate', '${_rate(pr.rate)} a year'),
        if (f.isFlexi)
          successDetail('Target', _taka(f.amount!))
        else
          successDetail('Interest earned', '+${_taka(pr.gross)}', accent: true),
        successDetail('Matures on', shortDate(pr.maturity)),
        if (f.isFd)
          successDetail('Interest', f.payout.label)
        else if (f.debits)
          successDetail('Debit day', '${ordinal(f.debitDay!)} of each month')
        else
          successDetail('Auto debit', 'Off · deposit any time'),
        if (f.nominee != null) successDetail('Nominee', nomineeSummary(f.nominees)),
        successDetail('Date & time', receiptDateTime(f.openedAt ?? DateTime.now())),
      ],
      actions: [
        (
          icon: PNGlyph.arrowUpRight,
          label: 'View deposit',
          onTap: () => widget.onView == null || _holding == null
              ? showPNToast(context, 'Opening ${f.title}')
              : widget.onView!(_holding!),
        ),
      ],
      onDone: () => Navigator.of(context).maybePop(),
      shareName: '${Brand.app} ${p.name} $account',
      shareText: '${Brand.app} ${p.name} opened · ••${account.substring(account.length - 4)}',
    );
  }
}

// ───────────────────────────── Pieces ─────────────────────────────

/// Line glyphs not in [PNGlyph] (Lucide geometry, 24×24).
abstract final class _SavingsGlyph {
  static const flag = '<path d="M4 15s1-1 4-1 5 2 8 2 4-1 4-1V3s-1 1-4 1-5-2-8-2-4 1-4 1z"/><path d="M4 22v-7"/>';
  static const cash =
      '<rect x="2" y="6" width="20" height="12" rx="2"/><circle cx="12" cy="12" r="2"/><path d="M6 12h.01M18 12h.01"/>';
  static const coins =
      '<circle cx="8" cy="8" r="6"/><path d="M18.09 10.37A6 6 0 1 1 10.34 18"/><path d="M7 6h1v4"/><path d="m16.71 13.88.7.71-2.82 2.82"/>';
  static const tag =
      '<path d="M12.586 2.586A2 2 0 0 0 11.172 2H4a2 2 0 0 0-2 2v7.172a2 2 0 0 0 .586 1.414l8.704 8.704a2.426 2.426 0 0 0 3.42 0l6.58-6.58a2.426 2.426 0 0 0 0-3.42z"/><circle cx="7.5" cy="7.5" r=".5"/>';
  static const calendar = '<rect x="3" y="4" width="18" height="18" rx="2"/><path d="M16 2v4M8 2v4M3 10h18"/>';
}

/// A line glyph on a glass squircle, like [GlyphAvatar] (38pt).
class _Avatar extends StatelessWidget {
  const _Avatar(this.svgBody) : size = 38;
  _Avatar.product(SavingsProduct p, {this.size = 38})
    : svgBody = switch (p) {
        SavingsProduct.fd => PNGlyph.lock.body,
        SavingsProduct.dps => _SavingsGlyph.calendar,
        SavingsProduct.flexi => _SavingsGlyph.flag,
      };
  final String svgBody;
  final double size;

  @override
  Widget build(BuildContext context) => PNGlassIcon(
    size: size,
    child: PNGlyphMark(svgBody: svgBody, size: size * .47),
  );
}

/// A first-screen card: what it's for over the product's name (each on one
/// line) with an ⓘ (opens Compare at this product), a full-width hairline,
/// then one line of facts: the rate (or, for Flexi, that it closes free) in
/// green, the minimum and term muted on the right.
class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap, required this.onInfo});
  final SavingsProduct product;
  final VoidCallback onTap;
  final VoidCallback onInfo;

  static String _taka(int v) => pnTaka(v, decimals: false).replaceFirst(' ', '');

  /// What each product is for, in plain words (v2's line).
  static String _intent(SavingsProduct p) => switch (p) {
    SavingsProduct.fd => 'Put money away once',
    SavingsProduct.dps => 'Save the same amount monthly',
    SavingsProduct.flexi => 'Save towards a goal',
  };

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final p = product;
    final (lead, rest) = switch (p) {
      SavingsProduct.fd => (
        'Up to ${p.highRate.toStringAsFixed(2)}%',
        'from ${_taka(p.min)} · ${p.minDays} days–${p.maxDays ~/ 30} mo',
      ),
      SavingsProduct.dps => (
        'Up to ${p.highRate.toStringAsFixed(2)}%',
        'target from ${_taka(p.min)} · ${p.minDays ~/ 30}–${p.maxDays ~/ 30} mo',
      ),
      SavingsProduct.flexi => (
        'No penalty to close',
        '${p.lowRate.toStringAsFixed(0)}–${p.highRate.toStringAsFixed(0)}% · any amount',
      ),
    };
    final intent = _intent(p);
    return SpringIn(
      child: PNPressable(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        scale: .98,
        semanticLabel: [intent, p.title, lead, rest].join('. '),
        child: PNGlass(
          radius: BorderRadius.circular(20),
          // The right edge is tight so the ⓘ's 44pt target ends at the
          // card's edge while the glyph sits where 14pt padding would put it.
          padding: const EdgeInsets.fromLTRB(14, 11, 4, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _Avatar.product(p, size: 34),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          intent,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          p.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PNTypography.caption1.copyWith(color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  // A 44pt target; the glyph is ~24pt from the card's edge.
                  PNPressable(
                    onTap: onInfo,
                    scale: .9,
                    semanticLabel: 'Compare ${p.name}',
                    child: SizedBox.square(
                      dimension: 44,
                      child: Center(child: PNIcon(PNGlyph.info, size: 18, color: c.textSecondary)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              // A hairline across the whole card, from the tile's edge.
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Container(height: 1, color: Colors.white.withValues(alpha: .12)),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: Row(
                  children: [
                    // The green rate: an accepted exception to the contrast rule.
                    Text(lead, style: PNTypography.bodySemi.copyWith(color: c.accentWord, fontSize: 13.5)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        rest,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "We suggest": the product, one plain line and why it fits.
class _SuggestionCard extends StatelessWidget {
  const _SuggestionCard({required this.product, required this.reasons});
  final SavingsProduct product;
  final List<String> reasons;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return SpringIn(
      child: PNGlass(
        radius: BorderRadius.circular(20),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Avatar.product(product),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(product.name, style: PNTypography.title.copyWith(color: c.textPrimary)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(product.plain, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            const SizedBox(height: 6),
            for (final r in reasons)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: PNIcon(PNGlyph.check, size: 14, color: c.accentWord),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(r, style: PNTypography.caption1.copyWith(color: c.textPrimary)),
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

/// The green result: what goes in, what comes out, and when. [warn] turns the
/// last line amber ("৳1,200 short of your goal"); [link] adds a text link.
class _ResultCard extends StatelessWidget {
  const _ResultCard({super.key, this.top, required this.amount, required this.bottom});
  final String? top;
  final String amount;
  final String bottom;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return SpringIn(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: PNPalette.successB.withValues(alpha: .14),
          border: Border.all(color: PNPalette.successB.withValues(alpha: .45)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (top != null) Text(top!, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            Text(amount, style: PNTypography.amountL.copyWith(color: c.accentWord, fontSize: 26)),
            const SizedBox(height: 2),
            Text(
              bottom,
              style: PNTypography.caption1.copyWith(color: bottom.startsWith('✓') ? c.accentWord : c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// What the deposit grows to: the total, then what you put in plus the
/// interest, and a bar with the interest in green. Before tax on interest,
/// which core banking takes at closing (10% or 15%).
class _GrowthCard extends StatelessWidget {
  const _GrowthCard({super.key, required this.plan});
  final Projection plan;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final pr = plan;
    String taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');
    final put = pr.monthly == null ? 'you put in' : 'you put in over ${pr.months} months';
    return SpringIn(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: PNPalette.successB.withValues(alpha: .14),
          border: Border.all(color: PNPalette.successB.withValues(alpha: .45)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('You get on ${shortDate(pr.maturity)}', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            Text(taka(pr.beforeTax), style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 26)),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: '${taka(pr.deposit)} $put'),
                  TextSpan(
                    text: '  +  ',
                    style: TextStyle(color: c.textSecondary),
                  ),
                  TextSpan(
                    text: '${taka(pr.gross)} interest',
                    style: PNTypography.caption1Semi.copyWith(color: c.accentWord),
                  ),
                ],
              ),
              style: PNTypography.caption1.copyWith(color: c.textPrimary),
            ),
            const SizedBox(height: 8),
            PNBreakdownBar(
              parts: [pr.deposit, pr.gross],
              colors: [Colors.white.withValues(alpha: .55), c.accentWord],
              height: 8,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text('Before tax on interest', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The nominee: the account's, applied automatically (a tick and who, or a
/// heads-up when the account has none), or one picked for this savings
/// ([own]). Tapping changes it for this savings.
class _NomineeRow extends StatelessWidget {
  const _NomineeRow({required this.nominees, required this.own, required this.onTap});
  final List<Nominee> nominees;
  final bool own;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final none = nominees.isEmpty;
    final value = none ? 'No nominee on your account' : nomineeSummary(nominees);
    final sub = none
        ? 'Tap to add one for this savings.'
        : own
        ? 'For this savings only. Tap to change.'
        : 'From your ${Brand.app} account. Tap to change for this savings.';
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: 'Nominee: $value. $sub',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nominee', style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 14)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (!none) ...[
                        PNIcon(PNGlyph.checkCircle, size: 16, color: c.accentWord),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PNTypography.bodySemi.copyWith(color: none ? flowAmber : c.textPrimary, fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    textAlign: TextAlign.right,
                    style: PNTypography.caption2.copyWith(color: c.textSecondary, height: 1.35),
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

/// What the plan is for, right on the review (FD, Fixed DPS): a field and the
/// purpose chips. Optional; it shows on the plan, never as its name.
class _PurposeField extends StatefulWidget {
  const _PurposeField({required this.initial, required this.onChanged});
  final String initial;
  final ValueChanged<String> onChanged;

  @override
  State<_PurposeField> createState() => _PurposeFieldState();
}

class _PurposeFieldState extends State<_PurposeField> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _pick(String goal) {
    HapticFeedback.selectionClick();
    final v = _text.text.trim() == goal ? '' : goal;
    _text.value = TextEditingValue(
      text: v,
      selection: TextSelection.collapsed(offset: v.length),
    );
    widget.onChanged(v);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Purpose'),
                TextSpan(
                  text: ' · optional',
                  style: TextStyle(color: c.textSecondary.withValues(alpha: .7)),
                ),
              ],
            ),
            style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: Colors.black.withValues(alpha: .2),
              border: Border.all(color: Colors.white.withValues(alpha: .16)),
            ),
            alignment: Alignment.centerLeft,
            child: TextField(
              controller: _text,
              maxLength: 30,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.done,
              style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
              decoration: InputDecoration.collapsed(
                hintText: 'e.g. Eid, Hajj',
                hintStyle: PNTypography.body.copyWith(color: c.textSecondary),
              ).copyWith(counterText: ''),
              onChanged: (v) {
                widget.onChanged(v);
                setState(() {});
              },
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final g in savingsGoals)
                FlowChip(label: g, height: 32, primary: _text.text.trim() == g, onTap: () => _pick(g)),
            ],
          ),
        ],
      ),
    );
  }
}

/// A review row: label left, value and › right. Without [onTap] it's a fact.
class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.label, required this.value, this.onTap});
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        children: [
          Text(label, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 14)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14),
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 6),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ],
      ),
    );
    return onTap == null
        ? Semantics(
            label: '$label: $value',
            child: ExcludeSemantics(child: row),
          )
        : PNPressable(onTap: onTap, scale: .98, semanticLabel: '$label: $value', child: row);
  }
}

/// − or + in a glass circle.
class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.label, required this.semanticLabel, required this.onTap});
  final String label;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    scale: .92,
    semanticLabel: semanticLabel,
    child: PNNativeGlass(
      width: 48,
      height: 48,
      radius: 24,
      interactive: true,
      child: Center(
        child: Text(label, style: PNTypography.title.copyWith(color: context.pn.colors.textPrimary, fontSize: 22)),
      ),
    ),
  );
}

/// Fixed-column grid of equal tiles.
class _Grid extends StatelessWidget {
  const _Grid({required this.columns, required this.children});
  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var r = 0; r < (children.length / columns).ceil(); r++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              for (var i = r * columns; i < r * columns + columns; i++) ...[
                if (i > r * columns) const SizedBox(width: 8),
                Expanded(child: i < children.length ? children[i] : const SizedBox()),
              ],
            ],
          ),
        ),
    ],
  );
}

/// A clear glass tile (r18); purple glass when selected (as in Top Up).
class _Tile extends StatelessWidget {
  const _Tile({
    required this.selected,
    required this.onTap,
    required this.child,
    required this.semanticLabel,
    this.minHeight = 62,
  });
  final double minHeight;
  final bool selected;
  final VoidCallback? onTap;
  final Widget child;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    return PNPressable(
      onTap: onTap,
      scale: .96,
      semanticLabel: selected ? '$semanticLabel, selected' : semanticLabel,
      child: AnimatedContainer(
        duration: PNMotion.fast,
        constraints: BoxConstraints(minHeight: minHeight),
        padding: EdgeInsets.symmetric(vertical: minHeight < 62 ? 6 : 0),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: selected ? context.pn.colors.accent.withAlpha(0xD9) : Colors.white.withValues(alpha: dark ? .08 : .55),
          border: Border.all(
            color: selected ? Colors.white.withValues(alpha: .35) : Colors.white.withValues(alpha: dark ? .16 : .7),
          ),
        ),
        child: child,
      ),
    );
  }
}

class _TileText extends StatelessWidget {
  const _TileText(this.text, {required this.selected, this.small = false, this.left = false});
  final String text;
  final bool selected;
  final bool small;
  final bool left;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: left ? TextAlign.left : TextAlign.center,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: PNTypography.bodySemi.copyWith(
      color: selected ? Colors.white : context.pn.colors.textPrimary,
      fontSize: small ? 14 : 15,
    ),
  );
}

/// A small underlined text link.
class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Center(
      child: PNPressable(
        onTap: onTap,
        scale: .96,
        semanticLabel: label,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Text(
            label,
            style: PNTypography.caption1Semi.copyWith(
              color: c.textPrimary,
              decoration: TextDecoration.underline,
              decorationColor: c.textPrimary.withValues(alpha: .6),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clear glass (r24) with a brighter top edge, like the success receipt.
class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    return SpringIn(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: dark ? .2 : .6)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, .12, 1],
            colors: dark
                ? [
                    Colors.white.withValues(alpha: .16),
                    Colors.white.withValues(alpha: .09),
                    Colors.white.withValues(alpha: .09),
                  ]
                : [
                    Colors.white.withValues(alpha: .75),
                    Colors.white.withValues(alpha: .55),
                    Colors.white.withValues(alpha: .55),
                  ],
          ),
        ),
        child: child,
      ),
    );
  }
}

// ───────────────────────────── Sheets ─────────────────────────────

class _SheetTitle extends StatelessWidget {
  const _SheetTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(text, style: PNTypography.titleL.copyWith(color: context.pn.colors.textPrimary)),
  );
}

/// One label/value line in a sheet.
class _Kv extends StatelessWidget {
  const _Kv(this.label, this.value, {this.color, this.strong = false});
  final String label;
  final String value;
  final Color? color;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 14)),
          ),
          Text(
            value,
            style: (strong ? PNTypography.title : PNTypography.bodySemi).copyWith(color: color ?? c.textPrimary),
          ),
        ],
      ),
    );
  }
}

/// "Compare all three": FD | Fixed DPS | Flexi DPS, row by row, and how FD
/// interest works. Opened from a card's ⓘ, that product's column is lit.
/// Optional, never a step.
class _CompareSheet extends StatelessWidget {
  const _CompareSheet({this.highlight});
  final SavingsProduct? highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    String up(double r) => 'up to ${r % 1 == 0 ? r.toStringAsFixed(0) : r.toStringAsFixed(1)}%';
    final fx = SavingsProduct.flexi;
    final f = '${fx.lowRate.toStringAsFixed(0)}–${fx.highRate.toStringAsFixed(0)}';
    // (label, [FD, Fixed DPS, Flexi DPS], which cells are green)
    final rows = <(String, List<String>, List<bool>)>[
      ('You put in', ['Once', 'Monthly, same amount', 'Monthly, any amount'], [false, false, false]),
      ('Rate', [up(SavingsProduct.fd.highRate), up(SavingsProduct.dps.highRate), '$f%'], [true, true, false]),
      ('Interest paid', ['At end', 'At end', 'At end'], [false, false, false]),
      ('Miss a month', ['—', 'Late fee', 'No charge'], [false, false, false]),
      ('Close early', ['Lower rate', 'Lower rate', 'Free'], [false, false, true]),
      ('Best for', ['Money you won’t touch', 'Building a habit', 'Money you may need'], [false, false, false]),
    ];
    final head = PNTypography.caption2Medium.copyWith(color: c.textSecondary);
    final cell = PNTypography.caption1Semi.copyWith(color: c.textPrimary);
    final hi = highlight == null ? -1 : SavingsProduct.values.indexOf(highlight!);
    Widget column(int i, Widget child) => Expanded(
      flex: 5,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: i == hi ? BoxDecoration(color: c.accentWord.withValues(alpha: .1)) : null,
        child: child,
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetTitle('Compare all three'),
        Row(
          children: [
            const Expanded(flex: 4, child: SizedBox()),
            for (final (i, p) in SavingsProduct.values.indexed)
              column(
                i,
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    p == SavingsProduct.fd ? 'FD' : p.name,
                    style: i == hi ? head.copyWith(color: c.accentWord) : head,
                  ),
                ),
              ),
          ],
        ),
        for (final (label, values, green) in rows)
          Container(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: c.divider)),
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 4,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(label, style: head),
                    ),
                  ),
                  for (var i = 0; i < 3; i++)
                    column(
                      i,
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(values[i], style: green[i] ? cell.copyWith(color: c.accentWord) : cell),
                      ),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: Colors.white.withValues(alpha: c.isDark ? .08 : .5),
            border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .14 : .7)),
          ),
          child: Text(
            'How FD interest works: Non-Cumulative pays simple interest at maturity. On terms over 12 months, '
            'Cumulative adds interest every 3 months, so it earns interest too.',
            style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.4),
          ),
        ),
      ],
    );
  }
}

/// "How it's calculated": the table, the tax-return tip and excise.
/// "How it's calculated", on the page (not a sheet): what goes in, the
/// interest, before tax, then tax on interest with and without a tax return
/// and Upload tax return. [taxOnly] keeps just the tax part (the details page).
class SavingsCalcCard extends StatelessWidget {
  const SavingsCalcCard({super.key, required this.plan, this.taxOnly = false});
  final Projection plan;
  final bool taxOnly;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final pr = plan;
    String taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');
    final note = PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.4);
    Widget rate(String head, double r) => Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: Colors.white.withValues(alpha: .06),
          border: Border.all(color: Colors.white.withValues(alpha: .14)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(head, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
            // White text with a pink dot: amounts are never set in pink.
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(color: c.kvExpense, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '${(r * 100).round()}% · −${taka(pr.taxAt(r))}',
                    style: PNTypography.caption1.copyWith(color: c.textPrimary),
                  ),
                ),
              ],
            ),
            Text(taka(pr.afterTax(r)), style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 16)),
          ],
        ),
      ),
    );
    return _GlassCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SheetTitle(taxOnly ? 'Tax on interest' : 'How it’s calculated'),
            if (!taxOnly) ...[
              if (pr.monthly != null) _Kv('Each month', '${taka(pr.monthly!)} × ${pr.months}'),
              _Kv('You put in', taka(pr.deposit)),
              _Kv(
                'Interest · ${pr.rate.toStringAsFixed(2)}% for ${termLabel(pr.days)}',
                '+${taka(pr.gross)}',
                color: c.accentWord,
              ),
              Divider(height: 14, color: c.divider),
              _Kv('You get, before tax', taka(pr.beforeTax), color: c.accentWord, strong: true),
              const SizedBox(height: 14),
            ],
            if (taxOnly) _Kv('Interest at maturity, before tax', '+${taka(pr.gross)}', color: c.accentWord),
            if (taxOnly) const SizedBox(height: 8),
            Text(
              'TAX ON INTEREST, TAKEN WHEN IT CLOSES',
              style: PNTypography.caption2Medium.copyWith(color: c.textSecondary, letterSpacing: 1),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                rate('With a tax return', taxWithReturn),
                const SizedBox(width: 8),
                rate('Without one', taxNoReturn),
              ],
            ),
            if (!taxReturnOnFile) ...[
              const SizedBox(height: 10),
              FlowWarning(
                'No tax return on your profile yet. Upload it any time before ${shortDate(pr.maturity)} '
                'and you pay 10%.',
              ),
              const SizedBox(height: 10),
              FlowChip(
                label: 'Upload tax return',
                height: 44,
                // Account Services' upload (Savings is only open with an account).
                onTap: () {
                  openTaxReturn(context, services: accountServices);
                },
              ),
            ],
            const SizedBox(height: 10),
            Text('The rate is set by the tax return on your profile when the deposit closes.', style: note),
          ],
        ),
      ),
    );
  }
}

/// FD interest: Non-Cumulative or Cumulative (over 12 months only), with what
/// [amount] for [days] from [from] comes to. On the review and an FD's
/// details.
Future<Payout?> pickFdPayout(
  BuildContext context, {
  required int amount,
  required int days,
  required DateTime from,
  required Payout selected,
}) => showGlassSheet<Payout>(
  context,
  builder: (_) => _PayoutSheet(amount: amount, days: days, from: from, selected: selected),
);

/// FD auto-renew's three options. On the review and an FD's details.
Future<Renewal?> pickFdRenewal(BuildContext context, Renewal selected) =>
    showGlassSheet<Renewal>(context, builder: (_) => _RenewalSheet(selected: selected));

/// The nominee for this savings: name and relationship, 100% share. Starts
/// from the account's; the change is for this savings only.
class _NomineeSheet extends StatefulWidget {
  const _NomineeSheet({this.initial});
  final Nominee? initial;

  @override
  State<_NomineeSheet> createState() => _NomineeSheetState();
}

class _NomineeSheetState extends State<_NomineeSheet> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late String? _relation = widget.initial?.relation;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _ready => _name.text.trim().isNotEmpty && _relation != null;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetTitle('Nominee'),
        Text(
          'Who gets this savings if something happens to you. It applies to this savings only.',
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 12),
        PNNativeGlass(
          height: 50,
          overlay: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              child: TextField(
                controller: _name,
                maxLength: 40,
                textCapitalization: TextCapitalization.words,
                style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17),
                decoration: const InputDecoration.collapsed(hintText: 'Full name').copyWith(counterText: ''),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final r in nomineeRelations)
              FlowChip(
                label: r,
                primary: _relation == r,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _relation = r);
                },
              ),
          ],
        ),
        const SizedBox(height: 12),
        const _Kv('Share', '100%'),
        const SizedBox(height: 8),
        FlowChip(
          label: 'Save nominee',
          primary: true,
          height: 48,
          onTap: _ready
              ? () => Navigator.of(context).pop<Nominee>((name: _name.text.trim(), relation: _relation!, share: 100))
              : null,
        ),
      ],
    );
  }
}

/// FD auto-renew: what happens at maturity, each with what it means.
class _RenewalSheet extends StatelessWidget {
  const _RenewalSheet({required this.selected});
  final Renewal selected;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetTitle('Auto-renew'),
        for (final v in Renewal.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Tile(
              selected: selected == v,
              semanticLabel: '${v.label}, ${v.line}',
              onTap: () => Navigator.of(context).pop(v),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _TileText(v.label, selected: selected == v, left: true),
                          const SizedBox(height: 2),
                          Text(
                            v.line,
                            style: PNTypography.caption1.copyWith(
                              color: selected == v ? Colors.white : c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selected == v) ...[
                      const SizedBox(width: 8),
                      const PNIcon(PNGlyph.check, size: 20, color: Colors.white),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PayoutSheet extends StatelessWidget {
  const _PayoutSheet({required this.amount, required this.days, required this.from, required this.selected});
  final int amount;
  final int days;
  final DateTime from;
  final Payout selected;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    String taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');
    final allowed = days > cumulativeAfterDays;
    final simple = project(SavingsProduct.fd, amount, days, from: from);
    final compound = project(SavingsProduct.fd, amount, days, payout: Payout.cumulative, from: from);
    Widget option(Payout v, String hint, {bool enabled = true}) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: enabled ? 1 : .45,
        child: _Tile(
          selected: selected == v,
          semanticLabel: '${v.label}, $hint${enabled ? '' : ', unavailable'}',
          onTap: enabled ? () => Navigator.of(context).pop(v) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _TileText(v.label, selected: selected == v, left: true),
                const SizedBox(height: 2),
                Text(
                  hint,
                  style: PNTypography.caption1.copyWith(color: selected == v ? Colors.white : c.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetTitle('How do you want your interest?'),
        option(
          Payout.nonCumulative,
          '${Payout.nonCumulative.line}. You get ${taka(simple.beforeTax)} on '
          '${shortDate(simple.maturity)}, before tax.',
        ),
        option(
          Payout.cumulative,
          allowed
              ? '${Payout.cumulative.line}. You get ${taka(compound.beforeTax)} on ${shortDate(compound.maturity)}, '
                    'before tax.'
              : 'Cumulative payout is only available for tenures greater than 12 months.',
          enabled: allowed,
        ),
      ],
    );
  }
}

/// Under the duration tiles: − [the duration] +. The − and + step through
/// every duration on offer; tapping the duration types it in months.
class _TermStepper extends StatelessWidget {
  const _TermStepper({required this.flow, this.detail});
  final SavingsFlow flow;

  /// Under the duration: its rate, or (Flexi) the month it ends.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final f = flow;
    final m = f.draftDays;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: Row(
        children: [
          const Spacer(),
          _RoundButton(
            label: '−',
            semanticLabel: 'Shorter',
            onTap: () {
              HapticFeedback.selectionClick();
              f.stepTerm(-1);
            },
          ),
          Expanded(
            flex: 4,
            child: PNPressable(
              scale: .96,
              semanticLabel: m == null ? 'Type the number of months' : '${termLabel(m)}. Tap to type months',
              onTap: () async {
                final r = f.monthRange;
                final typed = await showGlassSheet<int>(
                  context,
                  builder: (_) => _NumberSheet(
                    title: 'How many months?',
                    suffix: 'months',
                    hint: '${r.min}–${r.max}',
                    help: 'Between ${r.min} and ${r.max} months.',
                    initial: m != null && m % 30 == 0 ? m ~/ 30 : null,
                    error: (v) => f.termOptions.contains(v * 30) ? null : 'Between ${r.min} and ${r.max} months.',
                  ),
                );
                if (typed != null) f.setMonths(typed);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    m == null ? 'Set months' : termLabel(m),
                    style: PNTypography.title.copyWith(color: m == null ? c.textSecondary : c.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detail ?? 'Tap to type',
                    style: PNTypography.caption2.copyWith(color: detail == null ? c.textSecondary : c.accentWord),
                  ),
                ],
              ),
            ),
          ),
          _RoundButton(
            label: '+',
            semanticLabel: 'Longer',
            onTap: () {
              HapticFeedback.selectionClick();
              f.stepTerm(1);
            },
          ),
          const Spacer(),
        ],
      ),
    );
  }
}

/// A number typed in a sheet: the duration in months, or Flexi's amount.
class _NumberSheet extends StatefulWidget {
  const _NumberSheet({
    required this.title,
    required this.error,
    this.prefix,
    this.suffix,
    this.hint,
    this.help,
    this.initial,
    this.maxLength = 3,
  });
  final String title;
  final String? prefix;
  final String? suffix;
  final String? hint;

  /// Under the field while nothing's wrong ("Between 6 and 120 months.").
  final String? help;
  final int? initial;
  final int maxLength;

  /// Why a value can't be used, or null.
  final String? Function(int v) error;

  @override
  State<_NumberSheet> createState() => _NumberSheetState();
}

class _NumberSheetState extends State<_NumberSheet> {
  late final _text = TextEditingController(text: widget.initial?.toString() ?? '');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final v = int.tryParse(_text.text);
    final err = v == null ? null : widget.error(v);
    final ok = v != null && err == null;
    void done() => Navigator.of(context).pop(v);
    final big = PNTypography.title.copyWith(color: c.textPrimary);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetTitle(widget.title),
        Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Colors.black.withValues(alpha: .2),
            border: Border.all(color: err != null ? flowAmber : Colors.white.withValues(alpha: .16)),
          ),
          child: Row(
            children: [
              if (widget.prefix != null) Text(widget.prefix!, style: big),
              Expanded(
                child: TextField(
                  controller: _text,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(widget.maxLength),
                  ],
                  style: big,
                  decoration: InputDecoration.collapsed(
                    hintText: widget.hint,
                    hintStyle: PNTypography.title.copyWith(color: c.textSecondary),
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => ok ? done() : null,
                ),
              ),
              if (widget.suffix != null)
                Text(widget.suffix!, style: PNTypography.body.copyWith(color: c.textSecondary)),
            ],
          ),
        ),
        if (err != null || widget.help != null) ...[
          const SizedBox(height: 8),
          Text(
            err ?? widget.help!,
            style: PNTypography.caption1Semi.copyWith(color: err != null ? flowAmber : c.textSecondary),
          ),
        ],
        const SizedBox(height: 16),
        PNButton(label: 'Done', expand: true, onPressed: ok ? done : null),
      ],
    );
  }
}

/// What the monthly amount adds up to: smaller than the amount above it.
class _MaturityCard extends StatelessWidget {
  const _MaturityCard({
    required this.top,
    required this.amount,
    required this.line,
    required this.status,
    this.warn = false,
  });
  final String top;
  final String amount;
  final String line;
  final String status;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white.withValues(alpha: c.isDark ? .08 : .4),
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .14 : .5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(top, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
              ),
              const SizedBox(width: 8),
              Text(amount, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
            ],
          ),
          const SizedBox(height: 2),
          Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
          const SizedBox(height: 6),
          Text(status, style: PNTypography.caption1Semi.copyWith(color: warn ? flowAmber : c.accentWord)),
        ],
      ),
    );
  }
}

/// A plain note in a soft box.
class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: Colors.white.withValues(alpha: c.isDark ? .06 : .3),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PNIcon(PNGlyph.info, size: 16, color: c.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
          ),
        ],
      ),
    );
  }
}

/// Savings' "Which day each month?" grid, 1 to 28, for use elsewhere
/// (Family's automatic goal payments): the same tiles, inline.
class MonthDayGrid extends StatelessWidget {
  const MonthDayGrid({super.key, required this.selected, required this.onPick});
  final int? selected;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => _Grid(
    columns: 7,
    children: [
      for (var d = 1; d <= maxDebitDay; d++)
        _Tile(
          minHeight: 40,
          selected: selected == d,
          semanticLabel: 'Day $d',
          onTap: () => onPick(d),
          child: _TileText('$d', selected: selected == d, small: true),
        ),
    ],
  );
}

/// Any day from 1 to 28.
class _DayPickerSheet extends StatelessWidget {
  const _DayPickerSheet({this.selected});
  final int? selected;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _SheetTitle('Which day each month?'),
      _Grid(
        columns: 7,
        children: [
          for (var d = 1; d <= maxDebitDay; d++)
            _Tile(
              minHeight: 40,
              selected: selected == d,
              semanticLabel: 'Day $d',
              onTap: () => Navigator.of(context).pop(d),
              child: _TileText('$d', selected: selected == d, small: true),
            ),
        ],
      ),
    ],
  );
}

/// Early withdrawal and maturity, for this product.
class _TermsSheet extends StatelessWidget {
  const _TermsSheet({required this.rules});
  final List<(String, String)> rules;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetTitle('Terms and early withdrawal'),
        for (final (t, d) in rules) ...[
          Text(t, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
          const SizedBox(height: 4),
          Text(d, style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.4)),
          const SizedBox(height: 14),
        ],
      ],
    );
  }
}
