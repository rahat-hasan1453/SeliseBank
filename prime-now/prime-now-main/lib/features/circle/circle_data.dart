import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../../design_system/design_system.dart';

/// Split NOW: people you've connected with by QR, and the money between you.
///
/// One request to N people is N parts, each with its own state. Coming In and
/// Going Out are money *expected*, not debts: an open part is expected by the
/// person who asked; a lent loan flips, and the lender expects the repayment.
/// Paid, declined and cancelled parts are expected by nobody.

/// The customer, as a part's [CirclePart.by] or [CirclePart.to].
const me = 'me';

/// The account Split NOW money comes into and goes out of.
const circleAccount = 'Transaction Account';

/// The three kinds of request (business names).
enum CircleKind {
  spend(
    'Split Your Bills',
    'Split Bills',
    'Paid for lunch, a trip or a group bill? Collect everyone’s share.',
    PNGlyph.fileText,
    ['Team lunch', 'Weekend trip', 'Electricity bill', 'Birthday gift'],
  ),
  borrow(
    'Borrow Now, Pay Back Later',
    'Borrow Cash',
    'Short on cash? Borrow from people you trust and pay it back later.',
    PNGlyph.history,
    ['Bridge till salary', 'Medical', 'Rent this month'],
  ),
  contrib(
    'Ask for a Contribution',
    'Contribution',
    'A gift, Eid salami or a helping hand. Nothing to pay back.',
    PNGlyph.gift,
    ['Eid salami', 'Birthday gift', 'Community fund'],
  );

  const CircleKind(this.title, this.short, this.line, this.glyph, this.suggestions);
  final String title;

  /// On cards ("Spending", "Borrow Cash", "Contribution").
  final String short;
  final String line;
  final PNGlyph glyph;

  /// "What's it for?" chips.
  final List<String> suggestions;

  /// The request summary's note on where it counts.
  String get summaryNote => switch (this) {
    spend => 'Their shares show in your Coming In right away.',
    borrow => 'In your Coming In until they lend it. Once they do, it moves to your Going Out until you pay it back.',
    contrib => 'In your Coming In until they give or decline.',
  };
}

/// Where a part stands.
enum PartState { open, lent, paid, declined, cancelled }

/// One person's part of a request.
class CirclePart {
  CirclePart({
    required this.id,
    required this.group,
    required this.kind,
    required this.by,
    required this.to,
    required this.amount,
    required this.why,
    required this.state,
    required this.date,
    this.date2,
  });

  final int id;

  /// Parts sent together share it (one card on the asker's side).
  final int group;
  final CircleKind kind;

  /// Who asked, and who was asked ([me] or a person's id).
  final String by;
  final String to;
  final num amount;
  final String why;
  PartState state;

  DateTime date;

  /// When it was paid, lent or declined.
  DateTime? date2;

  bool get mine => by == me;

  /// The other person.
  String get other => mine ? to : by;

  bool get isLoan => kind == CircleKind.borrow;

  /// A loan still to be given: kept apart from Even Up, unticked in Pay Your Side.
  bool get isLoanAsk => isLoan && state == PartState.open;

  /// Which way money is expected to move, or null when nobody expects any.
  ({String from, String to})? get expected {
    if (state == PartState.open) return (from: to, to: by);
    if (isLoan && state == PartState.lent) return (from: by, to: to);
    return null;
  }

  /// A card line's kind: "Split Bills", or the loan's stage.
  String get lineKind => !isLoan
      ? kind.short
      : state == PartState.lent
      ? 'Borrow Cash · Repayment'
      : mine
      ? 'Borrow Cash · Loan to receive'
      : 'Borrow Cash · Loan to give';

  /// Direction words (PDF).
  String get direction {
    if (isLoan && state == PartState.lent) return mine ? 'Repayment To' : 'Repayment From';
    return mine ? 'You Requested From' : 'Requested By';
  }

  /// The tag on its card, or null (cancelled).
  CircleTag? get tag => switch (state) {
    PartState.cancelled => null,
    PartState.declined => CircleTag.declined,
    PartState.paid => CircleTag.paid,
    PartState.lent => mine ? CircleTag.payNow : CircleTag.unpaid,
    PartState.open => mine ? CircleTag.unpaid : CircleTag.payNow,
  };

