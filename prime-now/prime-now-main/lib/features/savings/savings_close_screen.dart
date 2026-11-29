import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../transfer/done_step.dart';
import '../transfer/flow_ui.dart';
import '../transfer/pin_sheet.dart';
import '../transfer/transfer_flow.dart' show receiptDateTime;
import 'holding_row.dart';
import 'my_savings_screen.dart' show SavingsFrom;
import 'savings_data.dart';
import 'savings_products.dart';
import '../../brand/brand_config.dart';

/// Close early, as a full page: the withdrawal summary (amount, interest
/// earned till today, tax on it, what's receivable and the credit account),
/// what stays saving, a terms tick, then Confirm & Close Saving (PIN). An FD
/// can take out part of it and keep the rest saving; a Fixed or Flexi DPS
/// closes in full.
class SavingsCloseScreen extends StatefulWidget {
  const SavingsCloseScreen({super.key, required this.holding, required this.book, required this.from});

  final SavingsHolding holding;
  final SavingsBook book;
  final SavingsFrom from;

  @override
  State<SavingsCloseScreen> createState() => _SavingsCloseScreenState();
}

class _SavingsCloseScreenState extends State<SavingsCloseScreen> {
  SavingsHolding get _h => widget.holding;

  /// FD: everything, or a typed part of it.
  bool _all = true;
  final _typed = TextEditingController();
  bool _agreed = false;

  /// After Confirm → PIN: what was paid out.
  CloseQuote? _done;
  DateTime? _doneAt;

  String get _last4 => widget.from.account.substring(widget.from.account.length - 4);

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  /// The amount taken out: all of it, or (FD) what's typed.
  double? get _amount {
    if (!_h.isFd || _all) return _h.saved;
    final v = double.tryParse(_typed.text);
    return v == null || v <= 0 || v > _h.saved ? null : v;
  }

  CloseQuote get _quote => _h.closeQuote(widget.book.today, amount: _amount ?? 0);

