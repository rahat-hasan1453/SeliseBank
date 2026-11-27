import 'dart:math' as math;

import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../business/business_mode.dart' show inBusiness;
import '../business/business_ui.dart' show BusinessSeal;
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton, showGlassSheet;
import '../transactions/data/transactions.dart' show Txn;
import '../transactions/transactions_sheet.dart' show showTransactionsSheet;
import '../transfer/flow_ui.dart' show FlowHeader;
import '../upcoming/upcoming_screen.dart' show OpenDetails, UpcomingIntent;
import 'wealth_data.dart';
import '../../brand/brand_config.dart';

/// Opens an app (Home's own way in), with an optional action.
typedef WealthOpen = void Function(PNApp app, [String? action]);

/// Expenses on the bars and the Income / Expenses / Saved row.
const wealthViolet = Color(0xFF8B6CFF);
const _coral = Color(0xFFFF8A7A);

/// The hero glow on the personal page: softened, not washed out.
const wealthGlow = .7;

/// "You owe" on the Split NOW card and its bar.
const _lavender = Color(0xFFB9B4CC);
const _pink = Color(0xFFF856AA);

/// Wealth Management (Business Overview in business): the month's income
/// against its expenses. Every taka that moved is in exactly one place, and
/// the tiles add up to Income, Expenses and Saved. Rises from the bottom like every app; ✕ closes it.
class WealthScreen extends StatefulWidget {
  const WealthScreen({
    super.key,
    required this.open,
    required this.openUpcoming,
    this.openBuddy,
    this.balance = 0,
    this.empty = false,
    this.firstDeposit,
    this.now,
    this.loadDelay = const Duration(milliseconds: 450),
    this.months = false,
    this.book,
    this.startMonth,
  });

  /// Your Months opens on this month (a bar tapped on the overview), or the
  /// current one.
  final DateTime? startMonth;

  /// "Your Months": the month-by-month page, pushed from the overview's
  /// month card (‹ back, no ✕). Otherwise the overview, today only.
  final bool months;

  /// Your Months reads the overview's book.
  final WealthBook? book;

  final WealthOpen open;

  /// Upcoming Payments, on a payment's detail or "What do you want to schedule?".
  final void Function(UpcomingIntent? intent) openUpcoming;
  /// NOW Buddy, opened on questions about the named month.
  final void Function(String month)? openBuddy;

  /// The account's balance now (safe to spend).
  final double balance;

  /// Nothing has moved yet.
  final bool empty;

  /// Money came in once and nothing has gone out.
  final double? firstDeposit;
  final DateTime? now;
  final Duration loadDelay;

  @override
  State<WealthScreen> createState() => _WealthScreenState();
}

class _WealthScreenState extends State<WealthScreen> {
  WealthBook? _book;
  DateTime? _month;

  @override
  void initState() {
    super.initState();
    // Your Months opens on the overview's book at once; the overview loads.
    if (widget.book != null) {
      _book = widget.book;
      _month = widget.startMonth ?? widget.book!.thisMonth;
    } else {
      _load();
    }
  }

  /// Your Months, in from the right, on the current month. Its pick stays
  /// there: the overview always shows today's month.
  void _openMonths(WealthBook b, [DateTime? month]) => Navigator.of(context).push(
    CupertinoPageRoute<void>(
      builder: (_) => WealthScreen(
        months: true,
        book: b,
        startMonth: month,
        now: widget.now,
        balance: widget.balance,
        open: widget.open,
        openUpcoming: widget.openUpcoming,
        openBuddy: widget.openBuddy,
      ),
    ),
  );

  Future<void> _load() async {
    await Future<void>.delayed(widget.loadDelay);
    if (!mounted) return;
    setState(() {
      _book = widget.book != null && _book == null
          ? widget.book
          : WealthBook(now: widget.now, empty: widget.empty, firstDeposit: widget.firstDeposit);
      _month ??= _book!.thisMonth;
      if (!_book!.months.contains(_month)) _month = _book!.thisMonth;
    });
  }

  bool get _biz => inBusiness;

  void _pick(DateTime m) => setState(() => _month = m);

  /// Choose a Month: every month there's history for. A row picks it.
  Future<void> _chooseMonth(WealthBook b, bool hidden) async {
    final m = await showGlassSheet<DateTime>(
      context,
      builder: (_) => WealthMonthSheet(
        months: b.months,
        selected: _month!,
        line: (m) {
          final l = b.monthOf(m).ledger!;
          return 'Income ${wTaka(l.inTotal, hidden: hidden)} · Expenses ${wTaka(l.out, hidden: hidden)}';
        },
      ),
    );
    if (m != null && mounted) _pick(m);
  }

  /// The Transactions sheet, narrowed to one part of the month.
  void _sheet(String title, bool Function(Txn t) only) =>
      showTransactionsSheet(context, now: widget.now, title: title, only: only);

