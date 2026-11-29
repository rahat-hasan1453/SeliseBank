import '../../design_system/design_system.dart';

/// Pay Bill configuration. Mocked until it comes from the server.
abstract final class BillConfig {
  /// An OTP follows the PIN at or above this amount (৳); credit card bills always ask.
  static const otpThreshold = 5000;

  /// Prepaid recharge tokens are 20 digits.
  static const tokenLength = 20;
}

enum BillCategory {
  creditCard('Credit Card', PNGlyph.card),
  education('Education', PNGlyph.fileText),
  electricity('Electricity', PNGlyph.zap),
  gas('Gas', PNGlyph.flame),
  insurance('Insurance', PNGlyph.shield),
  internet('Internet', PNGlyph.wifi),
  phone('Phone', PNGlyph.phone),
  water('Water', PNGlyph.droplet);

  const BillCategory(this.label, this.glyph);
  final String label;

  /// A scheduled bill's mark (Upcoming Payments).
  final PNGlyph glyph;
}

enum BillType {
  prepaid('PREPAID'),
  postpaid('POSTPAID'),
  regular('REGULAR-BILL');

  const BillType(this.label);
  final String label;
}

enum FieldKind { number, text, bank, branch, cardPick, fetch, latestFetch }

/// One step of a biller's form. The flow renders steps from these, so a new
/// biller is a schema, not a screen.
class BillField {
  /// Digits only, [min]–[max] long, grouped by 4. [prefix] (+880) is shown
  /// before the digits and isn't stored.
  const BillField.number(this.key, this.label, {required this.min, required this.max, this.short, this.prefix})
    : kind = FieldKind.number;

  /// Free text, upper-cased (a card holder's name).
  const BillField.text(this.key, this.label, {this.short}) : kind = FieldKind.text, min = 1, max = 40, prefix = null;

  const BillField.bank() : this._(FieldKind.bank, 'bank', 'Bank');
  const BillField.branch() : this._(FieldKind.branch, 'branch', 'Branch');
  const BillField.cardPick() : this._(FieldKind.cardPick, 'card', 'Card');

  /// Looks the bill up with the biller and asks to confirm it.
  const BillField.fetch() : this._(FieldKind.fetch, 'fetch', 'Bill');

  /// Fetches the latest unpaid bill right after the identifying fields (no
  /// month question); any month can be picked from a year grid instead.
  const BillField.latestFetch() : this._(FieldKind.latestFetch, 'latest', 'Bill');

  const BillField._(this.kind, this.key, this.label) : min = 0, max = 0, short = null, prefix = null;

  final FieldKind kind;
  final String key;
  final String label;
  final int min;
  final int max;

  /// Label on the pinned card and receipt ("Account", "Meter").
  final String? short;
  final String? prefix;

  String get lineLabel => short ?? label;
}

/// Where the amount comes from: the fetched bill (paid in full), or typed on
/// the keypad. A credit card's is typed: its statement isn't ours to show.
enum AmountMode { fetched, entered }

class Biller {
  const Biller({
    required this.id,
    required this.name,
    required this.brand,
    required this.monogram,
    required this.category,
    required this.type,
    required this.fields,
    required this.amount,
    this.token = false,
    this.oneTimeCard = const [],
  });

  final String id;

  /// "DPDC"; [brand] is how the success headline names it ("paid to DPDC").
  final String name;
  final String brand;

  /// Letters on the white logo plate until real artwork lands.
  final String monogram;
  final BillCategory category;
  final BillType type;
  final List<BillField> fields;
  final AmountMode amount;

  /// Prepaid: success shows a recharge token.
  final bool token;

  /// Credit card: the steps for a card that isn't saved.
  final List<BillField> oneTimeCard;

  bool get isCard => category == BillCategory.creditCard;
}

const _account = BillField.number('account', 'Account number', min: 6, max: 12, short: 'Account');
const _meter = BillField.number('meter', 'Meter or account number', min: 6, max: 12, short: 'Meter');

