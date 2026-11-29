import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;

import '../../design_system/design_system.dart' show PNGlyph;
import '../upcoming/upcoming_data.dart' show Repeat, RepeatUnit;
import 'family2_data.dart';

export 'family2_data.dart';

/// Family: the parent's side of the separate Prime NOW Kids app. Children,
/// their tasks and settings; goals, borrowing and lessons are sample data
/// until their own branches.

// ── Children ──

enum KidCard { none, active, blocked }

class Kid {
  const Kid({
    required this.id,
    required this.name,
    required this.age,
    required this.color,
    required this.balance,
    required this.approveTasks,
    required this.card,
    required this.account,
    required this.score,
  });

  final String id;
  final String name;
  final int age;
  final Color color;

  final double balance;

  /// "Finished tasks": true = I check, then pay.
  final bool approveTasks;
  final KidCard card;

  /// The last four of their Prime First Account.
  final String account;

  /// Performance score this month, out of 10 (the backend owns it).
  final double score;

  String get initial => name[0];

  /// "Shakir’s".
  String get possessive => '$name’s';
}

const sampleKids = [
  Kid(
    id: 'shakir',
    name: 'Shakir',
    age: 14,
    color: Color(0xFF9EE6C4),
    balance: 12000,
    approveTasks: true,
    card: KidCard.active,
    account: '4417',
    score: 8.8,
  ),
  Kid(
    id: 'zarin',
    name: 'Zarin',
    age: 12,
    color: Color(0xFF9ED8FF),
    balance: 3450,
    approveTasks: false,
    card: KidCard.none,
    account: '7752',
    score: 7.2,
  ),
  Kid(
    id: 'arshia',
    name: 'Arshia',
    age: 9,
    color: Color(0xFFFFC59E),
    balance: 860,
    approveTasks: true,
    card: KidCard.active,
    account: '2093',
    score: 6.4,
  ),
  Kid(
    id: 'raiha',
    name: 'Raiha',
    age: 7,
    color: Color(0xFFF6B8CB),
    balance: 420,
    approveTasks: true,
    card: KidCard.none,
    account: '5186',
    // Under 5: "Getting started", so her Borrow Cash shows "Not yet".
    score: 4.2,
  ),
];

// ── The score (placeholders: the backend owns the scale and the amounts) ──

typedef ScoreLevel = ({String range, String name, String unlocks, double from, double to});

const scoreLevels = <ScoreLevel>[
  (range: '0–4', name: 'Getting started', unlocks: 'Can’t borrow yet', from: 0, to: 5),
  (range: '5–7', name: 'Good', unlocks: 'Can borrow up to ৳2,000', from: 5, to: 8),
  (range: '8–9', name: 'Excellent', unlocks: 'Can borrow up to ৳4,000', from: 8, to: 10),
  (range: '10', name: 'Top of the family', unlocks: 'Can borrow up to ৳5,000, the most there is', from: 10, to: 11),
];

ScoreLevel levelOf(double score) => scoreLevels.lastWhere((l) => score >= l.from);

// ── Tasks ──

/// What a task is about: its line icon and tint. Custom tasks get a pencil.
enum TaskKind {
  bed(PNGlyph.bed, Color(0xFF9ED8FF)),
  room(PNGlyph.home, Color(0xFFB9A7FF)),
  homework(PNGlyph.bookOpen, Color(0xFFF6B8CB)),
  dishes(PNGlyph.utensils, Color(0xFFFFC59E)),
  trash(PNGlyph.trash, Color(0xFFD6D3E0)),
  laundry(PNGlyph.shirt, Color(0xFF9ED8FF)),
  pet(PNGlyph.paw, Color(0xFFF5C26B)),
  plants(PNGlyph.sprout, Color(0xFF9EE6C4)),
  custom(PNGlyph.edit, Color(0xFFB9A7FF));

  const TaskKind(this.glyph, this.tint);
  final PNGlyph glyph;
  final Color tint;
}

/// The popular tasks, with their suggested checklists.
typedef TaskPreset = ({String id, String name, TaskKind kind, List<String> list});

