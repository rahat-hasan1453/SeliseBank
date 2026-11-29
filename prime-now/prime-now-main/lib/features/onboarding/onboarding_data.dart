import 'package:flutter/foundation.dart';

import '../dashboard/data/latest_release.dart' show setLatestRelease;

import 'package:flutter/painting.dart' show Color;

import '../dashboard/data/home_data_state.dart' as dash;
import '../../brand/brand_config.dart';

/// Onboarding, mocked end to end: the login, opening the account and ordering
/// the card. Everything lives in one [Onboarding] so leaving midway and
/// resuming keeps every answer. No backend: any code works, and the NID scan
/// and face check are simulations.

// ── Sample NIDs (demo): which one is "scanned" decides the path ──

enum Persona {
  /// Already banks with Prime Bank: the record fills the details.
  existing,

  /// New to Prime Bank: everything comes from the NID or is asked.
  fresh,
}

/// What the NID says, and for an existing customer what the bank record says.
class NidRecord {
  const NidRecord({
    required this.name,
    required this.nid,
    required this.dob,
    required this.father,
    required this.mother,
    required this.permanent,
    this.recordPhone,
    this.marital,
    this.spouse,
    this.occupation,
    required this.tint,
    required this.ink,
  });

  /// As printed, in capitals.
  final String name;
  final String nid;
  final String dob;
  final String father;
  final String mother;
  final String permanent;

  /// The bank record's mobile number, masked (existing customers only).
  final String? recordPhone;
  final String? marital;
  final String? spouse;
  final String? occupation;

  /// The card's colours in the camera and thumbnails.
  final Color tint;
  final Color ink;

  String get initials => name.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join();

  /// "Mariah Khatun".
  String get properName => name.split(' ').map(titleWord).join(' ');

  NidRecord copyWith({String? name, String? nid, String? dob, String? father, String? mother, String? permanent}) =>
      NidRecord(
        name: name ?? this.name,
        nid: nid ?? this.nid,
        dob: dob ?? this.dob,
        father: father ?? this.father,
        mother: mother ?? this.mother,
        permanent: permanent ?? this.permanent,
        recordPhone: recordPhone,
        marital: marital,
        spouse: spouse,
        occupation: occupation,
        tint: tint,
        ink: ink,
      );
}

const sampleNids = {
  Persona.existing: NidRecord(
    name: 'MARIAH KHATUN',
    nid: '5082 602 5203 200',
    dob: '20 Nov 1990',
    father: 'Ruhul Amin',
    mother: 'Rahima Khatun',
    permanent: 'House 20/3, Road 03, Block E, Dhanmondi, Dhaka 1209',
    recordPhone: '+880 17•• ••• 902',
    marital: 'Married',
    spouse: 'Rahim Rahman',
    occupation: 'Service holder (private)',
    tint: Color(0xFFF3E7C9),
    ink: Color(0xFF5B3A12),
  ),
  Persona.fresh: NidRecord(
    name: 'RAFIQ UDDIN',
    nid: '4710 338 9216 045',
    dob: '3 Mar 1996',
    father: 'Abdul Karim',
    mother: 'Shirin Akter',
    permanent: 'Charpara, Mymensingh Sadar, Mymensingh 2200',
    tint: Color(0xFFD9EEF7),
    ink: Color(0xFF123B4D),
  ),
};

String titleWord(String w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1).toLowerCase();

/// The first word, properly cased ("MARIAH KHATUN" → "Mariah").
String firstName(String name) => titleWord(name.trim().split(RegExp(r'\s+')).first);

// ── The login ──

enum SignStep { name, phone, username, pin, pinAgain, faceId }

/// A mobile number in Bangladesh: 01, an operator digit, eight more.
bool validMobile(String digits) => RegExp(r'^01[3-9]\d{8}$').hasMatch(digits);

/// "01712290902" → "+880 1712 290902".
String showMobile(String digits) =>
    digits.length < 5 ? digits : '+880 ${digits.substring(1, 5)} ${digits.substring(5)}';

