import 'package:flutter/painting.dart';

/// Mobile operators in Bangladesh. [mark] is the monogram on the white logo
/// plate until real artwork lands.
enum Operator {
  gp('Grameenphone', 'GP'),
  robi('Robi', 'ROBI'),
  banglalink('Banglalink', 'BL'),
  airtel('Airtel', 'AIRTEL'),
  teletalk('Teletalk', 'TT');

  const Operator(this.label, this.mark);
  final String label;
  final String mark;
}

/// What kind of connection a number is.
enum ConnType {
  prepaid('Prepaid', 'Pay as you go'),
  postpaid('Postpaid', 'Monthly bill'),

  /// GP's digital SIM; offered only for Grameenphone numbers.
  skitto('Skitto', 'GP digital SIM');

  const ConnType(this.label, this.hint);
  final String label;
  final String hint;

  bool get packs => this != postpaid;
}

/// Top-up rules. Mocked until they come from the server.
abstract final class TopUpConfig {
  /// Number prefix → operator. A suggestion only: numbers can be ported.
  static const prefixes = {
    '013': Operator.gp,
    '017': Operator.gp,
    '018': Operator.robi,
    '014': Operator.banglalink,
    '019': Operator.banglalink,
    '016': Operator.airtel,
    '015': Operator.teletalk,
  };

  /// Recharge limits per operator (৳).
  static const range = {
    Operator.gp: (min: 20, max: 1000),
    Operator.robi: (min: 20, max: 1000),
    Operator.banglalink: (min: 20, max: 1000),
    Operator.airtel: (min: 20, max: 1000),
    Operator.teletalk: (min: 20, max: 1000),
  };

  /// The amount tiles.
  static const quickAmounts = [20, 50, 100, 200, 500, 1000];

  /// Tagged "Popular" when there's no last amount for the number.
  static const popular = 100;

  static const mobileLength = 11;
}

// ── Numbers ──

/// A mobile number as typed or pasted, as 01XXXXXXXXX: +880, 880, spaces and
/// dashes go; a leading 1 gets its 0.
String normalizeMobile(String input) {
  var d = input.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('880')) d = d.substring(3);
  if (d.startsWith('1') && d.length <= 10) d = '0$d';
  return d;
}

/// The operator a number's prefix suggests, or null when it isn't a valid
/// Bangladeshi mobile number.
Operator? detectOperator(String number) {
  final n = normalizeMobile(number);
  if (n.length != TopUpConfig.mobileLength) return null;
  return TopUpConfig.prefixes[n.substring(0, 3)];
}

/// "01795 942968".
String formatMobile(String number) {
  final n = normalizeMobile(number);
  return n.length <= 5 ? n : '${n.substring(0, 5)} ${n.substring(5)}';
}

// ── People ──

/// Someone to top up: you, a favourite, a recent number or a contact.
class TopUpPerson {
  const TopUpPerson({
    required this.name,
    required this.number,
    required this.color,
    this.operator,
    this.type,
    this.lastAmount,
    this.daysAgo,
    this.isMe = false,
  });

  final String name;

  /// 01XXXXXXXXX.
  final String number;
  final Color color;

  /// Known when topped up before; contacts only have a number.
  final Operator? operator;
  final ConnType? type;
  final int? lastAmount;
  final int? daysAgo;
  final bool isMe;

  String get initials => isMe ? 'ME' : name.split(' ').take(2).map((p) => p[0]).join().toUpperCase();

  String get when => switch (daysAgo) {
    null => '',
    0 => 'today',
    1 => 'yesterday',
    final d when d < 7 => '${d}d ago',
    final d when d < 31 => '${d ~/ 7}w ago',
    final d => '${d ~/ 30}mo ago',
  };
}

/// The signed-in user's own number (from the profile).
const myNumber = TopUpPerson(
  name: 'My number',
  number: '01795942968',
  color: Color(0xFFB9E894),
  operator: Operator.gp,
  type: ConnType.prepaid,
  lastAmount: 200,
  daysAgo: 6,
  isMe: true,
);

/// Mocked until saved numbers come from the server.
const mockTopUpFavorites = [
  TopUpPerson(
    name: 'Ammu',
    number: '01713556600',
    color: Color(0xFFFFC2D6),
    operator: Operator.gp,
    type: ConnType.prepaid,
    lastAmount: 500,
    daysAgo: 12,
  ),
  TopUpPerson(
    name: 'Rubel Mia',
    number: '01819556677',
    color: Color(0xFFFFD3A8),
    operator: Operator.robi,
    type: ConnType.prepaid,
    lastAmount: 100,
    daysAgo: 20,
  ),
];

const mockTopUpRecent = [
  TopUpPerson(
    name: 'Sumaiya Rahman',
    number: '01899887766',
    color: Color(0xFFFFB3C7),
    operator: Operator.robi,
    type: ConnType.prepaid,
    lastAmount: 200,
    daysAgo: 1,
  ),
  TopUpPerson(
    name: 'Shuvo Ahmed',
    number: '01911334455',
    color: Color(0xFFD7C4FF),
    operator: Operator.banglalink,
    type: ConnType.prepaid,
    lastAmount: 100,
    daysAgo: 3,
  ),
  TopUpPerson(
    name: 'Nasrin Sultana',
    number: '01612778899',
    color: Color(0xFFBFE3FF),
    operator: Operator.airtel,
    type: ConnType.postpaid,
    lastAmount: 300,
    daysAgo: 9,
  ),
  TopUpPerson(
    name: 'Office phone',
    number: '01552001122',
    color: Color(0xFFC8E6A0),
    operator: Operator.teletalk,
    type: ConnType.prepaid,
    lastAmount: 50,
    daysAgo: 35,
  ),
];