const taskPresets = <TaskPreset>[
  (
    id: 'bed',
    name: 'Make your bed',
    kind: TaskKind.bed,
    list: ['Straighten the sheet', 'Pillow on top', 'Fold the blanket'],
  ),
  (
    id: 'room',
    name: 'Tidy your room',
    kind: TaskKind.room,
    list: ['Pick up clothes', 'Put toys away', 'Organise the desk'],
  ),
  (id: 'hw', name: 'Do homework', kind: TaskKind.homework, list: ['All subjects done', 'Bag packed for tomorrow']),
  (id: 'table', name: 'Set the table', kind: TaskKind.dishes, list: ['Plates and glasses', 'Spoons and napkins']),
  (
    id: 'dish',
    name: 'Help with the dishes',
    kind: TaskKind.dishes,
    list: ['Clear the table', 'Wash and dry', 'Put them away'],
  ),
  (id: 'trash', name: 'Take out the trash', kind: TaskKind.trash, list: ['Tie the bag', 'Put in a new bag']),
  (id: 'laundry', name: 'Fold the laundry', kind: TaskKind.laundry, list: ['Fold', 'Put it away']),
  (id: 'pet', name: 'Feed or walk the pet', kind: TaskKind.pet, list: ['Food and water', 'A short walk']),
  (id: 'plants', name: 'Water the plants', kind: TaskKind.plants, list: ['Balcony', 'Living room']),
];

/// Where one child is on one task. There's no "in progress": the parent
/// never sees one. Overdue is for one-off tasks only.
enum KidStatus { review, overdue, redo, todo, paid }

/// Urgency order for chips and lists: to review first.
int urgency(KidStatus s) => s.index;

/// A day in a daily task's week strip. [off]: before the task started.
enum DayMark { done, review, missed, todo, future, off }

DayMark _mark(String ch) => switch (ch) {
  'd' => DayMark.done,
  'r' => DayMark.review,
  'm' => DayMark.missed,
  't' || 'x' => DayMark.todo,
  'o' => DayMark.off,
  _ => DayMark.future,
};

List<DayMark> weekFrom(String code) => [for (var i = 0; i < 7; i++) _mark(i < code.length ? code[i] : ' ')];

class FamilyTask {
  FamilyTask({
    required this.id,
    required this.name,
    required this.kind,
    required this.amount,
    required this.stars,
    required this.who,
    required this.list,
    this.repeat,
    this.due,
    this.ends,
    Map<String, String>? finished,
    Set<String>? auto,
    Set<String>? failed,
    Map<String, String>? notes,
    Map<String, String>? week,
    this.weekDone,
    this.weekOf,
    this.photos = true,
    this.stopped = false,
    this.hour = 18,
    this.minute = 0,
  }) : finished = finished ?? {},
       auto = auto ?? {},
       failed = failed ?? {},
       notes = notes ?? {},
       week = week ?? {};

  final String id;
  String name;
  TaskKind kind;

  /// Taka for each child, each time it's done (0 = stars only).
  int amount;
  int stars;

  /// Null: once.
  Repeat? repeat;

  /// "Fri 24 Oct" for a one-off; the first day for a repeating task.
  DateTime? due;

  /// A repeating task's last day, or null (until you stop it).
  DateTime? ends;

  final Map<String, KidStatus> who;
  List<String> list;

  /// When each child finished ("Today, 4:12 PM").
  final Map<String, String> finished;

  /// Paid the moment they finished (their approval is off).
  final Set<String> auto;

  /// An automatic payment that failed (the parent's balance was too low): to review.
  final Set<String> failed;

  /// The parent's redo notes.
  final Map<String, String> notes;

  /// Daily tasks: each child's week, Monday first (d done, r review, m missed,
  /// t to do, o before it started, blank to come).
  final Map<String, String> week;

  /// Weekly tasks: "This week: 1 of 1 done".
  final int? weekDone;
  final int? weekOf;

  /// The child sent photos (always optional for them).
  final bool photos;

  /// A repeating task you stopped: no new rounds; what's still waiting for
  /// you stays until it's dealt with.
  bool stopped;

  /// The time it's due by, each day it's due.
  int hour;
  int minute;

  bool get repeating => repeat != null;
  bool get daily => repeat?.unit == RepeatUnit.day;
  bool get starsOnly => amount == 0;

  /// Everyone still to do: the only time a one-off can be edited or cancelled.
  bool get untouched => who.values.every((s) => s == KidStatus.todo);
  bool get complete => who.isNotEmpty && who.values.every((s) => s == KidStatus.paid);