/// 8 to 20 letters or numbers (a dot is allowed, as in the suggestions).
bool validUsername(String u) => RegExp(r'^[a-z0-9.]{8,20}$', caseSensitive: false).hasMatch(u);

/// `name90`, `name.dhaka`, `name2026`, leaving out any too short to use.
List<String> usernameSuggestions(String name) {
  final n = name.trim().split(RegExp(r'\s+')).first.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
  if (n.isEmpty) return const [];
  return ['${n}90', '$n.dhaka', '${n}2026'].where(validUsername).toList();
}

/// All the same digit, or a straight run either way.
bool easyPin(String pin) => RegExp(r'^(\d)\1{5}$').hasMatch(pin) || pin == '123456' || pin == '654321';

/// A 4-digit card PIN that's one digit repeated, or a straight run either way.
bool easyCardPin(String pin) {
  if (RegExp(r'^(\d)\1{3}$').hasMatch(pin)) return true;
  final d = pin.codeUnits;
  bool run(int step) => [for (var i = 1; i < d.length; i++) d[i] - d[i - 1] == step].every((x) => x);
  return run(1) || run(-1);
}

/// What the last digit did while setting an mPIN or card PIN.
enum MpinOutcome { tooEasy, confirm, mismatch, startOver, matched }

/// Setting an mPIN: six digits, then the same six again. Easy ones are
/// refused; a miss says how many tries are left; the third starts over.
/// Shared by sign-up and the login update.
class MpinSetter {
  MpinSetter({
    this.digits = 6,
    this.isEasy = easyPin,
    this.tooEasy = 'Too easy to guess. Try another.',
    this.startOver = 'Let’s set a new one you’ll remember.',
    this.mismatch = _mpinMismatch,
  });

  /// The card PIN: four digits, with its own wording.
  MpinSetter.card()
    : this(
        digits: 4,
        isEasy: easyCardPin,
        tooEasy: 'PINs like 1234 or 1111 aren’t allowed. Pick another.',
        startOver: 'They didn’t match three times. Choose a new PIN.',
        mismatch: (left) => 'That doesn’t match. $left ${left == 1 ? 'try' : 'tries'} left.',
      );

  final int digits;
  final bool Function(String) isEasy;
  final String tooEasy;
  final String startOver;
  final String Function(int left) mismatch;

  static String _mpinMismatch(int left) =>
      'That doesn’t match. $left ${left == 1 ? 'try' : 'tries'} left, or set a different mPIN.';

  String entry = '';
  String first = '';
  int misses = 0;
  String? message;

  /// The message is a problem (red), not guidance.
  bool bad = false;

  /// Bumped on every miss: the dots shake.
  int shakes = 0;

  /// Typing it a second time.
  bool confirming = false;

  /// The PIN once both entries match.
  String get pin => first;

  /// A key from the keypad; true once all [digits] are in.
  bool key(String k) {
    if (k == '⌫') {
      if (entry.isNotEmpty) entry = entry.substring(0, entry.length - 1);
    } else if (entry.length < digits) {
      entry += k;
    }
    if (bad) message = null;
    bad = false;
    return entry.length == digits;
  }

  MpinOutcome submit() {
    if (!confirming) {
      if (isEasy(entry)) {
        entry = '';
        message = tooEasy;
        bad = true;
        shakes++;
        return MpinOutcome.tooEasy;
      }
      first = entry;
      entry = '';
      message = null;
      confirming = true;
      return MpinOutcome.confirm;
    }
    if (entry == first) {
      message = null;
      return MpinOutcome.matched;
    }
    misses++;
    if (misses >= 3) {
      restart();
      message = startOver;
      shakes++;
      return MpinOutcome.startOver;
    }
    final left = 3 - misses;
    entry = '';
    message = mismatch(left);
    bad = true;
    shakes++;
    return MpinOutcome.mismatch;
  }

  /// Back to the first entry, nothing kept.
  void restart() {
    entry = first = '';
    misses = 0;
    confirming = false;
    message = null;
    bad = false;
  }
}

// ── Account opening ──

