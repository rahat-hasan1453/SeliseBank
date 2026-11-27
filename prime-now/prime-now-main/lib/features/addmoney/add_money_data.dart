import 'package:flutter/foundation.dart';

import '../transfer/transfer_data.dart' show group4;
import '../../brand/brand_config.dart';

/// Add Money: bringing money into the customer's own Prime NOW account, from
/// another of their own Prime Bank accounts or cards, or from another bank,
/// card or wallet paid on the payment partner's page.
///
/// Assumptions, to change in one place when the client answers:
/// * The source is always the customer's own account or card.
/// * Prime Bank account numbers are 13 digits and card numbers 16.
/// * A saved Prime Bank card is charged without its CVV; the code sent to the
///   customer's registered number is the check.
/// * The payment page reports the method used, and ends paid, declined,
///   cancelled or with no answer.
/// * No minimum amount; the maximum is a placeholder.
abstract final class AddMoneyConfig {
  static const accountDigits = 13;
  static const cardDigits = 16;

  /// The most that can be added at once. A placeholder until the bank says.
  static const maxAmount = 500000;
}

enum SourceKind {
  account,
  card,
  other;

  /// How many digits a Prime Bank number of this kind has.
  int get digits => this == card ? AddMoneyConfig.cardDigits : AddMoneyConfig.accountDigits;

  /// "account" or "card", mid-sentence.
  String get noun => this == card ? 'card' : 'account';
}

/// Where the money comes from.
class MoneySource {
  const MoneySource({
    required this.kind,
    this.name = '',
    this.number = '',
    this.brand,
    this.method,
    this.type,
    this.branch,
    this.expiry,
    this.own = false,
  });

  /// Another bank, card or wallet: chosen on the payment page, so nothing is
  /// known here until that page reports the [method] used.
  const MoneySource.other({this.method})
    : kind = SourceKind.other,
      name = '',
      number = '',
      brand = null,
      type = null,
      branch = null,
      expiry = null,
      own = false;

  /// Business mode: your own personal Prime NOW account, money moved into
  /// the business.
  final bool own;

  /// "Savings", "Current", "Debit card", "Credit card", as the bank reports it.
  final String? type;

  /// An account's branch.
  final String? branch;

  /// A card's "MM/YY".
  final String? expiry;

  /// The same source with a card's expiry, once given.
  MoneySource withExpiry(String expiry) => MoneySource(
    kind: kind,
    name: name,
    number: number,
    brand: brand,
    type: type,
    branch: branch,
    expiry: expiry,
  );

  final SourceKind kind;

  /// The holder's name as Prime Bank returns it ("MARIAH KHATUN").
  final String name;

  /// Digits only.
  final String number;

  /// A card's network ("Visa", "Mastercard").
  final String? brand;

  /// What the payment page says was used ("Visa card •• 1881").
  final String? method;

  bool get isOther => kind == SourceKind.other;
  bool get isCard => kind == SourceKind.card;
  String get last4 => number.length <= 4 ? number : number.substring(number.length - 4);
  String get noun => kind.noun;

  /// "Prime Bank account", "Prime Bank Visa card".
  String get kindLabel => isCard ? '${Brand.bank} ${brand ?? ''} card'.replaceAll('  ', ' ') : '${Brand.bank} account';

  /// "Prime Bank account", or what the payment page reported.
  String get title => own ? 'My personal account' : (isOther ? (method ?? 'Another bank, card or wallet') : kindLabel);

  /// "•• 5267 · Mariah Khatun".
  String get line => own
      ? '${Brand.app} •• $last4 · ${titleCase(name)}'
      : isOther
      ? (method != null ? 'Paid on the secure payment page' : 'You’ll choose on the secure payment page')
      : '•• $last4 · ${titleCase(name)}';

  /// A saved row's title: "Account •• 5267", "Visa •• 4242".
  String get shortLine => '${isCard ? brand ?? 'Card' : 'Account'} •• $last4';

  /// Sources are the same when their numbers are.
  bool sameAs(MoneySource o) => !isOther && !o.isOther && number == o.number;
}

/// "MARIAH KHATUN" → "Mariah Khatun".
String titleCase(String s) => s
    .split(' ')
    .where((w) => w.isNotEmpty)
    .map((w) => '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}')
    .join(' ');

