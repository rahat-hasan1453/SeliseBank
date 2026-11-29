import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../transfer/flow_ui.dart' show FlowHeader, FlowPanel;
import 'loan_data.dart';
import 'loan_screen.dart' show AddMoneyFor, CopyButton;
import 'loan_ui.dart';

/// One loan: what's to repay and when, the facts, the timeline, and (when
/// the repay account is short, or the loan is overdue) Add money with the
/// shortfall filled in. Repaid loans have no action.
class LoanDetailScreen extends StatelessWidget {
  const LoanDetailScreen({super.key, required this.book, required this.loan, required this.addMoney});
  final LoanBook book;
  final Loan loan;
  final AddMoneyFor addMoney;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final l = loan;
    final today = book.now;
    final status = l.status(today);
    final short = book.shortfall(l);
    final act = short > 0 && (status == LoanStatus.dueSoon || status == LoanStatus.overdue);
    final muted = PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13);
    final rate = '${(LoanConfig.annualRate * 100).round()}% a year';
    final chip = switch (status) {
      LoanStatus.repaid => 'Repaid',
      LoanStatus.overdue => '${l.chip(today)} · was due ${loanDate(l.due)}',
      _ => '${l.chip(today)} · ${loanDate(l.due)}',
    };
    final steps = <({String text, bool done})>[
      (text: 'Applied · ${loanDate(l.applied)}', done: true),
      (text: '${taka(l.amount)} paid to ${l.invoice.supplier} · ${loanDate(l.applied)}', done: true),
      if (l.repaid)
        (text: 'Repaid ${takaExact(l.repay)} from $repayAccount · ${loanDate(l.repaidOn!)}', done: true)
      else
        (text: 'Auto-repay from $repayAccount · ${loanDate(l.due)}', done: false),
    ];
    return Scaffold(
      backgroundColor: c.canvas,
      body: Stack(
        children: [
          const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                FlowHeader(title: 'Loan', accent: '', onClose: null, onBack: () => Navigator.of(context).maybePop()),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 24),
                    children: [
                      Center(child: Text(l.repaid ? 'Repaid' : 'To repay', style: muted)),
                      const SizedBox(height: 2),
                      Center(
                        child: Text(
                          pnTaka(l.repay),
                          style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 32),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Center(child: LoanChip(chip, tone: toneOf(status))),
                      if (l.repaid) ...[
                        const SizedBox(height: 6),
                        Center(child: Text('Repaid on ${loanDate(l.repaidOn!)}', style: muted)),
                      ],
                      const SizedBox(height: 20),
                      LoanGlass(
                        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                        child: Column(
                          children: [
                            for (final (k, v) in [
                              ('Partner', l.partner.name),
                              ('Invoice', '${l.invoice.no} · ${l.invoice.item}'),
                              ('Paid to', l.invoice.supplier),
                            ])
                              Padding(padding: const EdgeInsets.only(right: 6), child: LoanKv(k, v)),
                            LoanKv('Loan ID', l.id, trailing: CopyButton(l.id)),
                            for (final (k, v) in [
                              ('Amount', taka(l.amount, decimals: true)),
                              ('Lending cost ($rate)', taka(l.cost, decimals: true)),
                            ])
                              Padding(padding: const EdgeInsets.only(right: 6), child: LoanKv(k, v)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      LoanGlass(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        child: _Timeline(steps: steps, late: status == LoanStatus.overdue),
                      ),
                      const SizedBox(height: 10),
                      switch (status) {
                        LoanStatus.overdue => LoanNote(
                          'We’ll repay it as soon as $repayAccount has enough'
                          '${short > 0 ? ': add ${taka(short)}' : ''}. A late fee may apply.',
                          color: c.dangerText,
                          glyph: PNGlyph.alertCircle,
                        ),
                        LoanStatus.dueSoon when short > 0 => LoanNote(
                          'Balance $repayAccount is ${taka(book.balance)}. '
                          'Add ${taka(short)} before ${loanDate(l.due)} to avoid a late fee.',
                          color: c.amberText,
                          glyph: PNGlyph.alertCircle,
                        ),
                        LoanStatus.repaid => const LoanNote(
                          'Repaid on time. Nothing more to do.',
                          glyph: PNGlyph.checkCircle,
                        ),
                        _ => LoanNote(
                          'Repays automatically on ${loanDate(l.due)} from $repayAccount. '
                          'We’ll remind you ${LoanConfig.remindDays} days before.',
                        ),
                      },
                    ],
                  ),
                ),
                if (act)
                  FlowPanel(
                    child: PNButton(label: 'Add money', expand: true, onPressed: () => addMoney(short)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dots on a line: filled for what's happened, open for what's next.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.steps, this.late = false});
  final List<({String text, bool done})> steps;
  final bool late;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      children: [
        for (var i = 0; i < steps.length; i++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 18,
                  child: Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      if (i < steps.length - 1)
                        Positioned(
                          top: 12,
                          bottom: 0,
                          child: Container(width: 1.5, color: c.textPrimary.withValues(alpha: .25)),
                        ),
                      if (i > 0)
                        Positioned(
                          top: 0,
                          height: 8,
                          child: Container(width: 1.5, color: c.textPrimary.withValues(alpha: .25)),
                        ),
                      Positioned(
                        top: 6,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: steps[i].done ? c.accentWord : Colors.transparent,
                            border: steps[i].done
                                ? null
                                : Border.all(color: late ? c.dangerText : c.amberText, width: 1.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      steps[i].text,
                      style: PNTypography.caption1.copyWith(
                        color: steps[i].done ? c.textPrimary : c.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