  /// The most urgent status among [kids] (all its children when null).
  KidStatus topStatus([Iterable<String>? kids]) {
    final ss = [for (final k in kids ?? who.keys) ?who[k]];
    if (ss.isEmpty) return KidStatus.paid;
    return ss.reduce((a, b) => urgency(a) <= urgency(b) ? a : b);
  }

  FamilyTask copy() => FamilyTask(
    id: id,
    name: name,
    kind: kind,
    amount: amount,
    stars: stars,
    who: Map.of(who),
    list: List.of(list),
    repeat: repeat,
    due: due,
    ends: ends,
    finished: Map.of(finished),
    auto: Set.of(auto),
    failed: Set.of(failed),
    notes: Map.of(notes),
    week: Map.of(week),
    weekDone: weekDone,
    weekOf: weekOf,
    photos: photos,
    stopped: stopped,
    hour: hour,
    minute: minute,
  );
}

String tk(num v) {
  final s = v.round().toString();
  final b = StringBuffer();
  // Bangladeshi grouping: the last three, then twos.
  if (s.length <= 3) return '৳$s';
  final head = s.substring(0, s.length - 3);
  for (var i = 0; i < head.length; i++) {
    b.write(head[i]);
    final left = head.length - i - 1;
    if (left > 0 && left.isEven) b.write(',');
  }
  return '৳$b,${s.substring(s.length - 3)}';
}

/// "৳100 + 25★", "10★", "৳20".
String rewardText(int amount, int stars) => [if (amount > 0) tk(amount), if (stars > 0) '$stars★'].join(' + ');

const _wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Fri 24 Oct".
String shortDay(DateTime d) => '${_wd[d.weekday - 1]} ${d.day} ${_mo[d.month - 1]}';

/// "Once · due Fri 24 Oct", "Every day", "Every week".
String whenLine(FamilyTask t) => t.repeat == null
    ? (t.due == null ? 'Once' : 'Once · due ${shortDay(t.due!)}')
    : t.stopped
    ? '${t.repeat!.label} · stopped'
    : t.repeat!.label;

/// The sheet's line: "Every day · until you stop it".
String whenLong(FamilyTask t) => t.repeat == null || t.stopped
    ? whenLine(t)
    : '${t.repeat!.label} · ${t.ends == null ? 'until you stop it' : 'until ${dayMonth(t.ends!)}'}';

/// "30 Nov".
String dayMonth(DateTime d) => '${d.day} ${_mo[d.month - 1]}';

// ── History ──

typedef HistoryRow = ({String task, String kid, String outcome, int amount, int stars, String time});
typedef HistoryDay = ({String day, List<HistoryRow> rows});

typedef Activity = ({PNGlyph glyph, String title, String line, int amount, bool incoming});

typedef ActivityDay = ({String day, List<Activity> rows});

/// A child's account activity, by day. Children without a card only pay by
/// QR: no card payments, no cash out.
List<ActivityDay> activityOf(String kid) => switch (kid) {
  'shakir' => const [
    (
      day: 'Today',
      rows: [(glyph: PNGlyph.bed, title: 'Reward · Make your bed', line: 'From you', amount: 20, incoming: true)],
    ),
    (
      day: 'Yesterday',
      rows: [
        (glyph: PNGlyph.card, title: 'Agora Gulshan', line: 'Card payment', amount: 240, incoming: false),
        (glyph: PNGlyph.target, title: 'New bicycle', line: 'Saved to a goal', amount: 200, incoming: false),
      ],
    ),
    (
      day: 'Mon 20 Oct',
      rows: [
        (glyph: PNGlyph.send, title: 'Pocket money', line: 'From you', amount: 500, incoming: true),
        (glyph: PNGlyph.bank, title: 'ATM · Dhanmondi 27', line: 'Cash out', amount: 500, incoming: false),
      ],
    ),
  ],
  'zarin' => const [
    (
      day: 'Yesterday',
      rows: [
        (glyph: PNGlyph.qrCode, title: 'Bookworm Café', line: 'QR payment', amount: 180, incoming: false),
        (glyph: PNGlyph.target, title: 'Summer camp', line: 'Saved to a goal', amount: 100, incoming: false),
      ],
    ),
    (
      day: 'Sun 19 Oct',
      rows: [(glyph: PNGlyph.paw, title: 'Reward · Walk the dog', line: 'From you', amount: 50, incoming: true)],
    ),
    (
      day: 'Wed 15 Oct',
      rows: [(glyph: PNGlyph.send, title: 'Pocket money', line: 'From you', amount: 400, incoming: true)],
    ),
  ],
  'arshia' => const [
    (
      day: 'Today',
      rows: [(glyph: PNGlyph.card, title: 'Shwapno Banani', line: 'Card payment', amount: 120, incoming: false)],
    ),
    (
      day: 'Mon 20 Oct',
      rows: [
        (glyph: PNGlyph.send, title: 'Pocket money', line: 'From you', amount: 300, incoming: true),
        (glyph: PNGlyph.target, title: 'Summer camp', line: 'Saved to a goal', amount: 50, incoming: false),
      ],
    ),
  ],
  _ => const [
    (
      day: 'Yesterday',
      rows: [(glyph: PNGlyph.qrCode, title: 'Pathshala Canteen', line: 'QR payment', amount: 60, incoming: false)],
    ),
    (
      day: 'Mon 20 Oct',
      rows: [(glyph: PNGlyph.send, title: 'Pocket money', line: 'From you', amount: 200, incoming: true)],
    ),
  ],
};

