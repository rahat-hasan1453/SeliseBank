import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton;
import '../onboarding/onboarding_ui.dart' show ObLabel, ObPage;
import '../transfer/flow_ui.dart' show FlowHeader, flowAmber;
import 'family_data.dart';
import 'family_parts.dart';
import 'family_task_sheet.dart' show SheetTop;
import 'family_ui.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Borrow Cash: small loans from the parent's account, with a limit set by
/// the child's score. No interest, no fees; paid back automatically.

/// The top of the Borrow Cash tab: not a card. The score ring (8.8 centred,
/// "score" under it) and what the child can still borrow.
class LimitSummary extends StatelessWidget {
  const LimitSummary({super.key, required this.family, required this.kid, required this.onHow});
  final FamilyState family;
  final Kid kid;
  final VoidCallback onHow;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final limit = family.limitOf(kid.id);
    final owes = family.owes(kid.id);
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Row(
        children: [
          ScoreRing(
            key: const ValueKey('limit-ring'),
            value: kid.score / 10,
            color: Colors.white, // the score: neutral, as everywhere
            size: 84,
            stroke: 7,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  kid.score.toStringAsFixed(1),
                  key: const ValueKey('limit-score'),
                  textAlign: TextAlign.center,
                  style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 22, height: 1),
                ),
                Text('score', style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 10.5)),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${kid.name} can borrow', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                Text(
                  limit == 0 ? 'Not yet' : '${tk(family.canBorrow(kid.id))} more',
                  style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 26),
                ),
                Text(
                  limit == 0
                      ? '${owes > 0 ? 'Owes ${tk(owes)} · ' : ''}Opens at a score of 5'
                      : 'Limit ${tk(limit)} · owes ${tk(owes)}',
                  style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
                ),
                PNPressable(
                  onTap: onHow,
                  semanticLabel: 'How the limit works',
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'How the limit works ›',
                      style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 12.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A loan card: who and what, then its line (asking, repaying, missed).
class LoanCard extends StatelessWidget {
  const LoanCard({super.key, required this.loan, required this.family, required this.onTap});
  final FamLoan loan;
  final FamilyState family;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final k = family.kid(loan.kid) ?? sampleKids.firstWhere((x) => x.id == loan.kid);
    final asking = loan.state == LoanState.asking;
    Widget footLine(PNGlyph? g, String text, {bool dot = false}) => Row(
      children: [
        if (dot) const ReviewDot() else if (g != null) PNIcon(g, size: 14, color: c.textPrimary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: PNTypography.caption1.copyWith(
              color: c.textPrimary,
              fontWeight: dot ? FontWeight.w700 : FontWeight.w500,
              fontSize: 12.5,
            ),
          ),
        ),
      ],
    );
    return PNPressable(
      onTap: onTap,
      scale: .985,
      semanticLabel: asking ? '${k.name} wants to borrow ${tk(loan.amount)}' : '${k.name} borrowed ${tk(loan.amount)}',
      child: FamGlass(
        border: asking ? PNPalette.lilac.withValues(alpha: .8) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                KidAvatar(k, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        asking ? '${k.name} wants to borrow' : '${k.name} borrowed',
                        style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                      ),
                      Text(
                        asking
                            ? 'Pays back ${tk(loan.monthly)} a month'
                            : '${tk(loan.paid)} paid back · ${tk(loan.left)} left',
                        style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                Text(tk(loan.amount), style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
              ],
            ),
            if (!asking) ...[const SizedBox(height: 10), FamBar(value: loan.progress, color: famRing)],
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
            ),
            if (asking)
              footLine(null, 'To review${loan.reason == null ? '' : ' · “${loan.reason}”'}', dot: true)
            else if (loan.missed != null)
              footLine(PNGlyph.alertCircle, 'Missed ${loan.missed} · trying again ${loan.next}')
            else
              footLine(PNGlyph.repeat, '${tk(loan.monthly)} a month · next ${loan.next}'),
          ],
        ),
      ),
    );
  }
}

/// A loan's sheet. Opened from History it stacks on top and darkens again.
Future<void> openLoanSheet(BuildContext context, FamilyHost host, FamLoan loan) => showFamSheet<void>(
  context,
  builder: (_) => LoanSheet(host: host, loan: loan),
);

