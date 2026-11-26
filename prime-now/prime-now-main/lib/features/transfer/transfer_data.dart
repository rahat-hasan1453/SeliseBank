import 'package:flutter/painting.dart';

import 'bank_data.dart';
import 'account_directory.dart' show accountHolder;

/// The user's own bank. Prime NOW is Prime Bank's app: "Prime NOW" is the
/// brand, "Prime Bank" is the bank name shown on accounts and transfers.
const ownBank = 'Prime Bank';

/// Prime NOW accounts, listed as their own bank on "Which bank?". Same bank
/// group as [ownBank]: instant, no speed to pick, names looked up.
const primeNow = 'Prime NOW';

/// Transfers that stay inside Prime Bank (Prime Bank or Prime NOW).
bool isOwnBank(String? bank) => bank == ownBank || bank == primeNow;

/// A bank name as received (QR, pasted details): the app's brand name means
/// the own bank.
String normalizeBank(String bank) => bank.trim().toLowerCase() == 'prime now' ? ownBank : bank;

/// Mobile wallets (MFS). A wallet number is the 11-digit phone number.
const bkash = 'bKash';
const nagad = 'Nagad';
const wallets = [
  bkash,
  nagad,
  'OK Wallet',
  'Rocket',
  'Islamic Wallet',
  'mCash',
  'SureCash',
  'Trust Axiata Pay - TAP',
  'UPay',
];
bool isWallet(String? bank) => wallets.contains(bank);

/// Each wallet's mark in assets/transfer, and how much larger than a square
/// mark it draws: wide and tall marks fill less of the tile at the same box.
const _walletMarks = <String, (String, double)>{
  bkash: ('bkash', 1),
  nagad: ('nagad', 1),
  'OK Wallet': ('ok_wallet', 1.25),
  'Rocket': ('rocket', 1.25),
  'Islamic Wallet': ('islamic_wallet', 1),
  'mCash': ('mcash', 1.25),
  'SureCash': ('surecash', 1),
  'Trust Axiata Pay - TAP': ('tap', 1),
  'UPay': ('upay', 1.1),
};

String walletAsset(String wallet) => 'assets/transfer/${_walletMarks[wallet]!.$1}.svg';
double walletMarkScale(String wallet) => _walletMarks[wallet]!.$2;

/// A Bangladesh mobile number (a wallet's account number): 11 digits, 01….
bool isMobileNumber(String digits) => RegExp(r'^01[3-9]\d{8}$').hasMatch(digits);

/// The digits of a number typed into Q1. A mobile number's country code is
/// dropped ("+880 1912-345678" and "8801912345678" → "01912345678"); nothing
/// else is touched, so bank account numbers stay as typed.
String numberDigits(String text) {
  final d = digitsOf(text);
  if (text.trimLeft().startsWith('+')) {
    // International: only +880 numbers are understood; "+8", "+88" are still being typed.
    if (d.startsWith('880')) return '0${d.substring(3)}';
    return '880'.startsWith(d) ? '' : d;
  }
  return RegExp(r'^8801[3-9]').hasMatch(d) ? d.substring(2) : d;
}

/// Starts like a mobile number (013–019) and isn't longer than one.
bool isMobileShaped(String digits) => RegExp(r'^01[3-9]\d{0,8}$').hasMatch(digits);

/// "01689 998769": a mobile number as people write it (5 + 6).
String phoneGroup(String digits) =>
    digits.length == 11 ? '${digits.substring(0, 5)} ${digits.substring(5)}' : group4(digits);

/// The number as shown on a card: the full mobile number for wallets, the
/// account grouped in 4s for banks.
String accountDisplay(String digits, String? bank) => isWallet(bank) ? phoneGroup(digits) : group4(digits);

/// Which saved people Q1 shows when opened from a Home shortcut.
enum ContactFilter {
  favorites('Favorites'),
  bkash('bKash'),
  nagad('Nagad'),
  bank('Bank'),

  /// The Large widget's Wallet chip: people on any wallet.
  anyWallet('Wallet');

  const ContactFilter(this.label);
  final String label;

  /// Title of the filtered list ("bKash contacts").
  String get title => this == favorites ? 'Favorites' : '$label contacts';

  bool matches(Favorite f) => switch (this) {
    favorites => true,
    // The wallet's name is the label ("bKash", "Nagad").
    bkash || nagad => f.bank == label,
    bank => !isWallet(f.bank),
    anyWallet => isWallet(f.bank),
  };

  /// The wallet a bKash / Nagad shortcut sends to (its number is a mobile number).
  String? get wallet => this == bkash || this == nagad ? label : null;

  /// The filter a Home shortcut's action names, if any.
  static ContactFilter? fromAction(String? action) => values.where((v) => v.label == action).firstOrNull;
}

/// Where the recipient came from; shown on the To card.
enum ToSource {
  favorite('favorites'),
  typed('typed'),
  paste('via paste'),
  qr('via QR');

  const ToSource(this.label);
  final String label;
}