// ── A child's settings ──

/// Card and QR payments: ask every time, over an amount, or never.
enum PayAsk { always, over, never }

/// Borrowing: ask every time or over an amount.
enum BorrowAsk { always, over }

/// The bank's ceiling for under-18 limits (a placeholder).
const bankMaxLimit = 5000;

class KidSettings {
  KidSettings(Kid k) : card = k.card, approveTasks = k.approveTasks, spendUsed = k.card == KidCard.none ? 240 : 1240;

  KidCard card;
  bool get hasCard => card != KidCard.none;
  bool online = true;

  /// Card and QR spending together; a child without a card only pays by QR.
  int spendLimit = 2000;
  int atmLimit = 2000;
  int spendUsed;
  int atmUsed = 500;
  PayAsk pay = PayAsk.over;
  int payOver = 500;
  bool approveTasks;
  bool askGoals = true;
  bool askTopUp = false;
  BorrowAsk borrow = BorrowAsk.always;
  int borrowOver = 2000;

  /// "Lesson rewards they ask for": every time, or only over [lessonOver].
  BorrowAsk lessonAsk = BorrowAsk.always;
  int lessonOver = 100;
}

// ── The whole family ──

/// How many children the demo shows.
enum FamilyMode { none, one, four }

class FamilyState extends ChangeNotifier {
  FamilyState({DateTime? today}) : today = today ?? DateTime(2025, 10, 24) {
    tasks = seedTasks(this.today);
  }

  final DateTime today;
  FamilyMode mode = FamilyMode.four;

  /// Demo: the account isn't open yet (Family is locked).
  bool accountOpen = true;

  /// Demo: the parent's balance is too low for the next payment (one-shot).
  bool lowBalance = false;

  late List<FamilyTask> tasks;
  final List<FamGoal> goals = seedGoals();
  final List<FamLoan> loans = seedLoans();
  final List<KidLesson> lessons = seedKidLessons();
  final Map<String, KidSettings> _settings = {};

  List<HistoryDay> history = seedHistory();

  List<Kid> get kids => [
    ...switch (mode) {
      FamilyMode.none => const <Kid>[],
      FamilyMode.one => [sampleKids.first],
      FamilyMode.four => sampleKids,
    },
    ...added,
  ];

  // ── Adding a child (Prime NOW Kids onboarding, the parent's side) ──

  /// Children added in this session, newest last.
  final List<Kid> added = [];

  /// A child who hasn't finished their side yet: their sign-in, and where they are.
  final Map<String, KidInvite> invites = {};

  /// Demo: the next account creation fails once (the backend's uniqueness check).
  bool createFails = false;

  /// Demo (one-shot each): what the next scanned document turns out to be.
  /// Can't be read (the camera asks to try again), an old 16-digit
  /// certificate, a certificate not in the government's birth register, or
  /// a child 18 or over.
  bool docUnreadable = false;
  bool docOld = false;
  bool docNotFound = false;
  bool docTooOld = false;

  /// Numbers of documents already used to add a child (each child once).
  final Map<String, String> usedDocs = {};

  /// The account is open: the child shows on Family, waiting to sign in.
  void addChild(Kid k, KidInvite invite) {
    added.add(k);
    invites[k.id] = invite;
    notifyListeners();
  }

