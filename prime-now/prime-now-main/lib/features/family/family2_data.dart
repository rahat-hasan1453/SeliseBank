import 'package:flutter/painting.dart' show Color;

import '../../design_system/design_system.dart' show PNGlyph;

/// Family part 2: goals, borrowing and lessons. Seed data shows every case
/// without the demo.

// ── Goals ──

enum GoalKind {
  bike(PNGlyph.bike, 'A bicycle', 'New bicycle'),
  phone(PNGlyph.phone, 'A phone', 'New phone'),
  game(PNGlyph.gamepad, 'A game', 'New game'),
  books(PNGlyph.bookOpen, 'Books', 'Books'),
  camp(PNGlyph.tent, 'A trip or camp', 'Trip or camp'),
  gift(PNGlyph.gift, 'A gift for someone', 'A gift'),
  boots(PNGlyph.bag, 'Boots', 'Football boots'),
  art(PNGlyph.palette, 'Art', 'Art set'),
  custom(PNGlyph.edit, 'Something else', '');

  const GoalKind(this.glyph, this.tile, this.name);
  final PNGlyph glyph;

  /// Its tile in "What are they saving for?".
  final String tile;

  /// The goal's default name.
  final String name;

  static const presets = [bike, phone, game, books, camp, gift];
}

/// One person's part of a goal: a child, or "you" (the parent).
class GoalShare {
  GoalShare(this.who, this.share, {this.paid = 0});
  final String who;
  int share;
  int paid;

  bool get you => who == 'you';
  int get left => (share - paid).clamp(0, share);
}

/// The parent's automatic payments into a goal.
class AutoPay {
  AutoPay({this.on = false, this.amount = 300, this.day = 12});
  bool on;
  int amount;
  int day;

  AutoPay copy() => AutoPay(on: on, amount: amount, day: day);
}

enum GoalState { asking, active, reached, spent, stopped, declined }

class FamGoal {
  FamGoal({
    required this.id,
    required this.name,
    required this.kind,
    required this.kids,
    required this.target,
    required this.shares,
    this.by,
    this.reason,
    this.state = GoalState.active,
    AutoPay? auto,
    this.note,
    this.ended,
    this.missed,
  }) : auto = auto ?? AutoPay();

  final String id;
  String name;
  GoalKind kind;

  /// Whose goal (one child, or several for a shared goal).
  final List<String> kids;
  int target;
  DateTime? by;

  /// The child's reason, when they asked.
  final String? reason;
  GoalState state;
  final List<GoalShare> shares;
  AutoPay auto;

  /// The parent's note on declining.
  String? note;

  /// When it ended.
  DateTime? ended;

  /// Your automatic payment that failed on this day (your balance was too
  /// low): retried the next day, shown on the goal until it goes through.
  DateTime? missed;

  bool get shared => kids.length > 1;
  int get saved => shares.fold(0, (t, s) => t + s.paid);
  double get progress => target == 0 ? 0 : (saved / target).clamp(0, 1);
  int get planned => shares.fold(0, (t, s) => t + s.share);
  GoalShare? get mine => shares.where((s) => s.you).firstOrNull;
  bool get past => state == GoalState.spent || state == GoalState.stopped || state == GoalState.declined;
}

// ── Lessons ──

enum LessonLevel { beginner, intermediate, advanced }

String levelLabel(LessonLevel l) => const ['Beginner', 'Intermediate', 'Advanced'][l.index];

class LibLesson {
  const LibLesson({
    required this.id,
    required this.name,
    required this.sub,
    required this.level,
    required this.minutes,
    required this.color,
    required this.glyph,
    required this.learn,
    this.age,
  });
  final String id;
  final String name;
  final String sub;
  final LessonLevel level;
  final int minutes;
  final Color color;
  final PNGlyph glyph;
  final List<String> learn;

  /// "A bit advanced for age 9": a warning below this age.
  final int? age;
}