  /// The details sheet's status word: Pay Now reads as Unpaid there.
  CircleTag? get word => tag == CircleTag.payNow ? CircleTag.unpaid : tag;

  /// Waiting on the customer: asks sent to them, and money they borrowed.
  bool get needsMe =>
      state != PartState.cancelled &&
      ((to == me && state == PartState.open) || (isLoan && by == me && state == PartState.lent));
}

/// Pay Now = waiting on the customer; Unpaid = waiting on them.
enum CircleTag {
  payNow('Pay Now'),
  unpaid('Unpaid'),
  paid('Paid'),
  declined('Declined');

  const CircleTag(this.label);
  final String label;
}

/// Someone you're connected with.
class CirclePerson {
  CirclePerson({required this.id, required this.name, required this.last4, required this.color});
  final String id;
  final String name;
  final String last4;
  final Color color;

  /// Disconnected; their history stays.
  bool gone = false;

  String get firstName => name.split(' ').first;
  String get initials => name.split(' ').take(2).map((p) => p[0]).join().toUpperCase();
}

/// Avatar fills, in the order people joined.
const circleColors = [
  Color(0xFFB9A7FF),
  Color(0xFFFFB3C7),
  Color(0xFF9EE6C4),
  Color(0xFFFFD59E),
  Color(0xFF9ED8FF),
  Color(0xFFF5B4E8),
  Color(0xFFC8E6A0),
  Color(0xFFFFC9A8),
];

/// How the pay sheet was opened: its title and slide verb.
enum PayVerb {
  pay('Pay', 'pay'),
  give('Give', 'give'),
  lend('Lend', 'lend'),
  payBack('Pay back', 'pay back'),
  evenUp('Even up', 'pay');

  const PayVerb(this.label, this.slide);
  final String label;

  /// "Slide to pay ৳X".
  final String slide;

  /// The PIN sheet's "to … ৳X".
  String get pin => this == evenUp ? 'even up' : label.toLowerCase();
}

/// What the pay sheet pays: [items] (ticked ones in [on]), or Even Up.
class PayPlan {
  PayPlan({required this.person, required this.items, required this.verb, this.decline, Set<int>? on}) : on = on ?? {};
  final String person;
  final List<CirclePart> items;
  final PayVerb verb;

  /// A single ask sent to the customer: it can be declined here.
  final CirclePart? decline;
  final Set<int> on;

  bool get evenUp => verb == PayVerb.evenUp;
}

/// One movement of money in “Name & You”. [month] counts from five months
/// ago (0) to this month (5).
typedef CircleMove = ({int month, int day, num amount, bool incoming, String kind, String why, String how, int? ref});

/// A person on the solar system: their net (+ coming in, − going out) and
/// whether money goes both ways.
typedef SolarPerson = ({CirclePerson person, num net, bool both});

/// The newcomer the demo's scanner finds.
const _newbie = ('arnob', 'Arnob Chowdhury', '4471');

/// Your people and your requests. Demo: full, or new to Split NOW ([empty]).
class CircleBook extends ChangeNotifier {
  CircleBook({DateTime Function()? clock, bool empty = false}) : _clock = clock ?? DateTime.now {
    setEmpty(empty, notify: false);
  }

  final DateTime Function() _clock;
  DateTime get now => _clock();

  /// Demo: "New to Split NOW", someone opening it for the first time.
  bool empty = false;

  /// The customer: their name (from onboarding) and account's last four.
  ({String name, String last4}) owner = (name: 'Mariah Khatun', last4: '9621');

  /// "Transaction Account •• 9621".
  String get ownAccount => '$circleAccount •• ${owner.last4}';

  final Map<String, CirclePerson> _people = {};
  final List<CirclePart> parts = [];
  int _seq = 100;

  /// Everyone ever connected (removed people keep their history).
  Map<String, CirclePerson> get allPeople => _people;

