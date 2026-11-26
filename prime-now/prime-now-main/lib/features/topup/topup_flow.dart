import 'package:flutter/foundation.dart';

import '../bills/bill_data.dart' show BillConfig;
import 'topup_data.dart';

/// Top-up steps.
abstract final class TopUpSteps {
  static const who = 'who';
  static const operator = 'operator';
  static const type = 'type';
  static const what = 'what';
  static const review = 'review';
  static const done = 'done';
}

/// Top-up's answers and which question is up: who → (operator, when the
/// To card is tapped) → prepaid or postpaid (once per number) → what to add
/// (amount or pack) → review → done.
class TopUpFlow extends ChangeNotifier {
  TopUpFlow({
    this.balance = 86000.35,
    this.otpThreshold = BillConfig.otpThreshold,
    Map<String, KnownNumber>? memory,
    this.favorites = const [],
  }) : memory = memory ?? topUpMemory;

  final double balance;
  final int otpThreshold;

  /// Operator, type and last amount per number, from past top-ups.
  final Map<String, KnownNumber> memory;

  /// Saved numbers (for "Save to favorites").
  List<TopUpPerson> favorites;

  /// 01XXXXXXXXX.
  String? number;
  String? name;
  bool isMe = false;
  Operator? operator;

  /// The operator came from the number's prefix (a guess: numbers port).
  bool detected = false;
  ConnType? type;

  /// The tab on "What do you want to add?".
  PackKind tab = PackKind.amount;

  /// Typed on the keypad, before Continue.
  String draft = '';
  int? amount;
  Pack? pack;
  String note = '';

  /// A step reopened by tapping its pinned card.
  String? editing;

  bool paid = false;
  String? reference;

  /// When the top-up went through (the receipt's date and time).
  DateTime? paidAt;

  void _set(VoidCallback f) {
    f();
    notifyListeners();
  }

  String get step {
    if (number == null) return TopUpSteps.who;
    if (paid) return TopUpSteps.done;
    if (editing != null) return editing!;
    if (type == null) return TopUpSteps.type;
    if (amount == null && pack == null) return TopUpSteps.what;
    return TopUpSteps.review;
  }

  // ── Who ──

  /// A favourite, recent number or contact.
  void pickPerson(TopUpPerson p) => _set(() {
    _start(p.number, name: p.name, isMe: p.isMe);
    if (p.operator != null && operator == null) {
      operator = p.operator;
      detected = false;
    }
    type ??= p.type;
  });

  /// A typed or pasted 11-digit number.
  void enterNumber(String input) => _set(() => _start(normalizeMobile(input)));

  void _start(String n, {String? name, bool isMe = false}) {
    _clear();
    number = n;
    this.name = name;
    this.isMe = isMe;
    final known = memory[n];
    if (known != null) {
      operator = known.operator;
      type = known.type;
      detected = false;
    } else {
      operator = detectOperator(n);
      detected = operator != null;
    }
  }

  void _clear() {
    number = null;
    name = null;
    isMe = false;
    operator = null;
    detected = false;
    type = null;
    tab = PackKind.amount;
    draft = '';
    amount = null;
    pack = null;
    note = '';
    editing = null;
    paid = false;
    reference = null;
  }

  /// Back to "Who are you topping up?".
  void startOver() => _set(_clear);

  // ── Operator, type ──

  /// Tapping the To card: "Which operator?".
  void editOperator() => _set(() => editing = TopUpSteps.operator);

  void setOperator(Operator o) => _set(() {
    if (o != operator) {
      operator = o;
      detected = false;
      // Skitto is Grameenphone's: a switch away asks the type again.
      if (type == ConnType.skitto && o != Operator.gp) type = null;
      pack = null;
    }
  });

  /// Done on "Which operator?".
  void doneOperator() => _set(() => editing = null);

  /// Skitto is offered only for Grameenphone.
  List<ConnType> get types => [ConnType.prepaid, ConnType.postpaid, if (operator == Operator.gp) ConnType.skitto];

  void setType(ConnType t) => _set(() {
    type = t;
    if (!t.packs) {
      tab = PackKind.amount;
      pack = null;
    }
    if (editing == TopUpSteps.type) editing = null;
  });

  // ── What ──

  /// Packs are for prepaid (and Skitto) numbers only.
  bool tabEnabled(PackKind k) => k == PackKind.amount || (type?.packs ?? false);

  void setTab(PackKind k) {
    if (tabEnabled(k)) _set(() => tab = k);
  }

  ({int min, int max}) get range => TopUpConfig.range[operator] ?? (min: 20, max: 1000);

  int get draftValue => int.tryParse(draft) ?? 0;

  /// Why the typed amount can't be used ("Max ৳1,000"), or null.
  String? get draftIssue {
    final v = draftValue;
    if (v == 0) return null;
    if (v > range.max) return 'Max ৳${_grouped(range.max)}';
    if (v < range.min) return 'Min ৳${range.min}';
    return null;
  }

  bool get canContinue => draftValue > 0 && draftIssue == null;

  /// The last amount topped up to this number, tagged "Last" on its tile.
  int? get lastAmount =>
      memory[number]?.lastAmount ??
      [myNumber, ...favorites, ...mockTopUpRecent].where((p) => p.number == number).firstOrNull?.lastAmount;

  void key(String k) => _set(() {
    if (k == '⌫') {
      if (draft.isNotEmpty) draft = draft.substring(0, draft.length - 1);
    } else if (draft.length < 5) {
      draft = (draft + k).replaceFirst(RegExp(r'^0+'), '');
    }
  });

  void setDraft(int v) => _set(() => draft = '$v');

  /// Continue on the amount.
  void confirmAmount() {
    if (!canContinue) return;
    _set(() {
      amount = draftValue;
      pack = null;
      if (editing == TopUpSteps.what) editing = null;
    });
  }

  void choosePack(Pack p) => _set(() {
    pack = p;
    amount = null;
    if (editing == TopUpSteps.what) editing = null;
  });

  /// Tapping the Amount or Pack card.
  void editWhat() => _set(() {
    editing = TopUpSteps.what;
    if (pack != null) tab = pack!.kind;
    if (amount != null) draft = '$amount';
  });

  void setNote(String v) => _set(() => note = v.trim());

  // ── Paying ──

  int get total => pack?.price ?? amount ?? 0;

  bool get otpRequired => total >= otpThreshold;

  /// Offered for a number that isn't saved yet (not your own).
  bool get canSave => !isMe && !favorites.any((f) => f.number == number);

  void markPaid({DateTime? now}) => _set(() {
    paid = true;
    paidAt = now ?? DateTime.now();
    reference = 'PT${paidAt!.millisecondsSinceEpoch % 100000000}';
    // Remembered for next time: operator and type aren't asked again.
    memory[number!] = (operator: operator!, type: type!, lastAmount: total);
  });

  /// Keeps the number; back to "What do you want to add?".
  void topUpAgain() => _set(() {
    paid = false;
    reference = null;
    paidAt = null;
    amount = null;
    pack = null;
    draft = '';
    note = '';
    editing = null;
  });
}

String _grouped(int v) => v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