/// A saved person. Favourites are already verified.
class Favorite {
  const Favorite({
    required this.name,
    required this.account,
    required this.bank,
    required this.color,
    required this.lastAmount,
    this.daysAgo = 0,
  });

  final String name;
  final String account;
  final String bank;
  final Color color;
  final int lastAmount;

  /// When they were last paid ("2d ago").
  final int daysAgo;

  String get when => switch (daysAgo) {
    0 => 'today',
    1 => 'yesterday',
    < 7 => '${daysAgo}d ago',
    < 31 => '${daysAgo ~/ 7}w ago',
    _ => '${daysAgo ~/ 30}mo ago',
  };

  String get firstName => name.split(' ').first;
  String get initials => name.split(' ').take(2).map((p) => p[0]).join().toUpperCase();
  String get last4 => account.substring(account.length - 4);
}

/// Mocked until the beneficiaries API lands.
const mockFavorites = [
  Favorite(name: 'Rafi Hasan', account: '29012230004410', bank: ownBank, color: Color(0xFFB9A7FF), lastAmount: 500),
  Favorite(
    name: 'Mitu Akter',
    account: '15010099882231',
    bank: 'BRAC Bank',
    color: Color(0xFFFFB3C7),
    lastAmount: 1200,
  ),
  Favorite(name: 'Sohel Rana', account: '29012230007788', bank: ownBank, color: Color(0xFF9EE6C4), lastAmount: 250),
  Favorite(
    name: 'Nabila Islam',
    account: '10470012345566',
    bank: 'City Bank',
    color: Color(0xFFFFD59E),
    lastAmount: 3000,
  ),
  Favorite(
    name: 'Arif Khan',
    account: '20501020334455',
    bank: 'Dutch-Bangla Bank',
    color: Color(0xFF9ED8FF),
    lastAmount: 800,
  ),
  Favorite(name: 'Tania Sultana', account: '29012230001122', bank: ownBank, color: Color(0xFFF5B0F0), lastAmount: 1500),
  Favorite(name: 'Ammu', account: '01713556600', bank: bkash, color: Color(0xFFFFC2D6), lastAmount: 2000),
  Favorite(name: 'Rubel Mia', account: '01819556677', bank: nagad, color: Color(0xFFFFD3A8), lastAmount: 700),
];

/// Accounts paid before, most recent first: Bennys' accounts and people
/// who aren't saved yet.
const mockRecent = [
  Favorite(
    name: 'Mitu Akter',
    account: '15010099882231',
    bank: 'BRAC Bank',
    color: Color(0xFFFFB3C7),
    lastAmount: 1200,
    daysAgo: 1,
  ),
  Favorite(
    name: 'Karim Uddin',
    account: '20501020119621',
    bank: 'Dutch-Bangla Bank',
    color: Color(0xFFC8E6A0),
    lastAmount: 150,
    daysAgo: 2,
  ),
  Favorite(name: 'Ammu', account: '01713556600', bank: bkash, color: Color(0xFFFFC2D6), lastAmount: 2000, daysAgo: 3),
  Favorite(
    name: 'Joy Das',
    account: '29012230008812',
    bank: ownBank,
    color: Color(0xFFB0C4FF),
    lastAmount: 650,
    daysAgo: 5,
  ),
  Favorite(
    name: 'Nabila Islam',
    account: '01922345566',
    bank: bkash,
    color: Color(0xFFFFD59E),
    lastAmount: 500,
    daysAgo: 6,
  ),
  Favorite(
    name: 'Shuvo Ahmed',
    account: '01911334455',
    bank: bkash,
    color: Color(0xFFD7C4FF),
    lastAmount: 300,
    daysAgo: 8,
  ),
  Favorite(
    name: 'Nasrin Sultana',
    account: '01612778899',
    bank: nagad,
    color: Color(0xFFBFE3FF),
    lastAmount: 1000,
    daysAgo: 9,
  ),
  Favorite(
    name: 'Arif Khan',
    account: '20501020334455',
    bank: 'Dutch-Bangla Bank',
    color: Color(0xFF9ED8FF),
    lastAmount: 800,
    daysAgo: 11,
  ),
  Favorite(
    name: 'Shapla Begum',
    account: '15010099004410',
    bank: 'BRAC Bank',
    color: Color(0xFFFFC8A8),
    lastAmount: 2200,
    daysAgo: 12,
  ),
  Favorite(
    name: 'Mahin Chowdhury',
    account: '10470012347731',
    bank: 'City Bank',
    color: Color(0xFFA8E6E0),
    lastAmount: 4000,
    daysAgo: 40,
  ),
];

/// What the Q1 field holds, from its text alone (no mode switch).
enum QueryKind {
  empty,

  /// Has letters: search people by name or bank.
  name,

  /// 1–4 digits: match people's last 4.
  last4,

  /// 5–9 digits: too short for an account; hint, plus matches.
  partial,

  /// 5–10 digits of a mobile number (013–019…): hint with the count.
  mobilePartial,

  /// A complete mobile number: a wallet number to send to.
  mobile,

  /// 10–16 digits: an account number to send to.
  account,

  /// 17+ digits: too long.
  tooLong,
}

