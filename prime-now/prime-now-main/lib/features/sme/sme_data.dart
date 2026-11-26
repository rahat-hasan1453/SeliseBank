import 'package:flutter/foundation.dart';

import '../onboarding/onboarding_data.dart' show Nominee, shareEqually;
import '../upgrade/upgrade_data.dart' show ProofFile;

/// SME (Small and Medium Enterprise): a personal customer's business banking.
/// One business per person: an "SME user" with its own SME mPIN, registered
/// with an OTP to the personal account's mobile; it then opens one business
/// account in five steps. A high-risk application goes to the bank's manual review
/// (contact point verification) before the account opens.

/// The five steps of opening a business account, in order.
enum SmeStep {
  documents('Documents', 'BIN certificate and trade licence'),
  details('Business details', 'Type, TIN, turnover and size'),
  face('Face check', 'A quick check that it’s you'),
  nominees('Nominees', 'Who receives the money'),
  open('Open account', 'Check and submit');

  const SmeStep(this.title, this.line);
  final String title;
  final String line;
}

const smeStepTitles = ['Documents', 'Details', 'Face', 'Nominees', 'Open'];

enum SmeStatus { opening, review, open }

/// The kinds of business (the screenshots' "Profession").
const smeBusinessTypes = ['Trader', 'Retailer', 'Wholesaler', 'Manufacturer', 'Service provider', 'Other'];

/// Number of people working in the business (the screenshots' "Manpower").
const smeStaffBands = ['Just me', '2 to 10', '11 to 50', '51 to 250', 'More than 250'];

class SmeBusiness {
  SmeBusiness({required this.name, this.status = SmeStatus.opening, Set<SmeStep>? done, this.accountNo})
    : done = done ?? {};

  String name;
  SmeStatus status;
  final Set<SmeStep> done;
  String? accountNo;

  // Documents
  ProofFile? bin;
  ProofFile? licence;

  // Business details
  String? type;
  String? address;
  String? tin;
  double? turnover;
  double? income;
  String? staff;
  double? assets;

  // Nominees: null not answered yet; true the personal account's.
  bool? sameNominees;
  final nominees = <Nominee>[];

  DateTime? submitted;

  /// The first step not done yet (Open account once all are).
  SmeStep get next => SmeStep.values.firstWhere((s) => !done.contains(s), orElse: () => SmeStep.open);

  String get last4 {
    final d = (accountNo ?? '').replaceAll(' ', '');
    return d.length >= 4 ? d.substring(d.length - 4) : d;
  }

  /// Where the business is, in a line.
  String get statusLine => switch (status) {
    SmeStatus.open => 'Business account ••$last4',
    SmeStatus.review => 'Under review · the bank will contact you',
    SmeStatus.opening when done.isEmpty => 'No business account yet',
    SmeStatus.opening => 'Opening · ${done.length} of 5 done',
  };

  String get initials => name.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join();
}

/// Where the SME app is.
enum SmePage {
  intro,
  register,
  unlock,
  reset,
  changeCurrent,
  newPin,
  ready,
  home,
  documents,
  details,
  face,
  nominees,
  review,
  opened,
  checking,
}

/// Why a new SME mPIN is being set.
enum PinPurpose { register, reset, change }

/// Registering a business: its name, the code, then the mPIN.
enum RegStep { name, code }

/// Business details, one question at a time.
enum DetailSub { name, type, tin, turnover, income, staff, assets, check }

/// Demo starting points: where the person's one business is.
enum SmeDemo {
  notOpened('Business: not opened yet', 'Opens on “Open your SME space”'),
  opening('Business: opening part-way', 'Documents done; four steps to go'),
  review('Business: under review', 'The bank is checking it'),
  justOpened('Business: just opened (empty)', 'Its account is open; nothing in or out yet'),
  active('Business: with activity', 'Suppliers, staff, rent and collections');

  const SmeDemo(this.label, this.line);
  final String label;
  final String line;

  /// The business account is open.
  bool get open => this == justOpened || this == active;
}

/// The person's business (SME): one only. Before its account opens, the SME
/// app is its opening; once open, its SME mPIN unlocks business mode.
class Sme extends ChangeNotifier {
  Sme({SmeDemo demo = SmeDemo.active}) {
    setDemo(demo, notify: false);
  }

  /// The one business (null before it's started).
  SmeBusiness? current;

  SmePage page = SmePage.intro;

  /// Pages slide in from the right going forward, from the left going back.
  bool forward = true;

  // Registration
  RegStep regStep = RegStep.name;
  String newName = '';
  PinPurpose purpose = PinPurpose.register;

  DetailSub detailSub = DetailSub.type;

  bool submitting = false;

  /// Opened from business Settings (Change or Forgot SME mPIN): the new mPIN
  /// closes the app back to Settings.
  bool fromSettings = false;

  /// Enters business mode (set by whoever opened the app).
  VoidCallback? enter;

  // Demo
  SmeDemo demo = SmeDemo.active;
  bool reviewNext = false;
  bool wrongPinNext = false;

  /// The business account is open.
  bool get isOpen => current?.status == SmeStatus.open;

  void setDemo(SmeDemo d, {bool notify = true}) {
    demo = d;
    current = switch (d) {
      SmeDemo.notOpened => null,
      SmeDemo.opening => _opening(),
      SmeDemo.review => _review(),
      SmeDemo.justOpened || SmeDemo.active => _open(),
    };
    page = startPage;
    forward = false;
    if (notify) notifyListeners();
  }

