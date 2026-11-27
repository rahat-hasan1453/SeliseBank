import 'package:flutter/foundation.dart';

import '../../business/business_mode.dart' show businessTransactions, inBusiness;
import '../../dashboard/data/latest_release.dart' show inLatest, latestTransactions;
import '../../../brand/brand_config.dart';

/// What a transaction was for. Drives the filter chips.
enum TxnCategory { transfer, bills, topUp, addMoney, circle, loan }

enum TxnStatus { done, failed, scheduled }

/// Logo shown for the channel or counterparty. Real brand assets are not in the
/// repo yet (spec open question 3), so wallets, operators and billers use the
/// prototype's fallback discs.
enum TxnLogo {
  bank,
  bkash,
  nagad,
  gp('GP'),
  robi('RB'),
  desco('DE'),
  dpdc('DP'),
  wasa('WA'),
  prime;

  const TxnLogo([this.initials]);
  final String? initials;
}

/// One line in the user's account history.
@immutable
class Txn {
  const Txn({
    required this.name,
    required this.channel,
    required this.shortId,
    required this.fullId,
    required this.logo,
    required this.amount,
    required this.credit,
    required this.at,
    required this.category,
    required this.ref,
    required this.remarks,
    this.status = TxnStatus.done,
    this.scheduledPayment = false,
  });

  /// Counterparty ("MD. SHAFAYAT ISLAM", "DESCO", "From bKash").
  final String name;

  /// Transfer · bKash · Nagad · Add Money · Bill Payment · Top Up · Circle · Loan.
  final String channel;

  /// "A/C …5267", "017…4521", "ID 0081…8812", "Circle …0412", "Loan …3391".
  final String shortId;

  /// Full account, phone or biller number (details view, search).
  final String fullId;
  final TxnLogo logo;
  final double amount;

  /// True = money in.
  final bool credit;
  final DateTime at;
  final TxnCategory category;
  final String ref;
  final String remarks;
  final TxnStatus status;

  /// Created as a scheduled payment (Transfer or Bill Payment only). Upcoming
  /// ones have [TxnStatus.scheduled]; past ones are done (Paid) or failed.
  final bool scheduledPayment;

  bool get upcoming => status == TxnStatus.scheduled;
  bool get failed => status == TxnStatus.failed;

  /// Counterparty name without the "From " prefix used for wallet top-ups.
  String get partyName => name.startsWith('From ') ? name.substring(5) : name;
}

/// The signed-in user.
const meName = 'MARIAH KHATUN';
const meAccount = '290122309621';