/// Under the number field while typing: "Account numbers are 13 digits (5/13)".
String numberHint(SourceKind kind, String digits) {
  final need = kind.digits;
  if (digits.isEmpty || digits.length == need) return '';
  return '${kind == SourceKind.card ? 'Card' : 'Account'} numbers are $need digits (${digits.length}/$need)';
}

/// What's wrong with an expiry typed as "MM/YY", or null. Incomplete is not wrong yet.
String? expiryIssue(String text, DateTime today) {
  if (!expiryComplete(text)) return null;
  final (m, y) = (int.parse(text.substring(0, 2)), 2000 + int.parse(text.substring(3)));
  if (m < 1 || m > 12) return 'That month doesn’t exist';
  return y < today.year || (y == today.year && m < today.month) ? 'This card has expired' : null;
}

bool expiryComplete(String text) => RegExp(r'^\d\d/\d\d$').hasMatch(text);

enum AddOutcome { added, failed, confirming }

/// One attempt to add money, as history keeps it.
class AddRecord {
  const AddRecord({
    required this.outcome,
    required this.source,
    required this.amount,
    required this.reference,
    required this.at,
    this.note = '',
    this.reason,
  });

  final AddOutcome outcome;
  final MoneySource source;
  final int amount;
  final String note;
  final String reference;
  final DateTime at;

  /// Why it didn't go through ("Declined by your bank").
  final String? reason;

  bool get added => outcome == AddOutcome.added;
}

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// "October 2026": history's section headers.
String monthLabel(DateTime d) => '${_months[d.month - 1]} ${d.year}';

/// "6 Oct 2026".
String dayLabel(DateTime d) => '${d.day} ${_months[d.month - 1].substring(0, 3)} ${d.year}';

/// How the payment partner's page ended. Closing it is a null result.
enum GatewayResult { paid, declined, noAnswer }

/// Prime Bank, as Add Money needs it. Mocked until the services exist.
abstract interface class AddMoneyBank {
  /// Whose [kind] of Prime Bank number this is, or null when there is none.
  Future<MoneySource?> lookup(String number, SourceKind kind);

  /// Moves the money once the code is in. Returns why it failed, or null.
  Future<String?> debit(MoneySource source, int amount);

  /// The customer's registered number, masked: where the code goes.
  String get codeSentTo;
}

/// Sample answers: any number is the customer's own, one ending 0000 doesn't
/// exist, and one ending 1111 never has enough money.
class MockAddMoneyBank implements AddMoneyBank {
  const MockAddMoneyBank({this.holder = 'MARIAH KHATUN'});

  /// The customer's name, as Prime Bank holds it.
  final String holder;

  @override
  Future<MoneySource?> lookup(String number, SourceKind kind) async {
    if (number.length != kind.digits || number.endsWith('0000')) return null;
    final card = kind == SourceKind.card;
    return MoneySource(
      kind: kind,
      name: holder,
      number: number,
      brand: card ? (number.startsWith('5') ? 'Mastercard' : 'Visa') : null,
      type: card ? (number.startsWith('5') ? 'Credit card' : 'Debit card') : 'Savings',
      branch: card ? null : 'Gulshan',
    );
  }

  @override
  Future<String?> debit(MoneySource source, int amount) async =>
      source.number.endsWith('1111') ? 'Not enough money ${source.isCard ? 'on this card' : 'in this account'}' : null;

  @override
  String get codeSentTo => '+880 17•• ••• 344';
}

/// The customer's own saved accounts and cards, and Add Money's history. The
/// same saved list is "Your own accounts" in My Bennys: saving or removing in
/// either place shows in both.
class AddMoneyBook extends ChangeNotifier {
  AddMoneyBook({List<MoneySource>? saved, List<AddRecord>? history})
    : saved = [...?saved],
      history = [...?history];