/// The six steps: title, line, and the order they come in.
const openingSteps = [
  (title: 'Quick compliance check', line: 'Two quick questions for tax rules'),
  (title: 'Your NID', line: 'Photos of the front and back'),
  (title: 'Face check', line: 'A 10-second selfie video'),
  (title: 'Your $kBrandBank account', line: 'Only if you already bank with us'),
  (title: 'A few more details', line: 'Address, family and work'),
  (title: 'Your nominee', line: 'Up to 10 people, and their shares'),
];

/// Where in a step the customer is.
enum OpenSub {
  compliance,
  usTaxNumber,
  nidPrep,
  nidReview,
  facePrep,
  link,
  present,
  marital,
  spouse,
  occupation,
  detailsReview,
  nominees,
  // A step's finished state, shown when going back to it.
  complianceDone,
  faceDone,
  linkDone,
}

/// The view of step [k] once it's finished: its answers and result.
OpenSub finishedSub(int k) => const [
  OpenSub.complianceDone,
  OpenSub.nidReview,
  OpenSub.faceDone,
  OpenSub.linkDone,
  OpenSub.detailsReview,
  OpenSub.nominees,
][k];

const maritalStatuses = ['Unmarried', 'Married', 'Divorced', 'Widowed'];

/// A draft for the client to confirm.
const occupations = [
  'Service holder (private)',
  'Service holder (government)',
  'Business',
  'Self-employed / freelancer',
  'Professional (doctor, engineer, lawyer…)',
  'Student',
  'Homemaker',
  'Farmer',
  'Retired',
  'Other',
];

const nomineeRelations = ['Mother', 'Father', 'Spouse', 'Son', 'Daughter', 'Brother', 'Sister', 'Other'];
const guardianRelations = ['Mother', 'Father', 'Grandparent', 'Uncle or aunt', 'Other'];

const maxNominees = 10;

/// Someone the account's money goes to; [share] is a percentage.
class Nominee {
  Nominee({
    required this.name,
    required this.relation,
    required this.dob,
    required this.idNumber,
    this.guardianName,
    this.guardianRelation,
    this.guardianNid,
    this.share = 100,
    this.photo = true,
  });

  final String name;
  final String relation;
  final DateTime dob;

  /// NID, or a birth certificate number when under 18.
  final String idNumber;
  final String? guardianName;
  final String? guardianRelation;
  final String? guardianNid;
  int share;

  /// Their photo is with the bank. Required now; old-app customers' nominees
  /// may not have one yet.
  bool photo;

  bool get minor => guardianName != null;
  String get initials => name.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join();
}

/// Under 18 on [today].
bool isMinor(DateTime dob, DateTime today) {
  final eighteen = DateTime(dob.year + 18, dob.month, dob.day);
  return today.isBefore(eighteen);
}

