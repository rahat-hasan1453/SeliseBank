import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show AssetImage, ImageProvider;

/// Settings, the skeleton: what the main page and its inner pages show.
/// Every item's real story comes later on its own branch; until then most
/// rows say "Nominees · coming soon" (their own name).

/// Where the customer is with their account: Settings shows only what
/// exists at each stage.
enum SettingsStage {
  /// Signed up, no account yet (stage 0).
  noAccount,

  /// Opening was left part-way (stage 0.x).
  opening,

  /// The account is open (stage 1 onwards).
  open,
}

/// Who is signed in, as Settings shows them. From onboarding (the NID that
/// was picked) or, for a straight login, the bank's record.
class SettingsProfile {
  const SettingsProfile({
    this.name = 'Mariah Khatun',
    this.username = 'mariah.k',
    this.biometric = 'Face ID',
    this.biometricOn = true,
    this.nominees = const [('Sumaiya Akter', 60), ('Rahim Rahman', 40)],
    String? lastLogin,
    this.stage = SettingsStage.open,
    this.callName = 'Mariah',
    this.phone = '01712290902',
    this.openingDone = 0,
    this.openingNext = '',
    this.address = 'Flat 5B, House 12, Road 7, Uttara, Dhaka 1230',
    this.email = 'mariah391@gmail.com',
    this.photo = sampleProfilePhoto,
    this.tfn,
    this.customerId = '2605710',
    this.dob = '20 Nov 1990',
    this.marital = 'Married',
    this.permanentAddress = 'House 20/3, Road 03, Block E, Dhanmondi, Dhaka 1209',
  }) : _lastLogin = lastLogin;

  /// Where they live now (certificates print it). My Profile calls it the
  /// communication address.
  final String address;

  /// On file, or null ("Not added yet").
  final String? email;

  /// Their profile photo, or null for initials.
  final ImageProvider? photo;

  /// "TFN number" on My Profile; null: "Not available".
  final String? tfn;

  /// From the bank, once the account is open.
  final String customerId;

  /// From the NID ("20 Nov 1990").
  final String dob;
  final String marital;
  final String permanentAddress;

  final SettingsStage stage;

  /// What they asked to be called; before the account there's no NID name.
  final String callName;

  /// The mobile number they signed up with ("01712290902").
  final String phone;

  /// Opening left part-way: steps done, and the next one.
  final int openingDone;
  final String openingNext;

  bool get hasAccount => stage == SettingsStage.open;

  /// "+880 17•• ••• 902".
  String get maskedPhone {
    final d = phone.replaceAll(RegExp(r'\D'), '');
    if (d.length < 6) return phone;
    return '+880 ${d.substring(1, 3)}•• ••• ${d.substring(d.length - 3)}';
  }

  /// The full name ("Mariah Khatun").
  final String name;
  final String username;

  /// "Face ID" or "Touch ID".
  final String biometric;
  final bool biometricOn;

  /// Each nominee and their share (%).
  final List<(String, int)> nominees;

  /// "4:30 PM, 13 Oct 2026". Unless given, this session's login: a few
  /// minutes before the app opened, so Settings always shows a recent one.
  String get lastLogin => _lastLogin ?? _loginAt(sessionStartedAt.subtract(const Duration(minutes: 4)));
  final String? _lastLogin;

  /// "MK"; before the account, the call name's initial ("M").
  String get initials => !hasAccount
      ? (callName.isEmpty ? '' : callName[0].toUpperCase())
      : name.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join();
}

/// The demo's profile photo.
/// The demo customer's photo (Unsplash Licence: Sunil Chandra Sharma,
/// unsplash.com/photos/mEHcxr7CxAw), cropped square, 600 px.
const sampleProfilePhoto = AssetImage('assets/dashboard/profile_photo.jpg');

/// "ma••••••@gmail.com".
String maskedEmail(String email) {
  final at = email.indexOf('@');
  if (at < 1) return email;
  return '${email.substring(0, at < 2 ? at : 2)}••••••${email.substring(at)}';
}

/// "20 •• ••••": the day only.
String maskedDob(String dob) => '${dob.split(' ').first} •• ••••';

/// A whole address: something@something.xx.
bool validEmail(String e) => RegExp(r'^[^@\s]+@[^@\s]+\.[A-Za-z]{2,}$').hasMatch(e) && emailTypo(e) == null;

/// Common slips in the domain, and what was meant.
const _domainSlips = {
  'gmil.com': 'gmail.com',
  'gmai.com': 'gmail.com',
  'gamil.com': 'gmail.com',
  'gnail.com': 'gmail.com',
  'gmail.co': 'gmail.com',
  'gmaill.com': 'gmail.com',
  'yaho.com': 'yahoo.com',
  'yahooo.com': 'yahoo.com',
  'hotmial.com': 'hotmail.com',
  'outlok.com': 'outlook.com',
};

