import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../design_system/design_system.dart';
import '../advance/advance_screen.dart' show sampleAdvanceBook;
import '../bills/bill_data.dart' show BillCategory, billers;
import '../bills/paybills_status.dart' show BillerState, payBillsBook;
import '../business/business_mode.dart' show businessContacts, inBusiness;
import '../circle/circle_data.dart' show circleBook;
import '../loan/loan_data.dart' show loanBook;
import '../savings/savings_data.dart' show savingsBook;
import '../transactions/data/transactions.dart';
import '../upcoming/upcoming_data.dart' show PayKind, UpcomingPeriod, upcomingBook;

/// Wealth Management (Business Overview in business): one month of the
/// account, built from the app's own history and books. Nothing here is
/// stored; it's worked out each time from what the other modules hold.

const _grey = Color(0xFF8A8FA8);
const wealthAmber = Color(0xFFFFB547);
const wealthGreen = Color(0xFF7BE05A);

/// Pay Bill: a lighter violet, so it stands off the purple skin.
const wealthPayBill = Color(0xFFB69CFF);

const monthNamesLong = [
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
String monthShort(DateTime m) => monthNamesLong[m.month - 1].substring(0, 3);
String monthLong(DateTime m) => monthNamesLong[m.month - 1];
String _dayMonth(DateTime d) => '${d.day} ${monthShort(d)}';

/// Amounts on the page and the widget, or •••• once the eye hides them.
/// The choice is remembered.
final wealthHidden = _Hidden();

class _Hidden extends ValueNotifier<bool> {
  _Hidden() : super(false) {
    SharedPreferences.getInstance().then((p) => value = p.getBool(_key) ?? value).ignore();
  }
  static const _key = 'wealth.hideAmounts';

  void toggle() {
    value = !value;
    SharedPreferences.getInstance().then((p) => p.setBool(_key, value)).ignore();
  }
}

/// "৳32,070" (or •••• while hidden).
String wTaka(num v, {bool hidden = false}) => hidden ? '৳••••' : pnTaka(v, decimals: false);

/// "৳4.1k".
String wShort(num v, {bool hidden = false}) => hidden ? '৳••••' : pnTakaShort(v);

/// One slice of the donut: a kind of spending (personal) or paying out (business).
typedef WealthSlice = ({String label, Color color, double amount});

/// One tile of "Your NOW Activity": what moved, one plain line, a status word.
/// [only] narrows the Transactions sheet to the tile's rows; null for
/// Savings (it opens My Savings).
typedef WealthActivity = ({
  PNApp app,
  String name,
  String sheetTitle,
  double amount,
  String what,
  String status,
  double bar,
  Color color,
  bool Function(Txn t)? only,
});

/// A payment due in the next 30 days.
typedef ComingUp = ({String? id, String name, DateTime date, double amount, bool automatic, PNApp app});

/// A hint in Worth a Look: one explicit button that opens an existing place.
typedef WealthHint = ({PNApp app, String title, String body, String action, String? open});

/// One part of the month's ledger: a kind of money, how many payments and
/// the amount (whole taka). [only] narrows the Transactions sheet to it.
typedef LedgerPart = ({
  String label,
  PNApp app,
  Color color,
  int count,
  double amount,
  bool Function(Txn t) only,
});

/// A reason under the verdict: a fact, good or not.
typedef MonthReason = ({bool ok, String text});

/// The personal month as one ledger: every taka that moved is in exactly
/// one place. Income is a tile per part of the app the money came in
/// through; Expenses is a tile per part it went out through (repayments and
/// Split NOW shares included); Saved is what went into savings, which is
/// neither. Each tile is rounded to whole taka first and the totals are
/// built from the rounded tiles, so what's on screen always adds up.
class WealthLedger {
  const WealthLedger({
    required this.income,
    required this.expenses,
    required this.saved,
    required this.lateBills,
  });

  /// Income, a tile per part of the app (Other catches any new kind).
  final List<LedgerPart> income;

  /// Expenses, a tile per part of the app (Other catches any new kind).
  final List<LedgerPart> expenses;

  /// Put into DPS and FDs this month.
  final double saved;

  /// Bills paid late in the month.
  final int lateBills;

  double get inTotal => income.fold(0, (s, p) => s + p.amount);
  double get out => expenses.fold(0, (s, p) => s + p.amount);

  /// The customer's own savings coming home at maturity: income, but left
  /// out of the ring so it doesn't make the month look richer.
  double get backFromSavings =>
      income.where((p) => p.label == WealthBook.backFromSavings).fold(0, (s, p) => s + p.amount);

  /// What the ring measures expenses against.
  double get ringIncome => inTotal - backFromSavings;

  /// Expenses as a part of income (null: nothing came in).
  double? get share => ringIncome <= 0 ? null : out / ringIncome;

  String get verdict => switch (share) {
    null => 'Nothing came in yet',
    final s when s <= .5 => 'A comfortable month',
    final s when s <= .9 => 'A steady month',
    final s when s <= 1 => 'A tight month',
    _ => 'Spent more than came in',
  };

  /// Amber from 90% (and when nothing came in).
  bool get warm => share == null || share! >= .9;

  /// No amounts: they're on the page below. Overdue repayments aren't a
  /// reason: they're today's, with their own strip that names them.
  List<MonthReason> get reasons => [
    (
      ok: lateBills == 0,
      text: lateBills == 0
          ? 'All bills paid on time'
          : '$lateBills ${lateBills == 1 ? 'bill' : 'bills'} paid late',
    ),
    (ok: saved > 0, text: saved > 0 ? 'Put money into savings' : 'Nothing put into savings'),
  ];
}

/// One kind of bill inside Pay Bill (Electricity, Water…): its payments and
/// the amount. Kinds with nothing this month are there too, at ৳0.
typedef BillKind = ({String kind, PNGlyph glyph, Color color, List<Txn> txns, double amount});

/// A repayment overdue today: what it is, how much, and since when.
typedef WealthOverdue = ({PNApp app, String name, double amount, DateTime since});

/// Everything the page shows for one month.
class WealthMonth {
  WealthMonth({
    required this.month,
    required this.current,
    required this.business,
    required this.slices,
    required this.cameIn,
    required this.activity,
    required this.ledger,
  });

  /// The first day of the month.
  final DateTime month;

  /// The month is still running.
  final bool current;
  final bool business;

  /// Business: what was paid out, by kind (the widget's donut).
  final List<WealthSlice> slices;

  /// Personal: came in. Business: collected.
  final double cameIn;

  /// Business activity.
  final List<WealthActivity> activity;

  /// Personal: the month's ledger (null in business).
  final WealthLedger? ledger;

  /// Business: paid out. Personal: Expenses.
  double get spent => ledger?.out ?? slices.fold(0, (s, x) => s + x.amount);
  double get saved => ledger?.saved ?? 0;
  bool get isEmpty => spent <= 0 && cameIn <= 0 && saved <= 0;
}

/// The account's months, worked out once per load: the months there's
/// history for (the last six at most), and each one's figures.
class WealthBook {
  /// In tests, [txns] stands in for the history and [principals] for the
  /// savings book's principal of a holding (by id).
  WealthBook({
    DateTime? now,
    this.firstDeposit,
    this.empty = false,
    @visibleForTesting List<Txn>? txns,
    @visibleForTesting this.principals,
  }) : now = now ?? DateTime.now(),
       _txns = empty
           ? const []
           : firstDeposit != null
           ? [_deposit(now ?? DateTime.now(), firstDeposit)]
           : [
               for (final t in txns ?? mockTransactions(now))
                 if (t.status == TxnStatus.done && !t.at.isAfter(now ?? DateTime.now())) t,
             ];

  final DateTime now;
  final Map<String, double>? principals;

  /// Money came in once and nothing has gone out yet.
  final double? firstDeposit;

  /// Nothing has moved yet: the page's "Your money, explained".
  final bool empty;
  final List<Txn> _txns;
  bool get business => inBusiness;

  static Txn _deposit(DateTime now, double amount) => Txn(
    name: 'Add Money',
    channel: 'Add Money',
    shortId: '',
    fullId: '',
    logo: TxnLogo.prime,
    amount: amount,
    credit: true,
    at: now,
    category: TxnCategory.addMoney,
    ref: '',
    remarks: '',
  );

  DateTime get thisMonth => DateTime(now.year, now.month);

  /// Every month with history, oldest first, ending with this month.
  List<DateTime> get months {
    if (_txns.isEmpty) return [thisMonth];
    final first = _txns.map((t) => t.at).reduce((a, b) => a.isBefore(b) ? a : b);
    final out = <DateTime>[];
    // Every month there's history for: the bars scroll, and Choose a Month lists them all.
    for (var m = thisMonth; ; m = DateTime(m.year, m.month - 1)) {
      out.insert(0, m);
      if (!m.isAfter(DateTime(first.year, first.month))) break;
    }
    return out;
  }

  bool _inMonth(DateTime at, DateTime m) => at.year == m.year && at.month == m.month;

  /// Up to [day] of the month (the comparison while a month is still running).
  List<Txn> _of(DateTime m, {int? day}) => [
    for (final t in _txns)
      if (_inMonth(t.at, m) && (day == null || t.at.day <= day)) t,
  ];

  // ── Business ──

  /// A business payee's role (Supplier, Salary…), from its saved Bennys.
  static final _roles = {
    for (final c in businessContacts())
      if (c.role != null) c.name.toUpperCase(): c.role!,
  };

  List<WealthSlice> _businessSlices(List<Txn> ts) {
    final out = ts.where((t) => !t.credit).toList();
    double sum(bool Function(Txn) f) => out.where(f).fold(0, (s, t) => s + t.amount);
    bool transfer(Txn t) => t.category == TxnCategory.transfer;
    bool role(Txn t, String r) => transfer(t) && _roles[t.name.toUpperCase()] == r;
    return [
      (label: 'Suppliers', color: const Color(0xFFF856AA), amount: sum((t) => role(t, 'Supplier'))),
      (label: 'Salaries', color: const Color(0xFF8B6CFF), amount: sum((t) => role(t, 'Salary'))),
      (label: 'Bills', color: const Color(0xFF4CC9F0), amount: sum((t) => t.category == TxnCategory.bills)),
      (label: 'Loan repaid', color: wealthAmber, amount: sum((t) => t.category == TxnCategory.loan)),
      (
        label: 'Other',
        color: _grey,
        amount: sum(
          (t) =>
              !role(t, 'Supplier') &&
              !role(t, 'Salary') &&
              t.category != TxnCategory.bills &&
              t.category != TxnCategory.loan,
        ),
      ),
    ].where((s) => s.amount > 0).toList();
  }

  /// "3% more than Oct" (the month before, to the same day while this runs).
  String _change(
    double now,
    double before,
    String prev, {
    required DateTime m,
    required bool Function(Txn) f,
  }) {
    if (before <= 0) {
      // Nothing by this day last month: the last month that had any, never "Nothing in Oct".
      for (var back = 1; back <= 12; back++) {
        final e = DateTime(m.year, m.month - back);
        final v = _of(e).where(f).fold<double>(0, (s, t) => s + t.amount);
        if (v > 0) return '${wTaka(v)} in ${monthShort(e)}';
      }
      return now > 0 ? (m == thisMonth ? 'First this month' : 'First in ${monthLong(m)}') : 'Nothing yet';
    }
    // Not "100% less": say what the month before was.
    if (now <= 0) return '${wTaka(before)} in $prev';
    final p = ((now - before) / before * 100).round();
    return p == 0
        ? 'Same as $prev'
        : p > 0
        ? '$p% more than $prev'
        : '${-p}% less than $prev';
  }

  WealthMonth monthOf(DateTime m) {
    final current = m == thisMonth;
    final ts = _of(m);
    final before = _of(DateTime(m.year, m.month - 1), day: current ? now.day : null);
    return WealthMonth(
      month: m,
      current: current,
      business: business,
      slices: business ? _businessSlices(ts) : const [],
      cameIn: ts.where((t) => t.credit).fold<double>(0, (s, t) => s + t.amount),
      activity: business ? _businessActivity(ts, before, m) : const [],
      ledger: business ? null : _ledger(ts, m, current),
    );
  }

  // ── The personal ledger ──

  static const _teal = Color(0xFF4FD1C5);
  static const _slate = Color(0xFF7F9CC0);
  static const _pink = Color(0xFFF856AA);
  static const _violet = wealthPayBill;
  static const _cyan = Color(0xFF4CC9F0);

  /// Split NOW's colour everywhere: its tiles, its card and its bar.
  static const splitBlue = Color(0xFF5B7CFA);

  static const savingsProfit = 'Savings profit';
  static const backFromSavings = 'Back from savings';

  /// Income tiles, in order: the same names and colours as Expenses, so a
  /// part of the app reads the same either way. Refunds sit on the tile of
  /// the feature they came back from.
  static const _incomeKinds = <(String, PNApp, Color)>[
    ('Add Money', PNApp.addmoney, wealthGreen),
    ('Transfer', PNApp.transfer, _pink),
    ('Split NOW', PNApp.circle, splitBlue),
    ('Loans', PNApp.loan, wealthAmber),
    ('Pay Bill', PNApp.pay, _violet),
    ('Top Up', PNApp.topup, _cyan),
    (savingsProfit, PNApp.savings, _teal),
    (backFromSavings, PNApp.savings, _slate),
    _other,
  ];

  /// Expense tiles, in order. Loans holds every repayment, NOW Advance
  /// instalments included; Pay Bill opens its own breakdown ([billKinds]).
  static const _expenseKinds = <(String, PNApp, Color)>[
    ('Transfer', PNApp.transfer, _pink),
    ('Pay Bill', PNApp.pay, _violet),
    ('Top Up', PNApp.topup, _cyan),
    ('Split NOW', PNApp.circle, splitBlue),
    ('Loans', PNApp.loan, wealthAmber),
    ('Card & other', PNApp.statement, _grey),
    _other,
  ];
  static const _other = ('Other', PNApp.statement, _grey);

  static String _feature(TxnCategory k) => switch (k) {
    TxnCategory.addMoney => 'Add Money',
    TxnCategory.transfer => 'Transfer',
    TxnCategory.circle => 'Split NOW',
    TxnCategory.loan => 'Loans',
    TxnCategory.bills => 'Pay Bill',
    TxnCategory.topUp => 'Top Up',
  };

  /// A credit from savings: interest paid out, or a deposit coming home at
  /// maturity. The history has no savings kind of its own yet, so it's told
  /// by its channel; [Txn.fullId] names the holding.
  static const savingsChannel = 'Savings';
  static bool fromSavings(Txn t) => t.credit && t.channel == savingsChannel;

  /// The original amount inside a savings credit: the holding's principal
  /// once it has matured, nothing for interest paid out along the way.
  /// (Until the client says how payouts arrive, the savings book splits it.)
  double _principalIn(Txn t) {
    final h = savingsBook.byId(t.fullId);
    final p =
        principals?[t.fullId] ??
        (h != null && !t.at.isBefore(DateTime(h.maturity.year, h.maturity.month, h.maturity.day)) ? h.saved : 0.0);
    return p.clamp(0, t.amount).toDouble();
  }

  /// The tiles a done transaction sits on, with the amount on each. Always
  /// one, except a savings maturity: its profit is Savings profit and its
  /// principal is Back from savings.
  List<(String, double)> placesOf(Txn t) {
    if (!t.credit) {
      return [(t.category == TxnCategory.addMoney ? 'Card & other' : _feature(t.category), t.amount)];
    }
    if (fromSavings(t)) {
      final back = _principalIn(t);
      return [
        if (t.amount - back > 0) (savingsProfit, t.amount - back),
        if (back > 0) (backFromSavings, back),
      ];
    }
    return [(_feature(t.category), t.amount)];
  }

  WealthLedger _ledger(List<Txn> ts, DateTime m, bool current) {
    // A new account (nothing yet, or one first deposit) has no savings or
    // advance history to read.
    final books = !empty && firstDeposit == null;
    final advance = books ? _advanceRepaid(m) : (count: 0, amount: 0.0);
    List<LedgerPart> side(bool credit, List<(String, PNApp, Color)> kinds) {
      final out = <LedgerPart>[];
      for (final (label, app, color) in kinds) {
        var amount = 0.0, count = 0;
        for (final t in ts) {
          if (t.credit != credit) continue;
          for (final (place, v) in placesOf(t)) {
            if (place == label) (amount, count) = (amount + v, count + 1);
          }
        }
        // NOW Advance instalments come from its book (they have no history
        // rows), so they're counted once, with the other repayments.
        if (!credit && label == 'Loans') (amount, count) = (amount + advance.amount, count + advance.count);
        if (count == 0) continue;
        bool only(Txn t) =>
            t.credit == credit &&
            t.status == TxnStatus.done &&
            _inMonth(t.at, m) &&
            placesOf(t).any((p) => p.$1 == label);
        out.add((label: label, app: app, color: color, count: count, amount: amount.roundToDouble(), only: only));
      }
      return out;
    }

    return WealthLedger(
      income: side(true, _incomeKinds),
      expenses: side(false, _expenseKinds),
      saved: books ? _saved(m).roundToDouble() : 0,
      lateBills: _lateBills(ts),
    );
  }

  /// Inside Pay Bill only: what kind of bill, from the biller directory
  /// (null: a biller it doesn't know, which goes to Other bills).
  static BillCategory? billCategory(Txn t) {
    final n = t.name.toUpperCase();
    for (final b in billers) {
      if (n == b.name.toUpperCase() || n.contains(b.brand.toUpperCase())) return b.category;
    }
    return null;
  }

  static const otherBills = 'Other bills';
  static String billKind(Txn t) => billCategory(t)?.label ?? otherBills;

  static const _billColors = {
    BillCategory.electricity: Color(0xFFFFD25A),
    BillCategory.gas: Color(0xFFFF8A5B),
    BillCategory.water: Color(0xFF5BB8FF),
    BillCategory.internet: Color(0xFF4FD1C5),
    BillCategory.phone: Color(0xFF7BE05A),
    BillCategory.education: Color(0xFFB98BFF),
    BillCategory.insurance: Color(0xFFF856AA),
    BillCategory.creditCard: Color(0xFFFFB547),
  };

  /// The month's bills by kind: every kind the app pays, the ones paid this
  /// month first (largest first), then the rest at ৳0; Other bills only
  /// when there are some. The kinds add up to the Pay Bill tile.
  List<BillKind> billKinds(DateTime m) {
    final bills = [
      for (final t in _of(m))
        if (!t.credit && t.category == TxnCategory.bills) t,
    ];
    BillKind kind(String label, PNGlyph glyph, Color color) {
      final ts = bills.where((t) => billKind(t) == label).toList()..sort((a, b) => b.at.compareTo(a.at));
      return (
        kind: label,
        glyph: glyph,
        color: color,
        txns: ts,
        amount: ts.fold<double>(0, (s, t) => s + t.amount).roundToDouble(),
      );
    }

    final all = [
      for (final c in BillCategory.values) kind(c.label, c.glyph, _billColors[c]!),
      kind(otherBills, PNGlyph.fileText, _grey),
    ]..sort((a, b) => b.amount.compareTo(a.amount));
    return [
      for (final k in all)
        if (k.txns.isNotEmpty || k.kind != otherBills) k,
    ];
  }

  /// Put into savings in [m]: instalments paid (DPS, Flexi) and deposits opened (FD).
  double _saved(DateTime m) {
    var s = 0.0;
    for (final h in savingsBook.active) {
      if (h.isFd) {
        if (_inMonth(h.opened, m)) s += h.saved;
      } else {
        for (final p in h.historyOn(now)) {
          if (_inMonth(p.date, m)) s += p.amount;
        }
      }
    }
    return s;
  }

  /// NOW Advance instalments paid in [m] (from its book, never the history,
  /// so they're counted once).
  ({int count, double amount}) _advanceRepaid(DateTime m) {
    var paid = 0.0, count = 0;
    for (final a in [...sampleAdvanceBook.active, ...sampleAdvanceBook.repaid]) {
      for (final p in a.payments) {
        if (p.paid > 0 && _inMonth(p.due, m) && !p.due.isAfter(now)) (paid, count) = (paid + p.paid, count + 1);
      }
    }
    return (count: count, amount: paid);
  }

  // ── What you hold and owe, today ──

  double get savingsTotal => savingsBook.totalSaved;
  int get savingsRunning => savingsBook.running.length; // as Home counts them
  double get loanLeft => loanBook.owed;
  String get loanPartners => {for (final l in loanBook.active) l.partner.name}.join(', ');
  double get loanOverdue => loanBook.overdue.fold<double>(0, (s, l) => s + l.amount);
  bool get hasAdvance => sampleAdvanceBook.active.isNotEmpty;
  double get advanceLeft => sampleAdvanceBook.active.fold<double>(0, (s, a) => s + a.left);
  double get advanceOverdue => sampleAdvanceBook.active.fold<double>(0, (s, a) => s + a.overdueSum);

  /// Repayments overdue today, the oldest first: the strip under Your month.
  List<WealthOverdue> get overdueNow {
    if (empty || firstDeposit != null) return const [];
    final out = <WealthOverdue>[
      for (final l in loanBook.overdue) (app: PNApp.loan, name: 'Loan', amount: l.amount, since: l.due),
      for (final a in sampleAdvanceBook.active)
        if (a.overdue.isNotEmpty)
          (
            app: PNApp.nowadvance,
            name: 'NOW Advance',
            amount: a.overdueSum.toDouble(),
            since: a.overdue.map((p) => p.due).reduce((x, y) => x.isBefore(y) ? x : y),
          ),
    ];
    return out..sort((a, b) => a.since.compareTo(b.since));
  }

  // ── Split NOW today ──

  double get owedToYou => circleBook.comingIn.fold<double>(0, (s, p) => s + p.amount);
  double get youOwe => circleBook.goingOut.fold<double>(0, (s, p) => s + p.amount);
  int get peopleOweYou => {for (final p in circleBook.comingIn) p.other}.length;

  /// Bills that failed first and were paid later that month.
  int _lateBills(List<Txn> ts) {
    final failed = mockTransactions(now).where(
      (t) => t.failed && t.category == TxnCategory.bills && ts.any((x) => _inMonth(x.at, t.at)),
    );
    return failed.where((f) => ts.any((t) => t.name == f.name && t.category == TxnCategory.bills)).length;
  }

  List<WealthActivity> _businessActivity(List<Txn> ts, List<Txn> before, DateTime m) {
    final prev = monthShort(DateTime(m.year, m.month - 1));
    bool qr(Txn t) => t.credit && t.channel == 'Collection';
    bool out(Txn t, TxnCategory c) => !t.credit && t.category == c && _inMonth(t.at, m);
    double sum(List<Txn> l, bool Function(Txn) f) => l.where(f).fold(0, (s, t) => s + t.amount);
    final collections = ts.where(qr).toList();
    final transfers = ts.where((t) => !t.credit && t.category == TxnCategory.transfer).toList();
    final salaries = transfers.where((t) => _roles[t.name.toUpperCase()] == 'Salary').map((t) => t.name).toSet();
    final bills = ts.where((t) => !t.credit && t.category == TxnCategory.bills).toList();
    final loans = sum(ts, (t) => !t.credit && t.category == TxnCategory.loan);
    final paidOut = _businessSlices(ts).fold<double>(0, (s, x) => s + x.amount);
    final thisOne = m == thisMonth ? 'this month' : 'in ${monthLong(m)}';
    final left = loanBook.owed;
    String plural(int n, String one) => '$n ${n == 1 ? one : '${one}s'}';
    final sent = sum(transfers, (_) => true);
    bool transfer(Txn t) => !t.credit && t.category == TxnCategory.transfer;
    return [
      (
        app: PNApp.collections,
        name: 'Collections',
        sheetTitle: 'Collections',
        amount: sum(collections, (_) => true),
        what: plural(collections.length, 'QR payment'),
        status: _change(sum(collections, (_) => true), sum(before, qr), prev, m: m, f: qr),
        bar: ts.where((t) => t.credit).isEmpty
            ? 0
            : sum(collections, (_) => true) / sum(ts, (t) => t.credit),
        color: wealthGreen,
        only: (t) => qr(t) && _inMonth(t.at, m) && t.status == TxnStatus.done,
      ),
      (
        app: PNApp.transfer,
        name: 'Transfer',
        sheetTitle: 'Transfers',
        amount: sent,
        what: salaries.isEmpty ? '${plural(transfers.length, 'payment')} sent' : 'Suppliers and salaries',
        status: salaries.isEmpty
            ? _change(sent, sum(before, transfer), prev, m: m, f: transfer)
            : '${salaries.length} staff paid',
        bar: paidOut <= 0 ? 0 : sent / paidOut,
        color: const Color(0xFFF856AA),
        only: (t) => out(t, TxnCategory.transfer) && t.status == TxnStatus.done,
      ),
      (
        app: PNApp.pay,
        name: 'Pay Bill',
        sheetTitle: 'Bills',
        amount: sum(bills, (_) => true),
        what: bills.isEmpty ? 'No bills paid' : '${plural(bills.length, 'bill')} paid',
        status: bills.isEmpty ? 'Nothing due' : 'All on time',
        bar: bills.isEmpty ? 0 : 1,
        color: const Color(0xFF4CC9F0),
        only: (t) => out(t, TxnCategory.bills) && t.status == TxnStatus.done,
      ),
      (
        app: PNApp.loan,
        name: 'Loans',
        sheetTitle: 'Loans',
        amount: loans,
        what: 'Repaid $thisOne',
        status: left > 0 ? '${wTaka(left)} left to repay' : 'Nothing left to repay',
        bar: loans + left <= 0 ? 0 : loans / (loans + left),
        color: wealthAmber,
        only: (t) => out(t, TxnCategory.loan) && t.status == TxnStatus.done,
      ),
    ];
  }

  // ── Coming up (this month only) ──

  /// How far ahead Coming up looks.
  static const comingUpDays = 30;

  /// Payments due in the next 30 days: scheduled ones
  /// pay themselves; bills still due are paid by hand.
  List<ComingUp> get comingUp {
    final today = DateTime(now.year, now.month, now.day);
    final end = today.add(const Duration(days: comingUpDays + 1));
    final out = <ComingUp>[
      for (final r in upcomingBook.due(period: UpcomingPeriod.sixMonths))
        if (r.date.isBefore(end) && !r.date.isBefore(today))
          (
            id: r.payment.id,
            name: r.payment.name,
            date: r.date,
            amount: r.payment.amount.toDouble(),
            automatic: true,
            app: r.payment.kind == PayKind.bill ? PNApp.pay : PNApp.transfer,
          ),
    ];
    for (final s in payBillsBook.ordered) {
      final key = s.month;
      if (s.amount == null || key == null || s.state != BillerState.due) continue;
      final parts = key.split('-');
      final due = DateTime(int.parse(parts[0]), int.parse(parts[1]) + 1, 10);
      if (due.isBefore(end) && !due.isBefore(today)) {
        out.add((
          id: null,
          name: s.saved.biller.name,
          date: due,
          amount: s.amount!.toDouble(),
          automatic: false,
          app: PNApp.pay,
        ));
      }
    }
    // A DPS instalment is a dated payment too: it's auto-debited.
    for (final h in savingsBook.active) {
      final due = h.nextDue;
      if (h.isFd || h.isFlexi || due == null || h.monthly == null) continue;
      if (due.isBefore(end) && !due.isBefore(today)) {
        out.add((
          id: null,
          name: '${h.title} instalment',
          date: due,
          amount: h.monthly!.toDouble(),
          automatic: true,
          app: PNApp.savings,
        ));
      }
    }
    return out..sort((a, b) => a.date.compareTo(b.date));
  }

  // ── Financial Health (personal only) ──

  /// 1–10, worked out by the bank's back end. Demo: 7.
  int? get health => business ? null : 7;

  // ── Worth a look (today, personal only) ──
  //
  // Coming up is what will happen anyway. Worth a look is what won't happen
  // unless you act, and would help if you did. Three fixed rules, in this
  // order, one card each, three at most; never anything in Coming up or the
  // overdue strip.

  /// Money owed to you counts after this many days.
  static const owedAfterDays = 7;

  /// Savings maturing within this many days (or matured and waiting).
  static const maturingWithinDays = 30;


  List<WealthHint> get hints {
    if (business) return const [];
    final out = <WealthHint>[];
    final today = DateTime(now.year, now.month, now.day);
    int daysAgo(DateTime d) => today.difference(DateTime(d.year, d.month, d.day)).inDays;

    // 1. Money owed to you: whoever owes the most, if it's a week old.
    final owing = <String, ({num amount, String why, DateTime date})>{};
    for (final p in circleBook.comingIn) {
      final o = owing[p.other];
      owing[p.other] = o == null
          ? (amount: p.amount, why: p.why, date: p.date)
          : (amount: o.amount + p.amount, why: o.why, date: o.date.isBefore(p.date) ? o.date : p.date);
    }
    final people = owing.entries.where((e) => daysAgo(e.value.date) >= owedAfterDays).toList()
      ..sort((a, b) => b.value.amount.compareTo(a.value.amount));
    if (people.firstOrNull case final e?) {
      final name = circleBook.allPeople[e.key]?.firstName ?? 'Someone';
      out.add((
        app: PNApp.circle,
        title: '$name owes you ${wTaka(e.value.amount)}',
        body: 'From ${e.value.why}, ${daysAgo(e.value.date)} days ago.',
        action: 'Open Split NOW',
        open: 'Person:${e.key}',
      ));
    }

    // 2. Savings about to mature, or matured and waiting: the soonest.
    final maturing = [
      for (final h in savingsBook.active)
        if (h.maturity.difference(today).inDays <= maturingWithinDays) h,
    ]..sort((a, b) => a.maturity.compareTo(b.maturity));
    if (maturing.firstOrNull case final h?) {
      final done = !h.maturity.isAfter(today);
      final what = h.isFd ? 'Your FD' : 'Your ${h.title}';
      out.add((
        app: PNApp.savings,
        title: done ? '$what has matured' : '$what matures on ${_dayMonth(h.maturity)}',
        body:
            '${wTaka(h.saved)}${done ? ' is waiting since ${_dayMonth(h.maturity)}' : ''}. '
            'Choose what happens to it.',
        action: 'Open My Savings',
        open: null,
      ));
    }

    // 3. A bill paid by hand last month and this month, and not scheduled.
    final last = DateTime(now.year, now.month - 1);
    final scheduled = upcomingBook.schedules.map((p) => p.name.toLowerCase()).toList();
    bool isScheduled(String name) {
      final first = name.toLowerCase().split(' ').first;
      return scheduled.any((n) => n.split(' ').first == first);
    }

    Set<String> paidIn(DateTime m) => {
      for (final t in _of(m))
        if (!t.credit && t.category == TxnCategory.bills && !t.scheduledPayment) t.name,
    };
    final byHand = paidIn(thisMonth).intersection(paidIn(last)).where((n) => !isScheduled(n)).toList()..sort();
    if (byHand.firstOrNull case final n?) {
      out.add((
        app: PNApp.upcoming,
        title: 'You pay $n by hand',
        body: 'You paid it in ${monthShort(last)} and ${monthShort(thisMonth)}. Schedule it so it pays itself.',
        action: 'Schedule it',
        open: null,
      ));
    }

    return out.take(3).toList();
  }

  String dayMonth(DateTime d) => _dayMonth(d);
}
