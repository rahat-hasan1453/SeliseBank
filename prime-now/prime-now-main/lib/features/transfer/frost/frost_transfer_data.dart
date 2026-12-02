import '../../../brand/brand_config.dart';
import '../account_directory.dart';
import 'frost_transfer_money.dart';

/// A person the user can send to in "My bank accounts" (demo data until the
/// beneficiary API; the photos are the prototype's).
class FrostPerson {
  const FrostPerson({
    required this.name,
    required this.short,
    required this.account,
    this.photo,
    this.starred = false,
    this.bank,
    this.wallet = false,
  });

  /// Another bank or a wallet (bKash…); null is our own bank.
  final String? bank;

  /// [account] is a wallet's mobile number.
  final bool wallet;

  String get bankName => bank ?? Brand.bank;

  /// Wallets are free, other banks go by NPSB (৳10), our own bank by [transferFee].
  int fee(int amount) => wallet ? 0 : bank != null ? (amount > 0 ? 10 : 0) : transferFee(amount);

  final String name;
  final String short;

  /// Digits only; [accountLabel] groups them for display.
  final String account;

  /// Asset path, or null for an initials avatar.
  final String? photo;
  final bool starred;

  String get initials => name.split(' ').take(2).map((p) => p[0]).join().toUpperCase();

  String get accountLabel =>
      wallet && account.length == 11 ? '${account.substring(0, 5)} ${account.substring(5)}' : groupDigits(account);
}

/// "1021 4467 0912" style grouping: runs of four from the left.
String groupDigits(String d) {
  final b = StringBuffer();
  for (var i = 0; i < d.length; i++) {
    if (i > 0 && i % 4 == 0) b.write(' ');
    b.write(d[i]);
  }
  return b.toString();
}

const _p = 'assets/transfer_frost/';

const frostSaved = [
  FrostPerson(name: 'Sonia Khan', short: 'Sonia', account: '102144670912', photo: '${_p}sk.jpg', starred: true),
  FrostPerson(
    name: 'Minhaz Chowdhury',
    short: 'Minhaz',
    account: '214033987710',
    photo: '${_p}mc.jpg',
    starred: true,
  ),
  FrostPerson(name: 'Mostofa Ahmed', short: 'Mostofa', account: '32451231238', photo: '${_p}rh.jpg'),
];

/// Recent: the saved people, then someone not saved yet.
const frostRecent = [
  ...frostSaved,
  FrostPerson(name: 'Shafiq Rahman', short: 'Shafiq', account: '3221448870'),
];

/// Resolves what was typed in the field to a person, or null.
///
/// Mocked until the account lookup API: the demo people and the app's
/// [accountDirectory] are searched by digits.
FrostPerson? lookupAccount(String input) {
  final d = input.replaceAll(RegExp(r'\D'), '');
  if (d.length < 10) return null;
  for (final p in frostRecent) {
    if (p.account.replaceAll(' ', '') == d) return p;
  }
  final holder = accountDirectory[d];
  if (holder == null) return null;
  final name = holder.name.split(' ').map((w) => w.isEmpty ? w : w[0] + w.substring(1).toLowerCase()).join(' ');
  return FrostPerson(name: name, short: name.split(' ').first, account: d);
}

/// Saved people whose name or number contains [q].
List<FrostPerson> filterSaved(String q) {
  final s = q.trim().toLowerCase();
  if (s.isEmpty) return frostSaved;
  final d = s.replaceAll(RegExp(r'\D'), '');
  return frostSaved.where((p) => p.name.toLowerCase().contains(s) || (d.isNotEmpty && p.account.contains(d))).toList();
}
