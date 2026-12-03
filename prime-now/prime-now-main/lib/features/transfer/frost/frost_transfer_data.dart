import '../../../brand/brand_config.dart';
import '../account_directory.dart';
import '../../beneficiary/frost_bene_data.dart';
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
    this.card = false,
    this.branch,
  });

  /// Other bank accounts: "Gulshan Avenue · Routing 060261726".
  final String? branch;

  /// Another bank or a wallet (bKash…); null is our own bank.
  final String? bank;

  /// [account] is a wallet's mobile number.
  final bool wallet;

  /// [account] is a card number (a card beneficiary; sent over NPSB).
  final bool card;

  String get bankName => bank ?? Brand.bank;

  /// Wallets are free, other banks go by NPSB (৳10), our own bank by [transferFee].
  int fee(int amount) => wallet
      ? 0
      : bank != null
      ? (amount > 0 ? 10 : 0)
      : transferFee(amount);

  final String name;
  final String short;

  /// Digits only; [accountLabel] groups them for display.
  final String account;

  /// Asset path, or null for an initials avatar.
  final String? photo;
  final bool starred;

  String get initials => name.split(' ').take(2).map((p) => p[0]).join().toUpperCase();

  String get accountLabel => card
      ? '•••• ${account.substring(account.length - 4)}'
      : wallet && account.length == 11
      ? '${account.substring(0, 5)} ${account.substring(5)}'
      : groupDigits(account);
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

/// Saved beneficiaries in our own bank: the beneficiary store's, so adding
/// or removing one shows up here at once.
List<FrostPerson> get frostSaved => [for (final b in frostBenes.ofKind(BeneKind.own)) b.person];

/// Recent: the saved people, then someone not saved yet.
List<FrostPerson> get frostRecent => [
  ...frostSaved,
  const FrostPerson(name: 'Shafiq Rahman', short: 'Shafiq', account: '3221448870'),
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
