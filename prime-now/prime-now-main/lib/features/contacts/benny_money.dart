import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton;
import '../transactions/data/money_flow_history.dart' show flowIn;
import '../transactions/data/transactions.dart';
import '../transfer/who_step.dart' show TransferLabel;
import 'contacts_data.dart';
import '../../brand/brand_config.dart';

/// Money between the customer and one Benny: every transfer whose
/// counterparty is them, at one of their saved accounts or their mobile number.

/// The window the money page looks at.
enum MoneyPeriod {
  three('3 months'),
  six('6 months'),
  year('This year'),
  all('All');

  const MoneyPeriod(this.label);
  final String label;
}

/// One transaction with a Benny.
class BennyTxn {
  const BennyTxn({required this.at, required this.amount, required this.received, required this.via, this.note = ''});
  final DateTime at;
  final int amount;
  final bool received;

  /// Where it went: "bKash", "Prime NOW", "BRAC Bank".
  final String via;
  final String note;

  String get title => received ? 'Received' : 'Sent to $via';
}

/// One month's bars.
typedef MoneyMonth = ({DateTime month, int sent, int received});

/// What passed between the customer and a Benny over a period.
class BennyMoney {
  BennyMoney(this.txns, {required this.from, required this.to});

  /// Newest first.
  final List<BennyTxn> txns;
  final DateTime from;
  final DateTime to;

  int get sent => txns.where((t) => !t.received).fold(0, (s, t) => s + t.amount);
  int get received => txns.where((t) => t.received).fold(0, (s, t) => s + t.amount);
  bool get isEmpty => txns.isEmpty;

  /// Every month in the period, oldest first, with its totals.
  List<MoneyMonth> get months {
    final out = <MoneyMonth>[];
    final last = DateTime(to.year, to.month);
    for (var m = DateTime(from.year, from.month); !m.isAfter(last); m = DateTime(m.year, m.month + 1)) {
      final inMonth = txns.where((t) => t.at.year == m.year && t.at.month == m.month);
      out.add((
        month: m,
        sent: inMonth.where((t) => !t.received).fold(0, (s, t) => s + t.amount),
        received: inMonth.where((t) => t.received).fold(0, (s, t) => s + t.amount),
      ));
    }
    return out;
  }

  /// "You've sent ৳27,500 more than you received." / "Even".
  String get balanceLine {
    final d = sent - received;
    if (d == 0) return 'Even';
    return d > 0
        ? 'You’ve sent ${_taka(d)} more than you received.'
        : 'You’ve received ${_taka(-d)} more than you sent.';
  }
}

String _taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _longMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// The transactions with [c] in [period], from [all] (the account's history).
BennyMoney moneyWith(Contact c, List<Txn> all, MoneyPeriod period, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final numbers = {c.phone, for (final a in c.accounts) a.number};
  // Their number, and their name too: sample numbers are reused across people.
  final matched = [
    for (final t in all)
      if (!t.upcoming &&
          !t.failed &&
          t.category == TxnCategory.transfer &&
          numbers.contains(t.fullId) &&
          c.isCalled(t.partyName))
        t,
  ]..sort((a, b) => b.at.compareTo(a.at));
  final from = switch (period) {
    MoneyPeriod.three => DateTime(today.year, today.month - 2),
    MoneyPeriod.six => DateTime(today.year, today.month - 5),
    MoneyPeriod.year => DateTime(today.year),
    MoneyPeriod.all =>
      matched.isEmpty ? DateTime(today.year, today.month) : DateTime(matched.last.at.year, matched.last.at.month),
  };
  String via(Txn t) => switch (t.logo) {
    TxnLogo.bkash => 'bKash',
    TxnLogo.nagad => 'Nagad',
    _ => c.accounts.where((a) => a.number == t.fullId).firstOrNull?.title ?? t.channel,
  };
  return BennyMoney(
    [
      for (final t in matched)
        if (!t.at.isBefore(from))
          BennyTxn(at: t.at, amount: t.amount.round(), received: t.credit, via: via(t), note: t.remarks),
    ],
    from: from,
    to: today,
  );
}