/// Mock billers, until the biller directory API.
const billers = [
  Biller(
    id: 'dpdc_post',
    name: 'DPDC',
    brand: 'DPDC',
    monogram: 'DPDC',
    category: BillCategory.electricity,
    type: BillType.postpaid,
    fields: [_account, BillField.latestFetch()],
    amount: AmountMode.fetched,
  ),
  Biller(
    id: 'dpdc_pre',
    name: 'DPDC',
    brand: 'DPDC',
    monogram: 'DPDC',
    category: BillCategory.electricity,
    type: BillType.prepaid,
    fields: [_meter],
    amount: AmountMode.entered,
    token: true,
  ),
  Biller(
    id: 'desco_pre',
    name: 'DESCO',
    brand: 'DESCO',
    monogram: 'DESCO',
    category: BillCategory.electricity,
    type: BillType.prepaid,
    fields: [_meter],
    amount: AmountMode.entered,
    token: true,
  ),
  Biller(
    id: 'breb_pre',
    name: 'BREB (Palli Bidyut)',
    brand: 'BREB',
    monogram: 'BREB',
    category: BillCategory.electricity,
    type: BillType.prepaid,
    fields: [_meter],
    amount: AmountMode.entered,
    token: true,
  ),
  Biller(
    id: 'tinytots',
    name: 'Tiny Tots & Summerfield International',
    brand: 'Tiny Tots',
    monogram: 'Ti',
    category: BillCategory.education,
    type: BillType.regular,
    fields: [
      BillField.number('student', 'Student ID', min: 5, max: 10, short: 'Student'),
      BillField.number('mobile', 'Guardian mobile number', min: 10, max: 10, short: 'Guardian', prefix: '+880'),
      BillField.latestFetch(),
    ],
    amount: AmountMode.fetched,
  ),
  Biller(
    id: 'summerfield',
    name: 'Summerfield International School',
    brand: 'Summerfield',
    monogram: 'SIS',
    category: BillCategory.education,
    type: BillType.regular,
    fields: [
      BillField.number('student', 'Student ID', min: 5, max: 10, short: 'Student'),
      BillField.number('mobile', 'Guardian mobile number', min: 10, max: 10, short: 'Guardian', prefix: '+880'),
      BillField.latestFetch(),
    ],
    amount: AmountMode.fetched,
  ),
  Biller(
    id: 'card',
    name: 'Credit Card Bill Payment',
    brand: 'your card',
    monogram: 'CARD',
    category: BillCategory.creditCard,
    type: BillType.regular,
    fields: [BillField.cardPick()],
    oneTimeCard: [
      BillField.number('cardNumber', 'Card number', min: 16, max: 16, short: 'Card'),
      BillField.text('holder', 'Card holder’s name', short: 'Holder'),
      BillField.bank(),
      BillField.branch(),
    ],
    amount: AmountMode.entered,
  ),
  Biller(
    id: 'wasa',
    name: 'Dhaka WASA',
    brand: 'Dhaka WASA',
    monogram: 'WASA',
    category: BillCategory.water,
    type: BillType.postpaid,
    fields: [_account, BillField.latestFetch()],
    amount: AmountMode.fetched,
  ),
  Biller(
    id: 'btcl',
    name: 'BTCL',
    brand: 'BTCL',
    monogram: 'BTCL',
    category: BillCategory.phone,
    type: BillType.postpaid,
    fields: [_account, BillField.latestFetch()],
    amount: AmountMode.fetched,
  ),
  Biller(
    id: 'lic',
    name: 'LIC',
    brand: 'LIC',
    monogram: 'LIC',
    category: BillCategory.insurance,
    type: BillType.regular,
    fields: [
      BillField.number('policy', 'Policy number', min: 6, max: 12, short: 'Policy'),
      BillField.fetch(),
    ],
    amount: AmountMode.fetched,
  ),
  Biller(
    id: 'titas',
    name: 'Titas Gas',
    brand: 'Titas Gas',
    monogram: 'TGAS',
    category: BillCategory.gas,
    type: BillType.regular,
    fields: [BillField.number('customer', 'Customer number', min: 6, max: 12, short: 'Customer')],
    amount: AmountMode.entered,
  ),
  Biller(
    id: 'link3',
    name: 'Link3 Internet',
    brand: 'Link3',
    monogram: 'L3',
    category: BillCategory.internet,
    type: BillType.regular,
    fields: [BillField.number('customer', 'Customer ID', min: 5, max: 10, short: 'Customer ID')],
    amount: AmountMode.entered,
  ),
  Biller(
    id: 'infolink',
    name: 'InfoLink',
    brand: 'InfoLink',
    monogram: 'IL',
    category: BillCategory.internet,
    type: BillType.regular,
    fields: [_account, BillField.fetch()],
    amount: AmountMode.fetched,
  ),
];

Biller billerById(String id) => billers.firstWhere((b) => b.id == id);

/// A card the user has saved.
class SavedCard {
  const SavedCard({required this.network, required this.last4, required this.holder, required this.bank});
  final String network;
  final String last4;
  final String holder;
  final String bank;

  String get label => '$network •• $last4';
}

const savedCards = [
  // Your own credit card, the same one as on My Bennys' You page (Visa •• 4242 is a debit card).
  SavedCard(network: 'Mastercard', last4: '3346', holder: 'MARIAH KHATUN', bank: 'City Bank'),
];

SavedCard? savedCard(String? last4) => savedCards.where((c) => c.last4 == last4).firstOrNull;

/// Someone else's credit card, paid as a one-time card: its number, holder
/// and bank. Without a [branch] Pay Bill still asks for it.
typedef OneTimeCard = ({String number, String holder, String bank, String? branch});

