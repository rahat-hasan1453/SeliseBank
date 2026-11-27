import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/buddy/buddy_data.dart' show BuddyTopic;
import 'package:prime_now/features/business/business_mode.dart';
import 'package:prime_now/features/card/card_state.dart' show CardController;
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/dashboard/overlays/widget_sheets.dart' show GlassCircleButton;
import 'package:prime_now/features/dashboard/data/home_controller.dart' show TileSize;
import 'package:prime_now/features/dashboard/data/home_data_state.dart' show HomeDataState;
import 'package:prime_now/features/sme/sme_data.dart' show SmeDemo;
import 'package:prime_now/features/transactions/data/transactions.dart';
import 'package:prime_now/features/upcoming/upcoming_screen.dart' show UpcomingIntent;
import 'package:prime_now/features/wealth/wealth_data.dart';
import 'package:prime_now/features/wealth/wealth_screen.dart';
import 'package:prime_now/features/wealth/wealth_widget.dart';

final _now = DateTime(2026, 11, 16, 12);

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
}

Future<void> _settle(WidgetTester t, [int n = 15]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Scrolls [f] to the middle of the page, clear of the NOW Buddy bar.
Future<void> _reveal(WidgetTester t, Finder f, {double step = 200}) async {
  await t.scrollUntilVisible(f, step, scrollable: find.byType(Scrollable).first);
  await _settle(t, 2);
  final y = t.getCenter(f).dy;
  await t.drag(find.byType(ListView).first, Offset(0, 420 - y));
  await _settle(t, 4);
}

/// From the overview, tap the month card: Your Months slides in.
Future<void> _toMonths(WidgetTester t) async {
  await t.tap(find.text('Details'));
  await _settle(t, 8);
  expect(_monthsPage, findsOneWidget);
}

/// Your Months (the page pushed from the overview).
final _monthsPage = find.byWidgetPredicate((w) => w is WealthScreen && w.months);

/// Every app the page opened, with its action.
final _opened = <(PNApp, String?)>[];
final _upcoming = <UpcomingIntent?>[];

Future<void> _pumpPage(WidgetTester t, {bool empty = false}) async {
  _phone(t);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: WealthScreen(
        now: _now,
        empty: empty,
        balance: 86000,
        loadDelay: Duration.zero,
        open: (app, [action]) => _opened.add((app, action)),
        openUpcoming: _upcoming.add,
      ),
    ),
  );
  await _settle(t, 5);
}

Future<void> _pumpWidget(WidgetTester t, TileSize size, Size box) async {
  _phone(t);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Scaffold(
        body: Center(
          child: SizedBox.fromSize(
            size: box,
            child: WealthWidget(
              size: size,
              now: _now,
              data: null,
              open: (app, [action]) => _opened.add((app, action)),
            ),
          ),
        ),
      ),
    ),
  );
  await _settle(t, 5);
}

Future<void> _pumpBox(WidgetTester t, Widget child) async {
  _phone(t);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Scaffold(
        body: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    ),
  );
  await _settle(t, 3);
}

/// A ledger with [earned] coming in and [spent] going out.
WealthLedger _ledger({
  double earned = 0,
  double back = 0,
  double spent = 0,
  double saved = 0,
  int late = 0,
}) {
  LedgerPart part(String label, double v) =>
      (label: label, app: PNApp.transfer, color: Colors.white, count: 1, amount: v, only: (_) => true);
  return WealthLedger(
    income: [
      if (earned > 0) part('Add Money', earned),
      if (back > 0) part(WealthBook.backFromSavings, back),
    ],
    expenses: [if (spent > 0) part('Transfer', spent)],
    saved: saved,
    lateBills: late,
  );
}

