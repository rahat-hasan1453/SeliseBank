import 'package:flutter/foundation.dart';

import '../../design_system/design_system.dart' show pnTaka;
import '../feedback/feedback_data.dart' show dayMonthShort;
import '../business/business_mode.dart' show inBusiness;

/// Loan: invoice financing for merchants. A partner (Hishabee) supplies the
/// customer's unpaid supplier invoices; the bank pays the supplier and the
/// customer repays the bank, automatically, on the due date. One invoice per
/// loan. Mocked until the partner and loan APIs.

/// ASSUMPTIONS until the bank confirms them.
abstract final class LoanConfig {
  /// The lending cost, a year.
  static const annualRate = 0.15;

  /// Days from taking the loan to its repayment.
  static const termDays = 30;

  /// A loan is due soon this many days (or fewer) before its date.
  static const dueSoonDays = 3;

  /// We remind the customer this many days before.
  static const remindDays = 3;

  /// No new loans while one is overdue.
  static const pauseWhenOverdue = true;
  static const pausedNote = 'New loans are paused while a loan is overdue';
}

/// The Prime NOW account loans repay from.
const repayAccount = '••9621';

/// Cost = amount × rate × days / 365, to the paisa: ৳1,500 → ৳18.49.
double lendingCost(num amount, {int days = LoanConfig.termDays}) =>
    (amount * LoanConfig.annualRate * days / 365 * 100).round() / 100;

/// "৳1,500" (whole) or "৳2,024.66"; no space after the sign.
String taka(num v, {bool decimals = false}) => pnTaka(v, decimals: decimals).replaceFirst(' ', '');

/// Whole taka unless there are paisa: ৳1,500 · ৳2,024.66.
String takaExact(num v) => taka(v, decimals: v != v.roundToDouble());

/// "pl-004" for "invoice-pl-004"; other numbers as they are.
String shortInvoice(String no) => no.startsWith('invoice-') ? no.substring(8) : no;

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// A lending partner. Each has its own limit; one not yet [live] shows as
/// "Soon".
class LoanPartner {
  const LoanPartner({
    required this.id,
    required this.name,
    required this.plate,
    required this.line,
    this.limit = 0,
    this.live = true,
  });

  final String id;
  final String name;

  /// Its mark on the white plate ("HB").
  final String plate;
  final String line;
  final double limit;
  final bool live;
}

const hishabee = LoanPartner(id: 'hishabee', name: 'Hishabee', plate: 'HB', line: 'Supplier invoices', limit: 75800);
const wegrow = LoanPartner(id: 'wegrow', name: 'WeGrow', plate: 'WG', line: 'Details coming soon', live: false);

/// An unpaid supplier invoice the partner sent.
class Invoice {
  const Invoice({required this.no, required this.item, required this.supplier, required this.amount});
  final String no;
  final String item;
  final String supplier;
  final double amount;
}

enum LoanStatus { active, dueSoon, overdue, repaid }

/// One loan: one invoice, paid to its supplier, repaid once.
class Loan {
  const Loan({
    required this.id,
    required this.invoice,
    required this.applied,
    this.partner = hishabee,
    this.repaidOn,
  });

  /// The Loan ID (not the invoice number).
  final String id;
  final Invoice invoice;
  final LoanPartner partner;
  final DateTime applied;
  final DateTime? repaidOn;

  double get amount => invoice.amount;
  double get cost => lendingCost(amount);
  double get repay => amount + cost;
  DateTime get due => _day(applied).add(const Duration(days: LoanConfig.termDays));
  bool get repaid => repaidOn != null;

  /// Days until it's due (negative: late).
  int daysLeft(DateTime today) => due.difference(_day(today)).inDays;

  LoanStatus status(DateTime today) {
    if (repaid) return LoanStatus.repaid;
    final d = daysLeft(today);
    if (d < 0) return LoanStatus.overdue;
    if (d <= LoanConfig.dueSoonDays) return LoanStatus.dueSoon;
    return LoanStatus.active;
  }