  /// Pay Bill's breakdown: a card per kind of bill, then every bill, which
  /// the cards filter.
  void _bills(WealthBook b, LedgerPart part, String mon, bool hidden) => showGlassSheet<void>(
    context,
    tall: true,
    builder: (_) =>
        _BillsSheet(kinds: b.billKinds(_month!), total: part.amount, month: mon, hidden: hidden, dayMonth: b.dayMonth),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final top = MediaQuery.paddingOf(context).top;
    final b = _book;
    final loaded = b != null;
    final empty = b?.empty ?? false;
    return Scaffold(
      backgroundColor: c.canvas,
      body: ValueListenableBuilder<bool>(
        valueListenable: wealthHidden,
        builder: (context, hidden, _) => Stack(
          children: [
            // Wealth (personal) only: a softer glow, so the tinted cards
            // aren't washed out. Business keeps its look.
            Positioned(
              left: 0,
              right: 0,
              top: -40,
              child: Opacity(opacity: _biz ? 1 : wealthGlow, child: PNHeroBackground(flow: !_biz)),
            ),
            // Business: the faint seal, below the eye (never behind it).
            if (_biz)
              Positioned(
                right: -38,
                top: top + 96,
                child: const IgnorePointer(child: BusinessSeal(size: 120, alpha: .22, angle: -.2)),
              ),
            SafeArea(
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FlowHeader(
                    title: widget.months ? 'Your' : (_biz ? 'Business' : 'Wealth'),
                    accent: widget.months ? ' Months' : (_biz ? ' Overview' : ' Management'),
                    // A page opened in place gets ‹, never a second close.
                    onClose: widget.months ? null : () => Navigator.of(context).maybePop(),
                    onBack: widget.months ? () => Navigator.of(context).maybePop() : null,
                    trailing: GlassCircleButton(
                      icon: hidden ? PNGlyph.eyeOff : PNGlyph.eye,
                      label: hidden ? 'Show amounts' : 'Hide amounts',
                      size: 44,
                      onTap: wealthHidden.toggle,
                    ),
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: PNMotion.base,
                      child: !loaded
                          ? const _Skeleton(key: ValueKey('loading'))
                          : RefreshIndicator(
                              key: const ValueKey('page'),
                              onRefresh: _load,
                              child: ListView(
                                padding: EdgeInsets.fromLTRB(
                                  PNSpace.edge,
                                  4,
                                  PNSpace.edge,
                                  empty || _biz ? 40 : 110,
                                ),
                                physics: const AlwaysScrollableScrollPhysics(),
                                children: empty ? _empty(context) : _page(context, b, hidden),
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            if (loaded && !empty && !_biz)
              Positioned(
                left: 16,
                right: 16,
                bottom: MediaQuery.paddingOf(context).bottom + 8,
                child: _BuddyBar(
                  month: monthLong(_month!),
                  onTap: widget.openBuddy == null ? null : () => widget.openBuddy!(monthLong(_month!)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── The page ──

  List<Widget> _page(BuildContext context, WealthBook b, bool hidden) {
    // Personal: the overview is today only; Your Months has the months.
    if (!_biz) return widget.months ? _monthsPage(context, b, hidden) : _overview(context, b, hidden);
    final m = b.monthOf(_month!);
    final bars = WealthMonthsChart(book: b, selected: m.month, hidden: hidden, onPick: _pick, figures: true);
    return [
      bars,
      AnimatedSwitcher(
        duration: PNMotion.base,
        child: Column(
          key: ValueKey(m.month),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _Label('Business activity'),
            _Grid(
              children: [
                for (final a in m.activity) _ActivityTile(a: a, hidden: hidden, onTap: () => _openTile(a, m)),
              ],
            ),
            // Business keeps its own layout: what's coming, this month only.
            if (m.current) ..._ahead(b, hidden),
          ],
        ),
      ),
    ];
  }

  /// The month's figures over its bars: the card both pages share.
  Widget _monthCard(WealthBook b, WealthMonth m, bool hidden, {VoidCallback? details}) => WealthMonthsChart(
    book: b,
    selected: m.month,
    hidden: hidden,
    // The bars pick the month in place, on both pages.
    onPick: _pick,
    figures: false,
    header: AnimatedSwitcher(
      duration: PNMotion.base,
      child: _MonthFigures(
        key: ValueKey(m.month),
        month: m,
        ledger: m.ledger!,
        hidden: hidden,
        onDetails: details,
      ),
    ),
  );

  /// The overview: today only. Health, this month's card (it opens Your
  /// Months), anything overdue, then what you hold and owe and what's ahead.
  List<Widget> _overview(BuildContext context, WealthBook b, bool hidden) {
    // The bars pick the month here too; Details, Income and Expenses open
    // Your Months on it.
    final m = b.monthOf(_month!);
    return [
      if (b.health case final h?) _HealthCard(score: h, onTap: () => showHealthSheet(context, h)),
      _monthCard(b, m, hidden, details: () => _openMonths(b, m.month)),
      for (final o in b.overdueNow)
        _OverdueStrip(
          item: o,
          amount: wTaka(o.amount, hidden: hidden),
          since: b.dayMonth(o.since),
          onTap: () => widget.open(o.app),
        ),
      ..._rightNow(b, hidden),
    ];
  }

  /// Your Months: the month chip, the tap-a-month bars, then Income and
  /// Expenses with their tiles.
  List<Widget> _monthsPage(BuildContext context, WealthBook b, bool hidden) {
    final m = b.monthOf(_month!);
    return [
      _MonthChip(month: m, onTap: () => _chooseMonth(b, hidden)),
      _monthCard(b, m, hidden),
      AnimatedSwitcher(
        duration: PNMotion.base,
        child: Column(
          key: ValueKey(m.month),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _ledger(context, m, m.ledger!, hidden),
        ),
      ),
    ];
  }

  /// Coming up and Worth a look: from today, never a past month's.
  List<Widget> _ahead(WealthBook b, bool hidden, {String? note}) => [
    if (b.comingUp.isNotEmpty) ...[
      _Heading('Coming up', note: note),
      _ComingUpCard(
        items: b.comingUp,
        hidden: hidden,
        onMore: () => widget.openUpcoming(null),
        onItem: (p) => p.id != null ? widget.openUpcoming(OpenDetails(p.id!, p.date)) : widget.open(p.app),
        dayMonth: b.dayMonth,
      ),
    ],
    if (b.hints case final hints when hints.isNotEmpty) ...[
      const _Heading('Worth a look'),
      _Hints(
        hints: hints,
        // "Schedule it" opens Upcoming Payments on "What do you want to schedule?".
        onAction: (h) => h.app == PNApp.upcoming ? widget.openUpcoming(null) : widget.open(h.app, h.open),
      ),
    ],
  ];

  /// Income and Expenses: the tiles behind the totals above.
  List<Widget> _ledger(BuildContext context, WealthMonth m, WealthLedger l, bool hidden) {
    final mon = monthLong(m.month);
    return [
      // The same tiles both ways, so a feature that goes both ways
      // (Transfer, Split NOW, Loans) looks the same in each. No total in the
      // header: it's the Income / Expenses figure above.
      for (final (title, parts, note, none) in [
        ('Income', l.income, 'Where it came from', 'Nothing came in'),
        ('Expenses', l.expenses, 'Where it went', 'Nothing spent'),
      ])
        _Section(
          title: title,
          note: parts.isEmpty ? none : note,
          split: [for (final p in parts) (p.amount, p.color)],
          children: [
            if (parts.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 10),
                child: _Tiles(
                  children: [
                    for (final p in parts)
                      _SpendTile(
                        part: p,
                        hidden: hidden,
                        onTap: title == 'Expenses' && p.label == 'Pay Bill'
                            ? () => _bills(_book!, p, mon, hidden)
                            : () => _sheet('${p.label} · $mon', p.only),
                      ),
                  ],
                ),
              ),
          ],
        ),
    ];
  }

  /// Today's balances and what's coming: what you hold and owe, Split NOW,
  /// Coming up and Worth a look.
  List<Widget> _rightNow(WealthBook b, bool hidden) {
    String t(num v) => wTaka(v, hidden: hidden);
    return [
      const _Heading('What you hold and owe'),
      WealthProducts(
        cards: [
          _Product(
            app: PNApp.savings,
            name: 'Savings',
            color: wealthGreen,
            amount: t(b.savingsTotal),
            caption: 'In your DPS and FDs',
            line: '${b.savingsRunning} running',
            onTap: () => widget.open(PNApp.savings),
          ),
          _Product(
            app: PNApp.loan,
            name: 'Loan',
            color: wealthAmber,
            amount: t(b.loanLeft),
            caption: b.loanLeft > 0 ? 'Left to repay' : 'Nothing borrowed',
            line: b.loanPartners,
            warn: b.loanOverdue > 0 ? '${t(b.loanOverdue)} overdue' : null,
            onTap: () => widget.open(PNApp.loan),
          ),
          if (b.hasAdvance)
            _Product(
              app: PNApp.nowadvance,
              name: 'NOW Advance',
              color: _coral,
              amount: t(b.advanceLeft),
              caption: 'Left to repay',
              line: 'Against your FD',
              warn: b.advanceOverdue > 0 ? '${t(b.advanceOverdue)} overdue' : null,
              onTap: () => widget.open(PNApp.nowadvance),
            ),
        ],
      ),
      const SizedBox(height: 14),
      _SplitCard(
        owedToYou: b.owedToYou,
        people: b.peopleOweYou,
        youOwe: b.youOwe,
        hidden: hidden,
        onTap: () => widget.open(PNApp.circle),
      ),
      ..._ahead(b, hidden, note: 'The next 30 days'),
    ];
  }

  void _openTile(WealthActivity a, WealthMonth m) {
    if (a.only == null) return widget.open(PNApp.savings);
    _sheet('${a.sheetTitle} · ${monthLong(m.month)}', a.only!);
  }

  // ── Before any money moves ──

  List<Widget> _empty(BuildContext context) {
    final c = context.pn.colors;
    return [
      const SizedBox(height: 8),
      PNCard(
        radius: 26,
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        child: Column(
          children: [
            WealthRing(
              value: 0,
              size: 140,
              semanticLabel: 'Nothing spent yet',
              child: Text('৳0', style: _st(PNTypography.amountL, c.textPrimary)),
            ),
            const SizedBox(height: 16),
            Text('Your money, explained', style: _st(PNTypography.titleL, c.textPrimary)),
            const SizedBox(height: 4),
            Text(
              'Once money comes in and goes out, you’ll see where it went, how you’re doing and what’s coming up.',
              textAlign: TextAlign.center,
              style: _st(PNTypography.caption1, c.textSecondary),
            ),
            const SizedBox(height: 16),
            PNButton(
              label: 'Add Money',
              icon: PNGlyph.plus,
              size: PNButtonSize.lg,
              expand: true,
              onPressed: () => widget.open(PNApp.addmoney),
            ),
          ],
        ),
      ),
      const _Heading('What you’ll see here'),
      // Information only: full brightness, no chevrons, no taps.
      const PNCard(
        radius: 26,
        padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
        child: Column(
          children: [
            WealthRow(
              app: PNApp.transactions,
              title: 'Where your money went',
              sub: 'Bills, transfers, Top Up and more',
            ),
            WealthDivider(),
            WealthRow(
              app: PNApp.savings,
              title: 'How your month is going',
              sub: 'Spent, saved and anything overdue',
            ),
            WealthDivider(),
            WealthRow(
              app: PNApp.upcoming,
              title: 'Coming up',
              sub: 'Payments due in the next 30 days',
            ),
          ],
        ),
      ),
    ];
  }
}

/// The business widget's empty donut: one grey ring.
final emptySlices = <PNDonutSlice>[
  (value: 1, color: Colors.white.withValues(alpha: .14), deep: Colors.white.withValues(alpha: .05)),
];

List<PNDonutSlice> donutSlices(List<WealthSlice> s) => s.isEmpty
    ? emptySlices
    : [for (final x in s) (value: x.amount, color: x.color, deep: Color.lerp(x.color, Colors.black, .35)!)];

TextStyle _st(TextStyle s, Color c) => s.copyWith(color: c);

String _plural(int n, String one, [String? many]) => '$n ${n == 1 ? one : many ?? '${one}s'}';

// ── Pieces ──

/// Business: a small capitals label.
class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
    child: Text(
      text.toUpperCase(),
      style: PNTypography.caption1Semi.copyWith(color: context.pn.colors.textSecondary, letterSpacing: 1.1),
    ),
  );
}

/// A section title on the background, as big as the card titles.
class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.note});
  final String text;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: _st(PNTypography.titleL, c.textPrimary)),
          if (note != null) ...[
            const SizedBox(height: 2),
            Text(note!, style: _st(PNTypography.caption1, c.textSecondary)),
          ],
        ],
      ),
    );
  }
}