  void setInvite(String kid, InviteStage? stage) {
    final i = invites[kid];
    if (i == null) return;
    if (stage == null) {
      invites.remove(kid);
    } else {
      i.stage = stage;
    }
    notifyListeners();
  }

  /// "Make new sign-in details": the old link and password stop working.
  void renewInvite(String kid) {
    final i = invites[kid];
    if (i == null) return;
    i.password = nextKidPassword();
    i.renewed++;
    notifyListeners();
  }

  Kid? kid(String id) => kids.where((k) => k.id == id).firstOrNull;

  KidSettings settingsOf(Kid k) => _settings.putIfAbsent(k.id, () => KidSettings(k));

  /// The children on [t] who are shown (the demo can show fewer).
  List<String> kidsOn(FamilyTask t) => [
    for (final k in kids)
      if (t.who.containsKey(k.id)) k.id,
  ];

  /// Tasks that involve anyone shown, most urgent first.
  List<FamilyTask> get visibleTasks {
    final list = [
      for (final t in tasks)
        if (kidsOn(t).isNotEmpty) t,
    ];
    list.sort((a, b) => urgency(a.topStatus(kidsOn(a))).compareTo(urgency(b.topStatus(kidsOn(b)))));
    return list;
  }

  List<FamilyTask> tasksOf(String kid) {
    final list = [
      for (final t in tasks)
        if (t.who.containsKey(kid)) t,
    ];
    list.sort((a, b) => urgency(a.topStatus([kid])).compareTo(urgency(b.topStatus([kid]))));
    return list;
  }

  /// Anything in [kid]'s task history (everyone's when null).
  bool hasTaskHistory(String? kid) => history.any((d) => d.rows.any((r) => kid == null || r.kid == kid));

  /// Tasks waiting for you for [kid] (the Overview's Tasks pill).
  int tasksWaiting(String kid) => tasks.where((t) => t.who[kid] == KidStatus.review).length;

  /// Monday = 0: today's place in a week strip.
  int get _dayIndex => today.weekday - 1;

  /// "8 of 12 done this week": daily rounds so far, weekly rounds, and
  /// one-offs due this week.
  ({int done, int of}) weekTally(String kid) {
    final monday = DateTime(today.year, today.month, today.day - _dayIndex);
    final sunday = monday.add(const Duration(days: 6));
    var done = 0, of = 0;
    for (final t in tasks) {
      final s = t.who[kid];
      if (s == null) continue;
      if (t.daily) {
        final code = t.week[kid] ?? '';
        for (var i = 0; i <= _dayIndex && i < code.length; i++) {
          if (code[i] == 'o' || code[i] == ' ') continue;
          of++;
          if (code[i] == 'd') done++;
        }
      } else if (t.repeating) {
        of += t.weekOf ?? 1;
        done += t.weekDone ?? 0;
      } else if (t.due != null && !t.due!.isBefore(monday) && !t.due!.isAfter(sunday)) {
        of++;
        if (s == KidStatus.paid) done++;
      }
    }
    return (done: done, of: of);
  }

  /// A child's "to review": tasks to review, goals asking, loans asking, and
  /// lessons asking for a reward, finished late or not paid.
  int waitingFor(String kid) =>
      tasks.where((t) => t.who[kid] == KidStatus.review).length +
      goals.where((g) => g.state == GoalState.asking && g.kids.contains(kid)).length +
      loans.where((l) => l.state == LoanState.asking && l.kid == kid).length +
      lessons.where((l) => l.kid == kid && l.waiting).length;

  // ── Goals, loans, lessons ──

  bool _shown(Iterable<String> ks) => ks.any((k) => kid(k) != null);

  /// Goals that involve anyone shown, waiting for you first.
  List<FamGoal> goalsFor({String? kid, bool past = false}) {
    final list = [
      for (final g in goals)
        if (g.past == past && (kid == null ? _shown(g.kids) : g.kids.contains(kid))) g,
    ];
    list.sort((a, b) => (waitingGoal(a) ? 0 : 1).compareTo(waitingGoal(b) ? 0 : 1));
    return list;
  }

  /// A goal waits for you only while the child asks to start it. A reached
  /// goal's money is free to spend straight away.
  bool waitingGoal(FamGoal g) => g.state == GoalState.asking;

