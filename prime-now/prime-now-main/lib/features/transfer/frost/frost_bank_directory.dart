import '../../beneficiary/frost_bene_data.dart';
import '../../history/frost_history_data.dart';
import 'frost_other_steps.dart';

/// One branch of a bank, with its 9-digit routing number:
/// bank code (3) · district (2) · branch (3) · check digit (1).
class FrostBranch {
  const FrostBranch(this.name, this.routing);

  final String name;
  final String routing;

  /// How a beneficiary stores it: "Gulshan Avenue · Routing 060261726".
  String get text => '$name · Routing $routing';

  /// Back from [text].
  static FrostBranch? parse(String? s) {
    if (s == null || !s.contains(' · Routing ')) return null;
    final p = s.split(' · Routing ');
    return FrostBranch(p.first, p.last);
  }

  @override
  bool operator ==(Object other) => other is FrostBranch && other.routing == routing;

  @override
  int get hashCode => routing.hashCode;
}

/// Demo bank codes until the Bangladesh Bank routing directory API.
const _bankCodes = {
  'AB Bank': '020',
  'Bank Asia': '070',
  'BRAC Bank': '060',
  'City Bank': '225',
  'Dutch-Bangla Bank': '090',
  'Eastern Bank': '095',
  'Islami Bank': '125',
  'Mutual Trust Bank': '145',
  'HSBC': '165',
  'Citibank': '040',
  'Dhaka Bank': '085',
  'Jamuna Bank': '130',
  'One Bank': '105',
  'Pubali Bank': '175',
  'Sonali Bank': '200',
  'Standard Chartered': '215',
  'Trust Bank': '240',
  'United Commercial Bank': '245',
};

String frostBankCode(FrostInst bank) => _bankCodes[bank.name] ?? '999';

/// Demo branch areas, with their district codes.
const _areas = [
  ('Gulshan Avenue', '26'),
  ('Gulshan 1', '26'),
  ('Banani', '26'),
  ('Mohakhali', '26'),
  ('Motijheel', '27'),
  ('Dilkusha', '27'),
  ('Dhanmondi', '26'),
  ('Kawran Bazar', '26'),
  ('Farmgate', '26'),
  ('Mirpur 1', '26'),
  ('Mirpur 10', '26'),
  ('Uttara', '26'),
  ('Bashundhara', '26'),
  ('Badda', '26'),
  ('Elephant Road', '26'),
  ('Islampur', '27'),
  ('Savar', '26'),
  ('Gazipur', '33'),
  ('Narayanganj', '67'),
  ('Agrabad, Chattogram', '15'),
  ('Nasirabad, Chattogram', '15'),
  ('Zindabazar, Sylhet', '91'),
  ('Khulna', '47'),
  ('Rajshahi', '81'),
  ('Bogura', '10'),
  ('Cumilla', '19'),
  ('Mymensingh', '61'),
  ('Rangpur', '85'),
  ('Barishal', '06'),
];

final _cache = <String, List<FrostBranch>>{};

/// Every branch of [bank] (demo).
List<FrostBranch> frostBranchesOf(FrostInst bank) => _cache.putIfAbsent(bank.name, () {
  final code = frostBankCode(bank);
  return [
    for (var i = 0; i < _areas.length; i++)
      () {
        final base = '$code${_areas[i].$2}${(i * 7 + 26).toString().padLeft(3, '0')}';
        final check = base.split('').fold<int>(0, (s, c) => s + int.parse(c)) % 10;
        return FrostBranch(_areas[i].$1, '$base$check');
      }(),
  ];
});

/// [bank]'s branch in [area] (demo data).
FrostBranch frostBranchIn(FrostInst bank, String area) => frostBranchesOf(bank).firstWhere((b) => b.name == area);

/// What the branch field suggests for [query]: names that start with it
/// first, then names that contain it; digits match the routing number.
List<FrostBranch> frostBranchSuggestions(FrostInst bank, String query, {int max = 5}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  final all = frostBranchesOf(bank);
  if (RegExp(r'^\d+$').hasMatch(q)) {
    return all.where((b) => b.routing.startsWith(q)).take(max).toList();
  }
  bool starts(FrostBranch b) => b.name.toLowerCase().split(RegExp(r'[ ,]+')).any((w) => w.startsWith(q));
  final first = all.where((b) => b.name.toLowerCase().startsWith(q) || starts(b));
  final rest = all.where((b) => !first.contains(b) && b.name.toLowerCase().contains(q));
  return [...first, ...rest].take(max).toList();
}

/// The four banks for "Which bank?"'s top row: the ones this user saves and
/// sends to most (each saved beneficiary and each transfer counts one; a tie
/// goes to the most recent). Short of four, popular banks fill the row.
/// [yours] is false when there is no usage yet.
({List<FrostInst> banks, bool yours}) frostBankShortcuts({List<FrostTxn>? history, DateTime? now}) {
  final score = <String, int>{};
  final last = <String, DateTime>{};
  void hit(String bank, DateTime? at) {
    score[bank] = (score[bank] ?? 0) + 1;
    final t = at ?? DateTime(2000);
    if (last[bank] == null || t.isAfter(last[bank]!)) last[bank] = t;
  }

  for (final b in frostBenes.ofKind(BeneKind.otherBank)) {
    hit(b.inst!.name, b.added);
  }
  for (final t in history ?? demoHistory(now)) {
    if (t.bank != null && !t.incoming && t.status != HStatus.failed) hit(t.bank!, t.date);
  }
  final used = [for (final n in score.keys) ?frostAllBanks.where((b) => b.name == n).firstOrNull]
    ..sort((a, b) {
      final s = score[b.name]!.compareTo(score[a.name]!);
      return s != 0 ? s : last[b.name]!.compareTo(last[a.name]!);
    });
  final top = used.take(4).toList();
  for (final p in frostPopularBanks) {
    if (top.length >= 4) break;
    if (!top.contains(p)) top.add(p);
  }
  return (banks: top, yours: used.isNotEmpty);
}