/// "✓ All bills paid on time" or "! Nothing put into savings".
class WealthReason extends StatelessWidget {
  const WealthReason(this.reason, {super.key, this.style});
  final MonthReason reason;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        children: [
          PNIcon(
            reason.ok ? PNGlyph.check : PNGlyph.info,
            size: 14,
            color: reason.ok ? wealthGreen : wealthAmber,
            stroke: 2.6,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              reason.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _st(style ?? PNTypography.caption1Semi, c.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// A modern progress ring: a faint full track, a round-capped arc with a
/// sweep gradient and a soft glow, and a white cap where it ends. Green,
/// amber from 90%. It moves to a new value over 400ms.
class WealthRing extends StatelessWidget {
  const WealthRing({
    super.key,
    required this.value,
    required this.size,
    this.warm = false,
    this.stroke = 12,
    this.semanticLabel,
    this.child,
  });

  /// 0–1 (more is drawn full).
  final double value;
  final double size;
  final bool warm;
  final double stroke;
  final String? semanticLabel;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    child: SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
        duration: const Duration(milliseconds: 400),
        curve: PNMotion.press,
        builder: (context, v, child) => CustomPaint(
          painter: _RingPainter(value: v, warm: warm, stroke: stroke),
          child: child,
        ),
        child: Center(child: child),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.value, required this.warm, required this.stroke});
  final double value;
  final bool warm;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2 - stroke / 2 - 2;
    final rect = Rect.fromCircle(center: center, radius: r);
    Paint line(double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, r, line(stroke)..color = Colors.white.withValues(alpha: .1));
    if (value <= 0) return;
    final light = warm ? const Color(0xFFFFD27A) : const Color(0xFFC8FF9E);
    final deep = warm ? wealthAmber : wealthGreen;
    const start = -math.pi / 2;
    final sweep = 2 * math.pi * math.max(value, .02);
    // The glow under the arc, then the arc.
    canvas.drawArc(
      rect,
      start,
      sweep,
      false,
      line(stroke + 6)
        ..color = deep.withValues(alpha: .35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawArc(
      rect,
      start,
      sweep,
      false,
      line(stroke)
        ..shader = SweepGradient(
          colors: [deep, light, deep],
          stops: const [0, .5, 1],
          transform: const GradientRotation(start),
        ).createShader(rect),
    );
    final end = start + sweep;
    canvas.drawCircle(
      center + Offset(math.cos(end), math.sin(end)) * r,
      stroke / 2 - 2,
      Paint()..color = Colors.white.withValues(alpha: .9),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.warm != warm || old.stroke != stroke;
}


/// A coloured dot and its name.
class _Key extends StatelessWidget {
  const _Key(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _Dot(color, size: 8),
      const SizedBox(width: 6),
      Text(text, style: _st(PNTypography.caption1, context.pn.colors.textSecondary)),
    ],
  );
}

class _Dot extends StatelessWidget {
  const _Dot(this.color, {this.size = 6});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// Each month's Income, Expenses and Saved as bars (business: Collected and
/// Paid out). Tap a month to see it (in step with the switcher above). Up to four
/// months share the width; more scroll, newest on the right.
class WealthMonthsChart extends StatelessWidget {
  const WealthMonthsChart({
    super.key,
    required this.book,
    required this.selected,
    required this.hidden,
    required this.onPick,
    required this.figures,
    this.header,
    this.tapHint = true,
  });

  /// "BY MONTH · TAP ONE TO SEE IT" where the bars pick; just "BY MONTH"
  /// where the whole card opens Your Months.
  final bool tapHint;
  final WealthBook book;
  final DateTime selected;
  final bool hidden;
  final ValueChanged<DateTime> onPick;

  /// Business: the picked month's Collected and Paid out above the bars.
  final bool figures;

  /// Personal: the picked month's figures, above a rule and the bars.
  final Widget? header;

  static const _slot = 92.0, _gap = 8.0, _tallest = 140.0;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final biz = book.business;
    final rows = [
      for (final mo in book.months)
        if (book.monthOf(mo) case final w)
          (m: mo, inn: w.ledger?.inTotal ?? w.cameIn, out: w.spent, saved: w.saved),
    ];
    final sel = rows.firstWhere((r) => r.m == selected, orElse: () => rows.last);
    final top = rows.fold<double>(1, (s, r) => math.max(s, math.max(r.inn, math.max(r.out, r.saved))));
    final saveC = c.textPrimary;
    Widget bar(double v, Color col, bool on) => AnimatedContainer(
      duration: PNMotion.base,
      width: 16,
      height: math.max(3, _tallest * v / top),
      decoration: BoxDecoration(
        color: on ? col : col.withValues(alpha: .32),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(5), bottom: Radius.circular(2)),
      ),
    );
    Widget figure(String k, double v, Color col) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Key(k, col),
          const SizedBox(height: 2),
          Text(wTaka(v, hidden: hidden), style: _st(PNTypography.bodySemi, c.textPrimary)),
        ],
      ),
    );
    return PNCard(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (figures) ...[
            Text(
              '${monthLong(sel.m)} ${sel.m.year}${sel.m == book.thisMonth ? ' · so far' : ''}',
              style: _st(PNTypography.titleL, c.textPrimary),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                figure(biz ? 'Collected' : 'Income', sel.inn, wealthGreen),
                figure(biz ? 'Paid out' : 'Expenses', sel.out, wealthViolet),
              ],
            ),
          ],
          ?header,
          if (header != null && rows.length > 1) ...[
            const SizedBox(height: 14),
            Container(height: 1, color: c.textPrimary.withValues(alpha: .12)),
            const SizedBox(height: 12),
            Text(
              tapHint ? 'BY MONTH · TAP ONE TO SEE IT' : 'BY MONTH',
              style: PNTypography.caption2Medium.copyWith(color: c.textSecondary, letterSpacing: 1.1),
            ),
          ],
          if (rows.length > 1) ...[
            if (figures) const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, box) {
                final fits = rows.length <= 4;
                final slot = fits ? (box.maxWidth - _gap * (rows.length - 1)) / rows.length : _slot;
                final strip = Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (i, r) in rows.indexed) ...[
                      if (i > 0) const SizedBox(width: _gap),
                      Semantics(
                        button: true,
                        selected: r.m == sel.m,
                        label: monthLong(r.m),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onPick(r.m),
                          child: AnimatedContainer(
                            duration: PNMotion.base,
                            width: slot,
                            padding: const EdgeInsets.fromLTRB(0, 12, 0, 10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              color: Colors.white.withValues(alpha: r.m == sel.m ? .1 : 0),
                              border: Border.all(color: Colors.white.withValues(alpha: r.m == sel.m ? .22 : 0)),
                            ),
                            child: Column(
                              children: [
                                SizedBox(
                                  height: _tallest + 8,
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      bar(r.inn, wealthGreen, r.m == sel.m),
                                      const SizedBox(width: 4),
                                      bar(r.out, wealthViolet, r.m == sel.m),
                                      if (!biz) ...[const SizedBox(width: 4), bar(r.saved, saveC, r.m == sel.m)],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  monthShort(r.m),
                                  style: _st(
                                    r.m == sel.m ? PNTypography.caption1Semi : PNTypography.caption1,
                                    r.m == sel.m ? c.textPrimary : c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
                return fits
                    ? strip
                    : SingleChildScrollView(scrollDirection: Axis.horizontal, reverse: true, child: strip);
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// A card with a title, a note, a thin bar of how it splits, then its tiles.
class _Section extends StatelessWidget {
  const _Section({required this.title, this.note, required this.split, required this.children});
  final String title;
  final String? note;
  final List<(double, Color)> split;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final parts = split.where((x) => x.$1 > 0).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: PNCard(
        radius: 26,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: _st(PNTypography.titleL, c.textPrimary)),
            if (note != null) ...[
              const SizedBox(height: 3),
              Text(note!, style: _st(PNTypography.caption1, c.textSecondary)),
            ],
            if (parts.isNotEmpty) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: Row(
                  children: [
                    for (final (i, (v, col)) in parts.indexed) ...[
                      if (i > 0) const SizedBox(width: 2),
                      Expanded(flex: math.max(1, (v * 100).round()), child: Container(height: 8, color: col)),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 6),
            for (final (i, w) in children.indexed) ...[if (i > 0) const WealthDivider(), w],
            if (children.isEmpty) const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }
}

/// A module glyph on a tile tinted with its colour.
class TintTile extends StatelessWidget {
  const TintTile(this.app, this.color, {super.key, this.size = 40});
  final PNApp app;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * .32),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [color.withValues(alpha: .55), color.withValues(alpha: .22)],
      ),
      border: Border.all(color: color.withValues(alpha: .6)),
    ),
    child: PNAppGlyph(app, size: size * .6),
  );
}

/// Tiles three to a row.
class _Tiles extends StatelessWidget {
  const _Tiles({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < children.length; i += 3) ...[
        if (i > 0) const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var k = i; k < i + 3; k++) ...[
                if (k > i) const SizedBox(width: 10),
                Expanded(child: k < children.length ? children[k] : const SizedBox()),
              ],
            ],
          ),
        ),
      ],
    ],
  );
}

/// An Income or Expenses tile: glyph, amount, name, "N payments", tinted with its colour.
class _SpendTile extends StatelessWidget {
  const _SpendTile({required this.part, required this.hidden, required this.onTap});
  final LedgerPart part;
  final bool hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final col = part.color;
    return PNPressable(
      onTap: onTap,
      semanticLabel: part.label,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [col.withValues(alpha: .28), col.withValues(alpha: .08)],
          ),
          border: Border.all(color: col.withValues(alpha: .4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PNAppGlyph(part.app, size: 26),
            const SizedBox(height: 14),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(wTaka(part.amount, hidden: hidden), style: _st(PNTypography.title, c.textPrimary)),
            ),
            Text(
              part.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _st(PNTypography.caption1Semi, c.textPrimary),
            ),
            Text(_plural(part.count, 'payment'), style: _st(PNTypography.caption2, c.textSecondary)),
          ],
        ),
      ),
    );
  }
}