  /// Who you're connected with now, in the order they joined.
  List<CirclePerson> get people => [
    for (final p in _people.values)
      if (!p.gone) p,
  ];

  CirclePerson person(String id) => _people[id]!;

  bool get isEmpty => people.isEmpty;

  /// Starts the demo over: new to Split NOW, or with everyone and their requests.
  void setEmpty(bool on, {bool notify = true}) {
    empty = on;
    owner = (name: 'Mariah Khatun', last4: '9621');
    _people.clear();
    parts.clear();
    if (!on) _seed();
    if (notify) notifyListeners();
  }

  void _seed() {
    const people = {
      'tanvir': ('Tanvir Hassan', '1623'),
      'nayana': ('Nayana Rahman', '3729'),
      'abir': ('Abir Hassan', '8152'),
      'shaila': ('Shaila Islam', '6217'),
      'sumaiya': ('Sumaiya Akter', '1679'),
      'ayesha': ('Ayesha Siddika', '1626'),
      'sabbir': ('Sabbir Ahmed', '2914'),
      'salma': ('Salma Begum', '0487'),
    };
    for (final (i, MapEntry(key: id, value: (name, last4))) in people.entries.indexed) {
      _people[id] = CirclePerson(id: id, name: name, last4: last4, color: circleColors[i % circleColors.length]);
    }
    const s = CircleKind.spend, b = CircleKind.borrow, c = CircleKind.contrib;
    void add(int g, CircleKind k, String by, String to, int amt, String why, String state, int day, int month) {
      final d = DateTime(2026, month, day);
      final open = state == 'open';
      parts.add(
        CirclePart(
          id: ++_seq,
          group: g,
          kind: k,
          by: by,
          to: to,
          amount: amt,
          why: why,
          state: PartState.values.byName(state),
          date: d,
          date2: open ? null : d.add(const Duration(days: 1)),
        ),
      );
    }

    // Every combination of kind × who asked × state, oldest first. Groups share a g.
    // Split bills you asked for.
    add(1, s, me, 'salma', 1500, 'Birthday gift pool', 'declined', 20, 9);
    add(2, s, me, 'ayesha', 600, 'Cinema snacks', 'cancelled', 22, 9);
    add(3, s, me, 'sumaiya', 900, 'Uber home', 'paid', 24, 9);
    add(4, s, me, 'abir', 1100, 'Pizza night', 'paid', 26, 9);
    add(5, s, me, 'sabbir', 800, 'Movie tickets', 'open', 9, 10);
    add(6, s, me, 'tanvir', 1200, 'Weekend trip gas money', 'open', 12, 10);
    add(7, s, me, 'nayana', 2000, 'Team lunch', 'open', 16, 10);
    add(7, s, me, 'abir', 2000, 'Team lunch', 'paid', 16, 10);
    add(7, s, me, 'shaila', 2000, 'Team lunch', 'paid', 16, 10);
    // Split bills asked of you.
    add(8, s, 'nayana', me, 700, 'Office cake', 'declined', 21, 9);
    add(9, s, 'shaila', me, 450, 'Tea stall', 'cancelled', 23, 9);
    add(10, s, 'ayesha', me, 1300, 'Groceries', 'paid', 27, 9);
    add(11, s, 'sumaiya', me, 500, 'Rickshaw fares', 'paid', 29, 9);
    add(12, s, 'abir', me, 1000, 'Concert tickets', 'open', 11, 10);
    add(39, s, 'abir', me, 600, 'Cricket match tickets', 'open', 13, 10);
    add(40, s, 'nayana', me, 900, 'Pharmacy run', 'open', 12, 10);
    add(13, s, 'tanvir', me, 2000, 'Dinner at Takeout', 'open', 14, 10);
    // Borrowing you asked for.
    add(14, b, me, 'sabbir', 3000, 'Laptop repair', 'declined', 18, 9);
    add(15, b, me, 'salma', 2500, 'Train tickets', 'cancelled', 19, 9);
    add(16, b, me, 'tanvir', 4000, 'Phone deposit', 'paid', 25, 9);
    add(17, b, me, 'ayesha', 1000, 'Lunch money', 'paid', 28, 9);
    add(18, b, me, 'abir', 1500, 'Bridge till salary', 'lent', 2, 10);
    add(19, b, me, 'sumaiya', 1200, 'Course fee', 'lent', 5, 10);
    add(35, b, me, 'shaila', 2000, 'Wedding gift', 'open', 13, 10);
    add(20, b, me, 'nayana', 3000, 'Rent this month', 'open', 15, 10);
    add(20, b, me, 'shaila', 3000, 'Rent this month', 'declined', 15, 10);
    add(20, b, me, 'sabbir', 3000, 'Rent this month', 'lent', 15, 10);
    // Borrowing asked of you.
    add(21, b, 'salma', me, 2000, 'Bus fare home', 'declined', 17, 9);
    add(22, b, 'shaila', me, 1500, 'Books', 'cancelled', 30, 9);
    add(23, b, 'nayana', me, 5000, 'Wedding shopping', 'paid', 1, 10);
    add(24, b, 'sumaiya', me, 800, 'Phone bill', 'paid', 3, 10);
    add(25, b, 'shaila', me, 1200, 'Fuel', 'lent', 6, 10);
    add(26, b, 'sabbir', me, 2500, 'Doctor visit', 'lent', 8, 10);
    add(36, b, 'abir', me, 700, 'Taxi home', 'open', 14, 10);
    add(27, b, 'ayesha', me, 2000, 'Emergency medical fund', 'open', 17, 10);
    add(41, s, 'ayesha', me, 450, 'Bus tickets', 'open', 16, 10);
    // Contributions you asked for.
    add(28, c, me, 'tanvir', 1000, 'Charity drive', 'declined', 16, 9);
    add(29, c, me, 'abir', 500, 'Farewell gift', 'cancelled', 20, 9);
    add(37, c, me, 'tanvir', 2000, 'Puja gift', 'declined', 11, 10);
    add(30, c, me, 'sumaiya', 5000, 'Eid salami', 'paid', 10, 10);
    add(30, c, me, 'salma', 5000, 'Eid salami', 'open', 10, 10);
    // Contributions asked of you.
    add(31, c, 'abir', me, 300, 'Mosque fund', 'declined', 15, 9);
    add(32, c, 'sabbir', me, 1000, 'Flood relief', 'cancelled', 26, 9);
    add(33, c, 'nayana', me, 2000, 'Mother’s birthday', 'paid', 4, 10);
    add(38, c, 'sumaiya', me, 1500, 'Wedding gift pool', 'open', 12, 10);
    add(34, c, 'salma', me, 1000, 'Community fund for this month', 'open', 18, 10);
  }