/// Lesson colours never repeat a child's own colour.
const lessonLibrary = <LibLesson>[
  LibLesson(
    id: 'budget',
    name: 'Budgeting 101',
    sub: 'Needs vs wants, and making a plan',
    level: LessonLevel.beginner,
    minutes: 5,
    color: Color(0xFFF5C26B),
    glyph: PNGlyph.bag,
    learn: ['Tell needs from wants', 'Split money into spend, save and give', 'Make a simple weekly plan'],
  ),
  LibLesson(
    id: 'shop',
    name: 'Smart shopping',
    sub: 'Compare prices before you buy',
    level: LessonLevel.intermediate,
    minutes: 7,
    color: Color(0xFFB9A7FF),
    glyph: PNGlyph.card,
    learn: ['Compare prices', 'Spot a real deal', 'Wait a day before big buys'],
  ),
  LibLesson(
    id: 'interest',
    name: 'What is interest?',
    sub: 'How money grows over time',
    level: LessonLevel.intermediate,
    minutes: 10,
    color: Color(0xFF7DD3C8),
    glyph: PNGlyph.coins,
    learn: ['Interest in plain words', 'Watch savings grow', 'Why borrowing costs money'],
  ),
  LibLesson(
    id: 'save',
    name: 'Save, spend, give',
    sub: 'Three jars for every taka',
    level: LessonLevel.beginner,
    minutes: 6,
    color: Color(0xFFC6E58A),
    glyph: PNGlyph.target,
    learn: ['The three jars', 'Setting a small goal', 'Giving to others'],
  ),
  LibLesson(
    id: 'safe',
    name: 'Money safety basics',
    sub: 'PINs, scams and staying safe',
    level: LessonLevel.beginner,
    minutes: 5,
    color: Color(0xFFF3D3A0),
    glyph: PNGlyph.shield,
    learn: ['Keep your PIN secret', 'Spot a scam message', 'Who to ask for help'],
  ),
  LibLesson(
    id: 'borrow',
    name: 'Borrowing and paying back',
    sub: 'What a loan really is',
    level: LessonLevel.advanced,
    minutes: 9,
    color: Color(0xFF9FB8FF),
    glyph: PNGlyph.coins,
    age: 12,
    learn: ['What borrowing means', 'Paying back on time', 'How your score works'],
  ),
];

LibLesson libLesson(String id) => lessonLibrary.firstWhere((l) => l.id == id);

/// Where one child is on one lesson. Lessons are never locked.
enum LessonState {
  /// Asked for a reward: waiting for you.
  asked,

  /// A reward promised, paid automatically when they finish (by the due date).
  promised,

  /// No reward.
  none,

  /// The due date passed: the promise lapsed; they can still finish.
  lapsed,

  /// Finished after the due date: waiting for you.
  late,

  /// Finished in time, but the promised reward couldn't be paid (your
  /// balance was too low): waiting for you.
  unpaid,

  /// Finished (History).
  finished,
}

class KidLesson {
  KidLesson({
    required this.kid,
    required this.lesson,
    required this.state,
    this.amount = 0,
    this.due,
    this.done = 0,
    this.of = 8,
    this.finished,
    this.lateDays = 0,
  });
  final String kid;
  final String lesson;
  LessonState state;

  /// Asked for, promised or paid.
  int amount;

  /// The reward's deadline ("Fri 31 Oct"), or null.
  String? due;

  /// Chapters done of [of].
  int done;
  final int of;

  /// When they finished.
  DateTime? finished;
  int lateDays;

  LibLesson get lib => libLesson(lesson);
  bool get waiting => state == LessonState.asked || state == LessonState.late || state == LessonState.unpaid;
}

// ── Borrow Cash ──

/// The score sets the limit, which covers everything owed.
int borrowLimit(double score) => score < 5
    ? 0
    : score < 8
    ? 2000
    : score < 10
    ? 4000
    : 5000;

enum LoanState { asking, active, paidOff, forgiven, declined }

typedef LoanPayment = ({String date, int amount, bool missed});

class FamLoan {
  FamLoan({
    required this.id,
    required this.kid,
    required this.amount,
    required this.monthly,
    this.reason,
    this.state = LoanState.active,
    this.paid = 0,
    List<LoanPayment>? payments,
    this.next = '15 Nov',
    this.missed,
    this.note,
    this.ended,
    this.started,
  }) : payments = payments ?? [];

