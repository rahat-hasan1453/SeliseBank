import 'package:flutter/foundation.dart';

import 'bill_data.dart';
import '../business/business_mode.dart' show inBusiness;
import '../dashboard/data/latest_release.dart' show inLatest, latestPaid;
import '../transactions/data/transactions.dart' show TxnCategory;

/// Where a saved biller stands this month, for the Pay Bills widget.
enum BillerState {
  /// Postpaid, this month's bill out and unpaid.
  due,

  /// Paid this month.
  paid,

  /// A credit card: the statement isn't ours to show, so just "Pay".
  card,

  /// Prepaid: recharged when needed.
  prepaid,
}

/// One saved biller's month. Postpaid amounts are MOCK (a real background
/// fetch needs the biller API); without one the shape still works: a due
/// bill with no [amount] shows just "Pay".
class BillerStatus {
  const BillerStatus({
    required this.saved,
    required this.state,
    this.amount,
    this.month,
    this.paidOn,
    this.rechargedAt,
    this.token,
  });

  final SavedBiller saved;
  final BillerState state;

  /// The bill (due or paid), or a prepaid meter's last recharge.
  final int? amount;

  /// The bill's month ("2026-10").
  final String? month;
  final DateTime? paidOn;

  /// Prepaid: the last recharge and its 20-digit token (never shown in full
  /// on Home).
  final DateTime? rechargedAt;
  final String? token;

  Biller get biller => saved.biller;
}

/// The widget's preview (Profile).
enum PayBillsDemo { normal, allPaid, none }

/// The saved billers and their month, for the Pay Bills widget.
class PayBillsBook extends ChangeNotifier {
  PayBillsBook({this.saved = mockSavedBillers, this.clock});

  final List<SavedBiller> saved;

  /// Today (tests fix it).
  final DateTime Function()? clock;
  DateTime get now => clock?.call() ?? DateTime.now();

  PayBillsDemo demo = PayBillsDemo.normal;
  void setDemo(PayBillsDemo d) {
    demo = d;
    notifyListeners();
  }

  /// The billers shown (none in the "No billers" preview).
  List<SavedBiller> get shown => demo == PayBillsDemo.none ? const [] : saved;

  /// MOCK: Home's October bill is out and unpaid; Mom's DPDC and the school
  /// are paid; the card is the customer's to pay; the office meter was
  /// recharged 18 days ago.
  BillerStatus status(SavedBiller s) {
    final n = now;
    final month = monthKey(n);
    final all = demo == PayBillsDemo.allPaid;
    final account = s.values['account'];
    if (s.biller.type == BillType.prepaid) {
      return BillerStatus(
        saved: s,
        state: BillerState.prepaid,
        amount: 1000,
        rechargedAt: DateTime(n.year, n.month, n.day - 18, 19, 40),
        token: '45210395718260349083',
      );
    }
    if (s.biller.isCard) {
      return all
          ? BillerStatus(saved: s, state: BillerState.paid, amount: 5000, month: month, paidOn: _day(n, 4))
          : BillerStatus(saved: s, state: BillerState.card);
    }
    if (account == '10234471' && !all) {
      return BillerStatus(saved: s, state: BillerState.due, amount: 2410, month: month);
    }
    final (amount, day) = switch (account) {
      '10234471' => (2410, 8),
      '55120098' => (1870, 6),
      _ => (680, 2),
    };
    return BillerStatus(saved: s, state: BillerState.paid, amount: amount, month: month, paidOn: _day(n, day));
  }

  /// [day] this month, never after today.
  DateTime _day(DateTime n, int day) => DateTime(n.year, n.month, day > n.day ? n.day : day);

  /// Unpaid bills first (biggest first), then cards, then prepaid, then paid.
  List<BillerStatus> get ordered {
    final list = [for (final s in shown) status(s)];
    int rank(BillerStatus s) => switch (s.state) {
      BillerState.due => 0,
      BillerState.card => 1,
      BillerState.prepaid => 2,
      BillerState.paid => 3,
    };
    final indexed = list.indexed.toList()
      ..sort((a, b) {
        final r = rank(a.$2).compareTo(rank(b.$2));
        if (r != 0) return r;
        if (a.$2.state == BillerState.due) return (b.$2.amount ?? 0).compareTo(a.$2.amount ?? 0);
        return a.$1.compareTo(b.$1); // otherwise as saved
      });
    return [for (final (_, s) in indexed) s];
  }

