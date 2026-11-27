import 'transfer_data.dart' show ownBank, primeNow;
import '../../brand/brand_config.dart';

/// A bank on "Which bank?". [short] is the label under its logo and its
/// monogram ("DBBL"); [aliases] are what people type for it ("dbbl").
class BankInfo {
  const BankInfo(this.name, {this.short, this.aliases = const []});

  final String name;
  final String? short;
  final List<String> aliases;

  /// Label under the logo in the Popular grid.
  String get label => short ?? name.split(' ').first;

  /// Letters on the white plate when there's no logo artwork.
  String get monogram {
    if (short != null) return short!;
    const skip = {'Bank', 'of', 'and', 'the', 'PLC', 'Limited'};
    final words = name.split(RegExp(r'[\s-]+')).where((w) => w.isNotEmpty && !skip.contains(w));
    return words.take(3).map((w) => w[0].toUpperCase()).join();
  }

  /// A–Z section letter.
  String get letter => name[0].toUpperCase();
}

/// Bangladesh's scheduled banks, A–Z. Prime Bank is the user's own bank;
/// Prime NOW (its app) is listed on its own. Mocked until the Bangladesh Bank list lands.
const bankDirectory = [
  BankInfo('AB Bank', aliases: ['abbl']),
  BankInfo('Agrani Bank', aliases: ['abl']),
  BankInfo('Al-Arafah Islami Bank', aliases: ['aibl']),
  BankInfo('Bangladesh Commerce Bank', aliases: ['bcbl']),
  BankInfo('Bangladesh Development Bank', aliases: ['bdbl']),
  BankInfo('Bangladesh Krishi Bank', aliases: ['bkb']),
  BankInfo('Bank Al-Falah'),
  BankInfo('Bank Asia', aliases: ['bal']),
  BankInfo('BASIC Bank'),
  BankInfo('Bengal Commercial Bank', aliases: ['bcb']),
  BankInfo('BRAC Bank', short: 'BRAC', aliases: ['bbl']),
  BankInfo('Citibank N.A.', short: 'Citi'),
  BankInfo('Citizens Bank'),
  BankInfo('City Bank', short: 'City', aliases: ['tcb', 'cbl']),
  BankInfo('Commercial Bank of Ceylon', aliases: ['cbc']),
  BankInfo('Community Bank Bangladesh', aliases: ['cbbl']),
  BankInfo('Dhaka Bank', aliases: ['dbl']),
  BankInfo('Dutch-Bangla Bank', short: 'DBBL', aliases: ['dbbl', 'dutch bangla']),
  BankInfo('Eastern Bank', short: 'EBL', aliases: ['ebl']),
  BankInfo('EXIM Bank', aliases: ['exim', 'export import']),
  BankInfo('First Security Islami Bank', aliases: ['fsibl']),
  BankInfo('Global Islami Bank', aliases: ['gib']),
  BankInfo('Habib Bank', aliases: ['hbl']),
  BankInfo('HSBC', short: 'HSBC', aliases: ['hongkong']),
  BankInfo('ICB Islamic Bank', aliases: ['icb']),
  BankInfo('IFIC Bank', aliases: ['ific']),
  BankInfo('Islami Bank Bangladesh', short: 'IBBL', aliases: ['ibbl']),
  BankInfo('Jamuna Bank', aliases: ['jbl']),
  BankInfo('Janata Bank'),
  BankInfo('Meghna Bank'),
  BankInfo('Mercantile Bank', aliases: ['mbl']),
  BankInfo('Midland Bank', aliases: ['mdb']),
  BankInfo('Modhumoti Bank'),
  BankInfo('Mutual Trust Bank', short: 'MTB', aliases: ['mtb', 'mtbl']),
  BankInfo('National Bank', aliases: ['nbl']),
  BankInfo('National Bank of Pakistan', aliases: ['nbp']),
  BankInfo('NCC Bank', aliases: ['ncc', 'national credit']),
  BankInfo('NRB Bank', aliases: ['nrb']),
  BankInfo('NRB Commercial Bank', aliases: ['nrbc']),
  BankInfo('One Bank', aliases: ['obl']),
  BankInfo('Padma Bank'),
  BankInfo(ownBank, short: kBrandBank),
  // The app as a bank of its own, only when the brand gives it its own name.
  if (primeNow != ownBank) BankInfo(primeNow, short: kBrandApp),
  BankInfo('Probashi Kallyan Bank', aliases: ['pkb']),
  BankInfo('Pubali Bank', aliases: ['pubali']),
  BankInfo('Rajshahi Krishi Unnayan Bank', aliases: ['rakub']),
  BankInfo('Rupali Bank'),
  BankInfo('Shahjalal Islami Bank', aliases: ['sjibl']),
  BankInfo('Shimanto Bank'),
  BankInfo('Social Islami Bank', aliases: ['sibl']),
  BankInfo('Sonali Bank'),
  BankInfo('South Bangla Agriculture and Commerce Bank', short: 'SBAC', aliases: ['sbac']),
  BankInfo('Southeast Bank', aliases: ['sebl']),
  BankInfo('Standard Bank', aliases: ['sbl']),
  BankInfo('Standard Chartered', short: 'SCB', aliases: ['scb', 'stanchart']),
  BankInfo('State Bank of India', aliases: ['sbi']),
  BankInfo('Trust Bank', aliases: ['tbl']),
  BankInfo('Union Bank', aliases: ['ubl']),
  BankInfo('United Commercial Bank', short: 'UCB', aliases: ['ucb', 'ucbl']),
  BankInfo('Uttara Bank'),
  BankInfo('Woori Bank'),
];