  /// The Demo sheet's Latest release: the released app's customer, with
  /// ৳636.66 coming in and ৳1,743.75 going out, all this month.
  void setLatest({bool notify = true}) {
    empty = false;
    _people.clear();
    parts.clear();
    const people = {'rafi': ('Rafi Ahmed', '5512'), 'tasnim': ('Tasnim Chowdhury', '3081')};
    for (final (i, MapEntry(key: id, value: (name, last4))) in people.entries.indexed) {
      _people[id] = CirclePerson(id: id, name: name, last4: last4, color: circleColors[i % circleColors.length]);
    }
    final n = now;
    void add(int g, String by, String to, num amount, String why, int day) => parts.add(
      CirclePart(
        id: ++_seq,
        group: g,
        kind: CircleKind.spend,
        by: by,
        to: to,
        amount: amount,
        why: why,
        state: PartState.open,
        date: DateTime(n.year, n.month, day.clamp(1, n.day)),
      ),
    );
    add(1, me, 'rafi', 400, 'Lunch at Banani', 3);
    add(2, me, 'tasnim', 236.66, 'Groceries', 6);
    add(3, 'rafi', me, 1143.75, 'Movie night', 8);
    add(4, 'tasnim', me, 600, 'Cab to the airport', 12);
    if (notify) notifyListeners();
  }

  CirclePart part(int id) => parts.firstWhere((r) => r.id == id);

  // ── The ledger ──

