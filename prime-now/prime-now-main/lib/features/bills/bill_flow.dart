import 'dart:math';

import 'package:flutter/foundation.dart';

import 'bill_data.dart';

/// Where a fetch is.
enum FetchState { idle, loading, found, notFound }

/// The latest-bill step: what's showing.
enum LatestView {
  /// Fetching the latest unpaid bill.
  loading,

  /// The (oldest) unpaid bill, to confirm.
  latest,

  /// Nothing unpaid.
  allPaid,

  /// The year grid: pick a month.
  grid,

  /// Fetching the month picked on the grid.
  monthLoading,

  /// The picked month's bill (unpaid to confirm, or already paid).
  monthBill,

  /// No such account, or no bill for the picked month.
  notFound,
}

/// The steps after a biller's own fields, the same for every biller.
abstract final class BillSteps {
  static const pick = 'pick';
  static const amount = 'amount';
  static const note = 'note';
  static const review = 'review';
  static const done = 'done';
}

/// Pay Bill's answers and which question is up, driven by the biller's
/// schema: its fields in order, then the amount (unless fetched), note,
/// review and done. A step is up when it's the first unanswered one, or when
/// the user taps its pinned card (amount, note).
class BillFlow extends ChangeNotifier {
  BillFlow({
    this.balance = 86000.35,
    this.otpThreshold = BillConfig.otpThreshold,
    this.directory = const MockBillDirectory(),
    DateTime? today,
  }) : today = today ?? DateTime.now();

  final double balance;
  final int otpThreshold;
  final BillDirectory directory;
  final DateTime today;

  Biller? biller;

  /// Set when the biller came from SAVED (its answers are pre-filled).
  SavedBiller? saved;
  final values = <String, String>{};

  /// What a field showed before "change account" cleared it.
  final drafts = <String, String>{};

  FetchState fetchState = FetchState.idle;

  /// The bill on screen: the latest unpaid one, or the picked month's.
  FetchedBill? bill;
  bool billConfirmed = false;

  // Latest-bill step.
  LatestView latestView = LatestView.loading;
  LatestBill? latest;
  bool _latestAsked = false;

  /// Paid / due by month, when the biller can say (the grid's dots).
  Map<String, MonthStatus>? history;

  /// The grid's year and selected month ("2026-09").
  late int gridYear = today.year;
  String? gridMonth;

  int? amount;
  String? note;
  String? editing;

  bool paid = false;
  String? reference;

  /// When the payment went through (the receipt's date and time).
  DateTime? paidAt;

  /// Prepaid recharge token (20 digits).
  String? token;

  void _set(VoidCallback f) {
    f();
    notifyListeners();
  }

  // ── Schema ──

  /// Pay another card (one time, never saved) instead of a saved one.
  bool get oneTimeCard => values['card'] == 'new';

  /// The biller's steps in order, with the one-time card's fields expanded.
  /// A branch already known from a routing number is skipped.
  List<BillField> get fields {
    final b = biller;
    if (b == null) return const [];
    return [
      for (final f in b.fields) ...[f, if (f.kind == FieldKind.cardPick && oneTimeCard) ...b.oneTimeCard],
    ];
  }

  /// The first field (by key) that isn't answered yet, or null.
  BillField? get pendingField {
    for (final f in fields) {
      final fetches = f.kind == FieldKind.fetch || f.kind == FieldKind.latestFetch;
      if (fetches ? !billConfirmed : !values.containsKey(f.key)) return f;
    }
    return null;
  }

  /// The step that's up: a field key, or one of [BillSteps].
  String get step {
    if (biller == null) return BillSteps.pick;
    if (paid) return BillSteps.done;
    if (editing != null) return editing!;
    final f = pendingField;
    if (f != null) return f.key;
    if (biller!.amount != AmountMode.fetched && amount == null) return BillSteps.amount;
    if (note == null) return BillSteps.note;
    return BillSteps.review;
  }

  BillField? get currentField => fields.where((f) => f.key == step).firstOrNull;

  // ── Picking a biller ──

  void pick(Biller b) => _set(() {
    _reset();
    biller = b;
  });