/// Approved prototype data (specs/transactions-sheet.html), with dates kept
/// relative to [now] so "Today" is always today. Replaced by the API.
List<Txn> mockTransactions([DateTime? now]) {
  // Business mode reads the business account's history, never this one.
  if (inBusiness) return businessTransactions(now);
  if (inLatest) return latestTransactions(now ?? DateTime.now());
  final n = now ?? DateTime.now();
  DateTime at(int days, int h, int m) => DateTime(n.year, n.month, n.day + days, h, m);
  // The oldest demo history (over 40 days back) sits on the 28th of the
  // month before last, whatever today is, so month views always show this
  // month and the two before it.
  DateTime when(int days, int h, int m) => days < -40 ? DateTime(n.year, n.month - 2, 28, h, m) : at(days, h, m);
  // Demo only: a monthly income and ordinary spending in the two months
  // before, so month-by-month views look like a real customer's. A transfer
  // carries its payee's own account number.
  Txn demo(
    String name,
    String channel,
    TxnCategory k,
    double amount,
    bool credit,
    int days,
    String why, {
    String account = '',
    TxnLogo logo = TxnLogo.bank,
  }) => Txn(
    name: name,
    channel: channel,
    shortId: account.isEmpty ? '' : 'A/C …${account.substring(account.length - 4)}',
    fullId: account,
    logo: logo,
    amount: amount,
    credit: credit,
    at: when(days, 10, 0),
    category: k,
    ref: 'DM${days.abs()}${amount.round()}',
    remarks: why,
  );
  Txn bill(String name, double amount, int days, String why, {TxnLogo logo = TxnLogo.bank}) =>
      demo(name, 'Bill Payment', TxnCategory.bills, amount, false, days, why, logo: logo);
  return [
    demo('From City Bank', 'Add Money', TxnCategory.addMoney, 125000, true, -31, 'Salary top-up'),
    demo('TANIA SULTANA', 'Transfer', TxnCategory.transfer, 11200, false, -27, 'House rent', account: '29012230001122'),
    demo('Titas Gas', 'Bill Payment', TxnCategory.bills, 3900, false, -24, 'September bill'),
    demo('Amma', 'Top Up', TxnCategory.topUp, 650, false, -21, 'Recharge'),
    demo('Team dinner', 'Split NOW', TxnCategory.circle, 1800, false, -19, 'Split'),
    demo('From City Bank', 'Add Money', TxnCategory.addMoney, 118000, true, -47, 'Salary top-up'),
    demo('TANIA SULTANA', 'Transfer', TxnCategory.transfer, 11200, false, -47, 'House rent', account: '29012230001122'),
    // Demo only: the household's other bills, so Pay Bill's breakdown has
    // every kind in it (this month, and a few the month before).
    bill('DESCO', 980, -9, 'Shop meter', logo: TxnLogo.desco),
    bill('DESCO', 1000, -14, 'Prepaid recharge', logo: TxnLogo.desco),
    bill('BREB (Palli Bidyut)', 760, -3, 'Village home'),
    bill('Dhaka WASA', 640, -6, 'Office connection', logo: TxnLogo.wasa),
    bill('Titas Gas', 1080, -8, 'November bill'),
    bill('Link3 Internet', 1500, -10, 'Home broadband'),
    bill('BTCL', 450, -7, 'Landline'),
    bill('Summerfield International School', 12500, -13, 'November tuition'),
    bill('LIC', 3200, -11, 'Policy premium'),
    bill('Credit Card Bill Payment', 8000, -5, 'Card bill'),
    bill('DESCO', 1380, -20, 'October bill', logo: TxnLogo.desco),
    bill('Dhaka WASA', 800, -22, 'October bill', logo: TxnLogo.wasa),
    bill('Link3 Internet', 1500, -25, 'Home broadband'),
    bill('Summerfield International School', 12500, -36, 'October tuition'),
    // Scheduled, upcoming
    Txn(
      name: 'NUSRAT JAHAN',
      channel: 'Transfer',
      shortId: 'A/C …7720',
      fullId: '1502231107720',
      logo: TxnLogo.bank,
      amount: 3000,
      credit: false,
      at: at(3, 10, 0),
      category: TxnCategory.transfer,
      ref: 'FT2602810QPLM',
      remarks: 'House rent',
      status: TxnStatus.scheduled,
      scheduledPayment: true,
    ),
    Txn(
      name: 'DPDC',
      channel: 'Bill Payment',
      shortId: '31231222',
      fullId: '31231222',
      logo: TxnLogo.dpdc,
      amount: 7240,
      credit: false,
      at: at(8, 9, 0),
      category: TxnCategory.bills,
      ref: 'BP2602880DPD',
      remarks: 'October bill',
      status: TxnStatus.scheduled,
      scheduledPayment: true,
    ),
    Txn(
      name: 'Sophia',
      channel: 'Transfer',
      shortId: 'A/C …5678',
      fullId: '1102231105678',
      logo: TxnLogo.prime,
      amount: 4400,
      credit: false,
      at: at(20, 10, 0),
      category: TxnCategory.transfer,
      ref: 'FT2602999SPH',
      remarks: 'Monthly allowance',
      status: TxnStatus.scheduled,
      scheduledPayment: true,
    ),
    // Scheduled, past
    Txn(
      name: 'Sophia',
      channel: 'Transfer',
      shortId: 'A/C …5678',
      fullId: '1102231105678',
      logo: TxnLogo.prime,
      amount: 4400,
      credit: false,
      at: at(-10, 10, 0),
      category: TxnCategory.transfer,
      ref: 'FT2602700SPH',
      remarks: 'Monthly allowance',
      scheduledPayment: true,
    ),
    Txn(
      name: 'DPDC',
      channel: 'Bill Payment',
      shortId: '31231222',
      fullId: '31231222',
      logo: TxnLogo.dpdc,
      amount: 7000,
      credit: false,
      at: at(-22, 9, 0),
      category: TxnCategory.bills,
      ref: 'BP2602580DPD',
      remarks: 'September bill',
      status: TxnStatus.failed,
      scheduledPayment: true,
    ),
    Txn(
      name: 'DPDC',
      channel: 'Bill Payment',
      shortId: '31231222',
      fullId: '31231222',
      logo: TxnLogo.dpdc,
      amount: 7000,
      credit: false,
      at: at(-21, 11, 7),
      category: TxnCategory.bills,
      ref: 'BP2602591DPD',
      remarks: 'September bill (retry)',
      scheduledPayment: true,
    ),
    // History
    Txn(
      name: 'MD. SHAFAYAT ISLAM',
      channel: 'Transfer',
      shortId: 'A/C …6304',
      fullId: '2118214066304',
      logo: TxnLogo.bank,
      amount: 200,
      credit: false,
      at: at(0, 16, 10),
      category: TxnCategory.transfer,
      ref: 'FT260199DTKX',
      remarks: 'debit account',
    ),
    Txn(
      name: 'From bKash',
      channel: 'Add Money',
      shortId: '017…8890',
      fullId: '01712348890',
      logo: TxnLogo.bkash,
      amount: 125000,
      credit: true,
      at: at(0, 11, 42),
      category: TxnCategory.addMoney,
      ref: 'AM2602802KBX',
      remarks: 'Salary top-up',
    ),
    Txn(
      name: 'RAFIQ HASAN',
      channel: 'bKash',
      shortId: '019…2231',
      fullId: '01911452231',
      logo: TxnLogo.bkash,
      amount: 2000,
      credit: false,
      at: at(0, 9, 5),
      category: TxnCategory.transfer,
      ref: 'BK2602807HJQ',
      remarks: 'Lunch',
    ),
    Txn(
      name: 'TANVIR AHMED',
      channel: 'Nagad',
      shortId: '018…3307',
      fullId: '01815563307',
      logo: TxnLogo.nagad,
      amount: 750,
      credit: false,
      at: at(-3, 18, 31),
      category: TxnCategory.transfer,
      ref: 'NG2602771PAZ',
      remarks: '—',
      status: TxnStatus.failed,
    ),
    Txn(
      name: 'Savings Circle',
      channel: 'Split NOW',
      shortId: 'Split NOW …0412',
      fullId: 'CIR-2026-0412',
      logo: TxnLogo.prime,
      amount: 1000,
      credit: false,
      at: at(-3, 8, 0),
      category: TxnCategory.circle,
      ref: 'CR2602770MNB',
      remarks: 'October contribution',
    ),
    Txn(
      name: 'DESCO',
      channel: 'Bill Payment',
      shortId: 'ID 0081…8812',
      fullId: '00812238812',
      logo: TxnLogo.desco,
      amount: 1450,
      credit: false,
      at: at(-4, 9, 15),
      category: TxnCategory.bills,
      ref: 'BP2602763DSC',
      remarks: 'September bill',
    ),
    Txn(
      name: 'Grameenphone',
      channel: 'Top Up',
      shortId: '017…4521',
      fullId: '01711234521',
      logo: TxnLogo.gp,
      amount: 500,
      credit: false,
      at: at(-6, 20, 2),
      category: TxnCategory.topUp,
      ref: 'TU2602741GPX',
      remarks: '—',
    ),
    Txn(
      name: '${Brand.app} Loan',
      channel: 'Loan',
      shortId: 'Loan …3391',
      fullId: 'LN-2026-3391',
      logo: TxnLogo.prime,
      amount: 20000,
      credit: true,
      at: at(-7, 12, 30),
      category: TxnCategory.loan,
      ref: 'LN2602733DIS',
      remarks: 'Loan disbursement',
    ),
    Txn(
      name: 'MARIAH KHATUN',
      channel: 'Add Money',
      shortId: 'A/C …9621',
      fullId: '290122309621',
      logo: TxnLogo.bank,
      amount: 5000,
      credit: true,
      at: at(-8, 14, 20),
      category: TxnCategory.addMoney,
      ref: 'AM2602722CTB',
      remarks: 'From City Bank',
    ),
    Txn(
      name: 'Dhaka WASA',
      channel: 'Bill Payment',
      shortId: 'ID 1120…4410',
      fullId: '11204474410',
      logo: TxnLogo.wasa,
      amount: 820,
      credit: false,
      at: at(-12, 10, 40),
      category: TxnCategory.bills,
      ref: 'BP2602681WSA',
      remarks: '—',
    ),
    Txn(
      name: 'Robi',
      channel: 'Top Up',
      shortId: '018…9921',
      fullId: '01819989921',
      logo: TxnLogo.robi,
      amount: 300,
      credit: false,
      at: at(-13, 21, 15),
      category: TxnCategory.topUp,
      ref: 'TU2602672RBI',
      remarks: '—',
    ),
    Txn(
      name: 'MARIAH KHATUN',
      channel: 'Transfer',
      shortId: 'A/C …9621',
      fullId: '290122309621',
      logo: TxnLogo.bank,
      amount: 200,
      credit: true,
      at: at(-15, 20, 59),
      category: TxnCategory.transfer,
      ref: 'FT2602651ABT',
      remarks: 'credit account',
    ),
    Txn(
      name: 'FAIROJE AKTER',
      channel: 'Transfer',
      shortId: 'A/C …4475',
      fullId: '2201190554475',
      logo: TxnLogo.bank,
      amount: 400,
      credit: false,
      at: at(-15, 15, 56),
      category: TxnCategory.transfer,
      ref: 'FT2602650FAK',
      remarks: '—',
    ),
    Txn(
      name: 'MARIAH KHATUN',
      channel: 'Transfer',
      shortId: 'A/C …9621',
      fullId: '290122309621',
      logo: TxnLogo.bank,
      amount: 200,
      credit: true,
      at: at(-15, 15, 50),
      category: TxnCategory.transfer,
      ref: 'FT2602649ABT',
      remarks: '—',
    ),
    Txn(
      name: 'SADIA RAHMAN',
      channel: 'Transfer',
      shortId: 'A/C …1180',
      fullId: '1801223011180',
      logo: TxnLogo.bank,
      amount: 15000,
      credit: false,
      at: when(-48, 13, 5),
      category: TxnCategory.transfer,
      ref: 'FT2602320SRH',
      remarks: 'Tuition',
    ),
  ];
}