  final String id;
  final String kid;
  int amount;
  int monthly;
  final String? reason;
  LoanState state;
  int paid;

  /// Newest first.
  final List<LoanPayment> payments;
  String next;

  /// The last missed payment's date ("15 Oct"), while it's being retried.
  String? missed;
  String? note;
  DateTime? ended;
  String? started;

  int get left => (amount - paid).clamp(0, amount);
  int get count => monthly <= 0 ? 0 : (amount / monthly).ceil();
  double get progress => amount == 0 ? 0 : (paid / amount).clamp(0, 1);
  bool get past => state == LoanState.paidOff || state == LoanState.forgiven || state == LoanState.declined;
}

/// "Sep 2027": the month the last of [count] payments lands, the 15th from
/// the month after [from].
String doneBy(DateTime from, int count) {
  const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final d = DateTime(from.year, from.month + count);
  return '${mo[d.month - 1]} ${d.year}';
}

// ── Seeds ──

List<FamGoal> seedGoals() => [
  FamGoal(
    id: 'scooter',
    name: 'Scooter',
    kind: GoalKind.bike,
    kids: ['raiha'],
    target: 2500,
    by: DateTime(2027, 3),
    reason: 'To ride to school with Rafi',
    state: GoalState.asking,
    shares: [GoalShare('raiha', 1500), GoalShare('you', 1000)],
  ),
  FamGoal(
    id: 'bike',
    name: 'New bicycle',
    kind: GoalKind.bike,
    kids: ['shakir'],
    target: 6500,
    by: DateTime(2026, 12),
    shares: [GoalShare('you', 3000, paid: 2400), GoalShare('shakir', 3500, paid: 2345)],
    auto: AutoPay(on: true, amount: 300, day: 24),
    missed: DateTime(2025, 10, 24),
  ),
  FamGoal(
    id: 'boots',
    name: 'Football boots',
    kind: GoalKind.boots,
    kids: ['shakir'],
    target: 3500,
    // Shakir's part is all in: adding the rest of yours reaches the goal.
    shares: [GoalShare('you', 1500, paid: 500), GoalShare('shakir', 2000, paid: 2000)],
  ),
  FamGoal(
    id: 'camp',
    name: 'Summer camp',
    kind: GoalKind.camp,
    kids: ['zarin', 'arshia'],
    target: 10000,
    by: DateTime(2026, 6),
    shares: [
      GoalShare('you', 5000, paid: 1000),
      GoalShare('zarin', 3000, paid: 500),
      GoalShare('arshia', 2000, paid: 200),
    ],
  ),
  FamGoal(
    id: 'art',
    name: 'Art set',
    kind: GoalKind.art,
    kids: ['arshia'],
    target: 1200,
    state: GoalState.reached,
    shares: [GoalShare('you', 600, paid: 600), GoalShare('arshia', 600, paid: 600)],
  ),
  // History.
  FamGoal(
    id: 'case',
    name: 'Phone case',
    kind: GoalKind.phone,
    kids: ['zarin'],
    target: 900,
    state: GoalState.spent,
    ended: DateTime(2025, 9, 12),
    shares: [GoalShare('you', 400, paid: 400), GoalShare('zarin', 500, paid: 500)],
  ),
  FamGoal(
    id: 'drone',
    name: 'Drone',
    kind: GoalKind.game,
    kids: ['shakir'],
    target: 9000,
    reason: 'To film the cricket matches',
    state: GoalState.declined,
    note: 'Too pricey for now',
    ended: DateTime(2025, 8, 3),
    shares: [GoalShare('shakir', 3000), GoalShare('you', 6000)],
  ),
  FamGoal(
    id: 'kite',
    name: 'Kite festival',
    kind: GoalKind.camp,
    kids: ['arshia'],
    target: 800,
    state: GoalState.stopped,
    ended: DateTime(2025, 7, 20),
    shares: [GoalShare('you', 400, paid: 150), GoalShare('arshia', 400, paid: 100)],
  ),
];

