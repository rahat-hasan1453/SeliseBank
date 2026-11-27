import 'package:flutter/widgets.dart';

import '../../contacts/benny_book.dart' show BennysDemo, bennyBook;
import '../../upcoming/upcoming_data.dart' show upcomingBook;
import '../../card/card_state.dart';
import '../../transfer/transfer_data.dart' show Favorite;
import '../../../brand/brand_config.dart';

/// Where a customer is with Prime NOW, for previewing Home: a brand-new
/// account, the same account after its first Add Money, and a regular.
enum HomeStage {
  day1('Day 1'),
  funded('After first Add Money'),
  returning('Returning'),

  /// The Demo sheet's Latest release: the released app's full customer.
  latest('Latest release');

  const HomeStage(this.label);
  final String label;
}

/// Before and just after onboarding: what Home's header asks for, and
/// whether the account-only widgets are locked. [none] is the normal Home.
enum OnboardingStage {
  none('Off'),

  /// No account yet: "Open an account"; widgets locked.
  openAccount('Open'),

  /// Opening was started and left part-way: "Resume" or "Start over".
  resume('Resume'),

  /// The account is open, with ৳0 and no card: "Order your card".
  orderCard('Card');

  const OnboardingStage(this.label);
  final String label;

  /// Widgets that need an account are dimmed with a lock.
  bool get locked => this == openAccount || this == resume;
}

/// Account opening's steps, in order (mock until onboarding lands).
const onboardingSteps = [
  'Your mobile number',
  'Your NID',
  'A selfie',
  'Your $kBrandBank account',
  'Your details',
  'Your mPIN',
];

/// Where the customer left off: the step to resume at (0-based), and
/// roughly how long the rest takes. Mock.
const resumeStep = 3;
const resumeMinutesLeft = 3;

/// Steps left, the resumed one included.
int get stepsLeft => onboardingSteps.length - resumeStep;

/// Months of activity before NOW Advance and WeGrow unlock. Mock: the bank
/// hasn't confirmed the real rule yet.
const loanUnlockMonths = 3;

/// What the customer has (or hasn't yet) on their account. Each Home widget
/// reads it to choose between its empty state and its filled one, so Home
/// keeps the same layout from day one and nothing moves when data arrives.
class HomeDataState extends ChangeNotifier {
  HomeDataState({
    required this.card,
    this.balanceFunded = true,
    this.firstDeposit = 0,
    this.hasRecipients = true,
    this.hasSpending = true,
    this.hasBills = true,
    this.activeMonths = 14,
    this.faceIdOn = true,
    this.identityVerified = true,
    this.stage = HomeStage.returning,
  });

  /// A brand-new account (Day 1), for a preview outside Home: it leaves the
  /// app's Bennys as they are (only Home's own data switches them).
  factory HomeDataState.day1(CardController card) =>
      HomeDataState(card: card)..apply(HomeStage.day1, bennys: false);

  final CardController card;
  HomeStage stage;

  /// Money has come in at least once; [firstDeposit] was the first amount.
  bool balanceFunded;
  double firstDeposit;

  /// Saved or recent transfer recipients.
  bool hasRecipients;

  /// People paid this session by a customer who started with none
  /// ([hasRecipients] false), newest first: Transfer's Recent and Home's
  /// Transfer widget show them, so "People you pay will show up here." holds.
  final paid = <Favorite>[];

  void addPaid(Favorite f) => _set(() {
    paid
      ..removeWhere((p) => p.account == f.account)
      ..insert(0, f);
  });

  /// Money has gone out (anything for Money Flow to chart).
  bool hasSpending;

  /// The customer's own bills (mock data). A bill they schedule counts too.
  bool hasBills;
  int activeMonths;
  bool faceIdOn;
  bool identityVerified;

  /// Onboarding: the header and locked widgets for a customer without an
  /// account yet (dev preview until onboarding lands).
  OnboardingStage onboarding = OnboardingStage.none;

  /// Opening left part-way: steps done and the step to resume at (mock
  /// until onboarding sets them).
  int resumeDone = resumeStep;
  String resumeNext = onboardingSteps[resumeStep];

  /// Steps left, the resumed one included.
  int get resumeLeft => onboardingSteps.length - resumeDone;

  /// "You're all set" was shown: the checklist leaves on the next visit.
  bool celebrated = false;

  /// It was shown on this visit, so it stays until Home is left.
  bool _celebratingNow = false;

  /// The customer hid Getting started (it can come back from Customize).
  bool checklistHidden = false;

  /// Face ID was off when the account opened: Getting started asks for it
  /// (and keeps the row, ticked, once it's on). On from sign-up: no row.
  bool faceIdTask = false;

  /// Getting started's rows for this customer, in order.
  List<ChecklistTask> get tasks => [
    for (final t in gettingStarted)
      if (t.id != 'faceid' || faceIdTask) t,
  ];