/// "mariah@gmil.com" → "mariah@gmail.com"; null when the domain looks right.
String? emailTypo(String e) {
  final at = e.lastIndexOf('@');
  if (at < 1) return null;
  final fix = _domainSlips[e.substring(at + 1).toLowerCase()];
  return fix == null ? null : '${e.substring(0, at)}@$fix';
}

/// A full name as on the NID (account open): two words of 2+ letters. Before
/// the account, what to call them: 2+ letters.
bool validProfileName(String v, {required bool full}) {
  final letters = v.replaceAll(RegExp(r'[^A-Za-z]'), '');
  if (!full) return letters.length >= 2;
  return v.trim().split(RegExp(r'\s+')).where((w) => w.replaceAll(RegExp(r'[^A-Za-z]'), '').length >= 2).length >= 2;
}

/// "2 nominees · 60% and 40%".
String nomineesLine(List<(String, int)> n) {
  if (n.isEmpty) return 'None added yet';
  if (n.length == 1) return '1 nominee · 100%';
  final shares = [for (final (_, s) in n) '$s%'];
  final list = '${shares.sublist(0, shares.length - 1).join(', ')} and ${shares.last}';
  return '${n.length} nominees · $list';
}

/// The app's version as Settings shows it. Mock until the release numbering
/// is wired in.
const appVersion = 'Version 10.0.4 (2051)';

/// Which build this is. Alpha (before [alphaUntil]) adds the Feedback &
/// Help widget to the default Home; the Profile switch overrides it for
/// review.
abstract final class AppRelease {
  /// The first version that isn't alpha.
  static const alphaUntil = '11.0.0';

  /// Profile's "Alpha build" switch (null: from the version).
  static bool? override;

  static bool get isAlpha => override ?? _before(_number(appVersion), alphaUntil);

  /// "10.0.4" from "Version 10.0.4 (2051)".
  static String _number(String v) => RegExp(r'\d+(\.\d+)*').firstMatch(v)?.group(0) ?? '0';

  static bool _before(String a, String b) {
    final x = a.split('.').map(int.parse).toList(), y = b.split('.').map(int.parse).toList();
    for (var i = 0; i < 3; i++) {
      final p = i < x.length ? x[i] : 0, q = i < y.length ? y[i] : 0;
      if (p != q) return p < q;
    }
    return false;
  }
}

enum SettingsLanguage {
  english('English', null),
  bangla('বাংলা', 'Bangla');

  const SettingsLanguage(this.label, this.line);
  final String label;
  final String? line;
}

/// Face ID or Touch ID: ways to log in instead of the mPIN.
enum Biometric {
  face('Face ID'),
  touch('Touch ID');

  const Biometric(this.label);
  final String label;
}

/// What this phone has (the demo's choice; the device decides in the app).
enum PhoneBiometrics {
  face('Face ID only', 'iPhones from the X on'),
  touch('Touch ID only', 'iPhone SE and older'),
  both('Both', 'Some Android phones'),
  none('Neither', null);

  const PhoneBiometrics(this.label, this.line);
  final String label;
  final String? line;

  bool has(Biometric b) => switch (this) {
    PhoneBiometrics.face => b == Biometric.face,
    PhoneBiometrics.touch => b == Biometric.touch,
    PhoneBiometrics.both => true,
    PhoneBiometrics.none => false,
  };
}

/// The card question the bank asks to confirm it's you, if any.
enum CardQuestion {
  expiry('Card expiry', null),
  pin('Card PIN', null),
  none('No card yet', 'Three questions');

  const CardQuestion(this.label, this.line);
  final String label;
  final String? line;
}

/// What Settings' switches and choices hold while the app runs. [onBiometric]
/// and [onUsername] report changes back to the login (its greeting and the
/// username it expects).
class SettingsState extends ChangeNotifier {
  SettingsState(this.profile, {this.onBiometric, this.onUsername, this.onProfile})
    : hardware = profile.biometric == 'Touch ID' ? PhoneBiometrics.touch : PhoneBiometrics.face,
      username = profile.username,
      name = profile.name,
      callName = profile.callName,
      email = profile.email,
      photo = profile.photo,
      tfn = profile.tfn,
      address = profile.address {
    on[profile.biometric == 'Touch ID' ? Biometric.touch : Biometric.face] = profile.biometricOn;
  }

  final SettingsProfile profile;

  /// The biometric that's on now (Face ID first), or null for mPIN only.
  final ValueChanged<Biometric?>? onBiometric;
  final ValueChanged<String>? onUsername;