  /// What the customer expects from [id].
  List<CirclePart> comingInFrom(String id) => [
    for (final r in parts)
      if (r.expected case (from: final f, to: me) when f == id) r,
  ];

  /// What [id] expects from the customer.
  List<CirclePart> goingOutTo(String id) => [
    for (final r in parts)
      if (r.expected case (from: me, to: final t) when t == id) r,
  ];

  /// Everything the customer expects.
  List<CirclePart> get comingIn => [
    for (final r in parts)
      if (r.expected?.to == me) r,
  ];

  /// Everything expected of the customer.
  List<CirclePart> get goingOut => [
    for (final r in parts)
      if (r.expected?.from == me) r,
  ];

  /// What can be paid now.
  List<CirclePart> payable(String id) => goingOutTo(id);

  /// What's expected from [id].
  List<CirclePart> openFrom(String id) => comingInFrom(id);

  /// Even Up: split bills and contributions only, both ways.
  List<CirclePart> evenIn(String id) => [
    for (final r in openFrom(id))
      if (!r.isLoan) r,
  ];
  List<CirclePart> evenOut(String id) => [
    for (final r in payable(id))
      if (!r.isLoan) r,
  ];
  num evenNet(String id) => sumOf(evenIn(id)) - sumOf(evenOut(id));

  /// Even Up is offered when split bills/contributions go both ways and more goes out.
  bool canEven(String id) => evenIn(id).isNotEmpty && evenOut(id).isNotEmpty && evenNet(id) < 0;

  /// + coming in, − going out.
  num net(String id) => sumOf(comingInFrom(id)) - sumOf(goingOutTo(id));

  bool bothWays(String id) => comingInFrom(id).isNotEmpty && goingOutTo(id).isNotEmpty;

  /// Removing [id] needs nothing open between you.
  bool canRemove(String id) =>
      comingInFrom(id).isEmpty &&
      goingOutTo(id).isEmpty &&
      !parts.any((r) => r.other == id && r.state == PartState.open);

  /// The people a list of parts is with.
  static int peopleIn(List<CirclePart> rs) => {for (final r in rs) r.other}.length;

  // ── Activity ──

  /// Cards, newest first: the customer's requests by group, others' one by
  /// one. Cancelled parts aren't shown anywhere. [pending]: only cards with
  /// something still open.
  List<List<CirclePart>> activity({bool pending = false}) {
    final groups = <String, List<CirclePart>>{};
    for (final r in parts.reversed) {
      if (r.state == PartState.cancelled) continue;
      (groups[r.mine ? 'g${r.group}' : 'r${r.id}'] ??= []).add(r);
    }
    // Newest first (a group by its date); ties keep the newest added first.
    final added = groups.values.toList();
    final list = [...added]
      ..sort((a, b) {
        final d = b.first.date.compareTo(a.first.date);
        return d != 0 ? d : added.indexOf(a).compareTo(added.indexOf(b));
      });
    if (!pending) return list;
    return [
      for (final rs in list)
        if (rs.any((x) => x.needsMe || (x.mine && x.state == PartState.open))) rs,
    ];
  }

  /// The parts of the customer's group request, minus cancelled ones.
  List<CirclePart> groupParts(int g) => [
    for (final r in parts)
      if (r.group == g && r.mine && r.state != PartState.cancelled) r,
  ];

  /// A group's "Paid : ৳X": paid and lent parts.
  static num groupPaid(List<CirclePart> rs) => sumOf([
    for (final r in rs)
      if (r.state == PartState.paid || (r.isLoan && r.state == PartState.lent)) r,
  ]);

  // ── The solar system ──

  /// Up to six people with the largest absolute net (everyone, if six or
  /// fewer), and how many more people there are.
  ({List<SolarPerson> shown, int more}) solar() {
    final all = people;
    final ranked = [
      for (final p in all)
        if (net(p.id) != 0 || all.length <= 6) (person: p, net: net(p.id), both: bothWays(p.id)),
    ]..sort((a, b) => b.net.abs().compareTo(a.net.abs()));
    final shown = ranked.take(6).toList();
    return (shown: shown, more: all.length - shown.length);
  }