/// A savings or loan product: where it stands today (never what moved this
/// month: that's in Income and Expenses). The whole card opens its app.
class _Product extends StatelessWidget {
  const _Product({
    required this.app,
    required this.name,
    required this.color,
    required this.amount,
    required this.caption,
    required this.line,
    required this.onTap,
    this.warn,
  });
  final PNApp app;
  final String name, amount, caption, line;
  final Color color;
  final String? warn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final big = PNTypography.titleL.copyWith(fontSize: 20);
    return PNPressable(
      onTap: onTap,
      semanticLabel: name,
      child: Container(
        height: 144,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [color.withValues(alpha: .5), color.withValues(alpha: .14)],
          ),
          border: Border.all(color: color.withValues(alpha: .55)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                PNAppGlyph(app, size: 20),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _st(PNTypography.caption1Semi, c.textPrimary),
                  ),
                ),
              ],
            ),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(amount, style: _st(big, c.textPrimary)),
            ),
            Text(caption, style: _st(PNTypography.caption2, c.textPrimary.withValues(alpha: .7))),
            const SizedBox(height: 8),
            Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _st(PNTypography.caption1Semi, c.textPrimary),
            ),
            if (warn != null)
              Row(
                children: [
                  const _Dot(wealthAmber),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      warn!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _st(PNTypography.caption1, c.textPrimary),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// No scrolling: with an odd number the first is full width; the rest sit
/// side by side.
class WealthProducts extends StatelessWidget {
  const WealthProducts({super.key, required this.cards});
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    final first = cards.length.isOdd ? cards.first : null;
    final rest = first == null ? cards : cards.sublist(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?first,
        for (var i = 0; i < rest.length; i += 2) ...[
          if (i > 0 || first != null) const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: rest[i]),
              const SizedBox(width: 12),
              Expanded(child: i + 1 < rest.length ? rest[i + 1] : const SizedBox()),
            ],
          ),
        ],
      ],
    );
  }
}