/// Sample money with the sample Bennys, dated relative to [now] so it stays
/// within the last six months. Farhan: ৳48,500 sent and ৳21,000 received in
/// the last six months, and some before; Sumaiya: a little; Imran and Pritom:
/// nothing yet.
List<Txn> mockBennyTransactions([DateTime? now]) {
  final n = now ?? DateTime.now();
  DateTime at(int monthsBack, int day, int hour) {
    final m = DateTime(n.year, n.month - monthsBack);
    // This month's ones never land after today.
    final d = monthsBack == 0 ? math.min(day, n.day) : day;
    return DateTime(m.year, m.month, d, hour);
  }

  var id = 0;
  Txn txn(
    String name,
    String fullId,
    TxnLogo logo,
    String channel,
    int amount,
    bool credit,
    DateTime when,
    String note,
  ) {
    id++;
    return Txn(
      name: name,
      channel: channel,
      shortId: fullId.startsWith('01')
          ? '${fullId.substring(0, 3)}…${fullId.substring(7)}'
          : 'A/C …${fullId.substring(fullId.length - 4)}',
      fullId: fullId,
      logo: logo,
      amount: amount.toDouble(),
      credit: credit,
      at: when,
      category: TxnCategory.transfer,
      ref: 'FTB${2600000 + id}',
      remarks: note,
    );
  }

  const farhan = 'FARHAN KABIR', phone = '01711223344', prime = '2901229004219', brac = '1501103734105001';
  const sumaiya = 'SUMAIYA RAHMAN', sumaiyaPhone = '01899887766';
  return [
    txn(farhan, phone, TxnLogo.bkash, 'bKash', 8000, false, at(0, 2, 10), 'Rent'),
    txn(farhan, prime, TxnLogo.prime, 'Transfer', 5000, true, at(1, 28, 18), 'From ${Brand.app}'),
    txn(farhan, prime, TxnLogo.prime, 'Transfer', 9000, false, at(1, 14, 12), ''),
    txn(farhan, prime, TxnLogo.prime, 'Transfer', 3000, true, at(2, 30, 9), ''),
    txn(farhan, phone, TxnLogo.nagad, 'Nagad', 6500, false, at(2, 12, 19), 'Groceries'),
    txn(farhan, brac, TxnLogo.bank, 'Transfer', 12000, false, at(3, 20, 11), 'School fees'),
    txn(farhan, prime, TxnLogo.prime, 'Transfer', 8000, true, at(3, 6, 16), ''),
    txn(farhan, phone, TxnLogo.bkash, 'bKash', 3000, false, at(4, 18, 13), ''),
    txn(farhan, prime, TxnLogo.prime, 'Transfer', 10000, false, at(5, 9, 10), 'Eid'),
    txn(farhan, prime, TxnLogo.prime, 'Transfer', 5000, true, at(5, 3, 20), ''),
    txn(farhan, phone, TxnLogo.bkash, 'bKash', 4000, false, at(8, 15, 12), ''),
    txn(sumaiya, sumaiyaPhone, TxnLogo.bkash, 'bKash', 2000, false, at(0, 1, 9), 'Lunch'),
    txn(sumaiya, sumaiyaPhone, TxnLogo.bkash, 'bKash', 1500, true, at(2, 21, 17), ''),
  ];
}

/// The account's history, as far as Bennys go: the account's own
/// transactions and the sample money with the sample Bennys.
List<Txn> bennyHistory([DateTime? now]) => [...mockTransactions(now), ...mockBennyTransactions(now)];

// ───────────────────────────── Pieces ─────────────────────────────

/// Sent, on the purple glow: the palette's light lilacs, which stand out
/// where the darker violet blended in. Received stays green.
const _sent = PNPalette.lilacText;
const _sentFade = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [PNPalette.lilacText, PNPalette.lilac],
);

/// "● You sent / ৳48,500".
class _Figure extends StatelessWidget {
  const _Figure({required this.label, required this.amount, required this.color, this.large = false});
  final String label;
  final int amount;
  final Color color;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            ),
            const SizedBox(width: 6),
            Text(label, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          _taka(amount),
          style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: large ? 22 : 19),
        ),
      ],
    );
  }
}