  Future<void> _confirm() async {
    final q = _quote;
    final ok = await showPinSheet(context, amount: q.receive.round(), verb: 'withdraw');
    if (ok != true || !mounted) return;
    HapticFeedback.heavyImpact();
    widget.book.closeEarly(_h, q.withdraw);
    setState(() {
      _done = q;
      _doneAt = DateTime.now();
    });
  }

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
            child: _done != null
                ? _success(context)
                : Column(
                    children: [
                      FlowHeader(
                        title: 'Close',
                        accent: ' ${_h.product.name}',
                        onClose: null,
                        onBack: () => Navigator.of(context).maybePop(),
                      ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
                          children: _body(context),
                        ),
                      ),
                      // Confirm docks bare; ‹ in the header already leaves.
                      Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
                        child: PNButton(
                          label: 'Confirm & Close Saving',
                          expand: true,
                          onPressed: _agreed && _amount != null ? _confirm : null,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final c = context.pn.colors;
    final h = _h;
    final valid = _amount != null;
    final q = _quote;
    final pct = '${(q.taxRate * 100).round()}%';
    return [
      Text(
        h.title,
        textAlign: TextAlign.center,
        style: PNTypography.caption1Semi.copyWith(color: c.textSecondary),
      ),
      const SizedBox(height: 14),
      if (h.isFd) ...[
        Text('How much do you want to withdraw?', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FlowChip(label: 'All ${savingsTaka(h.saved)}', primary: _all, onTap: () => setState(() => _all = true)),
            FlowChip(label: 'Other', primary: !_all, onTap: () => setState(() => _all = false)),
          ],
        ),
        if (!_all) ...[
          const SizedBox(height: 12),
          Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: Colors.black.withValues(alpha: .2),
              border: Border.all(
                color: _typed.text.isNotEmpty && !valid ? flowAmber : Colors.white.withValues(alpha: .16),
              ),
            ),
            child: Row(
              children: [
                Text('৳ ', style: PNTypography.title.copyWith(color: c.textPrimary)),
                Expanded(
                  child: TextField(
                    controller: _typed,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(9)],
                    style: PNTypography.title.copyWith(color: c.textPrimary),
                    decoration: InputDecoration.collapsed(
                      hintText: 'Amount',
                      hintStyle: PNTypography.title.copyWith(color: c.textSecondary),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Up to ${savingsTaka(h.saved)}. The rest keeps saving at ${savingsRate(h.rate)}.',
            style: PNTypography.caption1.copyWith(
              color: _typed.text.isNotEmpty && !valid ? flowAmber : c.textSecondary,
            ),
          ),
        ],
        const SizedBox(height: 16),
      ],
      _Box(
        title: 'Withdrawal summary',
        children: [
          _Row('Withdrawal amount', valid ? savingsTaka(q.withdraw) : '—'),
          _Row(
            'Interest earned till today · ${savingsRate(q.rate)}',
            valid ? '+${savingsTaka(q.interest)}' : '—',
            color: c.accentWord,
          ),
          _Row('Tax on interest · $pct', valid ? '−${savingsTaka(shownTax(q))}' : '—', dot: c.kvExpense),
          Divider(height: 14, color: c.divider),
          _Row('Receivable amount', valid ? savingsTaka(q.receive) : '—', strong: true),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: .16)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text('Credit account', style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
                ),
                Text('${Brand.app} ••$_last4', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      _Box(
        title: 'Savings remaining',
        children: [
          _Row('Savings remaining', valid ? savingsTaka(q.remaining) : '—'),
          if (!valid || q.remaining > 0) ...[
            _Row('Interest rate', savingsRate(h.rate)),
            _Row('Maturity date', shortDate(h.maturity)),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Nothing stays saving: ${h.title} closes today.',
                style: PNTypography.caption1.copyWith(color: c.textSecondary),
              ),
            ),
        ],
      ),
      const SizedBox(height: 10),
      Text(
        'Interest till today is an estimate at the early-closure rate; the bank confirms the final amount.',
        style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12),
      ),
      const SizedBox(height: 16),
      _tick(context),
    ];
  }

  /// The terms tick, at the end of the page.
  Widget _tick(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: () => setState(() => _agreed = !_agreed),
      scale: .98,
      semanticLabel: 'I confirm that I have reviewed the terms and conditions${_agreed ? ', checked' : ''}',
      child: Row(
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              color: _agreed ? PNPalette.violetDeep : Colors.transparent,
              border: Border.all(color: _agreed ? PNPalette.violetDeep : c.textSecondary, width: 1.5),
            ),
            child: _agreed ? const PNIcon(PNGlyph.check, size: 16, color: Colors.white) : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'I confirm that I have reviewed the terms and conditions.',
              style: PNTypography.caption1.copyWith(color: c.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _success(BuildContext context) {
    final h = _h;
    final q = _done!;
    final partial = q.remaining > 0;
    return SuccessPage(
      title: partial ? 'Withdrawn from ${h.product.name}' : '${h.product.name} closed',
      amount: q.receive,
      status: 'Credited to ${Brand.app} ••$_last4',
      fromName: widget.from.name,
      fromAccount: widget.from.account,
      toAvatar: SuccessPage.account(name: widget.from.name, number: widget.from.account).avatar,
      toTitle: '${Brand.app} Transaction Account',
      toDetail: '••$_last4',
      details: [
        successDetail('From', h.title),
        successDetail('Withdrawal amount', savingsTaka(q.withdraw)),
        successDetail('Interest earned', '+${savingsTaka(q.interest)}', accent: true),
        successDetail('Tax on interest', '−${savingsTaka(shownTax(q))}'),
        if (partial) successDetail('Still saving', savingsTaka(q.remaining)),
        successDetail('Date & time', receiptDateTime(_doneAt ?? DateTime.now())),
      ],
      onDone: () => Navigator.of(context).maybePop(),
      shareName: '${Brand.app} ${h.product.name} ${h.id}',
      shareText: '${partial ? 'Withdrew' : 'Closed'} ${h.title} · ${savingsTaka(q.receive)} to ••$_last4',
    );
  }
}

/// The tax as shown: what's left once the shown (rounded) lines are taken
/// from the receivable, so the lines on screen always add up. Display only:
/// the quote itself is unchanged.
@visibleForTesting
int shownTax(CloseQuote q) => q.withdraw.round() + q.interest.round() - q.receive.round();

/// A titled glass card.
class _Box extends StatelessWidget {
  const _Box({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final dark = c.isDark;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.color, this.strong = false, this.dot});
  final String label;
  final String value;
  final Color? color;
  final bool strong;

  /// A small dot before the value (an amount is never set in pink or green).
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: (strong ? PNTypography.bodySemi : PNTypography.caption1).copyWith(
                color: strong ? c.textPrimary : c.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (dot != null) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            value,
            style: (strong ? PNTypography.amountL.copyWith(fontSize: 22) : PNTypography.bodySemi).copyWith(
              color: color ?? c.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
