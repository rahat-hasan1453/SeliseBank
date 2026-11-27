import 'package:flutter/foundation.dart';

import '../onboarding/onboarding_data.dart' show BdAddress;
import '../../brand/brand_config.dart';

/// Upgrading a Simplified account to Regular ("Full KYC"): proof of income,
/// then proof of address. Mocked: the bank's checks are simulations, and the
/// option lists are a Bangladesh draft for the client to confirm.

/// Who is upgrading. In the app the bank decides; in the demo it follows
/// onboarding, and the intro's Demo pill can change it.
enum UpgradeCase {
  /// Banks with Prime Bank, and the bank has their income on file.
  existing('Existing customer', 'Income on file at {bank}'),

  /// Banks with Prime Bank, but the income couldn't be fetched.
  existingNoIncome('Existing customer, income not on file', 'They fill in their income'),

  /// New to Prime Bank: everything is asked.
  fresh('New customer', 'Everything from scratch');

  const UpgradeCase(this.label, this._line);
  final String label;
  final String _line;
  String get line => Brand.fill(_line);

  /// Their present address comes from the bank (not from onboarding).
  bool get banksWithUs => this != fresh;
}

/// What the bank has on file (existing customers).
typedef IncomeRecord = ({String occupation, String role, String sector, int monthly, String source});

const sampleIncomeRecord = (
  occupation: 'Service holder',
  role: 'Officer / Executive',
  sector: 'Private sector',
  monthly: 120000,
  source: 'Salary',
);

/// What the upgrade starts from: who it is and what's already known.
class UpgradeProfile {
  const UpgradeProfile({
    this.kase = UpgradeCase.existing,
    this.occupation = 'Service holder (private)',
    this.address = 'House 20/3, Road 03, Block E, Dhanmondi, Dhaka 1209',
    this.record = sampleIncomeRecord,
  });

  final UpgradeCase kase;

  /// The occupation they gave when opening the account (or on the bank's
  /// record); pre-fills the first income question.
  final String? occupation;

  /// Present address: the bank's (existing) or from onboarding (new).
  final String address;
  final IncomeRecord record;
}

// ── Limits ──

typedef Limits = ({double daily, double monthly});

const simplifiedLimits = (daily: 50000.0, monthly: 200000.0);
const regularLimits = (daily: 500000.0, monthly: 2000000.0);

// ── Income questions (a draft for the client to confirm) ──

/// Roles and sectors for each of onboarding's occupations.
const occupationDetails = <String, ({List<String> roles, List<String> sectors})>{
  'Service holder (private)': (
    roles: ['Officer / Executive', 'Manager', 'Engineer', 'Teacher', 'Doctor', 'Banker', 'Other'],
    sectors: ['Private sector', 'Multinational', 'NGO / development', 'Other'],
  ),
  'Service holder (government)': (
    roles: ['Officer / Executive', 'Manager', 'Engineer', 'Teacher', 'Doctor', 'Banker', 'Other'],
    sectors: ['Government', 'Semi-government / autonomous', 'Other'],
  ),
  'Business': (
    roles: ['Owner / proprietor', 'Partner', 'Director', 'Other'],
    sectors: ['Trading', 'Manufacturing', 'Services', 'Agriculture / fisheries', 'Import / export', 'Other'],
  ),
  'Self-employed / freelancer': (
    roles: ['Freelancer (IT / design)', 'Content creator', 'Tutor', 'Driver / ride-share', 'Shop owner', 'Other'],
    sectors: ['Online / IT', 'Education', 'Transport', 'Retail', 'Other'],
  ),
  'Professional (doctor, engineer, lawyer…)': (
    roles: ['Doctor', 'Engineer', 'Lawyer', 'Accountant', 'Architect', 'Consultant', 'Other'],
    sectors: ['Self-practice', 'Firm or partnership', 'Hospital / clinic', 'Other'],
  ),
  'Student': (roles: ['School', 'College', 'University'], sectors: ['Education']),
  'Homemaker': (roles: ['Homemaker'], sectors: ['Household']),
  'Farmer': (roles: ['Crop farmer', 'Livestock / poultry', 'Fisheries', 'Other'], sectors: ['Agriculture']),
  'Retired': (roles: ['Retired (government)', 'Retired (private)', 'Other'], sectors: ['Pension / savings']),
  'Other': (roles: ['Other'], sectors: ['Other']),
};

const incomeSources = [
  'Salary',
  'Business income',
  'Professional fees',
  'Rent',
  'Agriculture income',
  'Remittance from abroad',
  'Pension',
  'Family support (parents or spouse)',
  'Savings and investments',
  'Other',
];

/// "a service holder": the occupation in a sentence ("As a service holder,
/// …"). Null for "Other".
String? occupationPhrase(String occupation) => const {
  'Service holder (private)': 'a service holder',
  'Service holder (government)': 'a service holder',
  'Business': 'a businessperson',
  'Self-employed / freelancer': 'a self-employed person or freelancer',
  'Professional (doctor, engineer, lawyer…)': 'a professional',
  'Student': 'a student',
  'Homemaker': 'a homemaker',
  'Farmer': 'a farmer',
  'Retired': 'a retiree',
}[occupation];

// ── Proofs ──

enum ProofKind {
  income('Proof of income', 'A recent document that shows what you earn.', [
    ('Bank statement', 'Last 3 months, in your name'),
    ('Salary certificate', 'From your employer, this year'),
    ('Tax return acknowledgement', 'Your latest one'),
  ]),
  address('Proof of address', 'A recent document with your name and this address.', [
    ('Utility bill', 'Electricity, gas or water, last 3 months'),
    ('Bank statement', 'Last 3 months, in your name'),
    ('Tax document', 'Showing your address'),
  ]);