  /// A saved biller: its stored answers are filled in, so the flow starts at
  /// the first one it doesn't know.
  void pickSaved(SavedBiller s) => _set(() {
    _reset();
    biller = s.biller;
    saved = s;
    values.addAll(s.values);
  });

  /// A bill paid before that isn't a favourite: its answers filled in.
  void pickFilled(Biller b, Map<String, String> answers) => _set(() {
    _reset();
    biller = b;
    values.addAll(answers);
  });

  /// Tapping the biller card: back to "Which bill are you paying?".
  void startOver() => _set(_reset);

  void _reset() {
    biller = null;
    saved = null;
    values.clear();
    drafts.clear();
    _clearBill();
    amount = null;
    note = null;
    editing = null;
    paid = false;
    reference = null;
    paidAt = null;
    token = null;
  }

  void _clearBill() {
    fetchState = FetchState.idle;
    bill = null;
    billConfirmed = false;
    latestView = LatestView.loading;
    latest = null;
    _latestAsked = false;
    history = null;
    gridYear = today.year;
    gridMonth = null;
  }

  // ── Answers ──

  void answer(String key, String value) => _set(() {
    values[key] = value;
    drafts.remove(key);
    // A changed answer means the bill (and an amount taken from it) is stale.
    _clearBill();
    if (biller?.amount == AmountMode.fetched) amount = null;
  });

  /// Credit card: a saved card, or 'new' for a one-time card.
  void chooseCard(String last4OrNew) => _set(() {
    for (final f in biller!.oneTimeCard) {
      values.remove(f.key);
    }
    values['card'] = last4OrNew;
    amount = null;
  });

  /// The card's bank, with the branch when it came from a routing number.
  void pickBank(String bank, String? branch) => _set(() {
    values['bank'] = bank;
    if (branch != null) {
      values['branch'] = branch;
    } else {
      values.remove('branch');
    }
  });

  // ── Fetch ──

  /// Looks the bill up once every field before the fetch step is answered.
  Future<void> fetch() async {
    final b = biller;
    if (b == null || pendingField?.kind != FieldKind.fetch || fetchState != FetchState.idle) return;
    _set(() => fetchState = FetchState.loading);
    final asked = Map.of(values);
    final found = await directory.fetch(b, asked);
    if (biller != b || !mapEquals(asked, values)) return; // answers changed meanwhile
    _set(() {
      bill = found;
      fetchState = found == null ? FetchState.notFound : FetchState.found;
    });
  }

  /// "Yes, pay ৳1,350": fetched bills are paid in full.
  void confirmBill() => _set(() {
    billConfirmed = true;
    amount = bill!.amount;
  });

  /// "No, change account": back to the first identifying number, kept as a draft.
  void changeAccount() => _set(() {
    final f = fields.firstWhere((f) => f.kind == FieldKind.number);
    final v = values.remove(f.key);
    if (v != null) drafts[f.key] = v;
    _clearBill();
    amount = null;
  });

  // ── Latest bill, year grid ──

  bool get supportsLatest => directory.supportsLatest(biller!);
  bool get supportsHistory => directory.supportsHistory(biller!);

  /// Right after the identifying fields: the latest unpaid bill, no month
  /// question. A biller that can't tell opens on the year grid instead.
  Future<void> loadLatest() async {
    final b = biller;
    if (b == null || pendingField?.kind != FieldKind.latestFetch || _latestAsked) return;
    _latestAsked = true;
    final ids = Map.of(values);
    // Changing an answer clears the step (and _latestAsked): late replies are dropped.
    bool stale() => biller != b || !_latestAsked;
    if (directory.supportsHistory(b)) {
      directory.history(b, ids).then((h) {
        if (!stale()) _set(() => history = h);
      });
    }
    if (!directory.supportsLatest(b)) {
      _set(() {
        latestView = LatestView.grid;
        _preselect();
      });
      return;
    }
    _set(() => latestView = LatestView.loading);
    final found = await directory.latestUnpaid(b, ids);
    if (stale()) return;
    _set(() {
      latest = found;
      bill = found?.bill;
      latestView = found == null
          ? LatestView.notFound
          : found.bill == null
          ? LatestView.allPaid
          : LatestView.latest;
    });
  }