  static SmeBusiness _opening() => SmeBusiness(name: 'Rahman Traders', done: {SmeStep.documents})
    ..bin = const ProofFile(name: 'BIN certificate.pdf', bytes: 846000)
    ..licence = const ProofFile(name: 'Trade licence 2026.pdf', bytes: 1210000);
  static SmeBusiness _review() =>
      SmeBusiness(name: 'Rahman Traders', status: SmeStatus.review, done: {...SmeStep.values})
        ..submitted = DateTime(2026, 11, 8);
  static SmeBusiness _open() =>
      SmeBusiness(name: 'Rahman Traders', status: SmeStatus.open, done: {...SmeStep.values}, accountNo: openAccountNo)
        ..type = 'Wholesaler'
        ..tin = '412345678901'
        ..bin = const ProofFile(name: 'BIN certificate.pdf', bytes: 846000)
        ..licence = const ProofFile(name: 'Trade licence 2026.pdf', bytes: 1210000)
        ..address = '14 Moulvibazar Road, Old Dhaka'
        ..sameNominees = true;

  /// The business account's number in the demo.
  static const openAccountNo = '2901 2230 4471';

  /// Where the app opens: the intro, the opening, or the SME mPIN.
  SmePage get startPage => switch (current?.status) {
    null => SmePage.intro,
    SmeStatus.open => SmePage.unlock,
    _ => SmePage.home,
  };

  void go(SmePage p, {bool back = false}) {
    forward = !back;
    page = p;
    notifyListeners();
  }

  void changed() => notifyListeners();

  void toStart() => go(startPage, back: true);

  // ── Access ──

  void startRegister() {
    newName = '';
    regStep = RegStep.name;
    purpose = PinPurpose.register;
    go(SmePage.register);
  }

  /// The new mPIN is set (registering, after Forgot, or after Change).
  void pinSet() {
    switch (purpose) {
      case PinPurpose.register:
        current = SmeBusiness(name: newName.trim());
        go(SmePage.ready);
      case PinPurpose.reset:
        // Forgot from the locked screen: the business opens.
        enter?.call();
      case PinPurpose.change:
        go(SmePage.unlock, back: true);
    }
  }

  /// Cancels the application: what was filled in and the SME mPIN go.
  void cancel() {
    current = null;
    toStart();
  }

  // ── Opening ──

  /// The page for a step.
  static SmePage pageOf(SmeStep s) => switch (s) {
    SmeStep.documents => SmePage.documents,
    SmeStep.details => SmePage.details,
    SmeStep.face => SmePage.face,
    SmeStep.nominees => SmePage.nominees,
    SmeStep.open => SmePage.review,
  };

  static SmeStep? stepOf(SmePage p) => switch (p) {
    SmePage.documents => SmeStep.documents,
    SmePage.details => SmeStep.details,
    SmePage.face => SmeStep.face,
    SmePage.nominees => SmeStep.nominees,
    SmePage.review => SmeStep.open,
    _ => null,
  };

  void openStep(SmeStep s) {
    if (s == SmeStep.details) {
      final b = current!;
      detailSub = b.done.contains(SmeStep.details) ? DetailSub.check : _firstUnansweredDetail(b);
    }
    go(pageOf(s));
  }

  /// A step finished: on to the next one not done.
  void complete(SmeStep s) {
    final b = current!;
    b.done.add(s);
    openStep(b.next);
  }

  /// Back from a step: the one before it, or the opening page.
  void stepBack(SmeStep s) {
    if (s.index == 0) return go(SmePage.home, back: true);
    final prev = SmeStep.values[s.index - 1];
    if (prev == SmeStep.details) detailSub = DetailSub.check;
    go(pageOf(prev), back: true);
  }

  DetailSub _firstUnansweredDetail(SmeBusiness b) {
    if (b.type == null) return DetailSub.type;
    if (b.tin == null) return DetailSub.tin;
    if (b.turnover == null) return DetailSub.turnover;
    if (b.income == null) return DetailSub.income;
    if (b.staff == null) return DetailSub.staff;
    if (b.assets == null) return DetailSub.assets;
    return DetailSub.check;
  }

  void answered() {
    detailSub = _firstUnansweredDetail(current!);
    notifyListeners();
  }

  void editDetail(DetailSub s) {
    detailSub = s;
    notifyListeners();
  }

  void setSameNominees(bool same, List<Nominee> starter) {
    final b = current!;
    b.sameNominees = same;
    if (!same && b.nominees.isEmpty) b.nominees.addAll(starter);
    notifyListeners();
  }

  void addNominee(Nominee n) {
    current!.nominees.add(n);
    shareEqually(current!.nominees);
    notifyListeners();
  }

  /// Submitting: the account opens, or the bank reviews it first.
  Future<void> submit() async {
    submitting = true;
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    submitting = false;
    final b = current!;
    b.done.add(SmeStep.open);
    b.submitted = DateTime.now();
    if (reviewNext) {
      reviewNext = false;
      b.status = SmeStatus.review;
      go(SmePage.checking);
    } else {
      b.status = SmeStatus.open;
      b.accountNo = openAccountNo;
      go(SmePage.opened);
    }
  }

  /// Demo: the bank approves an application under review.
  void approve(SmeBusiness b) {
    b
      ..status = SmeStatus.open
      ..accountNo = openAccountNo;
    notifyListeners();
  }
}
