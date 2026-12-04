/// What a transaction was for: the "Type" dropdown.
enum HType {
  transfer('Fund transfer'),
  payment('Bill payment'),
  addMoney('Add money'),
  topUp('Recharge'),
  card('Card payment'),
  fdr('FDR'),
  dps('DPS');

  const HType(this.label);
  final String label;
}

/// The rail the money moved on: the "Method" dropdown.
enum HMethod {
  own('Own bank'),
  other('Other bank'),
  npsb('NPSB'),
  beftn('BEFTN'),
  wallet('Wallet'),
  card('Card'),
  cash('Cash / branch');

  const HMethod(this.label);
  final String label;
}

enum HDirection {
  all('All'),
  incoming('Money in'),
  outgoing('Money out');

  const HDirection(this.label);
  final String label;
}

enum HPeriod {
  d30('Last 30 days', 30),
  d90('Last 90 days', 90),
  thisMonth('This month', 0),
  all('All time', -1);

  const HPeriod(this.label, this.days);
  final String label;
  final int days;
}

enum HStatus { done, pending, failed }

class FrostTxn {
  const FrostTxn({
    required this.id,
    required this.title,
    required this.sub,
    required this.amount,
    required this.date,
    required this.type,
    required this.method,
    required this.accountNo,
    this.status = HStatus.done,
    this.fee = 0,
    this.bank,
  });

  final String id;
  final String title;
  final String sub;

  /// Signed: money out is negative.
  final int amount;
  final DateTime date;
  final HType type;
  final HMethod method;

  /// Last four digits of the account it touched.
  final String accountNo;
  final HStatus status;
  final int fee;

  /// Transfers to another bank: that bank's name (as in `frostAllBanks`).
  final String? bank;

  bool get incoming => amount > 0;
}

/// What the page is filtered by (the dropdowns and the search box).
class HFilter {
  const HFilter({this.type, this.method, this.direction = HDirection.all, this.period = HPeriod.d90, this.query = ''});

  final HType? type;
  final HMethod? method;
  final HDirection direction;
  final HPeriod period;
  final String query;

  HFilter copy({Object? type = _keep, Object? method = _keep, HDirection? direction, HPeriod? period, String? query}) =>
      HFilter(
        type: identical(type, _keep) ? this.type : type as HType?,
        method: identical(method, _keep) ? this.method : method as HMethod?,
        direction: direction ?? this.direction,
        period: period ?? this.period,
        query: query ?? this.query,
      );

  static const _keep = Object();

  int get active => (type != null ? 1 : 0) + (method != null ? 1 : 0) + (direction != HDirection.all ? 1 : 0);
}

/// Newest first, after the filters and the search.
List<FrostTxn> applyFilter(List<FrostTxn> all, HFilter f, {required String accountNo, DateTime? now}) {
  final n = now ?? DateTime.now();
  final q = f.query.trim().toLowerCase();
  final from = switch (f.period) {
    HPeriod.all => null,
    HPeriod.thisMonth => DateTime(n.year, n.month),
    _ => DateTime(n.year, n.month, n.day).subtract(Duration(days: f.period.days)),
  };
  final out = all.where((t) {
    if (t.accountNo != accountNo) return false;
    if (f.type != null && t.type != f.type) return false;
    if (f.method != null && t.method != f.method) return false;
    if (f.direction == HDirection.incoming && !t.incoming) return false;
    if (f.direction == HDirection.outgoing && t.incoming) return false;
    if (from != null && t.date.isBefore(from)) return false;
    if (q.isNotEmpty &&
        !('${t.title} ${t.sub} ${t.id} ${t.type.label} ${t.method.label} ${t.amount.abs()}'.toLowerCase().contains(
          q,
        ))) {
      return false;
    }
    return true;
  }).toList()..sort((a, b) => b.date.compareTo(a.date));
  return out;
}