  /// Paid this month (৳), and how many bills and cards are still to pay.
  int get paidTotal => ordered.where((s) => s.state == BillerState.paid).fold(0, (t, s) => t + (s.amount ?? 0));
  int get toGo => ordered.where((s) => s.state == BillerState.due || s.state == BillerState.card).length;

  /// Postpaid bills and cards: what has a "paid this month".
  int get billCount => ordered.where((s) => s.state != BillerState.prepaid).length;
  int get paidCount => ordered.where((s) => s.state == BillerState.paid).length;

  String get monthName => monthNames[now.month - 1];
}

/// Bill lookups that agree with the widget's MOCK month, so "Pay now ৳2,410"
/// lands on a ৳2,410 bill. Everything else goes to [MockBillDirectory].
class PayBillsDirectory implements BillDirectory {
  const PayBillsDirectory(this.book, {this.inner = const MockBillDirectory()});
  final PayBillsBook book;
  final MockBillDirectory inner;

  static const _names = {'10234471': 'MD. ABDUL KARIM', '55120098': 'ROKEYA BEGUM', '20231': 'AYAAN AHMED'};

  BillerStatus? _status(Biller b, Map<String, String> ids) {
    final id = ids['account'] ?? ids['student'];
    final s = book.saved
        .where((s) => s.billerId == b.id && (s.values['account'] ?? s.values['student']) == id)
        .firstOrNull;
    return s == null ? null : book.status(s);
  }

  FetchedBill _bill(BillerStatus s, Map<String, String> ids) {
    final m = monthDate(s.month ?? monthKey(book.now));
    return FetchedBill(
      customer: _names[ids['account'] ?? ids['student']] ?? 'MD. RAFIQUL HASAN',
      month: monthKey(m),
      due: DateTime(m.year, m.month + 1, 10),
      amount: s.amount ?? 0,
      paidOn: s.paidOn,
    );
  }

  @override
  bool supportsLatest(Biller biller) => inner.supportsLatest(biller);

  @override
  bool supportsHistory(Biller biller) => inner.supportsHistory(biller);

  @override
  Future<FetchedBill?> fetch(Biller biller, Map<String, String> values) async {
    final s = _status(biller, values);
    if (s == null || s.amount == null || (values['month'] != null && values['month'] != s.month)) {
      return inner.fetch(biller, values);
    }
    await Future<void>.delayed(inner.delay);
    return _bill(s, values);
  }

  @override
  Future<LatestBill?> latestUnpaid(Biller biller, Map<String, String> ids) async {
    final s = _status(biller, ids);
    if (s == null || s.amount == null) return inner.latestUnpaid(biller, ids);
    await Future<void>.delayed(inner.delay);
    final bill = _bill(s, ids);
    return s.state == BillerState.paid
        ? (bill: null, unpaid: const <String>[], lastPaid: bill)
        : (bill: bill, unpaid: [bill.month], lastPaid: null);
  }

  @override
  Future<Map<String, MonthStatus>> history(Biller biller, Map<String, String> ids) async {
    final h = await inner.history(biller, ids);
    final s = _status(biller, ids);
    if (s?.month case final m?) h[m] = s!.state == BillerState.paid ? MonthStatus.paid : MonthStatus.due;
    return h;
  }
}

/// The app's (mock, in memory).
final personalPayBillsBook = PayBillsBook();

/// The business's saved billers: none yet (never the personal ones).
final businessPayBillsBook = PayBillsBook(saved: const []);

/// The saved billers of the mode the app is in.
PayBillsBook get payBillsBook => inBusiness
    ? businessPayBillsBook
    : inLatest
    ? latestPayBillsBook
    : personalPayBillsBook;

/// Latest release's saved biller: the school, ready to pay (no amount shown,
/// so the widget says just "Pay").
final latestPayBillsBook = _LatestPayBills();

class _LatestPayBills extends PayBillsBook {
  _LatestPayBills()
    : super(
        saved: const [
          SavedBiller(
            nickname: 'Summerfield School',
            billerId: 'tinytots',
            values: {'student': '20231', 'mobile': '1712345678'},
          ),
        ],
      );

  /// Paid once she pays it here this month (the payment's on her ledger).
  @override
  BillerStatus status(SavedBiller s) {
    final paid = latestPaid.value
        .where((t) => t.category == TxnCategory.bills && t.name == s.biller.name && monthKey(t.at) == monthKey(now))
        .firstOrNull;
    return paid == null
        ? BillerStatus(saved: s, state: BillerState.due, month: monthKey(now))
        : BillerStatus(
            saved: s,
            state: BillerState.paid,
            amount: paid.amount.round(),
            month: monthKey(now),
            paidOn: paid.at,
          );
  }
}