/// The Popular grid, in order: the own bank first (instant, free).
const popularBanks = [
  ownBank,
  if (primeNow != ownBank) primeNow,
  'Dutch-Bangla Bank',
  'BRAC Bank',
  'City Bank',
  'Islami Bank Bangladesh',
  'Eastern Bank',
  'Standard Chartered',
];

BankInfo? bankNamed(String name) => bankDirectory.where((b) => b.name == name).firstOrNull;

/// A bank that matched a typed query. [alias] is set when it matched on a
/// short name or alias rather than its full name ("dbbl" → "DBBL").
typedef BankMatch = ({BankInfo bank, String? alias});

/// Banks whose name contains [query], or whose short name or an alias starts
/// with it (case-insensitive). Exact alias hits first, then A–Z.
List<BankMatch> matchBanks(String query, {List<BankInfo> banks = bankDirectory}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  final exact = <BankMatch>[];
  final rest = <BankMatch>[];
  for (final b in banks) {
    if (b.name.toLowerCase().contains(q)) {
      rest.add((bank: b, alias: null));
      continue;
    }
    final names = [?b.short, ...b.aliases];
    final hit = names.where((a) => a.toLowerCase().startsWith(q)).firstOrNull;
    if (hit == null) continue;
    final m = (bank: b, alias: b.short ?? hit.toUpperCase());
    (names.any((a) => a.toLowerCase() == q) ? exact : rest).add(m);
  }
  return [...exact, ...rest];
}

/// Bangladesh routing numbers are 9 digits: bank, district, branch.
const routingLength = 9;

/// A branch found by its routing number.
typedef Branch = ({String routing, String bank, String branch});

/// Looks up a 9-digit routing number. Swap [StubRoutingDirectory] for the
/// Bangladesh Bank routing table when it's available.
abstract interface class RoutingDirectory {
  Branch? lookup(String routing);
}

/// Mock: 9 digits starting with 170 are Prime Bank, Gulshan branch (the own
/// bank); 000… is not found; any other 9 digits are BRAC Bank, Gulshan.
class StubRoutingDirectory implements RoutingDirectory {
  const StubRoutingDirectory();

  @override
  Branch? lookup(String routing) {
    if (routing.length != routingLength || routing.startsWith('000')) return null;
    final bank = routing.startsWith('170') ? ownBank : 'BRAC Bank';
    return (routing: routing, bank: bank, branch: 'Gulshan');
  }
}

/// Branches offered after picking a bank (mock, the same for every bank).
const mockBranches = [
  'Agrabad',
  'Banani',
  'Bashundhara',
  'Dhanmondi',
  'Gulshan',
  'Mirpur',
  'Mohakhali',
  'Motijheel',
  'Narayanganj',
  'Sylhet',
  'Uttara',
];