enum _LView { detail, decline, forgive }

class LoanSheet extends StatefulWidget {
  const LoanSheet({super.key, required this.host, required this.loan});
  final FamilyHost host;
  final FamLoan loan;

  @override
  State<LoanSheet> createState() => _LoanSheetState();
}

class _LoanSheetState extends State<LoanSheet> {
  FamilyHost get _h => widget.host;
  FamilyState get _f => _h.family;
  FamLoan get _l => widget.loan;
  Kid get _k => _f.kid(_l.kid) ?? sampleKids.firstWhere((x) => x.id == _l.kid);
  _LView _view = _LView.detail;
  bool _back = false;
  bool _all = false;
  final _note = TextEditingController();

  /// The parent's edits to a request: kept here until Send, so closing the
  /// sheet leaves the child's ask as it was.
  late int _amount = _l.amount;
  late int _monthly = _l.monthly;
  int get _count => _monthly <= 0 ? 0 : (_amount / _monthly).ceil();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _go(_LView v, {bool back = false}) => setState(() {
    _back = back;
    _view = v;
  });

  int get _free => _f.canBorrow(_l.kid);
  bool get _overLimit => _amount > _free;

  Future<void> _send() async {
    final ok = await payFromParent(context, _h, _amount, line: 'Send ${tk(_amount)} to ${_k.name}');
    if (!ok || !mounted) return;
    final amount = _amount;
    _l
      ..amount = _amount
      ..monthly = _monthly
      ..state = LoanState.active
      ..paid = 0
      ..started = dayMonth(_f.today)
      ..next = '15 ${_months[_f.today.month % 12]}';
    _h.account.debit(amount.toDouble());
    _f.changed();
    famSuccess(
      context,
      _h,
      title: 'Money sent',
      amount: amount,
      status: 'In ${_k.possessive} account now',
      to: _k,
      details: [
        if (_l.reason != null) famDetail('For', _l.reason!),
        famDetail('Pays back', '${tk(_l.monthly)} a month · ${payments(_l.count)}'),
        famDetail('Interest', 'None'),
        famDetail('Transaction ID', famRef(), copy: true),
      ],
    );
  }

  void _decline() {
    _l
      ..state = LoanState.declined
      ..note = _note.text.trim().isEmpty ? null : _note.text.trim()
      ..ended = _f.today;
    _f.changed();
    Navigator.of(context).pop();
    showPNToast(context, 'Request declined');
  }

  void _forgive() {
    _l
      ..state = LoanState.forgiven
      ..missed = null
      ..ended = _f.today;
    _f.changed();
    Navigator.of(context).pop();
    showPNToast(context, 'The rest is forgiven');
  }