/// Demo history for the three demo accounts, until the statement API.
List<FrostTxn> demoHistory([DateTime? now]) {
  final n = now ?? DateTime.now();
  DateTime d(int ago, int h, int m) => DateTime(n.year, n.month, n.day, h, m).subtract(Duration(days: ago));
  FrostTxn t(
    String id,
    String title,
    String sub,
    int amt,
    int ago,
    HType ty,
    HMethod me, {
    String acc = '4135',
    HStatus st = HStatus.done,
    int fee = 0,
    int h = 11,
    int m = 20,
    String? bank,
  }) => FrostTxn(
    id: id,
    title: title,
    sub: sub,
    amount: amt,
    date: d(ago, h, m),
    type: ty,
    method: me,
    accountNo: acc,
    status: st,
    fee: fee,
    bank: bank,
  );
  return [
    t('TRX7481920365', 'Sonia Rahman', 'To ••8821 · Own bank', -10000, 0, HType.transfer, HMethod.own, h: 9, m: 41),
    t('TRX7481920211', 'Robi 01712 345678', 'Prepaid recharge', -299, 1, HType.topUp, HMethod.wallet, h: 20, m: 5),
    t('TRX7481919874', 'DESCO electricity', 'Bill · Dec 2026', -1840, 2, HType.payment, HMethod.own, h: 14, m: 12),
    t(
      'TRX7481919340',
      'Salary · Selise Ltd',
      'Credit from ••2210',
      85000,
      3,
      HType.transfer,
      HMethod.other,
      h: 10,
      m: 2,
    ),
    t(
      'TRX7481918802',
      'bKash cash-in',
      'From card ••4417',
      5000,
      4,
      HType.addMoney,
      HMethod.card,
      acc: '8080',
      h: 18,
      m: 30,
    ),
    t('TRX7481918155', 'Daraz', 'Card purchase', -3250, 5, HType.card, HMethod.card, acc: '3456', h: 13, m: 44),
    t(
      'TRX7481917620',
      'Rahim Uddin',
      'To City Bank ••3390 · NPSB',
      -7500,
      7,
      HType.transfer,
      HMethod.npsb,
      fee: 10,
      h: 16,
      m: 9,
      bank: 'City Bank',
    ),
    t(
      'TRX7481917011',
      'Karim Hossain',
      'To Dutch-Bangla ••1180 · BEFTN',
      -20000,
      9,
      HType.transfer,
      HMethod.beftn,
      st: HStatus.pending,
      h: 12,
      m: 51,
      bank: 'Dutch-Bangla Bank',
    ),
    t(
      'TRX7481916902',
      'Tanvir Alam',
      'To BRAC Bank ••5518 · NPSB',
      -6000,
      10,
      HType.transfer,
      HMethod.npsb,
      fee: 10,
      h: 19,
      m: 14,
      bank: 'BRAC Bank',
    ),
    t('TRX7481916488', 'DPS instalment', 'Monthly · Dream Saver', -5000, 11, HType.dps, HMethod.own, h: 8, m: 0),
    t(
      'TRX7481916120',
      'Nusrat Jahan',
      'To BRAC Bank ••7702 · NPSB',
      -8000,
      12,
      HType.transfer,
      HMethod.npsb,
      fee: 10,
      h: 18,
      m: 40,
      bank: 'BRAC Bank',
    ),
    t('TRX7481915902', 'Titas Gas', 'Bill · Nov 2026', -980, 13, HType.payment, HMethod.own, h: 15, m: 33),
    t('TRX7481915377', 'FDR interest', 'FDR ••5521 · Quarterly', 4200, 16, HType.fdr, HMethod.own, h: 6, m: 0),
    t(
      'TRX7481915101',
      'Tanvir Alam',
      'To BRAC Bank ••5518 · BEFTN',
      -15000,
      18,
      HType.transfer,
      HMethod.beftn,
      h: 10,
      m: 5,
      bank: 'BRAC Bank',
    ),
    t('TRX7481914860', 'Mehedi Hasan', 'From bKash', 2500, 19, HType.transfer, HMethod.wallet, h: 21, m: 17),
    t(
      'TRX7481914233',
      'GP 01911 222333',
      'Prepaid recharge',
      -149,
      22,
      HType.topUp,
      HMethod.wallet,
      st: HStatus.failed,
      h: 19,
      m: 2,
    ),
    t('TRX7481913690', 'Add money · Nagad', 'To account', 10000, 26, HType.addMoney, HMethod.wallet, h: 17, m: 25),
    t('TRX7481913144', 'Shwapno', 'Card purchase', -2180, 31, HType.card, HMethod.card, acc: '3456', h: 12, m: 10),
    t('TRX7481912507', 'Own transfer', 'To Salary Plus ••2210', -15000, 38, HType.transfer, HMethod.own, h: 10, m: 40),
    t('TRX7481911928', 'DPS instalment', 'Monthly · Dream Saver', -5000, 41, HType.dps, HMethod.own, h: 8, m: 0),
    t('TRX7481911302', 'WASA', 'Bill · Oct 2026', -620, 47, HType.payment, HMethod.own, h: 14, m: 3),
    t(
      'TRX7481910775',
      'Salary · Selise Ltd',
      'Credit from ••2210',
      85000,
      63,
      HType.transfer,
      HMethod.other,
      h: 10,
      m: 2,
    ),
    t(
      'TRX7481910204',
      'Nusrat Jahan',
      'To BRAC Bank ••7702 · NPSB',
      -12000,
      71,
      HType.transfer,
      HMethod.npsb,
      fee: 10,
      h: 9,
      m: 22,
      bank: 'BRAC Bank',
    ),
    t('TRX7481909611', 'Cash deposit', 'Gulshan branch', 30000, 84, HType.addMoney, HMethod.cash, h: 11, m: 48),
    t('TRX7481909048', 'FDR opened', 'FDR ••5521 · 12 months', -100000, 120, HType.fdr, HMethod.own, h: 10, m: 15),
    t(
      'TRX7481920102',
      'Interest credit',
      'Kotipoti · Monthly',
      1150,
      2,
      HType.fdr,
      HMethod.own,
      acc: '8056',
      h: 6,
      m: 0,
    ),
    t(
      'TRX7481919551',
      'Own transfer',
      'From Smart Savers ••4135',
      15000,
      12,
      HType.transfer,
      HMethod.own,
      acc: '8056',
      h: 10,
      m: 41,
    ),
    t(
      'TRX7481918420',
      'Add money · bKash',
      'To account',
      8000,
      20,
      HType.addMoney,
      HMethod.wallet,
      acc: '8056',
      h: 15,
      m: 6,
    ),
    t(
      'TRX7481917300',
      'Grameenphone 01711 000111',
      'Prepaid recharge',
      -399,
      35,
      HType.topUp,
      HMethod.wallet,
      acc: '8056',
      h: 13,
      m: 15,
    ),
    // Current ••2290 (joint).
    t(
      'TRX7481920402',
      'Rahim Rahman',
      'To ••5518 · BRAC Bank · NPSB',
      -12000,
      1,
      HType.transfer,
      HMethod.npsb,
      acc: '2290',
      fee: 10,
      h: 11,
      m: 7,
      bank: 'BRAC Bank',
    ),
    t(
      'TRX7481919701',
      'Office rent',
      'Credit from ••3390',
      45000,
      3,
      HType.transfer,
      HMethod.other,
      acc: '2290',
      h: 10,
      m: 30,
    ),
    t(
      'TRX7481918540',
      'DESCO electricity',
      'Bill · Dec 2026',
      -2310,
      6,
      HType.payment,
      HMethod.own,
      acc: '2290',
      h: 17,
      m: 52,
    ),
    t(
      'TRX7481916230',
      'Cash deposit',
      'Banani branch',
      20000,
      14,
      HType.addMoney,
      HMethod.cash,
      acc: '2290',
      h: 12,
      m: 18,
    ),
    // Salary ••7781.
    t(
      'TRX7481920520',
      'Salary · Selise Ltd',
      'Credit from ••2210',
      95000,
      2,
      HType.transfer,
      HMethod.other,
      acc: '7781',
      h: 9,
      m: 5,
    ),
    t(
      'TRX7481919260',
      'Own transfer',
      'To Smart Savers ••4135',
      -40000,
      2,
      HType.transfer,
      HMethod.own,
      acc: '7781',
      h: 9,
      m: 40,
    ),
    t(
      'TRX7481917880',
      'Banglalink 01911 223344',
      'Prepaid recharge',
      -199,
      8,
      HType.topUp,
      HMethod.wallet,
      acc: '7781',
      h: 21,
      m: 2,
    ),
  ];
}