/// The phone book, once the user allows contacts. Swap [MockContacts] for the
/// iOS contacts plugin.
abstract interface class ContactsSource {
  Future<bool> requestAccess();
  Future<List<TopUpPerson>> all();
}

class MockContacts implements ContactsSource {
  const MockContacts();

  @override
  Future<bool> requestAccess() async => true;

  @override
  Future<List<TopUpPerson>> all() async => const [
    TopUpPerson(name: 'Abir Hossain', number: '01845223190', color: Color(0xFFFFD59E)),
    TopUpPerson(name: 'Farhana Akter', number: '01334556677', color: Color(0xFF9EE6C4)),
    TopUpPerson(name: 'Imran Kabir', number: '01412345678', color: Color(0xFFB0C4FF)),
    TopUpPerson(name: 'Mitu Akter', number: '01710099882', color: Color(0xFFFFB3C7)),
    TopUpPerson(name: 'Tanvir Rahman', number: '01656789012', color: Color(0xFFA8E6E0)),
  ];
}

/// People whose name contains [query] (letters), or whose number contains
/// the typed digits.
List<TopUpPerson> matchPeople(List<TopUpPerson> people, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return people;
  final digits = RegExp(r'^[\d\s+-]+$').hasMatch(q);
  if (digits) {
    final d = normalizeMobile(q).replaceFirst(RegExp(r'^0'), '');
    return [
      for (final p in people)
        if (p.number.contains(d)) p,
    ];
  }
  return [
    for (final p in people)
      if (p.name.toLowerCase().contains(q)) p,
  ];
}

// ── Packs ──

enum PackKind {
  amount('Amount'),
  internet('Internet'),
  minutes('Minutes'),
  offers('Offers');

  const PackKind(this.label);
  final String label;
}

class Pack {
  const Pack({
    required this.id,
    required this.kind,
    required this.title,
    required this.days,
    required this.price,
    this.tag,
  });

  final String id;
  final PackKind kind;

  /// "10 GB", "300 min", "15 GB + 300 min".
  final String title;
  final int days;
  final int price;

  /// "Best value", "Combo".
  final String? tag;

  String get validity => days == 1 ? '1 day' : '$days days';

  /// "Internet pack", "Minutes pack", "Offer".
  String get kindLabel => switch (kind) {
    PackKind.internet => 'Internet pack',
    PackKind.minutes => 'Minutes pack',
    _ => 'Offer',
  };
}

/// The validity filters for [packs]: All, then each distinct validity.
List<int?> validityFilters(List<Pack> packs) => [
  null,
  ...({for (final p in packs) p.days}.toList()..sort()),
];

/// Operator packs. Swap [MockTopUpDirectory] for the API.
abstract interface class TopUpDirectory {
  Future<List<Pack>> packs(Operator operator);
}

/// The same pack ladder for every operator, priced slightly differently.
class MockTopUpDirectory implements TopUpDirectory {
  const MockTopUpDirectory({this.delay = const Duration(milliseconds: 400)});
  final Duration delay;

  @override
  Future<List<Pack>> packs(Operator operator) async {
    await Future<void>.delayed(delay);
    return mockPacks(operator);
  }
}

/// The mock pack ladder for [operator] (prices are MOCK until the operators'
/// catalogue API).
List<Pack> mockPacks(Operator operator) {
  final k = operator.index * 2;
  final o = operator.name;
  return [
    Pack(id: '$o-i1', kind: PackKind.internet, title: '1 GB', days: 1, price: 24 + k),
    Pack(id: '$o-i3', kind: PackKind.internet, title: '3 GB', days: 3, price: 69 + k),
    Pack(id: '$o-i7', kind: PackKind.internet, title: '5 GB', days: 7, price: 148 + k),
    Pack(id: '$o-i30', kind: PackKind.internet, title: '10 GB', days: 30, price: 298 + k, tag: 'Best value'),
    Pack(id: '$o-i30b', kind: PackKind.internet, title: '25 GB', days: 30, price: 499 + k),
    Pack(id: '$o-m3', kind: PackKind.minutes, title: '40 min', days: 3, price: 33 + k),
    Pack(id: '$o-m7', kind: PackKind.minutes, title: '100 min', days: 7, price: 78 + k),
    Pack(id: '$o-m30', kind: PackKind.minutes, title: '300 min', days: 30, price: 248 + k, tag: 'Best value'),
    Pack(id: '$o-o7', kind: PackKind.offers, title: '3 GB + 100 min', days: 7, price: 189 + k, tag: 'Combo'),
    Pack(id: '$o-o30', kind: PackKind.offers, title: '15 GB + 300 min', days: 30, price: 599 + k, tag: 'Combo'),
  ];
}

/// A mock pack by its id ("gp-i30").
Pack? mockPackById(String id) {
  final op = Operator.values.where((o) => id.startsWith('${o.name}-')).firstOrNull;
  return op == null ? null : mockPacks(op).where((p) => p.id == id).firstOrNull;
}

/// What the app remembers per number after a successful top-up.
typedef KnownNumber = ({Operator operator, ConnType type, int lastAmount});

/// In memory until top-up history has an API.
final topUpMemory = <String, KnownNumber>{};
