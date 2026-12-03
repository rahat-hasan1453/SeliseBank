import '../../../brand/brand_config.dart';
import '../account_directory.dart';
import '../../beneficiary/frost_bene_data.dart';
import '../transfer_data.dart' show isOwnBank;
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

  String get bankName => bank ?? kBrandBankShort;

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

const _p = 'assets/transfer_frost/';

/// Saved beneficiaries in our own bank: the beneficiary store's, so adding
/// or removing one shows up here at once.
List<FrostPerson> get frostSaved => [for (final b in frostBenes.ofKind(BeneKind.own)) b.person];

/// Recent: the saved people, then someone not saved yet.
List<FrostPerson> get frostRecent => [
  ...frostSaved,
  FrostPerson(name: 'Shafiq Rahman', short: 'Shafiq', account: '3221448870', photo: '${_p}shafiq.jpg'),
];

/// Other banks: the same demo people, with their other-bank accounts.
const frostOtherSaved = [
  FrostPerson(
    name: 'Sonia Khan',
    short: 'Sonia',
    account: '1501209988341',
    photo: '${_p}sonia.jpg',
    starred: true,
    bank: 'BRAC Bank',
  ),
  FrostPerson(name: 'Minhaz Chowdhury', short: 'Minhaz', account: '2103455671009', photo: '${_p}mc.jpg', bank: 'City Bank'),
  FrostPerson(
    name: 'Mostofa Ahmed',
    short: 'Mostofa',
    account: '1201100445566',
    photo: '${_p}mostofa.jpg',
    bank: 'Dutch-Bangla Bank',
  ),
];

const frostOtherRecent = [
  ...frostOtherSaved,
  FrostPerson(name: 'Shafiq Rahman', short: 'Shafiq', account: '1041060233871', photo: '${_p}shafiq.jpg', bank: 'Eastern Bank'),
];

/// MFS: the demo people's wallet numbers; [frostWalletPeople] puts them on the chosen service.
const frostWalletSaved = [
  FrostPerson(name: 'Sonia Khan', short: 'Sonia', account: '01766527499', photo: '${_p}sonia.jpg', starred: true, wallet: true),
  FrostPerson(name: 'Minhaz Chowdhury', short: 'Minhaz', account: '01718493245', photo: '${_p}mc.jpg', wallet: true),
  FrostPerson(name: 'Mostofa Ahmed', short: 'Mostofa', account: '01911334455', photo: '${_p}mostofa.jpg', wallet: true),
];

const frostWalletRecent = [
  ...frostWalletSaved,
  FrostPerson(name: 'Shafiq Rahman', short: 'Shafiq', account: '01552113344', photo: '${_p}shafiq.jpg', wallet: true),
];

List<FrostPerson> frostWalletPeople(List<FrostPerson> people, String wallet) => [
  for (final p in people)
    FrostPerson(name: p.name, short: p.short, account: p.account, photo: p.photo, starred: p.starred, bank: wallet, wallet: true),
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
  if (holder == null || !isOwnBank(holder.bank)) return null; // only our own bank's accounts
  final name = holder.name.split(' ').map((w) => w.isEmpty ? w : w[0] + w.substring(1).toLowerCase()).join(' ');
  // shortcut: a stand-in photo until the lookup API returns the holder's own.
  return FrostPerson(name: name, short: name.split(' ').first, account: d, photo: '${_p}shafiq.jpg');
}

/// Saved people whose name or number contains [q].
List<FrostPerson> filterSaved(String q, [List<FrostPerson>? list]) {
  final saved = list ?? frostSaved;
  final s = q.trim().toLowerCase();
  if (s.isEmpty) return saved;
  final d = s.replaceAll(RegExp(r'\D'), '');
  return saved.where((p) => p.name.toLowerCase().contains(s) || (d.isNotEmpty && p.account.contains(d))).toList();
}

/// The longest account number our bank issues; the field stops there.
const kOwnAccountMaxDigits = 14;

/// Other banks' numbers run to 16 digits.
const kOtherAccountMaxDigits = 16;