  /// Getting started belongs on Home from the moment the account opens
  /// (stage 1), for a customer still setting up who hasn't hidden it.
  bool get wantsChecklist =>
      !onboarding.locked &&
      stage != HomeStage.returning &&
      !checklistHidden &&
      !(checklistComplete && celebrated && !_celebratingNow);

  bool get hasCard => card.status != CardStatus.none;
  bool get loanEligible => activeMonths >= loanUnlockMonths;
  bool get hasAnyBill => hasBills || upcomingBook.hasBill;

  /// Money Flow: nothing yet, the first deposit only, or the full widget.
  FlowDataState get flow => !balanceFunded
      ? FlowDataState.empty
      : hasSpending
      ? FlowDataState.normal
      : FlowDataState.firstDeposit;

  int get checklistDone => tasks.where((t) => t.done(this)).length;
  bool get checklistComplete => checklistDone == tasks.length;

  void _set(VoidCallback f) {
    f();
    notifyListeners();
  }

  /// Sets everything to how [s] looks (the dev preview switch). [bennys]:
  /// also show or hide the app-wide Bennys (Day 1 has none).
  void apply(HomeStage s, {bool bennys = true}) => _set(() {
    stage = s;
    onboarding = OnboardingStage.none;
    final regular = s == HomeStage.returning;
    balanceFunded = s != HomeStage.day1;
    firstDeposit = s == HomeStage.day1 ? 0 : 5000;
    hasRecipients = regular;
    // A new customer has no Bennys yet either: every flow shows its first-time lines.
    if (bennys) bennyBook.demo = regular ? BennysDemo.normal : BennysDemo.none;
    hasSpending = regular;
    hasBills = regular;
    activeMonths = regular ? 14 : 0;
    faceIdOn = regular;
    faceIdTask = !regular;
    identityVerified = true;
    celebrated = false;
    checklistHidden = false;
    card.status = regular ? CardStatus.active : CardStatus.none;
    card.setOpen(false);
  });

  /// Shows [s]: a brand-new customer's empty data with that stage's header.
  void setOnboarding(OnboardingStage s) {
    if (s != OnboardingStage.none) apply(HomeStage.day1);
    _set(() => onboarding = s);
  }

  void markFunded(double amount) => _set(() {
    if (!balanceFunded) firstDeposit = amount;
    balanceFunded = true;
  });

  void turnOnFaceId() => _set(() => faceIdOn = true);

  /// Orders the debit card: inactive, arriving in a week.
  void orderCard(DateTime today, {bool virtual = false}) => _set(() {
    card.order(today.add(const Duration(days: 7)), virtual: virtual);
  });

  void markCelebrated() {
    celebrated = true;
    _celebratingNow = true;
  }

  void setChecklistHidden(bool v) => _set(() => checklistHidden = v);

  /// Something outside changed what counts as done (a bill scheduled).
  void refresh() => notifyListeners();
}

enum FlowDataState { empty, firstDeposit, normal }

/// What a Getting started row does when tapped.
enum ChecklistAction { none, addMoney, orderCard, faceId, scheduleBill }

/// One Getting started row. The list is config: change [gettingStarted] to
/// add a nominee, a transaction PIN, linking bKash…
class ChecklistTask {
  const ChecklistTask({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.done,
  });

  final String id;
  final String title;
  final String subtitle;
  final ChecklistAction action;
  final bool Function(HomeDataState s) done;
}

bool _funded(HomeDataState s) => s.balanceFunded;
bool _faceId(HomeDataState s) => s.faceIdOn;
bool _bill(HomeDataState s) => s.hasAnyBill;

/// The Getting started checklist, in order. The card isn't a task: it has
/// its own spot at the top of Home. Face ID is asked only when it was off
/// (see [HomeDataState.tasks]).
const gettingStarted = [
  ChecklistTask(
    id: 'addmoney',
    title: 'Add money',
    subtitle: 'From bKash, Nagad, card or another bank',
    action: ChecklistAction.addMoney,
    done: _funded,
  ),
  ChecklistTask(
    id: 'faceid',
    title: 'Turn on Face ID',
    subtitle: 'Log in and approve payments faster',
    action: ChecklistAction.faceId,
    done: _faceId,
  ),
  ChecklistTask(
    id: 'bill',
    title: 'Schedule a bill',
    subtitle: 'Pay DESCO, WASA or Titas automatically',
    action: ChecklistAction.scheduleBill,
    done: _bill,
  ),
];

/// Gives Home widgets the [HomeDataState]. Outside a scope (previews in
/// sheets, tests of a single widget) they show the returning customer.
class HomeDataScope extends InheritedNotifier<HomeDataState> {
  const HomeDataScope({super.key, required HomeDataState data, required super.child}) : super(notifier: data);

  static HomeDataState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HomeDataScope>()?.notifier;
}