/// A biller saved with its answers, so paying it skips what's known.
class SavedBiller {
  const SavedBiller({required this.nickname, required this.billerId, required this.values});
  final String nickname;
  final String billerId;
  final Map<String, String> values;

  Biller get biller => billerById(billerId);

  /// Everything a typed number can match: stored numbers and card last 4.
  Iterable<String> get searchable => values.values;
}

/// Mocked until saved billers come from the server.
const mockSavedBillers = [
  SavedBiller(nickname: 'Home', billerId: 'dpdc_post', values: {'account': '10234471'}),
  SavedBiller(nickname: 'Mom’s DPDC', billerId: 'dpdc_post', values: {'account': '55120098'}),
  SavedBiller(nickname: 'Ayaan’s school', billerId: 'tinytots', values: {'student': '20231', 'mobile': '1712345678'}),
  SavedBiller(nickname: 'Office meter', billerId: 'desco_pre', values: {'meter': '98765432'}),
];

/// The kinds on Pay Bill's first screen, in order (See all follows them).
/// A list so the client can reorder it; kinds left out are under See all.
const payBillKinds = [
  BillCategory.electricity,
  BillCategory.gas,
  BillCategory.water,
  BillCategory.internet,
  BillCategory.phone,
  BillCategory.creditCard,
  BillCategory.education,
];

/// A bill paid before: the biller and its identifying answers (one per
/// biller + account), the last amount and when.
class RecentBill {
  const RecentBill({required this.billerId, required this.values, required this.amount, required this.at});
  final String billerId;
  final Map<String, String> values;
  final int amount;
  final DateTime at;

  Biller get biller => billerById(billerId);

  /// The same biller and account as [other] (a favourite or another payment).
  bool sameBill(String id, Map<String, String> other) =>
      id == billerId && values.length == other.length && values.entries.every((e) => other[e.key] == e.value);
}

/// Mocked until payment history comes from the server: eight different
/// bills, newest first.
List<RecentBill> mockRecentBills(DateTime now) {
  RecentBill r(String id, Map<String, String> v, int amount, int daysAgo) => RecentBill(
    billerId: id,
    values: v,
    amount: amount,
    at: now.subtract(Duration(days: daysAgo)),
  );
  return [
    r('dpdc_post', {'account': '10234471'}, 1240, 3),
    r('link3', {'customer': '448120'}, 1200, 7),
    r('titas', {'customer': '22014471'}, 900, 14),
    r('card', {'card': '3346'}, 5000, 21),
    r('wasa', {'account': '70021945'}, 780, 33),
    r('dpdc_post', {'account': '55120098'}, 1650, 40),
    r('desco_pre', {'meter': '98765432'}, 500, 52),
    r('btcl', {'account': '66120034'}, 450, 65),
  ];
}

/// Bills paid this session, newest first: they top Pay Bill's Recent, even
/// for a customer who started with none.
final billSessionPaid = <RecentBill>[];

/// Billers whose name, category or type contains [query] (letters), A–Z
/// within each category.
List<Biller> matchBillers(String query, {List<Biller> from = billers}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return from;
  return [
    for (final b in from)
      if (b.name.toLowerCase().contains(q) ||
          b.category.label.toLowerCase().contains(q) ||
          b.type.label.toLowerCase().contains(q))
        b,
  ];
}

/// Saved billers whose stored account, meter, student ID, mobile or card
/// last 4 contains the typed [digits].
List<SavedBiller> matchSaved(String digits, List<SavedBiller> saved) {
  final d = digits.replaceAll(RegExp(r'\D'), '');
  if (d.isEmpty) return const [];
  return [
    for (final s in saved)
      if (s.searchable.any((v) => v.contains(d))) s,
  ];
}

// ── Months ──

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const monthNames = [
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

/// "2026-10" for October 2026.
String monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

DateTime monthDate(String key) {
  final p = key.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]));
}

/// "Oct 2026".
String monthLabel(String key) {
  final d = monthDate(key);
  return '${_months[d.month - 1]} ${d.year}';
}

/// "October".
String monthName(String key) => monthNames[monthDate(key).month - 1];

/// "Oct".
String monthShort(int month) => _months[month - 1];

/// "18 Sep".
String dayMonth(DateTime d) => '${d.day} ${_months[d.month - 1]}';

// ── Fetching a bill ──

class FetchedBill {
  const FetchedBill({
    required this.customer,
    required this.month,
    required this.due,
    required this.amount,
    this.lateFee = 0,
    this.paidOn,
  });

  final String customer;

  /// "2026-10".
  final String month;
  final DateTime due;

  /// What's paid (or was paid), late fee included.
  final int amount;
  final int lateFee;

  /// Set when this month is already paid.
  final DateTime? paidOn;

  bool get paid => paidOn != null;
}