/// "DD MM YYYY" digits → a real date in the past, or null.
DateTime? parseDob(String digits, DateTime today) {
  if (digits.length != 8) return null;
  final d = int.parse(digits.substring(0, 2)), m = int.parse(digits.substring(2, 4));
  final y = int.parse(digits.substring(4));
  if (m < 1 || m > 12 || d < 1 || y < 1900) return null;
  final date = DateTime(y, m, d);
  if (date.month != m || date.day != d || date.isAfter(today)) return null;
  return date;
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "3 Mar 2015".
String showDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Equal shares that add up to 100, the remainder on the first ones (34, 33, 33).
void shareEqually(List<Nominee> list) {
  if (list.isEmpty) return;
  final each = 100 ~/ list.length, extra = 100 - each * list.length;
  for (final (i, n) in list.indexed) {
    n.share = each + (i < extra ? 1 : 0);
  }
}

int totalShare(List<Nominee> list) => list.fold(0, (a, n) => a + n.share);

// ── Address (division → district → upazila/thana → post office → road → house) ──

/// A picked address.
class BdAddress {
  const BdAddress({
    required this.division,
    required this.district,
    required this.thana,
    required this.postOffice,
    required this.postCode,
    required this.road,
    required this.house,
  });
  final String division;
  final String district;
  final String thana;
  final String postOffice;
  final String postCode;
  final String road;
  final String house;

  /// "House 12/A, Road 5, Mirpur, Dhaka 1216".
  String get line => '$house, $road, $thana, $district $postCode';
}

const addressLevels = ['Division', 'District', 'Upazila / Thana', 'Post office', 'Road or village', 'House or holding'];

/// Demo depth for Dhaka and Mymensingh; elsewhere a few sample entries.
const divisions = ['Barishal', 'Chattogram', 'Dhaka', 'Khulna', 'Mymensingh', 'Rajshahi', 'Rangpur', 'Sylhet'];
const _districts = {
  'Dhaka': [
    'Dhaka',
    'Faridpur',
    'Gazipur',
    'Gopalganj',
    'Kishoreganj',
    'Madaripur',
    'Manikganj',
    'Munshiganj',
    'Narayanganj',
    'Narsingdi',
    'Rajbari',
    'Shariatpur',
    'Tangail',
  ],
  'Mymensingh': ['Jamalpur', 'Mymensingh', 'Netrokona', 'Sherpur'],
  'Chattogram': [
    'Bandarban',
    'Brahmanbaria',
    'Chandpur',
    'Chattogram',
    'Cox’s Bazar',
    'Cumilla',
    'Feni',
    'Khagrachari',
    'Lakshmipur',
    'Noakhali',
    'Rangamati',
  ],
};
const _thanas = {
  'Dhaka': [
    'Badda',
    'Banani',
    'Dhanmondi',
    'Gulshan',
    'Kafrul',
    'Mirpur',
    'Mohammadpur',
    'Motijheel',
    'Ramna',
    'Tejgaon',
    'Uttara',
  ],
  'Mymensingh': ['Bhaluka', 'Gafargaon', 'Muktagacha', 'Mymensingh Sadar', 'Trishal'],
};
const _postOffices = {
  'Dhanmondi': [('Dhanmondi', '1209'), ('Jigatola', '1209')],
  'Gulshan': [('Gulshan', '1212'), ('Banani', '1213')],
  'Mirpur': [('Mirpur', '1216'), ('Pallabi', '1216')],
  'Mohammadpur': [('Mohammadpur', '1207')],
  'Uttara': [('Uttara', '1230')],
  'Banani': [('Banani', '1213')],
  'Mymensingh Sadar': [('Mymensingh', '2200'), ('Kewatkhali', '2200')],
};

List<String> districtsOf(String division) =>
    _districts[division] ?? ['Sadar', 'North', 'South'].map((x) => '$division $x').toList();
List<String> thanasOf(String district) => _thanas[district] ?? ['$district Sadar', 'Kotwali'];
List<(String, String)> postOfficesOf(String thana) => _postOffices[thana] ?? [(thana, '1100')];

// ── The card ──

/// The three Prime NOW card designs, from the real artwork. Purple's image
/// is the whole card; orange and black are backgrounds the chip and marks go on.
enum CardDesign {
  purple('Purple', 'assets/card/purple.png', printed: true),
  orange('Orange', 'assets/card/orange.png'),
  black('Black', 'assets/card/black.png');

  const CardDesign(this.label, this.asset, {this.printed = false});
  final String label;
  final String asset;

  /// The chip, contactless mark, Prime NOW mark and Mastercard are in the image.
  final bool printed;
}

/// Letters and spaces only, up to 20.
bool validCardName(String v) => RegExp(r'^[A-Z ]{2,20}$').hasMatch(v.trim());

enum CardStep { design, deliver, activation, review }

enum Delivery { present, other }

enum Activation { now, onArrival }

/// The answers to the three card questions: the card and the name on it,
/// where to send it, and when to start using it. Onboarding's order and a
/// re-issue (Block, New Card) each keep one.
class CardOrder {
  CardStep step = CardStep.design;
  CardDesign design = CardDesign.purple;
  String nameOnCard = '';
  Delivery? delivery;
  BdAddress? deliveryAddress;
  Activation? activation;

  /// Fresh, with [name] on the card.
  void reset({String name = ''}) {
    step = CardStep.design;
    design = CardDesign.purple;
    nameOnCard = name;
    delivery = null;
    deliveryAddress = null;
    activation = null;
  }

  /// The next question not yet answered; [CardStep.review] once all are.
  CardStep get next => delivery == null
      ? CardStep.deliver
      : activation == null
      ? CardStep.activation
      : CardStep.review;

  /// All three answered and none being changed.
  bool get done => step == CardStep.review;
}

// ── Where the customer is ──

enum ObScreen {
  welcome,
  signup,
  hello,
  home,
  intro,
  opening,
  opened,
  card,
  cardDone,
  // Logging in.
  login,
  checking,
  loginPin,
  loginFaceId,
  tour,
  update,
  allSet,
  returning,
}

// ── Logging in: the phone decides which of three cases applies ──

/// Who this phone's owner is (the demo's choice; the device decides in the app).
enum PhoneOwner {
  fresh('A {app} customer, new to this phone', 'Username, then mPIN'),
  migrate('An old-app customer', 'Updates how they log in, once'),
  face('Remembered, Face ID on', 'Welcome back, log in with a glance'),
  touch('Remembered, Touch ID on', 'Same, with a fingerprint'),
  pin('Remembered, mPIN only', 'Welcome back, six digits');

  const PhoneOwner(this._label, this.line);
  final String _label;
  String get label => Brand.fill(_label);
  final String line;

  /// This phone remembers them: it opens on "Good morning, Mariah".
  bool get remembered => index >= PhoneOwner.face.index;

  /// "Face ID", "Touch ID", or null for mPIN only.
  String? get biometric => switch (this) {
    PhoneOwner.face => 'Face ID',
    PhoneOwner.touch => 'Touch ID',
    _ => null,
  };
}

/// The Demo sheet's Home stages (the dashboard's previews, in one place).
/// One per moment from sign-up to a settled Home. The demo stages keep Face
/// ID off so Get started shows all three tasks; Returning has it on.
enum DemoHome {
  stage0('Before the account (stage 0)'),
  stage0x('Opening left part-way (stage 0.x)'),
  stage1('Account just opened (stage 1)'),
  cardOrdered('Card on the way'),
  funded('After the first Add Money'),
  returning('Returning'),
  latest('Latest release');

  const DemoHome(this.label);
  final String label;
}

/// The one-time login update's steps (old-app customers).
const updateSteps = ['Find your account', 'Confirm it’s you', 'What’s changing', 'New username', 'New mPIN'];

/// Where the login update is, after the code.
enum UpdateStep { secure, newUsername, pin, pinAgain, faceId }

/// "Good morning", "Good afternoon" or "Good evening".
String greetingFor(DateTime t) => t.hour < 12
    ? 'Good morning'
    : t.hour < 17
    ? 'Good afternoon'
    : 'Good evening';

/// Home's stage: 0 nothing opened, 1 account open, 2 card ordered.
enum HomeStage { zero, one, two }

/// The demo's whole state.
class Onboarding extends ChangeNotifier {
  Onboarding({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  DateTime get today => _clock();

  ObScreen screen = ObScreen.welcome;
  HomeStage stage = HomeStage.zero;

  void go(ObScreen s) {
    screen = s;
    notifyListeners();
  }

  void changed() => notifyListeners();

  /// Counts restarts: Home's account starts again with each.
  int run = 0;

  /// Back to the Welcome screen with nothing kept.
  void restart() {
    run++;
    screen = ObScreen.welcome;
    stage = HomeStage.zero;
    signStep = SignStep.name;
    callName = phone = username = pin = '';
    faceId = null;
    persona = null;
    nid = null;
    _resetOpening();
    stoppedAt = null;
    _resetCard();
    _cardStarted = false;
    _resetLogin();
    homePreview = null;
    demoHome = null;
    notifyListeners();
  }

  // ── Logging in ──

  PhoneOwner owner = PhoneOwner.migrate;

  /// The real Home as a full customer's: after logging in (returning), or a
  /// Demo sheet preview. Null: Home follows onboarding.
  dash.HomeStage? homePreview;

  /// The name on their record ("What should we call you").
  String get ownerName => callName.isEmpty ? 'Mariah' : greetName;

  /// Their full name for Home: from the NID they scanned (Mariah Khatun or
  /// Rafiq Uddin), or for logging in, the record's.
  String get fullName => nid?.properName ?? (callName.isEmpty ? 'Mariah Khatun' : callName);

  /// Non-breaking spaces: the number never wraps.
  static const recordPhone = '+880\u00a017••\u00a0•••\u00a0902';

  String loginUsername = '';
  String newUsername = '';
  UpdateStep updateStep = UpdateStep.secure;

  /// The tutorial was opened from the username step's "?".
  bool tourFromHelp = false;

  /// After "Checking your username": the update's code sheet is due.
  bool codeDue = false;

  /// The update's code was right: its step 1 shows finished on Back.
  bool codeVerified = false;

  /// The language switch shows the other language.
  bool bangla = false;

  void _resetLogin() {
    loginUsername = newUsername = '';
    updateStep = UpdateStep.secure;
    tourFromHelp = codeDue = codeVerified = false;
  }

  /// The demo's "Who is this phone's owner?": everything starts again, on
  /// Welcome or, for a remembered phone, on its greeting.
  void pickOwner(PhoneOwner o) {
    restart();
    owner = o;
    if (o.remembered) {
      stage = HomeStage.two;
      faceId = o == PhoneOwner.face || o == PhoneOwner.touch;
      go(ObScreen.returning);
    }
  }

  /// The Demo sheet's "Show Home as" choice; null otherwise.
  DemoHome? demoHome;

  /// The Demo sheet's "Show Home as": Mariah, signed up, at that moment.
  void showHome(DemoHome h) {
    restart();
    demoHome = h;
    callName = 'Mariah';
    phone = '01712290902';
    username = 'mariah.k';
    faceId = h == DemoHome.returning || h == DemoHome.latest;
    if (h != DemoHome.stage0) {
      pickPersona(Persona.existing);
      livesAtPermanent = true;
    }
    // Latest release is on from here, so the account and books are hers.
    setLatestRelease(h == DemoHome.latest);
    switch (h) {
      case DemoHome.stage0:
        stage = HomeStage.zero;
      case DemoHome.stage0x:
        stage = HomeStage.zero;
        done.addAll({0, 1});
        step = 2;
        sub = OpenSub.facePrep;
        stoppedAt = 2;
      case DemoHome.stage1:
        stage = HomeStage.one;
        done.addAll({0, 1, 2, 3, 4, 5});
        addNominee(
          Nominee(name: 'Sumaiya Akter', relation: 'Sister', dob: DateTime(1994, 3, 2), idNumber: '1234567890'),
        );
      case DemoHome.cardOrdered:
        stage = HomeStage.two;
      case DemoHome.funded:
        stage = HomeStage.two;
        homePreview = dash.HomeStage.funded;
      case DemoHome.returning:
        stage = HomeStage.two;
        homePreview = dash.HomeStage.returning;
      case DemoHome.latest:
        stage = HomeStage.two;
        homePreview = dash.HomeStage.latest;
    }
    go(ObScreen.home);
  }

  /// "What's your username?" answered: a moment's check.
  void checkUsername(String u) {
    loginUsername = u;
    go(ObScreen.checking);
  }

  /// The check is done: the mPIN, or for the update the code.
  void checked() {
    if (owner == PhoneOwner.migrate) {
      codeDue = true;
      go(ObScreen.login);
    } else {
      go(ObScreen.loginPin);
    }
  }

  void setUpdateStep(UpdateStep s) {
    updateStep = s;
    screen = ObScreen.update;
    notifyListeners();
  }

  /// In: the app's Home, as a customer who already banks. The phone now
  /// remembers them.
  void loggedIn() {
    if (!owner.remembered) owner = faceId == true ? PhoneOwner.face : PhoneOwner.pin;
    if (nid == null) homePreview = dash.HomeStage.returning;
    stage = HomeStage.two;
    go(ObScreen.home);
  }

  /// Log out (Profile on Home): this phone greets them by name next time.
  void logOut() {
    if (!owner.remembered) owner = faceId == true ? PhoneOwner.face : PhoneOwner.pin;
    go(ObScreen.returning);
  }

  // ── The login made at sign-up ──

  SignStep signStep = SignStep.name;

  /// What to call them: every greeting. The NID name is used for everything else.
  String callName = '';
  String phone = '';
  String username = '';
  String pin = '';
  bool? faceId;

  String get greetName => firstName(callName.isEmpty ? 'there' : callName);

  // ── Account opening ──

  Persona? persona;

  /// What was read from the NID (corrected, for a new customer).
  NidRecord? nid;

  int step = 0;
  OpenSub sub = OpenSub.compliance;
  final Set<int> done = {};

  /// Set when they leave midway: Home shows the resume block.
  int? stoppedAt;

  /// How many face checks still to come will fail (no demo gesture shows it;
  /// tests set it to see the failure alert).
  int faceCheckFailures = 0;

  bool? usPerson;
  String usTaxNumber = '';
  bool frontScanned = false;
  bool backScanned = false;
  String? father;
  String? mother;
  String? permanent;

  /// Null: not answered; true: lives at the permanent address.
  bool? livesAtPermanent;
  BdAddress? present;
  String? marital;
  String spouse = '';
  String? occupation;
  bool _prefilled = false;
  final List<Nominee> nominees = [];

  bool get existing => persona == Persona.existing;
  bool get resuming => stage == HomeStage.zero && stoppedAt != null;

  void _resetOpening() {
    step = 0;
    sub = OpenSub.compliance;
    done.clear();
    usPerson = null;
    usTaxNumber = '';
    frontScanned = backScanned = false;
    father = mother = permanent = null;
    livesAtPermanent = null;
    present = null;
    marital = occupation = null;
    spouse = '';
    _prefilled = false;
    nominees.clear();
    persona = null;
    nid = null;
  }

  /// "Open an account": a fresh start on the intro.
  void openAccount() {
    _resetOpening();
    stoppedAt = null;
    go(ObScreen.intro);
  }

  /// "Start over" from the resume block.
  void startOver() => openAccount();

  /// "Let's go".
  void beginOpening() {
    step = 0;
    sub = OpenSub.compliance;
    go(ObScreen.opening);
  }

  /// ✕ on any step: progress kept, Home shows where they stopped (stage 0.x).
  void leaveOpening() {
    stoppedAt = step;
    go(ObScreen.home);
  }

  /// ✕ on the intro, before "Let's go": nothing was started, so Home stays
  /// at stage 0 ("Open an account"), not 0.x.
  void closeIntro() => go(ObScreen.home);

  /// Back to the exact step, earlier answers kept.
  void resume() => go(ObScreen.opening);

  /// Back: steps 2 to 6 have it, never step 1 or within a step.
  bool get canGoBack => step >= 1;

  /// Back to the previous step, shown finished. A new customer has no step 4.
  void backStep() {
    var k = step - 1;
    if (k == 3 && !existing) k = 2;
    step = k;
    sub = finishedSub(k);
    notifyListeners();
  }

  void setSub(OpenSub s) {
    sub = s;
    notifyListeners();
  }

  /// Step [i] finished: on to the next one. Returns a toast to show, if any.
  String? complete(int i) {
    done.add(i);
    return _next(i + 1);
  }

  String? _next(int k) {
    String? toast;
    if (k == 3 && !existing) {
      if (done.add(3)) toast = 'Your number is already verified, so step 4 is done';
      k = 4;
    }
    if (k >= openingSteps.length) {
      stage = HomeStage.one;
      stoppedAt = null;
      go(ObScreen.opened);
      return toast;
    }
    step = k;
    // Coming forward again through a finished step: it stays finished.
    if (done.contains(k)) {
      if (k == 4) _prefillDetails();
      sub = finishedSub(k);
      notifyListeners();
      return toast;
    }
    sub = switch (k) {
      0 => OpenSub.compliance,
      1 => OpenSub.nidPrep,
      2 => OpenSub.facePrep,
      3 => OpenSub.link,
      4 => OpenSub.present,
      _ => OpenSub.nominees,
    };
    if (k == 4) {
      _prefillDetails();
      sub = detailsNext;
    }
    notifyListeners();
    return toast;
  }

  /// The record (existing) or the NID (new) fills what it can, once.
  void _prefillDetails() {
    if (_prefilled) return;
    _prefilled = true;
    final r = nid!;
    father = r.father;
    mother = r.mother;
    permanent = r.permanent;
    if (existing) {
      livesAtPermanent = true;
      marital = r.marital;
      spouse = r.spouse ?? '';
      occupation = r.occupation;
    }
  }

  /// The first unanswered detail, or the review.
  OpenSub get detailsNext => livesAtPermanent == null
      ? OpenSub.present
      : marital == null
      ? OpenSub.marital
      : (marital == 'Married' && spouse.trim().isEmpty)
      ? OpenSub.spouse
      : occupation == null
      ? OpenSub.occupation
      : OpenSub.detailsReview;

  void nextDetail() => setSub(detailsNext);

  /// A sample NID picked on the camera.
  void pickPersona(Persona p) {
    if (persona != p) nid = sampleNids[p];
    persona = p;
    notifyListeners();
  }

  void pickMarital(String m) {
    marital = m;
    if (m != 'Married') {
      spouse = '';
    } else if (existing && spouse.isEmpty) {
      spouse = nid?.spouse ?? '';
    }
    nextDetail();
  }

  /// Add a nominee; shares go back to equal.
  void addNominee(Nominee n) {
    nominees.add(n);
    shareEqually(nominees);
    notifyListeners();
  }

  /// 5% steps, never under 5 or over 100.
  void nudgeShare(int i, int by) {
    final n = nominees[i];
    n.share = (n.share + by).clamp(5, 100);
    notifyListeners();
  }

  /// Changed details; the share stays.
  void updateNominee(int i, Nominee n) {
    n.share = nominees[i].share;
    nominees[i] = n;
    notifyListeners();
  }

  /// Gone; whoever is left goes back to equal shares.
  void removeNominee(int i) {
    nominees.removeAt(i);
    shareEqually(nominees);
    notifyListeners();
  }

  void splitEqually() {
    shareEqually(nominees);
    notifyListeners();
  }

  /// The account opened (mock).
  static const accountNumber = '2901 2230 9421 9';
  static const accountType = '$kBrandApp Simplified';
  String get accountLast4 => accountNumber.replaceAll(' ', '').substring(9);

  // ── The card ──

  /// The card order's answers (the questions are shared with a re-issue).
  final cardOrder = CardOrder();

  CardStep get cardStep => cardOrder.step;
  set cardStep(CardStep s) => cardOrder.step = s;
  CardDesign get design => cardOrder.design;
  set design(CardDesign d) => cardOrder.design = d;
  String get nameOnCard => cardOrder.nameOnCard;
  set nameOnCard(String v) => cardOrder.nameOnCard = v;
  Delivery? get delivery => cardOrder.delivery;
  set delivery(Delivery? v) => cardOrder.delivery = v;
  BdAddress? get deliveryAddress => cardOrder.deliveryAddress;
  set deliveryAddress(BdAddress? v) => cardOrder.deliveryAddress = v;
  Activation? get activation => cardOrder.activation;
  set activation(Activation? v) => cardOrder.activation = v;

  void _resetCard() => cardOrder.reset();

  /// Where they live now: the present address, or the permanent one.
  String get livesAt =>
      livesAtPermanent == false && present != null ? present!.line : (permanent ?? nid?.permanent ?? '');

  /// A card order left with ✕: its answers wait for "Order your card".
  bool _cardStarted = false;

  /// "Order your card": where they left off, or fresh with the name from the
  /// NID (first two words).
  void orderCard() {
    if (!_cardStarted) {
      _resetCard();
      nameOnCard = (nid?.name ?? callName.toUpperCase()).split(' ').take(2).join(' ');
      _cardStarted = true;
    }
    go(ObScreen.card);
  }

  void setCardStep(CardStep s) {
    cardStep = s;
    notifyListeners();
  }

  void cardOrdered() {
    _cardStarted = false;
    stage = HomeStage.two;
    go(ObScreen.cardDone);
  }
}