  List<FamLoan> loansFor({String? kid, bool past = false}) {
    final list = [
      for (final l in loans)
        if (l.past == past && (kid == null ? this.kid(l.kid) != null : l.kid == kid)) l,
    ];
    list.sort((a, b) => (a.state == LoanState.asking ? 0 : 1).compareTo(b.state == LoanState.asking ? 0 : 1));
    return list;
  }

  /// Everything a child still owes.
  int owes(String kid) => loans.where((l) => l.kid == kid && l.state == LoanState.active).fold(0, (t, l) => t + l.left);
  int limitOf(String kid) => borrowLimit(this.kid(kid)?.score ?? 0);
  int canBorrow(String kid) => (limitOf(kid) - owes(kid)).clamp(0, limitOf(kid));

  List<KidLesson> lessonsOf(String kid, {bool past = false}) {
    final list = [
      for (final l in lessons)
        if (l.kid == kid && (l.state == LessonState.finished) == past) l,
    ];
    list.sort((a, b) => (a.waiting ? 0 : 1).compareTo(b.waiting ? 0 : 1));
    return list;
  }

  KidLesson? lessonOf(String kid, String lesson) =>
      lessons.where((l) => l.kid == kid && l.lesson == lesson).firstOrNull;

  /// Bumped each time the demo starts over, so open pages can step back.
  int round = 0;

  /// Demo: picking how many children (even the same again) starts Family
  /// over from its first data.
  void setMode(FamilyMode m) {
    mode = m;
    added.clear();
    invites.clear();
    docUnreadable = docOld = docNotFound = docTooOld = false;
    usedDocs.clear();
    tasks = seedTasks(today);
    goals
      ..clear()
      ..addAll(seedGoals());
    loans
      ..clear()
      ..addAll(seedLoans());
    lessons
      ..clear()
      ..addAll(seedKidLessons());
    history = seedHistory();
    _settings.clear();
    lowBalance = false;
    round++;
    notifyListeners();
  }

  void setDemo({bool? account, bool? low}) {
    accountOpen = account ?? accountOpen;
    lowBalance = low ?? lowBalance;
    notifyListeners();
  }

  void changed() => notifyListeners();

  // ── What the parent does ──

  void _record(FamilyTask t, String kid, String outcome, {bool reward = true}) {
    final row = (
      task: t.name,
      kid: kid,
      outcome: outcome,
      amount: reward ? t.amount : 0,
      stars: reward ? t.stars : 0,
      time: 'Now',
    );
    if (history.isNotEmpty && history.first.day == 'Today') {
      history.first.rows.insert(0, row);
    } else {
      history.insert(0, (day: 'Today', rows: [row]));
    }
  }

  /// Today's mark in [kid]'s week strip ("d" done, "t" to do again).
  void _markToday(FamilyTask t, String kid, String ch) {
    final code = t.week[kid];
    if (!t.daily || code == null) return;
    final padded = code.padRight(_dayIndex + 1);
    t.week[kid] = padded.replaceRange(_dayIndex, _dayIndex + 1, ch);
  }

  /// A stopped task leaves the list once nothing on it waits for you.
  void _tidy(FamilyTask t) {
    if (t.stopped && !t.who.values.any((s) => s == KidStatus.review || s == KidStatus.redo)) tasks.remove(t);
  }

  /// Approve and pay (the mPIN was checked by the caller).
  void approve(FamilyTask t, String kid) {
    t.who[kid] = KidStatus.paid;
    t.failed.remove(kid);
    t.notes.remove(kid);
    _markToday(t, kid, 'd');
    _record(t, kid, t.starsOnly ? 'Rewarded' : 'Paid');
    _tidy(t);
    notifyListeners();
  }

  void askRedo(FamilyTask t, String kid, String note) {
    t.who[kid] = KidStatus.redo;
    if (note.trim().isEmpty) {
      t.notes.remove(kid);
    } else {
      t.notes[kid] = note.trim();
    }
    _markToday(t, kid, 't');
    _record(t, kid, 'Redo asked', reward: false);
    notifyListeners();
  }

  /// Cancel a one-off nobody has started: it leaves the list.
  void remove(FamilyTask t) {
    tasks.remove(t);
    notifyListeners();
  }