  /// Slot [k] of [slots] on one ring, as (cos, sin): slot 0 (+N) is bottom
  /// right, the others follow round from it.
  static Offset slot(int k, int slots) {
    final t = math.pi / 4 + k * 2 * math.pi / slots;
    return Offset(math.cos(t), math.sin(t));
  }

  /// Your People: everyone, the largest nets first, matching [query].
  List<CirclePerson> everyone([String query = '']) {
    final q = query.trim().toLowerCase();
    return [
      for (final p in people)
        if (p.name.toLowerCase().contains(q)) p,
    ]..sort((a, b) {
      final d = net(b.id).abs().compareTo(net(a.id).abs());
      return d != 0 ? d : a.name.compareTo(b.name);
    });
  }

  // ── History ──

  /// The first of the month five months ago: “Name & You” covers six months.
  DateTime get _from => DateTime(now.year, now.month - 5);

  /// [d]'s month, 0 (five months ago) to 5 (this month).
  int monthOf(DateTime d) => (d.year - _from.year) * 12 + d.month - _from.month;

  /// The six months' short names, oldest first.
  List<DateTime> get months => [for (var k = 0; k < 6; k++) DateTime(_from.year, _from.month + k)];

  /// Money that actually moved between the customer and [id] through Split NOW,
  /// newest first. The four oldest months are demo history.
  List<CircleMove> history(String id) {
    final out = <CircleMove>[];
    final seed = id.codeUnits.fold<int>(0, (a, c) => a + c);
    const old = [
      ('Split Bills', 'Lunch at Star Kabab'),
      ('Contribution', 'Office iftar'),
      ('Split Bills', 'Cinema tickets'),
      ('Split Bills', 'Groceries'),
      ('Contribution', 'Birthday cake'),
      ('Split Bills', 'Rickshaw fares'),
    ];
    for (var k = 0; k < 4; k++) {
      final i = ((seed * (k + 3)) % 7) * 400, o = ((seed * (k + 5)) % 5) * 500;
      if (i > 0) {
        final (kind, why) = old[(seed + k) % 6];
        final day = 4 + (seed + k * 7) % 20;
        out.add((month: k, day: day, amount: i, incoming: true, kind: kind, why: why, how: 'Paid', ref: null));
      }
      if (o > 0) {
        final (kind, why) = old[(seed + k + 3) % 6];
        final day = 2 + (seed * 3 + k) % 24;
        out.add((month: k, day: day, amount: o, incoming: false, kind: kind, why: why, how: 'Paid', ref: null));
      }
    }
    for (final r in parts.where((r) => r.other == id)) {
      final done = r.date2 ?? now;
      if (!r.isLoan && r.state == PartState.paid) {
        out.add((
          month: monthOf(done),
          day: done.day,
          amount: r.amount,
          incoming: r.mine,
          kind: r.kind.short,
          why: r.why,
          how: 'Paid',
          ref: r.id,
        ));
      }
      if (r.isLoan && (r.state == PartState.lent || r.state == PartState.paid)) {
        out.add((
          month: monthOf(r.date),
          day: r.date.day,
          amount: r.amount,
          incoming: r.mine,
          kind: 'Borrow Cash',
          why: r.why,
          how: 'Lent',
          ref: r.id,
        ));
        if (r.state == PartState.paid) {
          out.add((
            month: monthOf(done),
            day: done.day,
            amount: r.amount,
            incoming: !r.mine,
            kind: 'Borrow Cash',
            why: r.why,
            how: 'Repaid',
            ref: r.id,
          ));
        }
      }
    }
    return out.where((x) => x.month >= 0 && x.month <= 5).toList()
      ..sort((a, b) => a.month != b.month ? b.month.compareTo(a.month) : b.day.compareTo(a.day));
  }

  // ── Actions ──

  void _done(CirclePart r, PartState s) {
    r.state = s;
    r.date2 = now;
  }

  /// Withdraws unpaid parts the customer asked for.
  void cancel(Iterable<CirclePart> rs) {
    for (final r in rs) {
      if (r.mine && r.state == PartState.open) r.state = PartState.cancelled;
    }
    notifyListeners();
  }

