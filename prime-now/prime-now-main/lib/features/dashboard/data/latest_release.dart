import 'package:flutter/foundation.dart';

import '../../../design_system/design_system.dart';
import '../../business/business_mode.dart' show inBusiness;
import '../../account/account_state.dart';
import '../../circle/circle_data.dart' show circleBook;
import '../../feedback/feedback_data.dart';
import '../../transactions/data/transactions.dart';

/// The Demo sheet's "Latest release" Home: the released app's full customer,
/// whose Home matches the release screenshots. Every module reads its own
/// Latest release data while this is on, so the widgets and the modules they
/// open always agree. Business mode never shows it.
final latestRelease = ValueNotifier(false);

/// Latest release is showing (never in Business mode).
bool get inLatest => latestRelease.value && !inBusiness;

/// The customer: our Mariah, with Returning's name and account (the name in
/// the release's Settings shot is a real customer's, never copied).
const latestName = 'Mariah Khatun';
const latestAccountNo = '2901 2230 9621';

/// Her account: Regular, •• 9621. Payments made in Latest release come off
/// its balance.
AccountState latestAccount = _newAccount();

AccountState _newAccount() =>
    AccountState(name: latestName, initials: 'MK', accountNo: latestAccountNo, simplified: false, balance: 248600.75);

/// What she paid in this session (Transfer, Pay Bill, Top Up), newest first.
/// Statement, Transactions, Expenditure and the widgets read it with the
/// release's own history.
final latestPaid = ValueNotifier<List<Txn>>(const []);

/// A payment made in Latest release: on the ledger and off the balance.
void latestRecord({
  required String name,
  required String channel,
  required TxnCategory category,
  required double amount,
}) {
  final now = DateTime.now();
  latestPaid.value = [
    Txn(
      name: name,
      channel: channel,
      shortId: '',
      fullId: '',
      logo: TxnLogo.prime,
      amount: amount,
      credit: false,
      at: now,
      category: category,
      ref: 'LS${now.millisecondsSinceEpoch % 100000000}',
      remarks: channel,
    ),
    ...latestPaid.value,
  ];
  latestAccount.debit(amount);
}

/// Turns Latest release on or off for the whole app: Expenditure's name, and
/// the shared books (Split NOW, Feedback) seeded for it or put back.
void setLatestRelease(bool on) {
  if (latestRelease.value == on) return;
  latestRelease.value = on;
  // Each visit starts from the release's own figures.
  latestPaid.value = const [];
  latestAccount = _newAccount();
  appNames = on ? const {PNApp.expenditure: (label: 'Expenditure', short: 'Expenditure')} : const {};
  // Quietly: this runs as a Home is built, and that Home reads them fresh.
  if (on) {
    circleBook.setLatest(notify: false);
  } else {
    circleBook.setEmpty(false, notify: false);
  }
  feedbackBook.submissions
    ..clear()
    ..addAll(on ? latestSubmissions : mockSubmissions);
  feedbackBook.forced = null;
}

/// The release customer's one submission.
final latestSubmissions = <Submission>[
  Submission(
    id: 'FB220223738480',
    kind: SubmissionKind.feedback,
    category: 'FD or DPS',
    text: 'Please show the maturity amount before I open an FD.',
    created: DateTime(2026, 7, 14, 11, 5),
  ),
];

/// Latest release's transactions, newest first. They add up exactly to the
/// release: this month In ৳6,33,835.52 and Out ৳12,77,301.95; the last 3
/// months In ৳10,15,34,049.41 and Out ৳22,14,551.48; the last 12 months In
/// ৳10,19,02,339.06 and Out ৳22,19,062.43.
List<Txn> latestTransactions(DateTime now) {
  // [monthsAgo] months back, on [day] (this month: never after today).
  DateTime on(int monthsAgo, int day) =>
      DateTime(now.year, now.month - monthsAgo, monthsAgo == 0 ? day.clamp(1, now.day) : day, 10, 30);
  var seq = 0;
  Txn t(
    String name,
    String channel,
    TxnCategory k,
    double amount,
    bool credit,
    int monthsAgo,
    int day,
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
    at: on(monthsAgo, day),
    category: k,
    ref: 'LR${monthsAgo}0${++seq}${amount.round()}',
    remarks: why,
  );
  const transfer = TxnCategory.transfer, add = TxnCategory.addMoney;
  return [
    // This month: In 6,33,835.52 · Out 12,77,301.95.
    t('From City Bank', 'Add Money', add, 350000, true, 0, 1, 'Salary'),
    t('From BRAC Bank', 'Add Money', add, 200000, true, 0, 4, 'Savings move'),
    t('From FARHAN KABIR', 'Transfer', transfer, 83835.52, true, 0, 9, 'Share of trip', account: '29012230007731'),
    t('RAHMAN TRADERS', 'Transfer', transfer, 900000, false, 0, 2, 'Flat booking', account: '29012230004471'),
    t('SHAHANA BEGUM', 'Transfer', transfer, 250000, false, 0, 3, 'House rent', account: '29012230001122'),
    t('Summerfield School', 'Bill Payment', TxnCategory.bills, 18500, false, 0, 5, 'October tuition'),
    t('DPDC', 'Bill Payment', TxnCategory.bills, 4210.45, false, 0, 6, 'October bill', logo: TxnLogo.dpdc),
    t('bKash', 'Transfer', transfer, 100000, false, 0, 7, 'Send to bKash', logo: TxnLogo.bkash),
    t('Movie night', 'Split NOW', TxnCategory.circle, 3500, false, 0, 8, 'Split'),
    t('My number', 'Top Up', TxnCategory.topUp, 1091.50, false, 0, 10, 'Recharge', logo: TxnLogo.gp),
    // The two months before: In 10,09,00,213.89 · Out 9,37,249.53.
    t('From City Bank', 'Add Money', add, 100000000, true, 1, 12, 'Land sale'),
    t('From City Bank', 'Add Money', add, 450106.94, true, 1, 1, 'Salary'),
    t('RAHMAN TRADERS', 'Transfer', transfer, 500000, false, 1, 3, 'Flat booking', account: '29012230004471'),
    t('DPDC', 'Bill Payment', TxnCategory.bills, 12249.53, false, 1, 6, 'September bill', logo: TxnLogo.dpdc),
    t('From City Bank', 'Add Money', add, 450106.95, true, 2, 1, 'Salary'),
    t('SHAHANA BEGUM', 'Transfer', transfer, 425000, false, 2, 3, 'House rent and deposit', account: '29012230001122'),
    // Earlier in the year: In 3,68,289.65 · Out 4,510.95.
    t('From City Bank', 'Add Money', add, 368289.65, true, 3, 1, 'Salary'),
    t('Summerfield School', 'Bill Payment', TxnCategory.bills, 4510.95, false, 4, 5, 'Admission form'),
    // And whatever she paid since.
    ...latestPaid.value,
  ]..sort((a, b) => b.at.compareTo(a.at));
}

/// In and Out over the last [months] calendar months, this one included.
({double inflow, double outflow}) latestTotals(DateTime now, int months) {
  final from = DateTime(now.year, now.month - (months - 1));
  var i = 0.0, o = 0.0;
  for (final x in latestTransactions(now)) {
    if (x.at.isBefore(from) || x.failed || x.upcoming) continue;
    x.credit ? i += x.amount : o += x.amount;
  }
  return (inflow: i, outflow: o);
}