  /// Stop repeating: no new rounds after today. Children still waiting for
  /// your review (or redoing it) keep their round; everyone else is done.
  void stop(FamilyTask t) {
    t.stopped = true;
    t.who.removeWhere((_, s) => s != KidStatus.review && s != KidStatus.redo);
    _tidy(t);
    notifyListeners();
  }

  /// A new task goes to the top; an edited one replaces its old self. A new
  /// daily task starts its week strip today.
  void save(FamilyTask t) {
    if (t.daily) {
      for (final k in t.who.keys) {
        t.week.putIfAbsent(k, () => '${'o' * _dayIndex}t');
      }
    }
    final i = tasks.indexWhere((x) => x.id == t.id);
    if (i < 0) {
      tasks.insert(0, t);
    } else {
      tasks[i] = t;
    }
    notifyListeners();
  }
}

/// The task history the demo starts with.
List<HistoryDay> seedHistory() => [
  (
    day: 'Today',
    rows: [(task: 'Make your bed', kid: 'shakir', outcome: 'Paid', amount: 20, stars: 5, time: '7:10 AM')],
  ),
  (
    day: 'Yesterday',
    rows: [
      (task: 'Make your bed', kid: 'shakir', outcome: 'Paid', amount: 20, stars: 5, time: '7:05 AM'),
      (task: 'Make your bed', kid: 'arshia', outcome: 'Missed', amount: 0, stars: 0, time: 'All day'),
      (task: 'Do homework', kid: 'zarin', outcome: 'Rewarded automatically', amount: 0, stars: 10, time: '8:40 PM'),
      (task: 'Fold the laundry', kid: 'zarin', outcome: 'Redo asked', amount: 0, stars: 0, time: '5:12 PM'),
    ],
  ),
  (
    day: 'Tue 21 Oct',
    rows: [(task: 'Do homework', kid: 'shakir', outcome: 'Missed', amount: 0, stars: 0, time: 'All day')],
  ),
  (
    day: 'Sun 19 Oct',
    rows: [
      (task: 'Walk the dog', kid: 'zarin', outcome: 'Paid', amount: 50, stars: 10, time: '6:00 PM'),
      (task: 'Do homework', kid: 'shakir', outcome: 'Rewarded', amount: 0, stars: 10, time: '9:15 PM'),
    ],
  ),
];

/// Every case the spec lists, visible without the demo.
List<FamilyTask> seedTasks(DateTime today) => [
  FamilyTask(
    id: 'room',
    name: 'Clean your room',
    kind: TaskKind.room,
    amount: 100,
    stars: 25,
    due: DateTime(2025, 10, 24),
    list: ['Pick up clothes', 'Make the bed', 'Organise the desk', 'Be respectful'],
    who: {'shakir': KidStatus.review, 'raiha': KidStatus.todo},
    finished: {'shakir': 'Today, 4:12 PM'},
  ),
  FamilyTask(
    id: 'dog',
    name: 'Walk the dog',
    kind: TaskKind.pet,
    amount: 50,
    stars: 10,
    repeat: const Repeat(1, RepeatUnit.week),
    due: DateTime(2025, 10, 4),
    ends: DateTime(2025, 11, 30),
    list: ['Leash on', '20 minutes round the block'],
    who: {'zarin': KidStatus.review},
    finished: {'zarin': 'Sat 18 Oct, 5:30 PM'},
    failed: {'zarin'},
    weekDone: 1,
    weekOf: 1,
  ),
  FamilyTask(
    id: 'bed',
    name: 'Make your bed',
    kind: TaskKind.bed,
    amount: 20,
    stars: 5,
    repeat: const Repeat(1, RepeatUnit.day),
    due: DateTime(2025, 10, 1),
    list: ['Straighten the sheet', 'Pillow on top'],
    who: {'arshia': KidStatus.review, 'shakir': KidStatus.paid},
    finished: {'arshia': 'Today, 7:40 AM'},
    week: {'arshia': 'dddmr', 'shakir': 'ddddd'},
    // Photos are optional for the child: this review has none.
    photos: false,
  ),
  FamilyTask(
    id: 'plants',
    name: 'Water the plants',
    kind: TaskKind.plants,
    amount: 30,
    stars: 5,
    due: DateTime(2025, 10, 20),
    list: ['Balcony', 'Living room'],
    who: {'raiha': KidStatus.overdue},
  ),
  FamilyTask(
    id: 'hw',
    name: 'Do homework',
    kind: TaskKind.homework,
    amount: 0,
    stars: 10,
    repeat: const Repeat(1, RepeatUnit.day),
    due: DateTime(2025, 10, 1),
    list: ['All subjects done', 'Bag packed for tomorrow'],
    // Stars only: Shakir's review approves without an mPIN.
    who: {'shakir': KidStatus.review, 'zarin': KidStatus.paid, 'arshia': KidStatus.redo},
    finished: {'shakir': 'Today, 6:20 PM'},
    auto: {'zarin'},
    notes: {'arshia': 'Maths was missing'},
    week: {'shakir': 'dmddr', 'zarin': 'ddddd', 'arshia': 'ddmdx'},
  ),
  FamilyTask(
    id: 'table',
    name: 'Set the table',
    kind: TaskKind.dishes,
    amount: 30,
    stars: 5,
    due: DateTime(2025, 10, 25),
    list: ['Plates and glasses', 'Spoons and napkins'],
    who: {'shakir': KidStatus.todo, 'raiha': KidStatus.todo},
  ),
  FamilyTask(
    id: 'trash',
    name: 'Take out the trash',
    kind: TaskKind.trash,
    amount: 20,
    stars: 0,
    due: DateTime(2025, 10, 19),
    list: ['Tie the bag', 'Put in a new bag'],
    who: {'zarin': KidStatus.paid, 'arshia': KidStatus.paid},
  ),
  FamilyTask(
    id: 'laundry',
    name: 'Fold the laundry',
    kind: TaskKind.laundry,
    amount: 40,
    stars: 10,
    due: DateTime(2025, 10, 24),
    list: ['Fold', 'Put it away'],
    who: {'zarin': KidStatus.redo},
    notes: {'zarin': 'Socks still in the basket'},
  ),
];