/// List chips after the date chip.
enum TxnChip {
  all('All'),
  inflow('In'),
  outflow('Out'),
  transfer('Transfer'),
  bills('Bills'),
  topUp('Top Up'),
  loan('Loan'),
  scheduled('Scheduled');

  const TxnChip(this.label);
  final String label;

  /// Add Money and Circle have no chip of their own; they show under Transfer.
  bool matches(Txn t) => switch (this) {
    all => true,
    inflow => t.credit,
    outflow => !t.credit,
    transfer => const {TxnCategory.transfer, TxnCategory.addMoney, TxnCategory.circle}.contains(t.category),
    bills => t.category == TxnCategory.bills,
    topUp => t.category == TxnCategory.topUp,
    loan => t.category == TxnCategory.loan,
    scheduled => t.scheduledPayment,
  };
}

/// Date menu options. The range applies to completed and failed items only;
/// upcoming scheduled payments always show.
enum TxnPeriod {
  // The calendar month so far: what the Transactions widget's "Net · This
  // month" adds up.
  month('This month', null),
  days30('Last 30 Days', 30),
  months3('Last 3 Months', 91),
  all('All time', null);

  const TxnPeriod(this.label, this.days);
  final String label;
  final int? days;

  DateTime? from(DateTime now) => this == month
      ? DateTime(now.year, now.month)
      : days == null
      ? null
      : DateTime(now.year, now.month, now.day - days! + 1);
}

/// Applies the period, chip and search to [all]. Newest first.
List<Txn> filterTransactions(
  List<Txn> all, {
  required DateTime now,
  required TxnPeriod period,
  required TxnChip chip,
  String query = '',
}) {
  final from = period.from(now);
  final q = query.trim().toLowerCase();
  return all.where((t) {
    if (from != null && !t.upcoming && t.at.isBefore(from)) return false;
    if (!chip.matches(t)) return false;
    if (q.isEmpty) return true;
    return [t.name, t.channel, t.shortId, t.fullId, t.ref].any((s) => s.toLowerCase().contains(q));
  }).toList()..sort((a, b) => b.at.compareTo(a.at));
}