/// Split NOW in two halves: what friends owe you and what you owe. The dot
/// by each label is the bar's key.
class _SplitCard extends StatelessWidget {
  const _SplitCard({
    required this.owedToYou,
    required this.people,
    required this.youOwe,
    required this.hidden,
    required this.onTap,
  });
  final double owedToYou, youOwe;
  final int people;
  final bool hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final big = _st(PNTypography.titleL.copyWith(fontSize: 20), c.textPrimary);
    const owed = WealthBook.splitBlue;
    Widget half(String k, double v, String line, Color dot) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Dot(dot, size: 8),
              const SizedBox(width: 6),
              Text(k, style: _st(PNTypography.caption1, c.textSecondary)),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(wTaka(v, hidden: hidden), style: big),
          ),
          Text(line, maxLines: 1, overflow: TextOverflow.ellipsis, style: _st(PNTypography.caption2, c.textSecondary)),
        ],
      ),
    );
    return PNCard(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // The same name style as the Savings, Loan and NOW Advance cards.
              PNAppGlyph(PNApp.circle, size: 20),
              const SizedBox(width: 7),
              Expanded(child: Text('Split NOW', style: _st(PNTypography.caption1Semi, c.textPrimary))),
              const WealthChevron(),
            ],
          ),
          const SizedBox(height: 14),
          IntrinsicHeight(
            child: Row(
              children: [
                half('Friends owe you', owedToYou, _plural(people, 'person', 'people'), owed),
                Container(
                  width: 1,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  color: c.textPrimary.withValues(alpha: .12),
                ),
                half('You owe', youOwe, 'Settle in Split NOW', _lavender),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: Row(
              children: [
                Expanded(flex: math.max(1, owedToYou.round()), child: Container(height: 8, color: owed)),
                const SizedBox(width: 2),
                Expanded(flex: math.max(1, youOwe.round()), child: Container(height: 8, color: _lavender)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < children.length; i += 2) ...[
        if (i > 0) const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[i]),
              const SizedBox(width: 12),
              Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox()),
            ],
          ),
        ),
      ],
    ],
  );
}