/// Where a new child is in their side of onboarding, as the parent sees it.
enum InviteStage {
  /// The sign-in (link or QR, username, password) is with the child.
  sent,

  /// The child signed in: the parent approves it.
  asking,

  /// Approved: the child does their playful check and picks an avatar.
  settingUp,
}

/// A new child's sign-in: made when the account opens.
class KidInvite {
  KidInvite({required this.username, required this.password, this.stage = InviteStage.sent});
  final String username;
  String password;
  InviteStage stage;

  /// How many times new sign-in details were made (the old ones stop working).
  int renewed = 0;

  /// The phone the child signed in on (shown when they ask).
  String device = 'iPhone 12';
}

int _pw = 0;

/// A temporary password the child changes on first sign-in (mock).
String nextKidPassword() => const ['Tiger-482', 'Mango-317', 'Kite-905', 'River-264'][_pw++ % 4];

/// Which document a child is added with: their birth certificate, or their
/// NID if they have one.
enum KidDocKind { birthCertificate, nid }

/// What the scan read from a child's document. The number and date of birth
/// change only by scanning again; the name and gender can be fixed.
class KidDoc {
  KidDoc({
    required this.kind,
    required this.name,
    required this.dob,
    required this.number,
    this.gender,
    this.mother,
    this.father,
    this.birthPlace,
  });
  final KidDocKind kind;
  String name;
  final DateTime dob;
  final String number;
  String? gender;
  final String? mother;
  final String? father;
  final String? birthPlace;

  bool get isNid => kind == KidDocKind.nid;
  String get first => name.trim().split(RegExp(r'\s+')).first;
}

/// The demo's documents: a birth certificate (Nayeem, 11) and an NID
/// (Tahmid, 16). [old] gives a 16-digit certificate; [tooOld] a child of 20.
KidDoc sampleKidDoc(KidDocKind kind, {bool old = false, bool tooOld = false}) => kind == KidDocKind.nid
    ? KidDoc(
        kind: kind,
        name: 'Tahmid Rahman',
        dob: tooOld ? DateTime(2005, 6, 1) : DateTime(2009, 2, 3),
        number: '6014285137',
      )
    : KidDoc(
        kind: kind,
        name: 'Nayeem Rahman',
        dob: tooOld ? DateTime(2005, 6, 1) : DateTime(2014, 3, 12),
        number: old ? '2014269123456789' : '20142691234567891',
        gender: 'Male',
        mother: 'Mariah Khatun',
        father: 'Karim Rahman',
        birthPlace: 'Dhaka',
      );