enum MonthStatus { due, paid }

/// The latest-bill lookup: the oldest unpaid bill (null when all paid up),
/// every unpaid month oldest first, and the most recent paid bill.
typedef LatestBill = ({FetchedBill? bill, List<String> unpaid, FetchedBill? lastPaid});

/// The biller's bill lookups. Swap [MockBillDirectory] for the API.
abstract interface class BillDirectory {
  /// Can fetch the latest unpaid bill without being told the month.
  bool supportsLatest(Biller biller);

  /// Can say which months are paid and which are due (the grid's dots).
  bool supportsHistory(Biller biller);

  /// One bill: `values['month']` (this month when absent). Null when there's
  /// no bill for that account and month.
  Future<FetchedBill?> fetch(Biller biller, Map<String, String> values);

  /// Null when the account isn't found.
  Future<LatestBill?> latestUnpaid(Biller biller, Map<String, String> ids);

  /// Paid / due by month ("2026-10").
  Future<Map<String, MonthStatus>> history(Biller biller, Map<String, String> ids);
}

/// Mock bills for the last two years, stable per number:
/// - ending 0000: no such account;
/// - ending 9999: all paid up (this month's bill isn't out yet);
/// - 55120098 (Mom's DPDC): last month and this month unpaid;
/// - anything else: this month unpaid.
/// Unpaid past months carry a 5% late fee; bills are paid on the 18th.
class MockBillDirectory implements BillDirectory {
  const MockBillDirectory({
    this.delay = const Duration(milliseconds: 900),
    this.today,
    this.latest = true,
    this.historyOn = true,
  });
  final Duration delay;
  final DateTime? today;
  final bool latest;
  final bool historyOn;

  static const _names = {'10234471': 'MD. ABDUL KARIM', '55120098': 'ROKEYA BEGUM', '20231': 'AYAAN AHMED'};

  @override
  bool supportsLatest(Biller biller) => latest;

  @override
  bool supportsHistory(Biller biller) => historyOn;

  String _id(Biller biller, Map<String, String> values) =>
      biller.fields.where((f) => f.kind == FieldKind.number).map((f) => values[f.key]).firstOrNull ?? '';

  DateTime get _now => today ?? DateTime.now();

  /// Every bill the account has, by month (two years back).
  Map<String, FetchedBill> _ledger(String id) {
    if (id.isEmpty || id.endsWith('0000')) return const {};
    final now = _now;
    final cur = DateTime(now.year, now.month);
    final unpaid = <String>{
      if (id == '55120098') ...[
        monthKey(DateTime(cur.year, cur.month - 1)),
        monthKey(cur),
      ] else if (!id.endsWith('9999'))
        monthKey(cur),
    };
    final seed = id.codeUnits.fold<int>(7, (a, c) => (a * 31 + c) % 1000003);
    final base = id == '10234471' ? 1350 : 600 + (seed % 40) * 50;
    return {
      for (var i = id.endsWith('9999') ? 1 : 0; i < 24; i++)
        for (final m in [DateTime(cur.year, cur.month - i)])
          monthKey(m): () {
            final due = unpaid.contains(monthKey(m));
            final late = due && i > 0 ? (base * .05).round() : 0;
            final paidOn = DateTime(m.year, m.month, 18);
            return FetchedBill(
              customer: _names[id] ?? 'MD. RAFIQUL HASAN',
              month: monthKey(m),
              due: DateTime(m.year, m.month + 1, 10),
              amount: base + late,
              lateFee: late,
              paidOn: due ? null : (paidOn.isAfter(now) ? now : paidOn),
            );
          }(),
    };
  }

  @override
  Future<FetchedBill?> fetch(Biller biller, Map<String, String> values) async {
    await Future<void>.delayed(delay);
    return _ledger(_id(biller, values))[values['month'] ?? monthKey(_now)];
  }

  @override
  Future<LatestBill?> latestUnpaid(Biller biller, Map<String, String> ids) async {
    await Future<void>.delayed(delay);
    final ledger = _ledger(_id(biller, ids));
    if (ledger.isEmpty) return null;
    final months = ledger.keys.toList()..sort();
    final unpaid = [
      for (final m in months)
        if (!ledger[m]!.paid) m,
    ];
    final lastPaid = months.reversed.map((m) => ledger[m]!).where((b) => b.paid).firstOrNull;
    return (bill: unpaid.isEmpty ? null : ledger[unpaid.first], unpaid: unpaid, lastPaid: lastPaid);
  }

  @override
  Future<Map<String, MonthStatus>> history(Biller biller, Map<String, String> ids) async {
    await Future<void>.delayed(delay ~/ 2);
    return {
      for (final e in _ledger(_id(biller, ids)).entries) e.key: e.value.paid ? MonthStatus.paid : MonthStatus.due,
    };
  }
}