List<FamLoan> seedLoans() => [
  FamLoan(id: 'l1', kid: 'shakir', amount: 1000, monthly: 100, reason: 'Class party', state: LoanState.asking),
  FamLoan(
    id: 'l2',
    kid: 'shakir',
    amount: 800,
    monthly: 100,
    paid: 200,
    started: '15 Aug',
    payments: [(date: '15 Oct', amount: 100, missed: false), (date: '15 Sep', amount: 100, missed: false)],
  ),
  FamLoan(
    id: 'l3',
    kid: 'zarin',
    amount: 1200,
    monthly: 200,
    reason: 'Science fair kit',
    paid: 400,
    missed: '15 Oct',
    started: '15 Jul',
    payments: [
      (date: '15 Oct', amount: 200, missed: true),
      (date: '15 Sep', amount: 200, missed: false),
      (date: '15 Aug', amount: 200, missed: false),
    ],
  ),
  FamLoan(
    id: 'l4',
    kid: 'shakir',
    amount: 1000,
    monthly: 100,
    reason: 'Cricket bat',
    state: LoanState.paidOff,
    paid: 1000,
    started: '15 Oct 2024',
    ended: DateTime(2025, 8, 15),
    payments: [
      for (final m in const ['Aug', 'Jul', 'Jun', 'May', 'Apr', 'Mar', 'Feb', 'Jan', 'Dec', 'Nov'])
        (date: '15 $m', amount: 100, missed: false),
    ],
  ),
  FamLoan(
    id: 'l5',
    kid: 'arshia',
    amount: 1500,
    monthly: 150,
    reason: 'New headphones',
    state: LoanState.declined,
    note: 'Let’s save for it instead',
    ended: DateTime(2025, 9, 2),
  ),
  FamLoan(
    id: 'l6',
    kid: 'raiha',
    amount: 300,
    monthly: 50,
    reason: 'Book fair',
    state: LoanState.forgiven,
    paid: 100,
    started: '15 May',
    ended: DateTime(2025, 8, 10),
    payments: [(date: '15 Jul', amount: 50, missed: false), (date: '15 Jun', amount: 50, missed: false)],
  ),
];

/// Every child has Budgeting 101 (its sheet can't be assigned again), and
/// Shakir is on the advanced lesson (its picker shows a lock and age warnings).
List<KidLesson> seedKidLessons() => [
  KidLesson(kid: 'shakir', lesson: 'budget', state: LessonState.asked, amount: 200, done: 3),
  KidLesson(kid: 'shakir', lesson: 'save', state: LessonState.none, done: 2),
  KidLesson(kid: 'shakir', lesson: 'borrow', state: LessonState.none, done: 1),
  KidLesson(kid: 'shakir', lesson: 'safe', state: LessonState.finished, done: 8, finished: DateTime(2025, 10, 8)),
  KidLesson(
    kid: 'zarin',
    lesson: 'interest',
    state: LessonState.late,
    amount: 150,
    done: 8,
    lateDays: 3,
    due: 'Mon 20 Oct',
  ),
  KidLesson(
    kid: 'zarin',
    lesson: 'safe',
    state: LessonState.unpaid,
    amount: 50,
    done: 8,
    due: 'Fri 31 Oct',
    finished: DateTime(2025, 10, 23),
  ),
  KidLesson(kid: 'zarin', lesson: 'budget', state: LessonState.none, done: 5),
  KidLesson(kid: 'raiha', lesson: 'safe', state: LessonState.lapsed, amount: 50, done: 4, due: 'Mon 20 Oct'),
  KidLesson(kid: 'raiha', lesson: 'budget', state: LessonState.none, done: 2),
  KidLesson(
    kid: 'zarin',
    lesson: 'save',
    state: LessonState.finished,
    amount: 50,
    done: 8,
    finished: DateTime(2025, 10, 14),
  ),
  KidLesson(kid: 'arshia', lesson: 'budget', state: LessonState.promised, amount: 100, done: 1, due: 'Fri 31 Oct'),
];