  /// The sample customer: two accounts and two cards saved, and a few weeks of history.
  factory AddMoneyBook.sample({DateTime? now, String holder = 'MARIAH KHATUN'}) {
    final t = now ?? DateTime.now();
    DateTime ago(int days, int hour, int minute) =>
        DateTime(t.year, t.month, t.day, hour, minute).subtract(Duration(days: days));
    final account = MoneySource(
      kind: SourceKind.account,
      name: holder,
      number: '2118214035267',
      type: 'Savings',
      branch: 'Gulshan',
    );
    final visa = MoneySource(
      kind: SourceKind.card,
      name: holder,
      number: '4242424242424242',
      brand: 'Visa',
      type: 'Debit card',
      expiry: '08/29',
    );
    final mastercard = MoneySource(
      kind: SourceKind.card,
      name: holder,
      number: '5412750019283346',
      brand: 'Mastercard',
      type: 'Credit card',
      expiry: '11/27',
    );
    AddRecord rec(MoneySource s, int amount, String ref, DateTime at, {String note = '', String? reason}) => AddRecord(
      outcome: reason == null ? AddOutcome.added : AddOutcome.failed,
      source: s,
      amount: amount,
      note: note,
      reference: ref,
      at: at,
      reason: reason,
    );
    return AddMoneyBook(
      saved: [account, visa, mastercard],
      history: [
        rec(account, 15000, 'AM26275114', ago(11, 20, 12), note: 'Rent'),
        rec(const MoneySource.other(method: 'bKash'), 2000, 'AM26271093', ago(15, 11, 6)),
        rec(const MoneySource.other(), 2000, 'AM26271088', ago(15, 11, 3), reason: 'Declined by your bank'),
        rec(visa, 5000, 'AM26242031', ago(44, 9, 15), note: 'Groceries'),
      ],
    );
  }

  final List<MoneySource> saved;

  /// Newest first.
  final List<AddRecord> history;

  List<MoneySource> get accounts => [
    for (final s in saved)
      if (s.kind == SourceKind.account) s,
  ];
  List<MoneySource> get cards => [
    for (final s in saved)
      if (s.isCard) s,
  ];

  MoneySource? savedFor(MoneySource s) => saved.where((x) => x.sameAs(s)).firstOrNull;
  bool isSaved(MoneySource s) => savedFor(s) != null;

  /// Nothing saved: the first page asks where a new source is.
  bool get nothingSaved => saved.isEmpty;

  /// Saves [s]; false when it was saved already.
  bool save(MoneySource s) {
    if (s.isOther || isSaved(s)) return false;
    saved.add(s);
    notifyListeners();
    return true;
  }

  void remove(MoneySource s) {
    saved.removeWhere((x) => x.sameAs(s));
    notifyListeners();
  }

  void record(AddRecord r) {
    history.insert(0, r);
    if (r.added) _picked = savedFor(r.source) ?? _picked;
    notifyListeners();
  }

  // ── The Add Money widget ──

  /// Picked on the widget ("from … ▾"), or the source of the last money added.
  MoneySource? _picked;

  /// The last successful add from [s], if any.
  AddRecord? lastAddFrom(MoneySource s) => history.where((r) => r.added && r.source.sameAs(s)).firstOrNull;

  /// Saved sources, most recently used first (never-used ones last, in saved order).
  List<MoneySource> get recentSources {
    final used = <MoneySource>[];
    for (final r in history) {
      if (!r.added) continue;
      final s = savedFor(r.source);
      if (s != null && !used.any((u) => u.sameAs(s))) used.add(s);
    }
    final order = [...used, ...saved.where((s) => !used.any((u) => u.sameAs(s)))];
    final p = _picked == null ? null : savedFor(_picked!);
    return p == null ? order : [p, ...order.where((s) => !s.sameAs(p))];
  }

  /// The source the widget adds from: the one picked there, else the last used.
  MoneySource? get lastUsed => recentSources.firstOrNull;

  /// Remembers [s] as the widget's source.
  void pick(MoneySource s) {
    _picked = s;
    notifyListeners();
  }
}

/// The widget's three quick amounts: the customer's three most frequent past
/// amounts (rounded to ৳500, ascending), or ৳1,000 / ৳5,000 / ৳10,000 until
/// there are three.
List<int> quickAddAmounts(List<AddRecord> history) {
  const fallback = [1000, 5000, 10000];
  final counts = <int, int>{};
  for (final r in history) {
    if (!r.added || r.amount <= 0) continue;
    final v = ((r.amount / 500).round() * 500).clamp(500, AddMoneyConfig.maxAmount);
    counts[v] = (counts[v] ?? 0) + 1;
  }
  if (counts.length < 3) return fallback;
  final top =
      (counts.entries.toList()
            ..sort((a, b) => b.value.compareTo(a.value) != 0 ? b.value.compareTo(a.value) : a.key.compareTo(b.key)))
          .take(3)
          .map((e) => e.key)
          .toList()
        ..sort();
  return top;
}

/// "2118 2140 3526 7": the same grouping everywhere.
String groupNumber(String digits) => group4(digits);
