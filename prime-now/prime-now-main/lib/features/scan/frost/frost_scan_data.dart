import 'package:flutter/painting.dart';
import 'package:hugeicons/hugeicons.dart';

/// One of the user's accounts as a My QR tile. DEMO data (prototype `QA`).
/// [name] may hold {bank}, replaced by the brand's bank name.
class FrostQrAccount {
  const FrostQrAccount(this.name, this.no, this.a, this.b);
  final String name;
  final String no;

  /// The tile's two tints (prototype `--a`, `--b`).
  final Color a;
  final Color b;
}

const frostQrAccounts = [
  FrostQrAccount('Smart Savers', '1209 4400 4135', Color(0xFF6A63D6), Color(0xFF2C2A78)),
  FrostQrAccount('{bank} Savers', '1209 4400 0009', Color(0xFFA8445F), Color(0xFF4D1222)),
  FrostQrAccount('Current Account', '1209 4400 7720', Color(0xFFC0904F), Color(0xFF5E3F1A)),
];

/// Initials in the middle of every QR (the demo user's, "Mariah Khatun").
const frostQrInitials = 'MK';

/// The demo merchant behind the scanner's QR (prototype: Starbucks, Gulshan 2).
const frostMerchantName = 'Starbucks';
const frostMerchantPlace = 'Gulshan 2, Dhaka';

/// Quick amounts on the pay sheet.
const frostScanChips = [250, 500, 1000, 2000];

/// ৳ with Indian grouping and 2 decimals, as the prototype's `fmt`: 1,50,000.00.
String fmtPaisa(double v) {
  final s = v.toStringAsFixed(2);
  final dot = s.indexOf('.');
  final whole = s.substring(0, dot);
  final frac = s.substring(dot);
  if (whole.length <= 3) return s;
  final last3 = whole.substring(whole.length - 3);
  var rest = whole.substring(0, whole.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${parts.join(',')},$last3$frac';
}

/// A finished Scan & Pay payment.
class FrostScanReceipt {
  FrostScanReceipt({required this.amount, required this.from, required this.reference, required this.when});
  final double amount;

  /// "Smart Savers ••4135".
  final String from;
  final String reference;
  final DateTime when;

  /// Prototype: "QR" + the last 8 digits of the unix time in seconds.
  static String refFor(DateTime t) =>
      'QR${(t.millisecondsSinceEpoch ~/ 1000).toString().padLeft(10, '0').substring(2)}';

  /// "29 Nov 2026, 03:40 PM".
  String get stamp {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final h = when.hour % 12 == 0 ? 12 : when.hour % 12;
    return '${when.day} ${m[when.month - 1]} ${when.year}, ${h.toString().padLeft(2, '0')}:${when.minute.toString().padLeft(2, '0')} ${when.hour < 12 ? 'AM' : 'PM'}';
  }
}

/// A line in the Scan & Pay history sheet.
class FrostScanHistoryItem {
  const FrostScanHistoryItem({
    required this.title,
    required this.name,
    this.suffix = '',
    required this.sub,
    this.amount,
    this.note,
  });

  /// "Fund transferred to " + [name] (bold) + [suffix].
  final String title;
  final String name;
  final String suffix;
  final String sub;
  final String? amount;
  final String? note;

  /// The line's icon: a person added, money sent, or a QR payment.
  List<List<dynamic>> get icon => note == 'QR payment'
      ? HugeIcons.strokeRoundedQrCode
      : amount != null
      ? HugeIcons.strokeRoundedArrowUpRight01
      : HugeIcons.strokeRoundedUserAdd01;
}

/// Seed history, DEMO (prototype `#qlist`).
const frostScanHistorySeed = [
  FrostScanHistoryItem(title: '', name: 'Salman Desh', suffix: ' added as a beneficiary', sub: '2025-02-21, 03:29 pm'),
  FrostScanHistoryItem(
    title: 'Fund transferred to ',
    name: 'Salman Desh',
    sub: '2025-02-21, 03:29 pm',
    amount: '- ৳ 500.00',
    note: 'Sent',
  ),
];