  Widget _stepperRow(String title, String line, Widget stepper) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14.5)),
                Text(line, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          stepper,
        ],
      ),
    );
  }

  Widget _limitBox() {
    final c = context.pn.colors;
    final limit = _f.limitOf(_l.kid);
    final owes = _f.owes(_l.kid);
    final total = limit == 0 ? 1 : limit;
    final over = _overLimit;
    Widget key(Color col, String t) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 5),
        Text(t, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11)),
      ],
    );
    final track = ColoredBox(color: Colors.white.withValues(alpha: .14));
    return FamGlass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            limit == 0 ? 'Can’t borrow yet' : 'Limit ${tk(limit)} from the ${_k.score.toStringAsFixed(1)} score',
            style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14.5),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 6,
              // No limit yet: an empty track, nothing to split.
              child: limit == 0
                  ? track
                  : Row(
                      // Stretch: an empty ColoredBox is zero high otherwise.
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          flex: (owes / total * 1000).round(),
                          child: ColoredBox(color: famRing),
                        ),
                        Expanded(
                          flex: ((over ? _free : _amount) / total * 1000).round().clamp(0, 1000),
                          child: const ColoredBox(color: Colors.white),
                        ),
                        Expanded(
                          flex: (((total - owes - _amount).clamp(0, total)) / total * 1000).round(),
                          child: track,
                        ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 8),
          if (limit > 0)
            Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                key(famRing, 'Owes ${tk(owes)}'),
                key(Colors.white, 'This loan ${tk(_amount)}'),
                key(Colors.white.withValues(alpha: .3), 'Still free ${tk((_free - _amount).clamp(0, limit))}'),
              ],
            ),
          if (over) ...[
            if (limit > 0) const SizedBox(height: 8),
            Row(
              children: [
                const PNIcon(PNGlyph.alertCircle, size: 14, color: flowAmber),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    limit == 0
                        ? 'Borrowing opens at a score of 5; ${_k.name} is on ${_k.score.toStringAsFixed(1)}'
                        : '${_k.name} can borrow up to ${tk(_free)}',
                    style: PNTypography.caption1.copyWith(color: flowAmber, fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _payments() {
    final c = context.pn.colors;
    // A past loan's record shows every payment; an active one the latest 3.
    final all = _all || _l.past;
    final list = all ? _l.payments : _l.payments.take(3).toList();
    if (_l.payments.isEmpty || _l.state == LoanState.declined) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ObLabel('Payments · ${_l.payments.length}'),
        FamGlass(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (i, p) in list.indexed) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
                Padding(
                  key: ValueKey('pay-$i'),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  child: Row(
                    children: [
                      PNIcon(p.missed ? PNGlyph.alertCircle : PNGlyph.check, size: 15, color: c.textPrimary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          p.missed
                              ? 'Missed · not enough in ${_k.possessive} account'
                                    '${_l.missed == p.date ? ' · trying again ${_l.next}' : ''}'
                              : 'Paid back',
                          style: PNTypography.caption1.copyWith(color: c.textPrimary, fontSize: 13),
                        ),
                      ),
                      Text(
                        '${p.date} · ${tk(p.amount)}',
                        style: PNTypography.caption1Semi.copyWith(color: c.textSecondary, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (!all && _l.payments.length > 3)
          Center(
            child: PNTextButton(
              label: 'See all ${_l.payments.length} payments',
              onTap: () => setState(() => _all = true),
            ),
          ),
      ],
    );
  }

  Widget _head(String title) {
    final c = context.pn.colors;
    return Row(
      children: [
        KidAvatar(_k, size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 18)),
              if (_l.reason != null)
                Text('“${_l.reason}”', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _request() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head('${_k.name} wants to borrow'),
        const SizedBox(height: 16),
        FamGlass(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _stepperRow(
                'Amount',
                '${_k.name} asked for ${tk(_l.amount)}',
                AmountStepper(
                  label: 'Amount',
                  value: _amount,
                  min: 100,
                  onChanged: (v) => setState(() {
                    _amount = v;
                    if (_monthly > v) _monthly = v;
                  }),
                ),
              ),
              Divider(height: 1, thickness: 1, color: Colors.white.withValues(alpha: .1)),
              _stepperRow(
                'Pays back each month',
                '${payments(_count)} · done by ${doneBy(_f.today, _count)}',
                AmountStepper(
                  label: 'Each month',
                  value: _monthly,
                  step: 50,
                  min: 50,
                  max: _amount,
                  onChanged: (v) => setState(() => _monthly = v),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _limitBox(),
        const SizedBox(height: 12),
        NoteLine('No interest, no fees. Paid back automatically on the 15th from ${_k.possessive} account.'),
      ],
    );
  }

  Widget _active() {
    final c = context.pn.colors;
    final past = _l.past;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (past) ...[
          SheetTop(switch (_l.state) {
            LoanState.paidOff => 'Paid off',
            LoanState.forgiven => 'Forgiven',
            _ => 'Declined',
          }),
          const SizedBox(height: 14),
        ],
        _head(
          _l.state == LoanState.declined
              ? '${_k.name} asked to borrow ${tk(_l.amount)}'
              : past
              ? '${_k.name} borrowed ${tk(_l.amount)}'
              : '${_k.name} borrowed',
        ),
        const SizedBox(height: 14),
        if (_l.state != LoanState.declined)
          FamGlass(
            child: Row(
              children: [
                ScoreRing(
                  value: _l.progress,
                  color: famRing,
                  size: 64,
                  stroke: 6,
                  child: Text(
                    '${(_l.progress * 100).round()}%',
                    style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Paid back', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                      Text(tk(_l.paid), style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24)),
                      Text(
                        'of ${tk(_l.amount)} · ${tk(_l.left)} left',
                        style: PNTypography.caption1.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        if (_l.state == LoanState.declined && _l.note != null) ...[
          NoteLine(
            'You declined${_l.ended == null ? '' : ' on ${dayMonth(_l.ended!)}'}: “${_l.note}”',
            glyph: PNGlyph.close,
          ),
        ],
        const SizedBox(height: 12),
        FamGlass(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              if (_l.state != LoanState.declined) KvRow('Each month', '${tk(_l.monthly)} on the 15th'),
              if (_l.state == LoanState.active) KvRow('Next payment', _l.next),
              if (_l.state == LoanState.active) KvRow('Done by', doneBy(_f.today, (_l.left / _l.monthly).ceil())),
              if (_l.past && _l.ended != null)
                KvRow(switch (_l.state) {
                  LoanState.paidOff => 'Paid off',
                  LoanState.forgiven => 'Forgiven',
                  _ => 'Declined',
                }, dayMonth(_l.ended!)),
              const KvRow('Interest', 'None'),
            ],
          ),
        ),
        _payments(),
        if (_l.state == LoanState.active) ...[
          const SizedBox(height: 10),
          const NoteLine(
            'A missed payment lowers the score a little; paying the next time brings it back. There are no fees.',
          ),
        ],
      ],
    );
  }

  Widget _subHead(String title) {
    final c = context.pn.colors;
    return Row(
      children: [
        GlassCircleButton(
          icon: PNGlyph.chevronLeft,
          label: 'Back',
          size: 38,
          onTap: () => _go(_LView.detail, back: true),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(title, style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 18)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final asking = _l.state == LoanState.asking;
    final body = switch (_view) {
      _LView.detail => asking ? _request() : _active(),
      _LView.decline => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _subHead('Decline request'),
          const SizedBox(height: 14),
          Text(
            '${_k.name} will see it in their app. Add a note if you like.',
            style: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 14),
          ),
          const SizedBox(height: 12),
          FamGlass(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: TextField(
              controller: _note,
              minLines: 2,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              style: PNTypography.body.copyWith(color: c.textPrimary),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: 'e.g. Let’s save for it instead',
                hintStyle: PNTypography.body.copyWith(color: c.textSecondary),
              ),
            ),
          ),
        ],
      ),
      _LView.forgive => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _subHead('Forgive the rest?'),
          const SizedBox(height: 14),
          Text(
            '${_k.name} won’t pay back the ${tk(_l.left)} left. No money moves, the loan closes, and the score '
            'isn’t lowered.',
            style: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 14),
          ),
        ],
      ),
    };
    final footer = switch (_view) {
      _LView.detail when asking => FooterPair(
        secondary: 'Decline',
        danger: true,
        onSecondary: () => _go(_LView.decline),
        primary: 'Send ${tk(_amount)}',
        onPrimary: _overLimit || _f.limitOf(_l.kid) == 0 ? null : _send,
      ),
      _LView.detail when _l.state == LoanState.active => FooterPair(
        secondary: 'Forgive the rest',
        onSecondary: () => _go(_LView.forgive),
      ),
      _LView.detail => null,
      _LView.decline => FooterPair(primary: 'Decline request', onPrimary: _decline),
      _LView.forgive => FooterPair(
        secondary: 'Keep it',
        onSecondary: () => _go(_LView.detail, back: true),
        primary: 'Forgive ${tk(_l.left)}',
        onPrimary: _forgive,
      ),
    };
    return FamSheet(
      footer: footer,
      child: ViewSwap(view: _view, back: _back, child: body),
    );
  }
}

/// "1 payment", "8 payments".
String payments(int n) => n == 1 ? '1 payment' : '$n payments';

/// Past loans, newest first; each opens its record on top.
Future<void> openLoanHistory(BuildContext context, FamilyHost host, {String? kid}) {
  final f = host.family;
  final past = f.loansFor(kid: kid, past: true)
    ..sort((a, b) => (b.ended ?? DateTime(0)).compareTo(a.ended ?? DateTime(0)));
  return openHistorySheet(
    context,
    title: kid == null ? 'Borrow Cash history' : '${f.kid(kid)!.possessive} Borrow Cash history',
    empty: (
      glyph: PNGlyph.coins,
      title: 'No past loans yet',
      line: 'Paid off, forgiven and declined loans show up here.',
    ),
    rows: [
      for (final l in past)
        (
          leading: KidAvatar(f.kid(l.kid) ?? sampleKids.firstWhere((x) => x.id == l.kid), size: 40),
          title: l.reason ?? 'Borrowed',
          line: [
            whoName(f, l.kid),
            if (l.ended != null) dayMonth(l.ended!),
            switch (l.state) {
              LoanState.paidOff => 'Paid off',
              LoanState.forgiven => 'Forgiven',
              _ => 'Declined',
            },
          ].join(' · '),
          amount: tk(l.amount),
          onTap: () => openLoanSheet(context, host, l),
        ),
    ],
  );
}

/// "Nothing borrowed right now" for one child, or for everyone ([k] null).
Widget _borrowEmpty(FamilyState f, Kid? k) {
  final hasPast = f.loansFor(kid: k?.id, past: true).isNotEmpty;
  return EmptyCard(
    glyph: PNGlyph.coins,
    title: 'Nothing borrowed right now',
    line:
        '${k == null ? 'If your children ask' : 'If ${k.name} asks'} to borrow, it shows here.'
        '${hasPast ? ' Past loans are in History.' : ''}',
  );
}

/// A child's Borrow Cash tab with nothing asking or being paid back.
/// Null [k]: the landing (all children).
Widget borrowEmpty(FamilyState f, [Kid? k]) => _borrowEmpty(f, k);

// ── Borrow Cash page ──

/// The landing's Borrow Cash "See all".
void openBorrowPage(BuildContext context, FamilyHost host) => Navigator.of(context).push(
  CupertinoPageRoute<void>(
    builder: (_) => ObPage(child: BorrowPage(host: host)),
  ),
);

/// ‹ · Borrow Cash · 🕒, child filter chips, then To review and Paying back.
class BorrowPage extends StatefulWidget {
  const BorrowPage({super.key, required this.host});
  final FamilyHost host;

  @override
  State<BorrowPage> createState() => _BorrowPageState();
}

class _BorrowPageState extends State<BorrowPage> {
  FamilyState get _f => widget.host.family;
  String? _kid;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _f,
    builder: (context, _) {
      // A child hidden by the demo drops the filter back to All.
      if (_kid != null && _f.kid(_kid!) == null) _kid = null;
      final all = _f.loansFor(kid: _kid);
      final groups = [
        (
          'To review',
          [
            for (final l in all)
              if (l.state == LoanState.asking) l,
          ],
        ),
        (
          'Paying back',
          [
            for (final l in all)
              if (l.state == LoanState.active) l,
          ],
        ),
      ];
      return Column(
        children: [
          FlowHeader(
            title: 'Borrow Cash',
            accent: '',
            onClose: null,
            onBack: () => Navigator.of(context).maybePop(),
            trailing: GlassCircleButton(
              icon: PNGlyph.clock,
              label: 'Borrow Cash history',
              size: 44,
              onTap: () => openLoanHistory(context, widget.host, kid: _kid),
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(PNSpace.edge, 0, PNSpace.edge, MediaQuery.paddingOf(context).bottom + 24),
              children: [
                KidFilter(kids: _f.kids, value: _kid, onChanged: (k) => setState(() => _kid = k)),
                if (all.isEmpty) ...[const SizedBox(height: 14), _borrowEmpty(_f, _kid == null ? null : _f.kid(_kid!))],
                for (final (label, ls) in groups)
                  if (ls.isNotEmpty) ...[
                    ObLabel(label),
                    for (final l in ls)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: LoanCard(loan: l, family: _f, onTap: () => openLoanSheet(context, widget.host, l)),
                      ),
                  ],
              ],
            ),
          ),
        ],
      );
    },
  );
}