  /// The month the grid opens on: the latest unpaid month, else the most
  /// recent month with a bill, else this month.
  void _preselect() {
    if (gridMonth != null) return;
    final unpaid =
        latest?.unpaid ??
        [
          for (final e in (history ?? {}).entries)
            if (e.value == MonthStatus.due) e.key,
        ];
    final known = (history?.keys.toList() ?? [])..sort();
    final pick = unpaid.isNotEmpty
        ? (unpaid.toList()..sort()).last
        : latest?.lastPaid?.month ?? (known.isNotEmpty ? known.last : monthKey(today));
    gridMonth = pick;
    gridYear = monthDate(pick).year;
  }

  /// "Pay a different month" / "Pick another month".
  void openGrid() => _set(() {
    values.remove('month');
    latestView = LatestView.grid;
    _preselect();
  });

  bool isFuture(int year, int month) => DateTime(year, month).isAfter(DateTime(today.year, today.month));

  /// The grid goes two years back, and no further ahead than this year.
  int get minYear => today.year - 2;
  bool get canYearBack => gridYear > minYear;
  bool get canYearForward => gridYear < today.year;
  void yearBack() => _set(() => gridYear = canYearBack ? gridYear - 1 : gridYear);
  void yearForward() => _set(() => gridYear = canYearForward ? gridYear + 1 : gridYear);

  void selectMonth(int month) {
    if (isFuture(gridYear, month)) return;
    _set(() => gridMonth = monthKey(DateTime(gridYear, month)));
  }

  /// "Get Sep 2026 bill": pins the month on the biller card and fetches it.
  Future<void> getMonth() async {
    final b = biller;
    final m = gridMonth;
    if (b == null || m == null) return;
    _set(() {
      values['month'] = m;
      bill = null;
      latestView = LatestView.monthLoading;
    });
    final asked = Map.of(values);
    final found = await directory.fetch(b, asked);
    if (biller != b || !mapEquals(asked, values)) return;
    _set(() {
      bill = found;
      latestView = found == null ? LatestView.notFound : LatestView.monthBill;
    });
  }

  /// "Back to latest bill".
  void backToLatest() => _set(() {
    values.remove('month');
    bill = latest?.bill;
    latestView = latest == null
        ? LatestView.notFound
        : latest!.bill == null
        ? LatestView.allPaid
        : LatestView.latest;
  });

  // ── Amount, note ──

  void setAmount(int value) => _set(() {
    amount = value;
    if (editing == BillSteps.amount) editing = null;
  });

  void setNote(String value) => _set(() {
    note = value.trim();
    if (editing == BillSteps.note) editing = null;
  });

  /// Tapping the amount or note card.
  void edit(String step) => _set(() => editing = step);

  // ── Paying ──

  int get total => amount ?? 0;

  /// The PIN is followed by an OTP at or above the threshold, and always for
  /// credit card bills.
  bool get otpRequired => (biller?.isCard ?? false) || total >= otpThreshold;

  /// Credit card bills always go over BEFTN.
  String? get paidVia => (biller?.isCard ?? false) ? 'BEFTN · next working day' : null;

  /// Saving is offered when it isn't saved already, and never for a one-time card.
  bool get canSave => saved == null && !oneTimeCard;

  /// Reminders aren't offered for credit cards.
  bool get canRemind => !(biller?.isCard ?? true);

  void markPaid({Random? random, DateTime? now}) => _set(() {
    final r = random ?? Random();
    paid = true;
    paidAt = now ?? DateTime.now();
    reference = 'PB${today.millisecondsSinceEpoch % 100000000}';
    if (biller!.token) {
      token = List.generate(BillConfig.tokenLength, (_) => r.nextInt(10)).join();
    }
  });

  /// The card being paid: a saved card, or the one-time card's details.
  SavedCard? get card => savedCard(values['card']);
  String? get cardLast4 {
    if (!oneTimeCard) return values['card'];
    final n = values['cardNumber'];
    return n == null || n.length < 4 ? null : n.substring(n.length - 4);
  }
}