/// One module's month: no score, just what moved and a status line.
class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.a, required this.hidden, required this.onTap});
  final WealthActivity a;
  final bool hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNCard(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ModuleTile(a.app, size: 30, dot: a.color),
              const SizedBox(width: 10),
              Expanded(child: Text(a.name, style: _st(PNTypography.caption1Semi, c.textPrimary))),
              const WealthChevron(),
            ],
          ),
          const SizedBox(height: 22),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(wTaka(a.amount, hidden: hidden), style: _st(PNTypography.titleL, c.textPrimary)),
          ),
          Text(
            a.what,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _st(PNTypography.caption2, c.textSecondary),
          ),
          const SizedBox(height: 8),
          WealthBar(a.bar, color: a.color, height: 4),
          const SizedBox(height: 6),
          Text(
            hidden && a.status.contains('৳') ? a.status.replaceAll(RegExp(r'৳[\d,]+'), '৳••••') : a.status,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _st(PNTypography.caption2Medium, c.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _ComingUpCard extends StatelessWidget {
  const _ComingUpCard({
    required this.items,
    required this.hidden,
    required this.onMore,
    required this.onItem,
    required this.dayMonth,
  });
  final List<ComingUp> items;
  final bool hidden;

  /// "N more in Upcoming Payments".
  final VoidCallback onMore;
  final ValueChanged<ComingUp> onItem;
  final String Function(DateTime) dayMonth;

  /// Rows shown here; the rest are a tap away.
  static const _shown = 3;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNCard(
      radius: 26,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, p) in items.take(_shown).indexed) ...[
            if (i > 0) const WealthDivider(),
            WealthRow(
              app: p.app,
              tint: switch (p.app) {
                PNApp.pay => wealthPayBill,
                PNApp.savings => wealthGreen,
                _ => _pink,
              },
              title: p.name,
              sub: '${dayMonth(p.date)} · ${p.automatic ? 'automatic' : 'you pay by hand'}',
              amount: wTaka(p.amount, hidden: hidden),
              onTap: () => onItem(p),
            ),
          ],
          // The rest are in Upcoming Payments.
          if (items.length > _shown) ...[
            const WealthDivider(),
            PNPressable(
              onTap: onMore,
              semanticLabel: 'See all in Upcoming Payments',
              child: Padding(
                padding: const EdgeInsets.fromLTRB(48, 14, 0, 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${items.length - _shown} more in Upcoming Payments',
                        style: _st(PNTypography.caption1Semi, c.textPrimary),
                      ),
                    ),
                    const WealthChevron(),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Worth a Look: one hint at a time with the next peeking in; dots say how many.
class _Hints extends StatefulWidget {
  const _Hints({required this.hints, required this.onAction});
  final List<WealthHint> hints;
  final ValueChanged<WealthHint> onAction;

  @override
  State<_Hints> createState() => _HintsState();
}

class _HintsState extends State<_Hints> {
  int _i = 0;
  final _pages = PageController(viewportFraction: .9);

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final n = widget.hints.length;
    return Column(
      children: [
        SizedBox(
          height: 132,
          child: PageView.builder(
            controller: _pages,
            padEnds: false,
            itemCount: n,
            onPageChanged: (i) => setState(() => _i = i),
            itemBuilder: (context, i) {
              final h = widget.hints[i];
              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: PNCard(
                  radius: 26,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ModuleTile(h.app, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              h.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _st(PNTypography.bodySemi, c.textPrimary),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              h.body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: _st(PNTypography.caption1, c.textSecondary),
                            ),
                            const Spacer(),
                            PNButton(label: h.action, size: PNButtonSize.sm, onPressed: () => widget.onAction(h)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (n > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var k = 0; k < n; k++)
                AnimatedContainer(
                  duration: PNMotion.base,
                  width: k == _i ? 18 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(3),
                    color: c.textPrimary.withValues(alpha: k == _i ? .9 : .3),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Docked like the search fields: ask NOW Buddy about the picked month.
/// It opens NOW Buddy on money questions, not its general welcome.
class _BuddyBar extends StatelessWidget {
  const _BuddyBar({required this.month, this.onTap});
  final String month;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      semanticLabel: 'Ask Assistant about $month',
      child: PNNativeGlass(
        radius: 28,
        interactive: true,
        child: SizedBox(
          height: 54,
          child: Row(
            children: [
              const SizedBox(width: 16),
              PNIcon(PNGlyph.sparkles, size: 20, color: c.accentWord),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Ask Assistant about $month', style: _st(PNTypography.body, c.textSecondary)),
              ),
              PNIcon(PNGlyph.arrowUp, size: 18, color: c.textSecondary),
              const SizedBox(width: 18),
            ],
          ),
        ),
      ),
    );
  }
}

/// Card-sized blocks while the page loads, like Transactions.
class _Skeleton extends StatelessWidget {
  const _Skeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final fill = context.pn.colors.textPrimary.withValues(alpha: .08);
    Widget block(double h, {double radius = 26}) => Container(
      height: h,
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(radius)),
    );
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(PNSpace.edge, 10, PNSpace.edge, 40),
      children: [
        block(140),
        const SizedBox(height: 12),
        Row(
          children: [
            for (var i = 0; i < 3; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(child: block(58, radius: 20)),
            ],
          ],
        ),
        const SizedBox(height: 12),
        block(220),
        const SizedBox(height: 14),
        block(240),
      ],
    );
  }
}

/// A row: tile, title and line, amount. With a tap it's one tap target and
/// shows a chevron; without one it's information at full brightness.
class WealthRow extends StatelessWidget {
  const WealthRow({
    super.key,
    required this.app,
    required this.title,
    required this.sub,
    this.amount,
    this.tint,
    this.onTap,
  });
  final PNApp app;
  final String title, sub;
  final String? amount;

  /// A tile tinted with this colour (otherwise the glass one).
  final Color? tint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          if (tint != null) TintTile(app, tint!, size: 36) else ModuleTile(app),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _st(PNTypography.bodySemi, c.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _st(PNTypography.caption1, c.textSecondary),
                ),
              ],
            ),
          ),
          if (amount != null) ...[
            const SizedBox(width: 8),
            Text(amount!, style: _st(PNTypography.bodySemi, c.textPrimary)),
          ],
          if (onTap != null) ...[const SizedBox(width: 8), const WealthChevron()],
        ],
      ),
    );
    if (onTap == null) return Semantics(label: title, child: row);
    return PNPressable(onTap: onTap, semanticLabel: title, child: row);
  }
}

// ── Shared with the widget ──

/// A module's glyph on a glass tile, with its colour dot.
class ModuleTile extends StatelessWidget {
  const ModuleTile(this.app, {super.key, this.size = 36, this.dot});
  final PNApp app;
  final double size;
  final Color? dot;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size * .3),
            color: c.textPrimary.withValues(alpha: .12),
            border: Border.all(color: c.textPrimary.withValues(alpha: .18)),
          ),
          child: PNAppGlyph(app, size: size * .62),
        ),
        if (dot != null)
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: dot,
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF2A1F45), width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

class WealthBar extends StatelessWidget {
  const WealthBar(this.value, {super.key, required this.color, this.height = 6});
  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: Stack(
      children: [
        Container(height: height, color: context.pn.colors.textPrimary.withValues(alpha: .12)),
        FractionallySizedBox(
          widthFactor: value.isNaN ? 0 : value.clamp(0, 1),
          child: Container(height: height, color: color),
        ),
      ],
    ),
  );
}

class WealthChevron extends StatelessWidget {
  const WealthChevron({super.key});

  @override
  Widget build(BuildContext context) =>
      PNIcon(PNGlyph.chevronRight, size: 16, color: context.pn.colors.textSecondary);
}

class WealthDivider extends StatelessWidget {
  const WealthDivider({super.key});

  @override
  Widget build(BuildContext context) =>
      Container(height: 1, margin: const EdgeInsets.only(left: 48), color: context.pn.colors.divider);
}