  /// The chip: "Active", "Due in 2 days", "Due today", "Overdue 1 day", "Repaid".
  String chip(DateTime today) {
    final d = daysLeft(today);
    return switch (status(today)) {
      LoanStatus.active => 'Active',
      LoanStatus.dueSoon => d == 0 ? 'Due today' : 'Due in $d day${d == 1 ? '' : 's'}',
      LoanStatus.overdue => 'Overdue ${-d} day${d == -1 ? '' : 's'}',
      LoanStatus.repaid => 'Repaid',
    };
  }

  /// "1 day late".
  String late(DateTime today) => '${-daysLeft(today)} day${daysLeft(today) == -1 ? '' : 's'} late';
}

/// The widget's (and the dev switch's) states.
enum LoanDemo {
  normal('Normal'),
  dueSoonShort('Due soon short'),
  overdue('Overdue'),
  nothingOwed('Nothing owed'),
  notSetUp('Not set up');

  const LoanDemo(this.label);
  final String label;
}

/// What the Small and Medium widgets show: the first that applies.
enum LoanCard { overdue, dueSoonShort, standard, notSetUp }

/// The customer's loans, their partners' invoices and the repay account's
/// balance (mock, in memory).
class LoanBook extends ChangeNotifier {
  LoanBook({this.clock, LoanDemo demo = LoanDemo.normal}) {
    load(demo);
  }

  /// Now (tests and the demo fix it to 5 Dec 2026).
  final DateTime Function()? clock;
  DateTime get now => clock?.call() ?? DateTime.now();

  final partners = const [hishabee, wegrow];
  final loans = <Loan>[];
  final invoices = <Invoice>[];

  /// The repay account's balance.
  double balance = 0;

  /// Whether the customer has looked at their limit yet.
  bool setUp = true;
  LoanDemo demo = LoanDemo.normal;

  /// Swaps in a demo state (the Profile switch).
  void load(LoanDemo d) {
    demo = d;
    final s = mockLoanState(d);
    loans
      ..clear()
      ..addAll(s.loans);
    invoices
      ..clear()
      ..addAll(mockInvoices);
    balance = s.balance;
    setUp = d != LoanDemo.notSetUp;
    notifyListeners();
  }

  /// Unpaid loans, soonest due first.
  List<Loan> get active => loans.where((l) => !l.repaid).toList()..sort((a, b) => a.due.compareTo(b.due));

  /// Repaid loans, latest first.
  List<Loan> get repaid => loans.where((l) => l.repaid).toList()..sort((a, b) => b.repaidOn!.compareTo(a.repaidOn!));

  Loan? byId(String id) => loans.where((l) => l.id == id).firstOrNull;
  Invoice? invoice(String no) => invoices.where((i) => i.no == no).firstOrNull;

  /// Borrowed and not repaid (the amounts paid to suppliers).
  double get owed => active.fold(0, (s, l) => s + l.amount);
  double used(LoanPartner p) => active.where((l) => l.partner.id == p.id).fold(0, (s, l) => s + l.amount);
  double available(LoanPartner p) => p.limit - used(p);

  /// The next repayment that hasn't passed.
  Loan? get nextDue => active.where((l) => l.daysLeft(now) >= 0).firstOrNull;

  List<Loan> get overdue => active.where((l) => l.status(now) == LoanStatus.overdue).toList();
  bool get anyOverdue => overdue.isNotEmpty;
  bool get canBorrow => !(LoanConfig.pauseWhenOverdue && anyOverdue);

  /// What the account is short of for [l], in whole taka (0: covered).
  int shortfall(Loan l) => l.repay <= balance ? 0 : (l.repay - balance).ceil();

  /// The due-soon loan the balance doesn't cover.
  Loan? get dueSoonShort =>
      active.where((l) => l.status(now) == LoanStatus.dueSoon && shortfall(l) > 0).firstOrNull;

  /// The partners the customer can borrow from now.
  List<LoanPartner> get eligible => partners.where((p) => p.live && available(p) > 0).toList();

  bool fits(Invoice i, [LoanPartner p = hishabee]) => i.amount <= available(p);

  /// Invoices that fit the limit.
  List<Invoice> get ready => invoices.where(fits).toList();

  LoanCard get card {
    if (!setUp) return LoanCard.notSetUp;
    if (anyOverdue) return LoanCard.overdue;
    if (dueSoonShort != null) return LoanCard.dueSoonShort;
    return LoanCard.standard;
  }