QueryKind classifyQuery(String text) {
  final t = text.trim();
  if (t.isEmpty) return QueryKind.empty;
  if (RegExp(r'[^\d\s\-+()]').hasMatch(t)) return QueryKind.name;
  final digits = numberDigits(t);
  final n = digits.length;
  if (n == 0) return QueryKind.empty;
  if (n <= 4) return QueryKind.last4;
  // A 10-digit 013–019 number is a mobile number still being typed, not an account.
  if (isMobileShaped(digits)) return n == 11 ? QueryKind.mobile : QueryKind.mobilePartial;
  if (n <= 9) return QueryKind.partial;
  if (n <= 16) return QueryKind.account;
  return QueryKind.tooLong;
}

/// People matching [text]: by name or bank for letters (case-insensitive),
/// by the last digits typed against each account's last 4 otherwise.
List<Favorite> matchPeople(List<Favorite> people, String text) {
  final kind = classifyQuery(text);
  if (kind == QueryKind.empty) return people;
  if (kind == QueryKind.name) {
    final q = text.trim().toLowerCase();
    return people.where((p) => p.name.toLowerCase().contains(q) || p.bank.toLowerCase().contains(q)).toList();
  }
  final d = numberDigits(text);
  final tail = d.length <= 4 ? d : d.substring(d.length - 4);
  return people.where((p) => p.last4.contains(tail)).toList();
}

/// Account-holder name lookup, from the mock account directory: its holder,
/// or null when the number isn't anyone's (Prime NOW / Prime Bank only).
Future<String?> lookupName(String account, String bank) async {
  await Future<void>.delayed(const Duration(milliseconds: 350));
  return accountHolder(account, bank);
}

/// Fee for each speed (৳).
const instantFee = 10;

/// Digits only.
String digitsOf(String s) => s.replaceAll(RegExp(r'\D'), '');

/// "2901 2230 9621" from digits.
String group4(String digits) {
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && i % 4 == 0) b.write(' ');
    b.write(digits[i]);
  }
  return b.toString();
}

/// Prime NOW's own shared account details (account sheet Copy all / Share):
/// "Account number: …" and "Bank & branch: Prime Bank · …". Returns the
/// account digits and the bank, or null when [text] isn't that format.
({String account, String bank})? parseSharedDetails(String text) {
  final ac = RegExp(r'Account (?:number|no\.?)\s*:\s*([\d\s-]+)', caseSensitive: false).firstMatch(text);
  final bank = RegExp(r'Bank(?: & branch)?\s*:\s*([^\n]+)', caseSensitive: false).firstMatch(text);
  if (ac == null || bank == null) return null;
  // The branch follows the bank ("Prime Bank · Gulshan"): keep a known bank name.
  final line = bank.group(1)!.toLowerCase().replaceFirst('prime now', ownBank.toLowerCase());
  final known = bankDirectory.map((b) => b.name).where((b) => line.startsWith(b.toLowerCase())).firstOrNull;
  final b = known ?? bank.group(1)!.split(RegExp(r'\s*[·,|–-]\s*')).first.trim();
  return (account: digitsOf(ac.group(1)!), bank: b);
}

/// What a scanned QR gives us.
typedef QrPayee = ({String account, String? bank, String? name, int? amount, bool verified});

/// Reads a Prime NOW receive QR (`primenow://pay?ac=…&name=…&amt=…`, always
/// verified) or a Bangla QR (EMVCo: merchant name in tag 59, account digits
/// from the merchant account template, not verified). Null if neither.
QrPayee? parseQr(String raw) {
  final uri = Uri.tryParse(raw);
  if (uri != null && uri.scheme == 'primenow' && uri.host == 'pay') {
    final ac = digitsOf(uri.queryParameters['ac'] ?? '');
    if (ac.length < 10) return null;
    return (
      account: ac,
      bank: normalizeBank(uri.queryParameters['bank'] ?? ownBank),
      name: uri.queryParameters['name'],
      amount: int.tryParse(uri.queryParameters['amt'] ?? ''),
      verified: true,
    );
  }
  if (raw.startsWith('000201')) {
    final tags = _tlv(raw);
    final name = tags['59'];
    String? account;
    for (var t = 26; t <= 51; t++) {
      final inner = tags['$t'];
      if (inner == null) continue;
      final digits = _tlv(inner).values.map(digitsOf).where((d) => d.length >= 10);
      if (digits.isNotEmpty) {
        account = digits.first;
        break;
      }
    }
    if (account == null) return null;
    final amt = double.tryParse(tags['54'] ?? '');
    return (account: account, bank: null, name: name, amount: amt?.round(), verified: false);
  }
  return null;
}

/// EMVCo tag-length-value.
Map<String, String> _tlv(String s) {
  final out = <String, String>{};
  var i = 0;
  while (i + 4 <= s.length) {
    final tag = s.substring(i, i + 2);
    final len = int.tryParse(s.substring(i + 2, i + 4));
    if (len == null || i + 4 + len > s.length) break;
    out[tag] = s.substring(i + 4, i + 4 + len);
    i += 4 + len;
  }
  return out;
}