  void decline(CirclePart r) {
    _done(r, PartState.declined);
    notifyListeners();
  }

  /// "Request Again": the declined part is asked again today.
  void again(CirclePart r) {
    r.state = PartState.open;
    r.date = now;
    r.date2 = null;
    notifyListeners();
  }

  /// Disconnects [id] on both sides. History stays.
  void remove(String id) {
    _people[id]!.gone = true;
    notifyListeners();
  }

  /// Scanning someone's QR connects you both. Returns the person and whether
  /// you were already connected (no duplicate).
  ({CirclePerson person, bool already}) connect() {
    final (id, name, last4) = _newbie;
    final p = _people[id];
    if (p != null && !p.gone) return (person: p, already: true);
    final added = p ?? CirclePerson(id: id, name: name, last4: last4, color: circleColors[6]);
    added.gone = false;
    _people[id] = added;
    notifyListeners();
    return (person: added, already: false);
  }

  /// The pay sheet for [items] to [id]. With several, loans to give start unticked.
  PayPlan payPlan(String id, List<CirclePart> items, PayVerb verb, {CirclePart? decline}) => PayPlan(
    person: id,
    items: items,
    verb: verb,
    decline: decline,
    on: {
      for (final r in items)
        if (items.length == 1 || !r.isLoanAsk) r.id,
    },
  );

  /// Even Up with [id]: split bills and contributions both ways, loans apart.
  PayPlan evenUpPlan(String id) => PayPlan(person: id, items: const [], verb: PayVerb.evenUp);

  /// What [plan] pays.
  num payTotal(PayPlan plan) => plan.evenUp
      ? -evenNet(plan.person)
      : sumOf([
          for (final r in plan.items)
            if (plan.on.contains(r.id)) r,
        ]);

  /// After the PIN: Even Up pays both ways off; otherwise each ticked item
  /// is paid, or lent when it's a loan asked of the customer.
  void pay(PayPlan plan) {
    if (plan.evenUp) {
      for (final r in [...evenIn(plan.person), ...evenOut(plan.person)]) {
        _done(r, PartState.paid);
      }
    } else {
      for (final r in plan.items.where((r) => plan.on.contains(r.id))) {
        _done(r, r.isLoan && r.to == me && r.state == PartState.open ? PartState.lent : PartState.paid);
      }
    }
    notifyListeners();
  }

  /// Sends a request: one open part per person. Returns its group.
  int send({required CircleKind kind, required List<(String, int)> shares, required String why}) {
    final g = ++_seq;
    for (final (id, amount) in shares) {
      parts.add(
        CirclePart(
          id: ++_seq,
          group: g,
          kind: kind,
          by: me,
          to: id,
          amount: amount,
          why: why.isEmpty ? kind.short : why,
          state: PartState.open,
          date: now,
        ),
      );
    }
    notifyListeners();
    return g;
  }
}

num sumOf(Iterable<CirclePart> rs) => rs.fold<num>(0, (s, r) => s + r.amount);

/// An equal split that never loses a taka: the remainder goes to the first
/// people (৳1,001 / 3 = 334, 334, 333).
List<int> equalSplit(int total, int n) {
  final base = total ~/ n, rem = total - base * n;
  return [for (var i = 0; i < n; i++) base + (i < rem ? 1 : 0)];
}

/// "৳1,500".
/// Whole taka, or with paisa when there are any (৳636.66).
String circleTaka(num v) => pnTaka(v, decimals: v != v.roundToDouble()).replaceFirst(' ', '');

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String monthName(DateTime d) => _months[d.month - 1];

/// "12 Oct".
String circleDay(DateTime d) => '${d.day} ${monthName(d)}';

/// "12 Oct, 2026".
String circleDate(DateTime d) => '${circleDay(d)}, ${d.year}';

/// "19 Oct 2026, 11:07 AM".
String circleStamp(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${circleDay(d)} ${d.year}, $h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

/// The app's Split NOW book (demo data); tests give their own.
final circleBook = CircleBook();

@visibleForTesting
void resetCircleBook() => circleBook.setEmpty(false);