  /// Seen the limit (opening the hub sets the customer up).
  void markSetUp() {
    if (setUp) return;
    setUp = true;
    notifyListeners();
  }

  var _seq = 104;

  /// Takes a loan on [i]: the supplier is paid now, repaid in
  /// [LoanConfig.termDays].
  Loan take(Invoice i, {LoanPartner partner = hishabee}) {
    final l = Loan(id: '01724811868${_seq++}', invoice: i, partner: partner, applied: now);
    loans.add(l);
    invoices.remove(i);
    setUp = true;
    notifyListeners();
    return l;
  }
}

/// The demo's "today".
final loanToday = DateTime(2026, 12, 5, 10, 30);

/// The app's loans (mock, in memory), on the demo's clock.
final personalLoanBook = LoanBook(clock: () => loanToday);

/// The business's loans: not set up yet.
final businessLoanBook = LoanBook(clock: () => loanToday, demo: LoanDemo.notSetUp);

/// The loans of the mode the app is in.
LoanBook get loanBook => inBusiness ? businessLoanBook : personalLoanBook;

/// "7 Dec".
String loanDate(DateTime d) => dayMonthShort(d);

const _rahim = 'Rahim Traders';
const _karim = 'Karim & Sons';

/// Hishabee's eligible invoices (mock).
const mockInvoices = [
  Invoice(no: 'invoice-pl-002', item: 'Food Items', supplier: _rahim, amount: 1500),
  Invoice(no: 'invoice-pl-001', item: 'Food Items', supplier: _rahim, amount: 1000),
  Invoice(no: 'invoice-pl-003', item: 'Food Items', supplier: _karim, amount: 500),
  Invoice(no: 'RZB006', item: 'Food Items', supplier: _karim, amount: 2000),
  Invoice(no: 'RZB001', item: 'Food Items', supplier: _karim, amount: 80000),
];

/// Five older loans, all repaid on their date.
final mockRepaid = [
  for (final (i, no, sup, amt, applied) in [
    (96, 'RZB002', _karim, 1200.0, DateTime(2026, 6, 2)),
    (97, 'invoice-pl-000', _rahim, 3000.0, DateTime(2026, 6, 20)),
    (98, 'RZB003', _karim, 2500.0, DateTime(2026, 7, 14)),
    (99, 'RZB004', _rahim, 800.0, DateTime(2026, 8, 30)),
    (100, 'RZB005', _karim, 1500.0, DateTime(2026, 10, 1)),
  ])
    Loan(
      id: '01724811868${i.toString().padLeft(3, '0')}',
      invoice: Invoice(no: no, item: 'Food Items', supplier: sup, amount: amt),
      applied: applied,
      repaidOn: applied.add(const Duration(days: LoanConfig.termDays)),
    ),
];

/// Each demo state's loans and balance. Normal and Due soon short have the
/// same three loans (pl-004 not yet due); Overdue has pl-004 a day late.
({List<Loan> loans, double balance}) mockLoanState(LoanDemo d) {
  Loan loan(int i, String no, String sup, double amt, DateTime applied) => Loan(
    id: '01724811868$i',
    invoice: Invoice(no: no, item: 'Food Items', supplier: sup, amount: amt),
    applied: applied,
  );
  final rzb007 = loan(101, 'RZB007', _karim, 2000, DateTime(2026, 11, 7));
  final rzb008 = loan(102, 'RZB008', _rahim, 3000, DateTime(2026, 11, 21));
  final pl004Late = loan(103, 'invoice-pl-004', _rahim, 2500, DateTime(2026, 11, 4));
  final pl004 = loan(103, 'invoice-pl-004', _rahim, 2500, DateTime(2026, 11, 28));
  return switch (d) {
    LoanDemo.normal => (loans: [rzb007, rzb008, pl004, ...mockRepaid], balance: 5200),
    LoanDemo.dueSoonShort => (loans: [rzb007, rzb008, pl004, ...mockRepaid], balance: 1200),
    LoanDemo.overdue => (loans: [rzb007, rzb008, pl004Late, ...mockRepaid], balance: 1200),
    LoanDemo.nothingOwed => (loans: [...mockRepaid], balance: 1200),
    LoanDemo.notSetUp => (loans: <Loan>[], balance: 1200),
  };
}