/// Pay Bill · November: a card per kind of bill (all of them, ৳0 when
/// nothing was paid), then every bill. Tapping a card filters the list;
/// tapping it again, or All, shows everything.
class _BillsSheet extends StatefulWidget {
  const _BillsSheet({
    required this.kinds,
    required this.total,
    required this.month,
    required this.hidden,
    required this.dayMonth,
  });
  final List<BillKind> kinds;
  final double total;
  final String month;
  final bool hidden;
  final String Function(DateTime d) dayMonth;

  @override
  State<_BillsSheet> createState() => _BillsSheetState();
}

class _BillsSheetState extends State<_BillsSheet> {
  String? _kind;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    String t(num v) => wTaka(v, hidden: widget.hidden);
    final shown = [
      for (final k in widget.kinds)
        if (_kind == null || k.kind == _kind)
          for (final b in k.txns) (bill: b, kind: k),
    ]..sort((a, b) => b.bill.at.compareTo(a.bill.at));
    final paid = widget.kinds.where((k) => k.txns.isNotEmpty).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Expanded(child: Text('Pay Bill · ${widget.month}', style: _st(PNTypography.titleL, c.textPrimary))),
              Text(t(widget.total), style: _st(PNTypography.titleL, c.textPrimary)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 2, 8, 12),
          child: Text(
            '${_plural(shown.length, 'bill')}${_kind == null ? ' in $paid ${paid == 1 ? 'kind' : 'kinds'}' : ''}'
            ' · tap a kind to see only those',
            style: _st(PNTypography.caption1, c.textSecondary),
          ),
        ),
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              // The summary: a card per kind, four to a row.
              for (var i = 0; i < widget.kinds.length; i += 4) ...[
                if (i > 0) const SizedBox(height: 8),
                Row(
                  children: [
                    for (var k = i; k < i + 4; k++) ...[
                      if (k > i) const SizedBox(width: 8),
                      Expanded(
                        child: k < widget.kinds.length
                            ? _KindCard(
                                kind: widget.kinds[k],
                                amount: t(widget.kinds[k].amount),
                                on: _kind == widget.kinds[k].kind,
                                dim: _kind != null && _kind != widget.kinds[k].kind,
                                onTap: widget.kinds[k].txns.isEmpty
                                    ? null
                                    : () => setState(
                                        () => _kind = _kind == widget.kinds[k].kind ? null : widget.kinds[k].kind,
                                      ),
                              )
                            : const SizedBox(),
                      ),
                    ],
                  ],
                ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 20, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        (_kind ?? 'All bills').toUpperCase(),
                        style: PNTypography.caption1Semi.copyWith(color: c.textSecondary, letterSpacing: 1.1),
                      ),
                    ),
                    if (_kind != null)
                      PNPressable(
                        onTap: () => setState(() => _kind = null),
                        semanticLabel: 'Show all bills',
                        child: Text('Show all', style: _st(PNTypography.caption1Semi, c.textPrimary)),
                      ),
                  ],
                ),
              ),
              AnimatedSize(
                duration: PNMotion.base,
                alignment: Alignment.topCenter,
                child: PNCard(
                  radius: 26,
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
                  child: Column(
                    children: [
                      for (final (i, r) in shown.indexed) ...[
                        if (i > 0) const WealthDivider(),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              TintTile(PNApp.pay, r.kind.color, size: 36),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r.bill.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: _st(PNTypography.bodySemi, c.textPrimary),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${r.kind.kind} · ${widget.dayMonth(r.bill.at)}',
                                      style: _st(PNTypography.caption1, c.textSecondary),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(t(r.bill.amount), style: _st(PNTypography.bodySemi, c.textPrimary)),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ],
    );
  }
}

/// A kind of bill in the summary: its mark, name and amount. Selected, it
/// takes its colour's rim; a kind with no bills can't be picked.
class _KindCard extends StatelessWidget {
  const _KindCard({required this.kind, required this.amount, required this.on, required this.dim, this.onTap});
  final BillKind kind;
  final String amount;
  final bool on, dim;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final none = kind.txns.isEmpty;
    final col = kind.color;
    return PNPressable(
      onTap: onTap,
      semanticLabel: kind.kind,
      child: AnimatedOpacity(
        duration: PNMotion.base,
        opacity: none || dim ? .45 : 1,
        child: AnimatedContainer(
          duration: PNMotion.base,
          padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: none ? c.textPrimary.withValues(alpha: .06) : col.withValues(alpha: on ? .32 : .16),
            border: Border.all(
              color: none ? c.textPrimary.withValues(alpha: .1) : col.withValues(alpha: on ? .9 : .35),
              width: on ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PNIcon(kind.glyph, size: 18, color: none ? c.textSecondary : col, stroke: 2.2),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(amount, style: _st(PNTypography.caption1Semi, c.textPrimary)),
              ),
              Text(
                kind.kind,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _st(PNTypography.caption2, c.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An overdue repayment, today: what it is and how much, since when, and
/// one way to act on it.
class _OverdueStrip extends StatelessWidget {
  const _OverdueStrip({required this.item, required this.amount, required this.since, required this.onTap});
  final WealthOverdue item;
  final String amount, since;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: wealthAmber.withValues(alpha: .16),
          border: Border.all(color: wealthAmber.withValues(alpha: .55)),
        ),
        child: Row(
          children: [
            const PNIcon(PNGlyph.info, size: 20, color: wealthAmber, stroke: 2.4),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$amount overdue', style: _st(PNTypography.bodySemi, c.textPrimary)),
                  const SizedBox(height: 2),
                  Text(
                    '${item.name} · due since $since',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _st(PNTypography.caption1, c.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Opens the product, where the repayment is made.
            PNButton(label: 'Repay', size: PNButtonSize.sm, onPressed: onTap),
          ],
        ),
      ),
    );
  }
}

/// The month, named once: a chip under the title, deliberately not lined
/// up with the header's round buttons. Opens Choose a Month.
class _MonthChip extends StatelessWidget {
  const _MonthChip({required this.month, required this.onTap});
  final WealthMonth month;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final name = '${monthLong(month.month)} ${month.month.year}';
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: PNPressable(
          onTap: onTap,
          semanticLabel: 'Choose a month, $name',
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              color: c.textPrimary.withValues(alpha: .1),
              border: Border.all(color: c.textPrimary.withValues(alpha: .2)),
            ),
            child: AnimatedSize(
              duration: PNMotion.base,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(name, style: _st(PNTypography.bodySemi, c.textPrimary)),
                  if (month.current) Text('  · so far', style: _st(PNTypography.caption1, c.textSecondary)),
                  const SizedBox(width: 6),
                  PNIcon(PNGlyph.chevronDown, size: 16, color: c.textPrimary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Choose a Month: every month with history, grouped by year, newest
/// first; a check on the picked one. A row pops with its month.
class WealthMonthSheet extends StatelessWidget {
  const WealthMonthSheet({super.key, required this.months, required this.selected, required this.line});
  final List<DateTime> months;
  final DateTime selected;

  /// "Income ৳X · Expenses ৳Y".
  final String Function(DateTime m) line;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final years = <int, List<DateTime>>{};
    for (final m in months.reversed) {
      (years[m.year] ??= []).add(m);
    }
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .75),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text('Choose a Month', style: _st(PNTypography.titleL, c.textPrimary)),
          ),
          const SizedBox(height: 4),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: [
                for (final MapEntry(key: year, value: list) in years.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 16, 8, 2),
                    child: Text(
                      '$year',
                      style: PNTypography.caption1Semi.copyWith(color: c.textSecondary, letterSpacing: 1.1),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Column(
                      children: [
                        for (final m in list) ...[
                          PNPressable(
                            onTap: () => Navigator.of(context).pop(m),
                            semanticLabel: '${monthLong(m)} $year',
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(monthLong(m), style: _st(PNTypography.bodySemi, c.textPrimary)),
                                        const SizedBox(height: 2),
                                        Text(line(m), style: _st(PNTypography.caption1, c.textSecondary)),
                                      ],
                                    ),
                                  ),
                                  if (m == selected) PNIcon(PNGlyph.check, size: 20, color: c.textPrimary, stroke: 2.4),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The picked month's figures, heading the bars' card: the month named,
/// Income and Expenses big, Saved under them.
class _MonthFigures extends StatelessWidget {
  const _MonthFigures({
    super.key,
    required this.month,
    required this.ledger,
    required this.hidden,
    this.onDetails,
  });

  /// "Details ›" at the top right, and Income and Expenses, open Your
  /// Months on this month (the overview's card). Null: none of that.
  final VoidCallback? onDetails;
  final WealthMonth month;
  final WealthLedger ledger;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final big = _st(PNTypography.amountL.copyWith(fontSize: 24), c.textPrimary);
    Widget figure(String k, double v, Color col) {
      final body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Key(k, col),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(wTaka(v, hidden: hidden), style: big),
          ),
        ],
      );
      return Expanded(
        child: onDetails == null
            ? body
            : PNPressable(onTap: onDetails, scale: .97, semanticLabel: '$k: details', child: body),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${monthLong(month.month)}${month.current ? ' so far' : ' ${month.month.year}'}'.toUpperCase(),
                style: PNTypography.caption1Semi.copyWith(color: c.textSecondary, letterSpacing: 1.1),
              ),
            ),
            if (onDetails != null)
              PNPressable(
                onTap: onDetails,
                semanticLabel: 'Details',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Text('Details', style: _st(PNTypography.caption1Semi, c.textPrimary)),
                      const SizedBox(width: 2),
                      const WealthChevron(),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            figure('Income', ledger.inTotal, wealthGreen),
            const SizedBox(width: 12),
            figure('Expenses', ledger.out, wealthViolet),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _Key('Saved', c.textPrimary),
            const SizedBox(width: 6),
            Text(wTaka(ledger.saved, hidden: hidden), style: _st(PNTypography.bodySemi, c.textPrimary)),
            Text(' into DPS and FDs', style: _st(PNTypography.caption1, c.textSecondary)),
          ],
        ),
      ],
    );
  }
}


// ── Financial Health ──

/// The word for a 1–10 score.
String healthWord(int score) => switch (score) {
  >= 9 => 'Strong',
  >= 7 => 'Good',
  >= 4 => 'Fair',
  _ => 'Needs care',
};

const _healthBands = [('9–10', 'Strong'), ('7–8', 'Good'), ('4–6', 'Fair'), ('1–3', 'Needs care')];

/// The score in the ring: "7/10".
class _HealthRing extends StatelessWidget {
  const _HealthRing({required this.score, required this.size, required this.stroke});
  final int score;
  final double size;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return WealthRing(
      value: score / 10,
      size: size,
      stroke: stroke,
      warm: score < 4,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text('$score', style: _st(PNTypography.amountL, c.textPrimary)),
          Text('/10', style: _st(PNTypography.caption2Medium, c.textSecondary)),
        ],
      ),
    );
  }
}