  const ProofKind(this.title, this.purpose, this.documents);
  final String title;
  final String purpose;

  /// Each accepted document and what qualifies.
  final List<(String, String)> documents;

  /// "proof of income".
  String get lower => title.toLowerCase();
}

const proofFormats = 'JPG, PDF or PNG, up to 5 MB';

/// Where the file comes from: the iOS options.
enum ProofSource { camera, photos, files }

/// An uploaded file.
class ProofFile {
  const ProofFile({required this.name, required this.bytes, this.path});
  final String name;
  final int bytes;

  /// On the phone; null in tests and demos.
  final String? path;

  /// "PDF", "JPG" or "PNG".
  String get format {
    final ext = name.contains('.') ? name.split('.').last.toUpperCase() : 'FILE';
    return ext == 'JPEG' || ext == 'HEIC' ? 'JPG' : ext;
  }

  bool get isImage => format != 'PDF';

  /// "PDF · 1.2 MB".
  String get detail {
    final size = bytes >= 1024 * 1024
        ? '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB'
        : '${(bytes / 1024).ceil()} KB';
    return '$format · $size';
  }
}

/// One proof: the document type picked, then the one file.
class Proof {
  String? type;
  ProofFile? file;
}

// ── The flow ──

enum UpgradePage { intro, income, address, done }

/// Within step 1, for customers who answer the income questions.
enum IncomeSub { occupation, role, sector, monthly, source, proof }

class Upgrade extends ChangeNotifier {
  Upgrade(this.profile) : kase = profile.kase;

  final UpgradeProfile profile;

  UpgradeCase kase;

  /// Demo: the next upload comes back "not verified".
  bool failNext = false;

  UpgradePage page = UpgradePage.intro;
  IncomeSub sub = IncomeSub.occupation;

  String? occupation;

  /// The occupation is onboarding's, not yet changed here.
  bool occupationFromOnboarding = false;
  String? role;
  String? sector;
  int? monthly;
  String? source;

  final proofs = {ProofKind.income: Proof(), ProofKind.address: Proof()};

  /// A new present address; replaces the old one once verified.
  BdAddress? newAddress;

  void _set(VoidCallback f) {
    f();
    notifyListeners();
  }

  /// Demo: who is upgrading.
  void setCase(UpgradeCase k) => _set(() => kase = k);

  void setFailNext(bool v) => _set(() => failNext = v);

  /// "Let's go": step 1, with onboarding's occupation already answered.
  void begin() => _set(() {
    occupation = role = sector = source = null;
    monthly = null;
    occupationFromOnboarding = false;
    for (final p in proofs.values) {
      p
        ..type = null
        ..file = null;
    }
    newAddress = null;
    if (kase != UpgradeCase.existing && occupationDetails.containsKey(profile.occupation)) {
      occupation = profile.occupation;
      occupationFromOnboarding = true;
    }
    page = UpgradePage.income;
    sub = _nextIncome();
  });

  ({List<String> roles, List<String> sectors})? get _details =>
      occupation == null ? null : occupationDetails[occupation];

  List<String> get roles => _details?.roles ?? const [];
  List<String> get sectors => _details?.sectors ?? const [];

  /// The first unanswered question, or the proof. A question with one
  /// possible answer answers itself.
  IncomeSub _nextIncome() {
    if (kase == UpgradeCase.existing) return IncomeSub.proof;
    if (occupation == null) return IncomeSub.occupation;
    if (role == null && roles.length == 1) role = roles.single;
    if (role == null) return IncomeSub.role;
    if (sector == null && sectors.length == 1) sector = sectors.single;
    if (sector == null) return IncomeSub.sector;
    if (monthly == null) return IncomeSub.monthly;
    if (source == null) return IncomeSub.source;
    return IncomeSub.proof;
  }

  void pickOccupation(String o) => _set(() {
    if (o != occupation) role = sector = null;
    occupation = o;
    occupationFromOnboarding = false;
    sub = _nextIncome();
  });

  void pickRole(String r) => _set(() {
    role = r;
    sub = _nextIncome();
  });

  void pickSector(String s) => _set(() {
    sector = s;
    sub = _nextIncome();
  });

  void setMonthly(int v) => _set(() {
    monthly = v;
    sub = _nextIncome();
  });

  void pickSource(String s) => _set(() {
    source = s;
    sub = _nextIncome();
  });

  /// A pinned answer tapped: ask it again.
  void edit(IncomeSub s) => _set(() => sub = s);

  // ── Proofs ──

  Proof proof(ProofKind k) => proofs[k]!;

  void pickType(ProofKind k, String type) => _set(() => proof(k).type = type);

  /// The upload came back: kept, or (demo) "not verified". Returns false
  /// when it wasn't verified.
  bool uploaded(ProofKind k, ProofFile f) {
    if (failNext) {
      _set(() => failNext = false);
      return false;
    }
    _set(() => proof(k).file = f);
    return true;
  }

  /// ✕ on the file: the chips come back, the type kept.
  void removeFile(ProofKind k) => _set(() => proof(k).file = null);

  bool has(ProofKind k) => proof(k).file != null;

  // ── Steps ──

  void toAddress() => _set(() => page = UpgradePage.address);

  /// Back from step 2: step 1 as it was left.
  void back() => _set(() {
    page = UpgradePage.income;
    sub = IncomeSub.proof;
  });

  /// The present address shown on step 2.
  String get address => newAddress?.line ?? profile.address;

  /// A changed address needs its own proof.
  void changeAddress(BdAddress a) => _set(() {
    newAddress = a;
    proof(ProofKind.address).file = null;
  });

  void applied() => _set(() => page = UpgradePage.done);
}