/// Sent and received side by side for each month, month names under them.
class _Bars extends StatelessWidget {
  const _Bars({required this.months, required this.height});
  final List<MoneyMonth> months;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final top = months.fold(1, (m, x) => math.max(m, math.max(x.sent, x.received)));
    Widget bar(int v, Color color, double width, {Gradient? fade}) => Container(
      width: width,
      height: v == 0 ? 2 : math.max(3, height * v / top),
      decoration: BoxDecoration(
        color: fade == null ? color : null,
        gradient: fade,
        borderRadius: BorderRadius.circular(width / 2),
      ),
    );
    return LayoutBuilder(
      builder: (context, box) {
        final slot = box.maxWidth / months.length;
        final w = (slot * .2).clamp(3.0, 10.0);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final m in months)
              SizedBox(
                width: slot,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: height,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          bar(m.sent, _sent, w, fade: _sentFade),
                          SizedBox(width: w * .4),
                          bar(m.received, flowIn, w),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _months[m.month.month - 1],
                      style: PNTypography.caption3.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// On a Benny's page: the last six months with them, opening the full page.
class BennyMoneyCard extends StatelessWidget {
  const BennyMoneyCard({super.key, required this.contact, required this.money, required this.onOpen});
  final Contact contact;
  final BennyMoney money;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final m = money;
    return PNPressable(
      onTap: onOpen,
      scale: .98,
      semanticLabel: m.isEmpty
          ? 'You and ${contact.firstName}, no money between you yet'
          : 'You and ${contact.firstName}, last 6 months: '
                'you sent ${_taka(m.sent)}, you received ${_taka(m.received)}. See all',
      child: PNGlass(
        radius: BorderRadius.circular(20),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'You and ${contact.firstName} · last 6 months',
                    style: PNTypography.caption1.copyWith(color: c.textSecondary),
                  ),
                ),
                Text('See all ›', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
              ],
            ),
            const SizedBox(height: 8),
            if (m.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('No money between you yet', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
              )
            else ...[
              Row(
                children: [
                  Expanded(child: _Figure(label: 'You sent', amount: m.sent, color: _sent)),
                  Expanded(child: _Figure(label: 'You received', amount: m.received, color: flowIn)),
                ],
              ),
              const SizedBox(height: 12),
              _Bars(months: m.months, height: 48),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Farhan & you": a period, the two totals and the difference, the monthly
/// bars, and every transaction between you by month.
class BennyMoneyScreen extends StatefulWidget {
  const BennyMoneyScreen({super.key, required this.contact, required this.history, required this.now});
  final Contact contact;
  final List<Txn> history;
  final DateTime now;

  @override
  State<BennyMoneyScreen> createState() => _BennyMoneyScreenState();
}

class _BennyMoneyScreenState extends State<BennyMoneyScreen> {
  MoneyPeriod _period = MoneyPeriod.six;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final m = moneyWith(widget.contact, widget.history, _period, widget.now);
    String? month;
    return Scaffold(
      backgroundColor: c.canvas,
      body: Stack(
        children: [
          const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
          SafeArea(
            bottom: false,
            child: Column(
              children: [
                Padding(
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
                            onTap: () => Navigator.of(context).maybePop(),
                          ),
                        ),
                        PNAccentTitle(widget.contact.firstName, ' & you', large: true, onHero: true),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      PNSpace.edge,
                      8,
                      PNSpace.edge,
                      MediaQuery.paddingOf(context).bottom + 16,
                    ),
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final p in MoneyPeriod.values)
                            _PeriodChip(
                              label: p.label,
                              selected: p == _period,
                              onTap: () => setState(() => _period = p),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(child: _Figure(label: 'You sent', amount: m.sent, color: _sent, large: true)),
                          Expanded(
                            child: _Figure(label: 'You received', amount: m.received, color: flowIn, large: true),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(m.balanceLine, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                      const SizedBox(height: 18),
                      if (m.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 30),
                          child: Text(
                            'No money between you in this period',
                            textAlign: TextAlign.center,
                            style: PNTypography.body.copyWith(color: c.textSecondary),
                          ),
                        )
                      else ...[
                        _Bars(months: m.months, height: 120),
                        for (final t in m.txns) ...[
                          if ('${t.at.year}-${t.at.month}' != month)
                            Padding(
                              padding: const EdgeInsets.only(top: 22),
                              child: TransferLabel(
                                () {
                                  month = '${t.at.year}-${t.at.month}';
                                  return _longMonths[t.at.month - 1];
                                }(),
                              ),
                            ),
                          _TxnRow(txn: t),
                        ],
                      ],
                    ],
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

class _PeriodChip extends StatelessWidget {
  const _PeriodChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .95,
      semanticLabel: selected ? '$label, selected' : label,
      child: AnimatedContainer(
        duration: PNMotion.fast,
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          color: selected ? context.pn.colors.accent.withAlpha(0xD9) : Colors.white.withValues(alpha: c.isDark ? .08 : .5),
          border: Border.all(color: Colors.white.withValues(alpha: selected ? .35 : (c.isDark ? .16 : .7))),
        ),
        // As wide as its label: a row of chips, not a stack of bars.
        child: Center(
          widthFactor: 1,
          child: Text(
            label,
            style: PNTypography.caption1Semi.copyWith(color: selected ? Colors.white : c.textPrimary),
          ),
        ),
      ),
    );
  }
}

/// ↗ "Sent to bKash" / ↙ "Received", the date and note, and the amount.
class _TxnRow extends StatelessWidget {
  const _TxnRow({required this.txn});
  final BennyTxn txn;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final t = txn;
    final sub = ['${t.at.day} ${_months[t.at.month - 1]}', if (t.note.isNotEmpty) t.note].join(' · ');
    final amount = '${t.received ? '+' : '−'}${_taka(t.amount)}';
    return Semantics(
      label: '${t.title}, $sub, $amount',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            PNGlassIcon(
              size: 40,
              child: PNIcon(t.received ? PNGlyph.arrowDownLeft : PNGlyph.arrowUpRight, size: 18, color: c.textPrimary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                  Text(sub, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            Text(
              amount,
              style: PNTypography.bodySemi.copyWith(color: t.received ? flowIn : c.textPrimary),
            ),
          ],
        ),
      ),
    );
  }
}