/// The first card: the ring, "FINANCIAL HEALTH", the word, "7 out of 10".
/// Only the number and its word: nothing else comes from the back end.
class _HealthCard extends StatelessWidget {
  const _HealthCard({required this.score, required this.onTap});
  final int score;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: PNCard(
        radius: 26,
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Semantics(
          label: 'Financial Health, ${healthWord(score)}, $score out of 10',
          child: Row(
            children: [
              _HealthRing(score: score, size: 72, stroke: 8),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'FINANCIAL HEALTH',
                      style: PNTypography.caption2Medium.copyWith(color: c.textSecondary, letterSpacing: 1.1),
                    ),
                    const SizedBox(height: 2),
                    Text(healthWord(score), style: _st(PNTypography.amountL.copyWith(fontSize: 24), c.textPrimary)),
                    Text('$score out of 10', style: _st(PNTypography.caption1, c.textSecondary)),
                  ],
                ),
              ),
              const WealthChevron(),
            ],
          ),
        ),
      ),
    );
  }
}

/// What the number is: the ring, the word, one line, the four bands.
/// The same glass sheet as Wealth's others (Choose a Month, Pay Bill): title
/// on the left, the grabber, a tap outside closes it.
Future<void> showHealthSheet(BuildContext context, int score) => showGlassSheet<void>(
  context,
  // Darker than the others: the card behind has a ring and bars too, and
  // they mustn't show through.
  scrimAlpha: .62,
  shade: .55,
  builder: (context) {
    final c = context.pn.colors;
    final word = healthWord(score);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text('Financial Health', style: _st(PNTypography.titleL, c.textPrimary)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 18, 8, 8),
          child: Column(
            children: [
              _HealthRing(score: score, size: 112, stroke: 11),
              const SizedBox(height: 10),
              Text(word, style: _st(PNTypography.amountL, c.textPrimary)),
              const SizedBox(height: 6),
              Text(
                'A number from 1 to 10 for how your money is doing. '
                '${Brand.bank} works it out from how you use ${Brand.app}.',
                textAlign: TextAlign.center,
                style: _st(PNTypography.body, c.textSecondary),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  for (final (i, (range, name)) in _healthBands.indexed) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: Colors.white.withValues(alpha: name == word ? .16 : .05),
                          border: Border.all(color: Colors.white.withValues(alpha: name == word ? .7 : .1)),
                        ),
                        child: Column(
                          children: [
                            Text(range, style: _st(PNTypography.bodySemi, c.textPrimary)),
                            Text(name, style: _st(PNTypography.caption2, c.textSecondary)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  },
);