Txn _txn(DateTime at, double amount, {bool credit = false, String channel = 'Transfer', String id = ''}) => Txn(
  name: 'X',
  channel: channel,
  shortId: '',
  fullId: id,
  logo: TxnLogo.bank,
  amount: amount,
  credit: credit,
  at: at,
  category: TxnCategory.transfer,
  ref: '',
  remarks: '',
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    wealthHidden.value = false;
    _opened.clear();
    _upcoming.clear();
  });
  tearDown(() {
    appMode.value = AppMode.personal;
    setBusinessDemo(SmeDemo.active);
  });

  // ── The ledger: every taka once, the parts add up ──

  test('every month: each done payment is on exactly one tile, and the tiles make Income and Expenses', () {
    final b = WealthBook(now: _now);
    final done = [
      for (final t in mockTransactions(_now))
        if (t.status == TxnStatus.done && !t.at.isAfter(_now)) t,
    ];
    expect(b.months.map(monthShort), ['Sep', 'Oct', 'Nov']);
    for (final mo in b.months) {
      final l = b.monthOf(mo).ledger!;
      final mine = done.where((t) => t.at.year == mo.year && t.at.month == mo.month).toList();
      final credits = mine.where((t) => t.credit).toList();
      final debits = mine.where((t) => !t.credit).toList();
      final m = monthShort(mo);

      // Each credit is on one Income tile; each debit on one Expense tile.
      for (final t in mine) {
        expect(l.income.where((p) => p.only(t)).length, t.credit ? 1 : 0, reason: '$m ${t.name} ${t.amount}');
        expect(l.expenses.where((p) => p.only(t)).length, t.credit ? 0 : 1, reason: '$m ${t.name} ${t.amount}');
      }
      expect(l.income.fold<int>(0, (s, p) => s + p.count), credits.length, reason: m);

      // NOW Advance instalments come from its book, once, on the Loans tile.
      final loans = l.expenses.where((p) => p.label == 'Loans').firstOrNull;
      final loanDebits = debits.where((t) => t.category == TxnCategory.loan);
      final advance = (loans?.amount ?? 0) - loanDebits.fold<double>(0, (s, t) => s + t.amount).roundToDouble();
      expect(advance, greaterThanOrEqualTo(0), reason: m);
      final advanceCount = (loans?.count ?? 0) - loanDebits.length;
      expect(l.expenses.fold<int>(0, (s, p) => s + p.count), debits.length + advanceCount, reason: m);

      // Amounts: the tiles add up to Income and Expenses (whole taka).
      final rawIn = credits.fold<double>(0, (s, t) => s + t.amount);
      final rawOut = debits.fold<double>(0, (s, t) => s + t.amount) + advance;
      expect(l.inTotal, closeTo(rawIn, l.income.length * .5), reason: m);
      expect(l.out, closeTo(rawOut, l.expenses.length * .5), reason: m);
      expect(l.inTotal, l.income.fold<double>(0, (s, p) => s + p.amount), reason: m);
      expect(l.out, l.expenses.fold<double>(0, (s, p) => s + p.amount), reason: m);
      for (final v in [...l.income.map((p) => p.amount), ...l.expenses.map((p) => p.amount), l.saved]) {
        expect(v, v.roundToDouble(), reason: '$m: whole taka');
      }
    }
  });

  test('scheduled and failed payments are left out', () {
    final b = WealthBook(now: _now);
    final l = b.monthOf(b.thisMonth).ledger!;
    for (final t in mockTransactions(_now).where((t) => t.status != TxnStatus.done)) {
      expect([...l.income, ...l.expenses].any((p) => p.only(t)), isFalse, reason: t.name);
    }
  });

  test('the demo months match the design: Sep, Oct and Nov', () {
    final b = WealthBook(now: _now);
    final nov = b.monthOf(b.thisMonth).ledger!;
    expect((nov.inTotal, nov.out, nov.saved), (150400, 47040, 3083));
    expect((nov.share! * 100).round(), 31);
    expect([for (final p in nov.income) (p.label, p.amount)], [
      ('Add Money', 130000),
      ('Transfer', 400),
      ('Loans', 20000),
    ]);
    expect([for (final p in nov.expenses) (p.label, p.amount)], [
      ('Transfer', 6800),
      ('Pay Bill', 32380),
      ('Top Up', 800),
      ('Split NOW', 1000),
      ('Loans', 6060),
    ]);
    final oct = b.monthOf(DateTime(2026, 10)).ledger!;
    expect((oct.inTotal, oct.out), (125000, 46820));
    final sep = b.monthOf(DateTime(2026, 9)).ledger!;
    expect((sep.inTotal, sep.out), (118000, 26200));
  });

  test('savings: an FD maturity splits into profit and money back; only the profit counts in the ring', () {
    final at = DateTime(2026, 11, 10);
    final b = WealthBook(
      now: _now,
      principals: {'FD-1': 100000},
      txns: [
        _txn(at, 108000, credit: true, channel: WealthBook.savingsChannel, id: 'FD-1'),
        // Quarterly interest from an FD still running: all profit.
        _txn(at, 1500, credit: true, channel: WealthBook.savingsChannel, id: 'FD-2'),
        _txn(at, 20000, credit: true),
        _txn(at, 10000),
      ],
    );
    final l = b.monthOf(b.thisMonth).ledger!;
    final tiles = {for (final p in l.income) p.label: p.amount};
    expect(tiles[WealthBook.savingsProfit], 8000 + 1500);
    expect(tiles[WealthBook.backFromSavings], 100000);
    expect(l.inTotal, 129500);
    expect(l.backFromSavings, 100000);
    expect(l.ringIncome, 29500);
    expect(l.share, closeTo(l.out / 29500, 1e-9));
    // Money back from savings alone: nothing came in for the ring.
    expect(_ledger(back: 100000, spent: 10).share, isNull);
  });

  test('Pay Bill breakdown: the kinds add up to the tile', () {
    final b = WealthBook(now: _now);
    for (final mo in b.months) {
      final l = b.monthOf(mo).ledger!;
      final bills = l.expenses.where((p) => p.label == 'Pay Bill').firstOrNull;
      final kinds = b.billKinds(mo);
      expect(kinds.fold<double>(0, (s, k) => s + k.amount), bills?.amount ?? 0, reason: monthShort(mo));
      expect(kinds.fold<int>(0, (s, k) => s + k.txns.length), bills?.count ?? 0, reason: monthShort(mo));
    }
    Txn bill(String name) => Txn(
      name: name,
      channel: 'Bill Payment',
      shortId: '',
      fullId: '',
      logo: TxnLogo.bank,
      amount: 1,
      credit: false,
      at: _now,
      category: TxnCategory.bills,
      ref: '',
      remarks: '',
    );
    expect(WealthBook.billKind(bill('DESCO')), 'Electricity');
    expect(WealthBook.billKind(bill('BREB (Palli Bidyut)')), 'Electricity');
    expect(WealthBook.billKind(bill('Link3 Internet')), 'Internet');
    expect(WealthBook.billKind(bill('Titas Gas')), 'Gas');
    expect(WealthBook.billKind(bill('Dhaka WASA')), 'Water');
    expect(WealthBook.billKind(bill('Corner Shop')), 'Other bills');
    // Every kind the app pays is in the summary, paid ones first; Other only when used.
    final nov = b.billKinds(DateTime(2026, 11));
    expect(nov.length, 8);
    expect([for (final k in nov) k.kind], [
      'Education',
      'Credit Card',
      'Electricity',
      'Insurance',
      'Internet',
      'Water',
      'Gas',
      'Phone',
    ]);
    expect(nov.firstWhere((k) => k.kind == 'Electricity').txns.length, 4); // three DESCO, one Palli Bidyut
    expect(nov.any((k) => k.kind == 'Other bills'), isFalse);
  });

  test('verdicts at 50, 90 and 100%, and nothing earned', () {
    expect(_ledger(earned: 100, spent: 50).verdict, 'A comfortable month');
    expect(_ledger(earned: 100, spent: 51).verdict, 'A steady month');
    expect(_ledger(earned: 100, spent: 90).verdict, 'A steady month');
    expect(_ledger(earned: 100, spent: 91).verdict, 'A tight month');
    expect(_ledger(earned: 100, spent: 100).verdict, 'A tight month');
    expect(_ledger(earned: 100, spent: 101).verdict, 'Spent more than came in');
    expect(_ledger(spent: 10).verdict, 'Nothing came in yet');
    expect(_ledger(spent: 10).share, isNull);
    expect(_ledger(earned: 100, spent: 89).warm, isFalse);
    expect(_ledger(earned: 100, spent: 90).warm, isTrue);
  });

  test('reasons: late bills and savings, never overdue (that has its own strip)', () {
    String texts(WealthLedger l) => l.reasons.map((r) => r.text).join(' | ');
    expect(texts(_ledger(saved: 10)), 'All bills paid on time | Put money into savings');
    expect(texts(_ledger(late: 2)), '2 bills paid late | Nothing put into savings');
    final b = WealthBook(now: _now);
    expect(texts(b.monthOf(b.thisMonth).ledger!), isNot(contains('overdue')));
    final due = b.overdueNow.single;
    expect((due.app, due.name, due.amount), (PNApp.nowadvance, 'NOW Advance', 4792));
    expect(WealthBook(now: _now, empty: true).overdueNow, isEmpty);
  });

  // ── The page ──

  testWidgets('opens from the Home icon, rising over Home', (t) async {
    _phone(t);
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const DashboardScreen()));
    await _settle(t, 2);
    final icon = find.widgetWithText(PNAppIcon, 'Wealth');
    await t.ensureVisible(icon);
    await _settle(t, 3);
    await t.tap(icon);
    await _settle(t);
    expect(find.byType(WealthScreen), findsOneWidget);
    expect(find.text('FINANCIAL HEALTH'), findsOneWidget);
    expect(find.text('NOVEMBER SO FAR'), findsOneWidget);
  });

  testWidgets('the overview is today only: Health, this month with Details, then hold and owe, Coming up', (t) async {
    await _pumpPage(t);
    for (final gone in [
      'November 2026',
      'Where it came from',
      'Where it went',
      'Right now',
    ]) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    expect(find.textContaining('change with the month you pick'), findsNothing);
    expect(find.text('FINANCIAL HEALTH'), findsOneWidget);
    expect(find.text('NOVEMBER SO FAR'), findsOneWidget);
    expect(find.text('Details'), findsOneWidget);
    expect(find.text('BY MONTH · TAP ONE TO SEE IT'), findsOneWidget);
    // Health sits above the month card; the month card has no ring.
    expect(t.getTopLeft(find.text('FINANCIAL HEALTH')).dy, lessThan(t.getTopLeft(find.text('NOVEMBER SO FAR')).dy));
    final monthCard = find.ancestor(of: find.text('NOVEMBER SO FAR'), matching: find.byType(PNCard));
    expect(find.descendant(of: monthCard, matching: find.byType(WealthRing)), findsNothing);
    expect(find.text(wTaka(150400)), findsOneWidget);
    expect(find.text(wTaka(47040)), findsOneWidget);
    expect(find.text(wTaka(3083)), findsOneWidget);
    final since = WealthBook(now: _now).overdueNow.single.since;
    expect(find.text('NOW Advance · due since ${since.day} ${monthShort(since)}'), findsOneWidget);
    await _reveal(t, find.text('What you hold and owe'));
    expect(find.text('3 running'), findsOneWidget);
    expect(find.text('Against your FD'), findsOneWidget);
    expect(find.textContaining('Added'), findsNothing);
    await _reveal(t, find.text('Coming up'));
    await _reveal(t, find.text('Settle in Split NOW'));
    expect(find.textContaining('You paid'), findsNothing);
  });

  testWidgets('a bar on the overview filters the card in place; Details opens Your Months on that month', (t) async {
    await _pumpPage(t);
    await t.tap(find.text('Oct'));
    await _settle(t, 8);
    // Same page: the card shows October.
    expect(_monthsPage, findsNothing);
    expect(find.text('OCTOBER 2026'), findsOneWidget);
    expect(find.text(wTaka(46820)), findsOneWidget);
    // Details (or Income / Expenses) opens Your Months on October, ‹ and no ✕.
    await _toMonths(t);
    expect(find.bySemanticsLabel('Back'), findsWidgets);
    expect(find.text('October 2026'), findsOneWidget);
    await t.tap(find.byWidgetPredicate((w) => w is GlassCircleButton && w.label == 'Back'));
    await _settle(t, 10);
    await t.tap(find.text('Expenses').first);
    await _settle(t, 8);
    expect(_monthsPage, findsOneWidget);
    expect(find.text('October 2026'), findsOneWidget);
  });

  testWidgets('Your Months: October changes the figures and tiles; back, the overview is still November', (t) async {
    await _pumpPage(t);
    await _toMonths(t);
    final closes = find.byWidgetPredicate((w) => w is GlassCircleButton && w.label == 'Close');
    expect(closes, findsNothing); // ‹ only: never two closes
    await _reveal(t, find.text('Oct'), step: -200);
    await t.tap(find.text('Oct'));
    await _settle(t, 8);
    expect(find.text('OCTOBER 2026'), findsOneWidget);
    expect(find.text(wTaka(46820)), findsWidgets);
    await _reveal(t, find.text('Income').last);
    expect(find.text('Where it came from'), findsOneWidget);
    await t.tap(find.byWidgetPredicate((w) => w is GlassCircleButton && w.label == 'Back'));
    await _settle(t, 10);
    expect(_monthsPage, findsNothing);
    await t.drag(find.byType(ListView).first, const Offset(0, 4000));
    await _settle(t, 6);
    expect(find.text('NOVEMBER SO FAR'), findsOneWidget);
    expect(find.text('OCTOBER 2026'), findsNothing);
  });

  testWidgets('Coming up is the next 30 days: no payday, no safe to spend', (t) async {
    await _pumpPage(t);
    await _reveal(t, find.text('Coming up'));
    expect(find.text('The next 30 days'), findsOneWidget);
    expect(find.textContaining('payday'), findsNothing);
    expect(find.textContaining('Safe to spend'), findsNothing);
    final b = WealthBook(now: _now);
    final today = DateTime(_now.year, _now.month, _now.day);
    for (final x in b.comingUp) {
      expect(x.date.difference(today).inDays, inInclusiveRange(0, WealthBook.comingUpDays), reason: x.name);
    }
  });

  testWidgets('Split NOW is royal blue on its tiles and its card', (t) async {
    final nov = WealthBook(now: _now).monthOf(DateTime(2026, 11)).ledger!;
    expect(nov.expenses.firstWhere((p) => p.label == 'Split NOW').color, WealthBook.splitBlue);
    await _pumpPage(t);
    await _reveal(t, find.text('Settle in Split NOW'));
    final card = find.ancestor(of: find.text('Settle in Split NOW'), matching: find.byType(PNCard));
    final dots = t.widgetList<Container>(find.descendant(of: card, matching: find.byType(Container)));
    bool blue(Container c) => c.color == WealthBook.splitBlue ||
        (c.decoration is BoxDecoration && (c.decoration! as BoxDecoration).color == WealthBook.splitBlue);
    expect(dots.where(blue).length, 2); // the key's dot and the bar
  });

  testWidgets('the chip opens Choose a Month: every month by year, newest first, the picked one checked', (t) async {
    await _pumpPage(t);
    await _toMonths(t);
    expect(find.bySemanticsLabel('Previous month'), findsNothing);
    await t.tap(find.text('November 2026'));
    await _settle(t, 6);
    expect(find.text('Choose a Month'), findsOneWidget);
    expect(find.text('2026'), findsOneWidget);
    final names = ['November', 'October', 'September'];
    final ys = [for (final n in names) t.getTopLeft(find.text(n)).dy];
    expect(ys, [...ys]..sort());
    expect(find.text('Income ${wTaka(125000)} · Expenses ${wTaka(46820)}'), findsOneWidget);
    final check = t.getCenter(find.byWidgetPredicate((w) => w is PNIcon && w.glyph == PNGlyph.check).last);
    expect(check.dy, closeTo(t.getCenter(find.text('November')).dy, 20));

    await t.tap(find.text('October'));
    await _settle(t, 8);
    expect(find.text('Choose a Month'), findsNothing);
    expect(find.text('October 2026'), findsOneWidget);
    expect(find.text('  · so far'), findsNothing);
    expect(find.text('OCTOBER 2026'), findsOneWidget);
    expect(find.text(wTaka(46820)), findsWidgets);
  });

  test('months has no cap: 20 months of history give 20 months', () {
    final b = WealthBook(
      now: _now,
      txns: [for (var k = 0; k < 20; k++) _txn(DateTime(2026, 11 - k, 5), 1000, credit: true)],
    );
    expect(b.months.length, 20);
    expect(b.months.first, DateTime(2025, 4));
    expect(b.months.last, DateTime(2026, 11));
  });

  testWidgets('the glow is softer on Wealth (personal) only', (t) async {
    double glow() => t
        .widget<Opacity>(find.ancestor(of: find.byType(PNHeroBackground), matching: find.byType(Opacity)).first)
        .opacity;
    await _pumpPage(t);
    expect(glow(), wealthGlow);
    expect(wealthGlow, .7);
    appMode.value = AppMode.business;
    await _pumpPage(t);
    expect(glow(), 1);
  });

  testWidgets('Pay Bill opens a tall breakdown: every kind, then every bill; a kind filters the list', (t) async {
    await _pumpPage(t);
    await _toMonths(t);
    await _reveal(t, find.text('Pay Bill'));
    await t.tap(find.text('Pay Bill'));
    await _settle(t, 8);
    expect(find.text('Pay Bill · November'), findsOneWidget);
    for (final k in ['Electricity', 'Water', 'Gas', 'Internet', 'Phone', 'Education', 'Insurance', 'Credit Card']) {
      expect(find.text(k), findsOneWidget, reason: k);
    }
    expect(find.text('ALL BILLS'), findsOneWidget);
    expect(find.text('DESCO'), findsNWidgets(3));
    expect(find.text('Dhaka WASA'), findsNWidgets(2));

    await t.tap(find.text('Water'));
    await _settle(t, 6);
    expect(find.text('WATER'), findsOneWidget);
    expect(find.text('DESCO'), findsNothing);
    expect(find.text('Dhaka WASA'), findsNWidgets(2));
    await t.tap(find.text('Show all'));
    await _settle(t, 6);
    expect(find.text('DESCO'), findsNWidgets(3));
  });

  testWidgets('the Assistant bar names the month and opens Buddy on it', (t) async {
    final asked = <String>[];
    _phone(t);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: WealthScreen(
          now: _now,
          loadDelay: Duration.zero,
          open: (_, [_]) {},
          openUpcoming: (_) {},
          openBuddy: asked.add,
        ),
      ),
    );
    await _settle(t, 5);
    await t.tap(find.text('Ask Assistant about November'));
    expect(asked, ['November']);
    final topic = BuddyTopic.money('November');
    expect(topic.questions.first, 'Where did my money go in November?');
  });

  testWidgets('any other tile opens the Transactions sheet for that tile and month', (t) async {
    await _pumpPage(t);
    await _toMonths(t);
    await _reveal(t, find.text('Top Up'));
    await t.tap(find.text('Top Up'));
    await _settle(t, 12);
    expect(find.text('Top Up · November'), findsOneWidget);
  });

  testWidgets('product cards and Split NOW open their apps', (t) async {
    await _pumpPage(t);
    await _reveal(t, find.text('NOW Advance'));
    await t.tap(find.text('Savings'));
    await t.tap(find.text('NOW Advance'));
    await _reveal(t, find.text('Split NOW').last);
    await t.tap(find.text('Split NOW').last);
    expect(_opened, [(PNApp.savings, null), (PNApp.nowadvance, null), (PNApp.circle, null)]);
  });

  testWidgets('up to four months fill the width; five or more scroll', (t) async {
    final b = WealthBook(now: _now);
    await _pumpBox(t, WealthMonthsChart(book: b, selected: b.thisMonth, hidden: false, onPick: (_) {}, figures: false));
    expect(find.byType(SingleChildScrollView), findsNothing);
    final card = t.getRect(find.byType(PNCard));
    final sep = t.getRect(find.ancestor(of: find.text('Sep'), matching: find.byType(AnimatedContainer)).first);
    final nov = t.getRect(find.ancestor(of: find.text('Nov'), matching: find.byType(AnimatedContainer)).first);
    expect(sep.left, card.left + 16);
    expect(nov.right, card.right - 16);

    final long = WealthBook(
      now: _now,
      txns: [for (var k = 0; k < 6; k++) _txn(DateTime(2026, 11 - k, 5), 1000, credit: true)],
    );
    expect(long.months.length, 6);
    await _pumpBox(
      t,
      WealthMonthsChart(book: long, selected: long.thisMonth, hidden: false, onPick: (_) {}, figures: false),
    );
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    final slot = find.ancestor(of: find.text('Nov'), matching: find.byType(AnimatedContainer)).first;
    expect(t.getSize(slot).width, 92);
  });

  testWidgets('three products: one wide and two halves; two: side by side', (t) async {
    Widget card(String k) => SizedBox(key: ValueKey(k), height: 40);
    await _pumpBox(t, WealthProducts(cards: [card('a'), card('b'), card('c')]));
    final a = t.getSize(find.byKey(const ValueKey('a'))).width;
    final b = t.getSize(find.byKey(const ValueKey('b'))).width;
    expect(a, 358);
    expect(b, (358 - 12) / 2);
    expect(t.getTopLeft(find.byKey(const ValueKey('c'))).dy, t.getTopLeft(find.byKey(const ValueKey('b'))).dy);
    await _pumpBox(t, WealthProducts(cards: [card('a'), card('b')]));
    expect(t.getSize(find.byKey(const ValueKey('a'))).width, (358 - 12) / 2);
    expect(t.getTopLeft(find.byKey(const ValueKey('a'))).dy, t.getTopLeft(find.byKey(const ValueKey('b'))).dy);
  });

  testWidgets('a new customer sees the empty ring and three plain rows, none dimmed', (t) async {
    await _pumpPage(t, empty: true);
    expect(find.text('Your money, explained'), findsOneWidget);
    expect(find.byType(WealthRing), findsOneWidget);
    expect(find.byType(PNDonut), findsNothing);
    expect(find.text('৳0'), findsOneWidget);
    await t.tap(find.text('Add Money'));
    expect(_opened, [(PNApp.addmoney, null)]);
    for (final row in ['Where your money went', 'How your month is going', 'Coming up']) {
      final f = find.text(row);
      await t.ensureVisible(f);
      expect(find.ancestor(of: f, matching: find.byType(PNPressable)), findsNothing, reason: row);
      expect(find.ancestor(of: f, matching: find.byType(Opacity)), findsNothing, reason: row);
    }
    expect(find.byType(WealthChevron), findsNothing);
    final book = WealthBook(now: _now, empty: true);
    expect(book.monthOf(book.thisMonth).isEmpty, isTrue);
  });

  testWidgets('business: Collected and Paid out on top, business activity, no Your month', (t) async {
    appMode.value = AppMode.business;
    setBusinessDemo(SmeDemo.active);
    await _pumpPage(t);
    expect(find.text('BUSINESS ACTIVITY'), findsOneWidget);
    expect(find.text('Collections'), findsOneWidget);
    expect(find.text('Collected'), findsOneWidget);
    expect(find.text('Paid out'), findsOneWidget);
    expect(find.byType(WealthRing), findsNothing);
    expect(find.text('Income'), findsNothing);
    expect(PNApp.expenditure.label, 'Business Overview');
    expect(PNApp.expenditure.shortLabel, 'Overview');
  });

  testWidgets('the eye hides every amount on the page and the widget, and is remembered', (t) async {
    await _pumpPage(t);
    expect(find.textContaining('৳••••'), findsNothing);
    await t.tap(find.bySemanticsLabel('Hide amounts'));
    await _settle(t, 4);
    expect(wealthHidden.value, isTrue);
    expect(find.text(wTaka(150400)), findsNothing);
    expect(find.textContaining('৳••••'), findsWidgets);
    expect((await SharedPreferences.getInstance()).getBool('wealth.hideAmounts'), isTrue);
    await _pumpWidget(t, TileSize.l, const Size(360, 360));
    expect(find.text('৳••••'), findsNWidgets(3)); // Income, Expenses, Saved
  });

  // ── The widget ──

  testWidgets('the widget is one tap target: it opens the page', (t) async {
    await _pumpWidget(t, TileSize.m, const Size(360, 170));
    await t.tap(find.byType(WealthWidget));
    expect(_opened, [(PNApp.expenditure, null)]);
  });

  testWidgets('widget S, M and L: the month and its figures, no ring or verdict', (t) async {
    void none() {
      expect(find.byType(WealthRing), findsNothing);
      expect(find.text('A comfortable month'), findsNothing);
      expect(find.text('31%'), findsNothing);
      expect(t.takeException(), isNull);
    }

    await _pumpWidget(t, TileSize.s, const Size(170, 170));
    expect(find.text('NOV SO FAR'), findsOneWidget);
    for (final k in [wTaka(150400), wTaka(47040), wTaka(3083)]) {
      expect(find.text(k), findsOneWidget, reason: k);
    }
    none();
    await _pumpWidget(t, TileSize.m, const Size(360, 170));
    expect(find.text('NOVEMBER SO FAR'), findsOneWidget);
    for (final k in ['Income', 'Expenses', wTaka(150400), wTaka(47040), wTaka(3083)]) {
      expect(find.text(k), findsOneWidget, reason: k);
    }
    none();
    await _pumpWidget(t, TileSize.l, const Size(360, 360));
    for (final k in ['Sep', 'Oct', 'Nov', wTaka(150400), wTaka(47040)]) {
      expect(find.text(k), findsOneWidget, reason: k);
    }
    none();
  });

  testWidgets('widget empty: the grey ring at every size', (t) async {
    final empty = HomeDataState(card: CardController(), balanceFunded: false);
    for (final (size, box) in [
      (TileSize.s, const Size(170, 170)),
      (TileSize.m, const Size(360, 170)),
      (TileSize.l, const Size(360, 360)),
    ]) {
      _phone(t);
      await t.pumpWidget(
        MaterialApp(
          theme: PNTheme.dark(),
          home: Scaffold(
            body: Center(
              child: SizedBox.fromSize(
                size: box,
                child: WealthWidget(size: size, now: _now, data: empty, open: (_, [_]) {}),
              ),
            ),
          ),
        ),
      );
      await _settle(t, 3);
      expect(find.byType(WealthRing), findsOneWidget, reason: '$size');
      expect(find.byType(PNDonut), findsNothing, reason: '$size');
      expect(t.takeException(), isNull);
    }
  });

  // ── Financial Health, Coming up, Worth a look (wealth-health) ──

  testWidgets('Financial Health sits on top in personal mode, and its sheet shows the bands', (t) async {
    await _pumpPage(t);
    for (final k in ['FINANCIAL HEALTH', 'Good', '7 out of 10']) {
      expect(find.text(k), findsOneWidget, reason: k);
    }
    expect(find.byType(WealthRing), findsWidgets);
    await t.tap(find.text('FINANCIAL HEALTH'));
    await _settle(t, 8);
    for (final k in ['9–10', '7–8', '4–6', '1–3', 'Strong', 'Fair', 'Needs care']) {
      expect(find.text(k), findsWidgets, reason: k);
    }
  });

  testWidgets('no Financial Health on the empty page or in business', (t) async {
    await _pumpPage(t, empty: true);
    expect(find.text('FINANCIAL HEALTH'), findsNothing);
    appMode.value = AppMode.business;
    setBusinessDemo(SmeDemo.active);
    await _pumpPage(t);
    expect(find.text('FINANCIAL HEALTH'), findsNothing);
    expect(find.text('Worth a look'), findsNothing);
  });

  test('healthWord at the band edges', () {
    expect([for (final n in [3, 4, 6, 7, 8, 9]) healthWord(n)], [
      'Needs care',
      'Fair',
      'Fair',
      'Good',
      'Good',
      'Strong',
    ]);
  });

  test('Coming up: a DPS instalment in the next 30 days, automatic, opening Savings', () {
    final b = WealthBook(now: _now);
    final dps = b.comingUp.where((x) => x.name.endsWith(' instalment')).toList();
    expect(dps, isNotEmpty);
    for (final x in dps) {
      expect(x.automatic, isTrue);
      expect(x.app, PNApp.savings);
    }
  });

  test('Worth a look: at most 3, never "due", "still to pay" or "free until payday"', () {
    final hints = WealthBook(now: _now).hints;
    expect(hints.length, lessThanOrEqualTo(3));
    for (final h in hints) {
      expect(h.title.toLowerCase(), isNot(contains('is due')), reason: h.title);
      expect(h.title.toLowerCase(), isNot(contains('still to pay')), reason: h.title);
      expect(h.title.toLowerCase(), isNot(contains('payday')), reason: h.title);
    }
  });


  test('demo history fills 3 calendar months, mid-month and on the 1st', () {
    for (final now in [DateTime(2026, 11, 18, 12), DateTime(2026, 12, 1, 9)]) {
      expect(WealthBook(now: now).months.length, 3, reason: '$now');
    }
  });

  test('the Pay Bill tile uses #B69CFF', () {
    final nov = WealthBook(now: _now).monthOf(DateTime(2026, 11)).ledger!;
    expect(nov.expenses.firstWhere((p) => p.label == 'Pay Bill').color, const Color(0xFFB69CFF));
  });
}
