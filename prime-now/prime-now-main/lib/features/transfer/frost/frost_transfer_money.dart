import 'package:hugeicons/hugeicons.dart';

import '../../account/frost/frost_account_data.dart' as ad;
import '../../history/frost_ledger.dart';

/// 20,00,000: Bangladeshi grouping (last three, then pairs).
String fmtTaka(int n) {
  final s = n.toString();
  if (s.length <= 3) return s;
  final head = s.substring(0, s.length - 3), tail = s.substring(s.length - 3);
  final b = StringBuffer();
  for (var i = 0; i < head.length; i++) {
    if (i > 0 && (head.length - i) % 2 == 0) b.write(',');
    b.write(head[i]);
  }
  return '$b,$tail';
}

const _ones = [
  '', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve', //
  'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen',
];
const _tens = ['', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety'];

String _w2(int n) => n < 20 ? _ones[n] : _tens[n ~/ 10] + (n % 10 != 0 ? '-${_ones[n % 10]}' : '');

String _w3(int n) {
  final h = n >= 100 ? '${_ones[n ~/ 100]} hundred${n % 100 != 0 ? ' ' : ''}' : '';
  return h + (n % 100 != 0 ? _w2(n % 100) : '');
}

String _raw(int n) {
  final parts = <String>[];
  for (final (v, label) in [(10000000, 'crore'), (100000, 'lakh'), (1000, 'thousand')]) {
    final q = n ~/ v;
    if (q != 0) {
      parts.add('${q >= 100 ? _raw(q) : _w2(q)} $label');
      n %= v;
    }
  }
  if (n != 0) parts.add(_w3(n));
  return parts.join(' ');
}

/// "Ten thousand taka only"; empty for zero.
String takaInWords(int n) {
  if (n == 0) return '';
  final s = _raw(n);
  return '${s[0].toUpperCase()}${s.substring(1)} taka only';
}

/// 1% of the amount, mirroring the design's ৳100 on ৳10,000. Swap for the
/// bank's real fee rules.
int transferFee(int amount) => (amount * 0.01).round();

/// A repeating transfer: how often, from when, until when.
class FrostSchedule {
  const FrostSchedule({required this.frequency, required this.start, required this.end});

  final String frequency;
  final DateTime start;
  final DateTime end;

  static const _m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  /// "Monthly, Jan - Mar".
  String get summary => '$frequency, ${_m[start.month - 1]} - ${_m[end.month - 1]}';

  /// "27 Jun 2026".
  static String day(DateTime d) => '${d.day} ${_m[d.month - 1]} ${d.year}';
}

/// An account or card the money can leave from.
class FrostAccount {
  const FrostAccount({
    required this.name,
    required this.no,
    required int balance,
    required this.type,
    required this.icon,
    this.isCard = false,
  }) : _seed = balance;

  final String name;
  final String no;
  final int _seed;

  /// Live: the seeded balance and everything the ledger booked since.
  int get balance => FrostLedger.instance.adjust(no, _seed.toDouble()).round();
  final String type;
  final List<List<dynamic>> icon;
  final bool isCard;

  /// "Smart Savers ••4135".
  String get label => '$name ••$no';
}

/// Demo accounts (Figma 11 / 12) until the accounts API.
final frostAccounts = [
  for (final a in ad.frostAccounts)
    FrostAccount(
      name: a.name,
      no: a.last4,
      balance: a.seed.round(),
      type: a.name == 'Current' ? 'Current' : 'Savings',
      icon: HugeIcons.strokeRoundedBank,
    ),
];

final frostCards = [
  FrostAccount(
    name: 'Prepaid VISA',
    no: '8080',
    balance: 12400,
    type: 'Prepaid card*',
    icon: HugeIcons.strokeRoundedCreditCard,
    isCard: true,
  ),
];