  /// My Profile changed something (name, email, photo, TFN, address): the
  /// app keeps it for the next Home, which starts a new SettingsState.
  final ValueChanged<SettingsState>? onProfile;

  bool notifications = true;
  SettingsLanguage language = SettingsLanguage.english;

  /// What logs in: the username (Reset username changes it).
  String username;

  /// What this phone has, and which of them is on.
  PhoneBiometrics hardware;
  final Map<Biometric, bool> on = {Biometric.face: false, Biometric.touch: false};

  // ── The demo's switches (press and hold Login and Security) ──

  CardQuestion cardQuestion = CardQuestion.expiry;

  /// "Make the next attempt fail": each applies once.
  bool failIdentity = false;
  bool failRecognise = false;
  bool notEnrolled = false;
  bool permissionOff = false;

  void _set(VoidCallback f) {
    f();
    notifyListeners();
  }

  /// Face ID or Touch ID is on.
  bool get biometricOn => on.entries.any((e) => e.value && hardware.has(e.key));

  /// The phone's biometrics, Face ID first.
  List<Biometric> get available => [
    for (final b in Biometric.values)
      if (hardware.has(b)) b,
  ];

  bool isOn(Biometric b) => hardware.has(b) && on[b]!;

  void setOn(Biometric b, bool v) {
    _set(() => on[b] = v);
    onBiometric?.call(available.where(isOn).firstOrNull);
  }

  /// The phone's own biometric on or off (the Settings widget's nudge).
  void setBiometric(bool v) {
    if (available.isEmpty) return;
    setOn(available.first, v);
  }

  void setUsername(String u) {
    _set(() => username = u);
    onUsername?.call(u);
  }

  void setHardware(PhoneBiometrics h) => _set(() {
    hardware = h;
    on.updateAll((_, _) => false);
    onBiometric?.call(null);
  });

  void setCardQuestion(CardQuestion q) => _set(() => cardQuestion = q);

  void setDemo({bool? identity, bool? recognise, bool? enrolled, bool? permission}) => _set(() {
    failIdentity = identity ?? failIdentity;
    failRecognise = recognise ?? failRecognise;
    notEnrolled = enrolled ?? notEnrolled;
    permissionOff = permission ?? permissionOff;
  });

  void setLanguage(SettingsLanguage l) => _set(() => language = l);

  // ── My Profile: what can change ──

  /// The NID name (account open) and what to call them (before it).
  String name;
  String callName;
  String? email;
  ImageProvider? photo;
  String? tfn;

  /// The communication (present) address.
  String address;

  /// The name My Profile and App Settings show.
  String get displayName => profile.hasAccount ? name : callName;

  /// "MK"; before the account, the call name's initial ("M").
  String get initials => !profile.hasAccount
      ? (callName.isEmpty ? '' : callName[0].toUpperCase())
      : name.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join();

  /// Name ✎: the NID name once the account is open, else the call name.
  void setName(String v) => _profile(() => profile.hasAccount ? name = v : callName = v);
  void setEmail(String? v) => _profile(() => email = v);
  void setPhoto(ImageProvider? v) => _profile(() => photo = v);
  void setTfn(String? v) => _profile(() => tfn = v);
  void setAddress(String v) => _profile(() => address = v);

  void _profile(VoidCallback f) {
    _set(f);
    onProfile?.call(this);
  }

  /// Demo: the next proof upload isn't verified (once).
  bool failProof = false;
  void setFailProof(bool v) => _set(() => failProof = v);

  /// "mPIN, username, Face ID on"; "Face ID and Touch ID off"; with neither,
  /// "mPIN and username".
  String get securityLine {
    final have = available;
    if (have.isEmpty) return 'mPIN and username';
    final lit = [
      for (final b in have)
        if (on[b]!) b.label,
    ];
    final names = lit.isEmpty ? [for (final b in have) b.label] : lit;
    return 'mPIN, username, ${names.join(' and ')} ${lit.isEmpty ? 'off' : 'on'}';
  }

  /// "English · Transparent · notifications on", with the app's [theme].
  /// "English · Transparent · Blue · notifications on".
  /// Null [skin]: business, which has one look.
  String preferencesLine(String theme, [String? skin = 'Purple']) =>
      '${language == SettingsLanguage.bangla ? 'Bangla' : language.label} · $theme · '
      '${skin == null ? '' : '$skin · '}notifications ${notifications ? 'on' : 'off'}';
}

/// When this app session began (the demo's "login").
final sessionStartedAt = DateTime.now();

String _loginAt(DateTime t) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.hour < 12 ? 'AM' : 'PM'}, ${t.day} ${months[t.month - 1]} ${t.year}';
}
