import 'package:flutter/painting.dart';

import '../transfer/transfer_data.dart';
import '../../brand/brand_config.dart';

/// What a saved account is for. [group] heads its section on a contact's
/// page; [tag] is the small chip on the contacts list.
enum AccountKind {
  prime('{bank}', '{bank}'),
  bank('Other bank', 'Other bank'),
  wallet('Wallet', 'Wallet'),
  topup('Top up', 'Top up'),
  card('Credit card', 'Credit card');

  const AccountKind(this._group, this._tag);
  final String _group;
  final String _tag;
  String get group => Brand.fill(_group);
  String get tag => Brand.fill(_tag);
}

/// One of a contact's saved accounts.
class ContactAccount {
  const ContactAccount({
    required this.kind,
    required this.title,
    required this.number,
    this.branch,
    this.holder,
    this.type,
  });

  final AccountKind kind;

  /// The bank, wallet or operator ("BRAC Bank", "bKash", "Grameenphone"), or
  /// a card's name ("City Bank credit card").
  final String title;

  /// Digits only: an account number, a mobile number or a card number.
  final String number;

  /// A bank account's branch, or a credit card's when known (Pay Bill asks
  /// for it otherwise).
  final String? branch;

  /// The name on the account or card, in capitals, when it isn't simply the
  /// person's own (or, for Prime Bank, the name the bank confirmed).
  final String? holder;

  /// A top-up number's "Prepaid" or "Postpaid".
  final String? type;

  /// After the number: a branch, a top-up's type, a holder's name.
  String? get sub => switch (kind) {
    AccountKind.topup => type,
    AccountKind.bank => branch != null ? '$branch branch' : holder,
    AccountKind.card => holder,
    _ => null,
  };

  /// The number as shown, with what follows it ("01711 223344 · Prepaid").
  String get line => '$numberLine${sub == null ? '' : ' · $sub'}';

  /// A credit card's bank ("City Bank" from "City Bank credit card").
  String get cardBank => title.replaceFirst(RegExp(r' credit card$'), '');

  String get last4 => number.length <= 4 ? number : number.substring(number.length - 4);

  /// Bank accounts in full, grouped in fours; wallets and top-ups as a mobile
  /// number; cards by their last four.
  String get numberLine => switch (kind) {
    AccountKind.wallet || AccountKind.topup => phoneGroup(number),
    AccountKind.card => '•••• $last4',
    _ => group4(number),
  };

  /// The same account, as far as saving twice goes.
  bool sameAs(ContactAccount o) => switch (kind) {
    AccountKind.wallet => o.kind == AccountKind.wallet && o.title == title && o.number == number,
    AccountKind.topup => o.kind == AccountKind.topup && o.number == number,
    AccountKind.card => o.kind == AccountKind.card && o.number == number,
    _ => (o.kind == AccountKind.prime || o.kind == AccountKind.bank) && o.number == number,
  };
}

/// A person: a name, a mobile number, and the accounts saved for them.
class Contact {
  Contact({
    required this.id,
    required this.name,
    required this.phone,
    required this.color,
    List<ContactAccount>? accounts,
    this.favourite = false,
    Set<String>? aliases,
    this.role,
  }) : accounts = [...?accounts],
       aliases = {...?aliases};

  final int id;
  String name;

  /// 01XXXXXXXXX.
  String phone;
  final Color color;
  final List<ContactAccount> accounts;

  /// Starred: their own section at the top of My Bennys and every picker.
  bool favourite;

  /// A business Benny's role (Supplier, Salary, Shop rent, Customer); null
  /// for personal Bennys.
  String? role;

  /// The names of Bennys merged into this one, so their payments still count.
  final Set<String> aliases;

  /// Whether a payment to [party] was to this person (by name, or a merged one's).
  bool isCalled(String party) {
    final p = party.toUpperCase();
    return p == name.toUpperCase() || aliases.any((a) => a.toUpperCase() == p);
  }

  /// "MD. FARHAN KABIR" → "Farhan".
  String get firstName {
    final words = name.split(' ').where((w) => w.isNotEmpty && !w.endsWith('.'));
    final w = words.isEmpty ? name : words.first;
    return w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}';
  }

  String get initials {
    final words = name.split(' ').where((w) => w.isNotEmpty && !w.endsWith('.')).toList();
    return (words.isEmpty ? [name] : words).take(2).map((w) => w[0]).join().toUpperCase();
  }

  /// Whether [number] is already saved as one of [kinds].
  bool has(String number, Set<AccountKind> kinds) => accounts.any((a) => kinds.contains(a.kind) && a.number == number);

  /// The wallets already saved for [number], in the order they were added.
  List<String> walletsFor(String number) => [
    for (final a in accounts)
      if (a.kind == AccountKind.wallet && a.number == number) a.title,
  ];

  /// The kinds of account this person holds, once each, in section order.
  List<String> get tags => {
    for (final k in AccountKind.values)
      if (accounts.any((a) => a.kind == k)) k.tag,
  }.toList();

  /// Phone numbers, one each: the wallets and top-up saved on it (wallets
  /// first), in the order the numbers were first saved.
  List<PhoneLine> get phones {
    final byNumber = <String, List<ContactAccount>>{};
    for (final a in accounts) {
      if (a.kind == AccountKind.wallet || a.kind == AccountKind.topup) (byNumber[a.number] ??= []).add(a);
    }
    return [
      for (final e in byNumber.entries)
        (
          number: e.key,
          ways: [
            ...e.value.where((a) => a.kind == AccountKind.wallet),
            ...e.value.where((a) => a.kind == AccountKind.topup),
          ],
        ),
    ];
  }

  /// Prime Bank and other banks' accounts.
  List<ContactAccount> get banks => [
    ...accounts.where((a) => a.kind == AccountKind.prime),
    ...accounts.where((a) => a.kind == AccountKind.bank),
  ];

  List<ContactAccount> get cards => accounts.where((a) => a.kind == AccountKind.card).toList();

  /// Every way to pay them, in the page's order: number by number, banks, cards.
  List<ContactAccount> get ways => [for (final p in phones) ...p.ways, ...banks, ...cards];

  /// Their mobile number and every saved number, for spotting the same person twice.
  Set<String> get numbers => {if (phone.isNotEmpty) phone, for (final a in accounts) a.number};
}

/// One of a Benny's phone numbers and what's saved on it.
typedef PhoneLine = ({String number, List<ContactAccount> ways});

/// The Benny earlier in [all] who shares a phone or account number with [c]:
/// likely the same person, so the later one offers to merge.
Contact? twinOf(Contact c, List<Contact> all) {
  final mine = c.numbers;
  for (final o in all) {
    if (identical(o, c)) return null;
    if (o.numbers.any(mine.contains)) return o;
  }
  return null;
}

/// What [people] become as one Benny: numbers (once each, and how many they
/// shared), bank accounts and cards (the same one once).
({int phones, int shared, List<ContactAccount> banks, List<ContactAccount> cards}) mergePreview(List<Contact> people) {
  final seen = <String, int>{};
  for (final p in people) {
    for (final n in {if (p.phone.isNotEmpty) p.phone, for (final l in p.phones) l.number}) {
      seen[n] = (seen[n] ?? 0) + 1;
    }
  }
  List<ContactAccount> once(Iterable<ContactAccount> all) {
    final out = <ContactAccount>[];
    for (final a in all) {
      if (!out.any(a.sameAs)) out.add(a);
    }
    return out;
  }

  return (
    phones: seen.length,
    shared: seen.values.where((v) => v > 1).length,
    banks: once(people.expand((p) => p.banks)),
    cards: once(people.expand((p) => p.cards)),
  );
}

/// Merges [others] into [keep] (whose name stays) and takes them out of
/// [all]: every account once, their names kept for the payment history, a
/// star if any had one. Nothing is lost.
void mergeInto(List<Contact> all, Contact keep, Iterable<Contact> others) {
  for (final o in others) {
    if (identical(o, keep)) continue;
    for (final a in o.accounts) {
      if (!keep.accounts.any(a.sameAs)) keep.accounts.add(a);
    }
    keep.aliases
      ..add(o.name)
      ..addAll(o.aliases);
    if (o.favourite) keep.favourite = true;
    if (keep.phone.isEmpty) keep.phone = o.phone;
    all.remove(o);
  }
  keep.aliases.remove(keep.name);
}

/// The next free Benny id in [all].
int nextContactId(List<Contact> all) => all.fold(0, (m, x) => x.id > m ? x.id : m) + 1;

/// Favourites, then everyone else: the order of My Bennys and the pickers.
({List<Contact> favourites, List<Contact> rest}) byFavourite(List<Contact> all) => (
  favourites: [
    for (final c in all)
      if (c.favourite) c,
  ],
  rest: [
    for (final c in all)
      if (!c.favourite) c,
  ],
);

/// A mobile number as typed ("01…", "8801…", "+8801…"), or null when it
/// isn't a complete one.
String? contactMobile(String text) {
  final d = numberDigits(text);
  return isMobileNumber(d) ? d : null;
}

/// Whether [query] is a number being typed (digits, spaces, +, -) rather than a name.
bool isNumberQuery(String query) => RegExp(r'^[\d\s+\-]+$').hasMatch(query.trim()) && digitsOf(query).isNotEmpty;

/// Bennys matching [query]: by name for letters; by mobile number for digits,
/// and then only those whose number really contains them.
List<Contact> matchContacts(List<Contact> contacts, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return contacts;
  if (isNumberQuery(query)) {
    final d = numberDigits(query);
    return contacts.where((c) => c.phone.contains(d)).toList();
  }
  return contacts.where((c) => c.name.toLowerCase().contains(q)).toList();
}

const contactPastels = [Color(0xFFB9A7FF), Color(0xFFFFB3C7), Color(0xFF9EE6C4), Color(0xFFFFD59E), Color(0xFF9ED8FF)];

/// Mocked until contacts come from the server. A fresh list each time, since
/// contacts are edited in place.
List<Contact> mockContacts() => [
  Contact(
    id: 1,
    name: 'Farhan Kabir',
    phone: '01711223344',
    color: contactPastels[0],
    accounts: const [
      ContactAccount(kind: AccountKind.prime, title: primeNow, number: '2901229004219', holder: 'FARHAN KABIR'),
      ContactAccount(kind: AccountKind.bank, title: 'BRAC Bank', number: '1501103734105001', branch: 'Gulshan'),
      ContactAccount(kind: AccountKind.wallet, title: bkash, number: '01711223344'),
      ContactAccount(kind: AccountKind.wallet, title: nagad, number: '01711223344'),
      ContactAccount(kind: AccountKind.topup, title: 'Grameenphone', number: '01711223344', type: 'Prepaid'),
      ContactAccount(
        kind: AccountKind.card,
        title: 'Meghna Bank credit card',
        number: '4529890000003783',
        branch: 'Gulshan',
      ),
    ],
  ),
  Contact(
    id: 2,
    name: 'Sumaiya Rahman',
    phone: '01899887766',
    color: contactPastels[1],
    accounts: const [
      ContactAccount(kind: AccountKind.wallet, title: bkash, number: '01899887766'),
      ContactAccount(kind: AccountKind.topup, title: 'Robi', number: '01899887766', type: 'Prepaid'),
    ],
  ),
  Contact(id: 3, name: 'Imran Talukdar', phone: '01655667788', color: contactPastels[2]),
  Contact(
    id: 4,
    name: 'Pritom Saha',
    phone: '01700000118',
    color: contactPastels[3],
    accounts: const [
      ContactAccount(
        kind: AccountKind.card,
        title: 'City Bank credit card',
        number: '3764000000001002',
        branch: 'Motijheel',
      ),
    ],
  ),
];

/// The app's Bennys, shared by My Bennys, Transfer, Top Up and Pay Bill (the
/// ): every case once. Deepto is saved twice (sharing a number),
/// so My Bennys hints at merging them.
List<Contact> devContacts() {
  final base = mockContacts();
  base[0].favourite = true; // Farhan: every kind of account
  base[3].favourite = true; // Pritom: a credit card only
  return [
    ...base,
    Contact(
      id: 5,
      name: 'Deepto',
      phone: '01718090090',
      color: contactPastels[4],
      favourite: true,
      accounts: const [
        ContactAccount(kind: AccountKind.wallet, title: bkash, number: '01718090090'),
        ContactAccount(kind: AccountKind.wallet, title: nagad, number: '01718090090'),
        ContactAccount(kind: AccountKind.topup, title: 'Grameenphone', number: '01718090090', type: 'Prepaid'),
        ContactAccount(kind: AccountKind.topup, title: 'Airtel', number: '01689450500', type: 'Prepaid'),
        ContactAccount(kind: AccountKind.prime, title: ownBank, number: '2118214039021', holder: 'DEEPTO SARKAR'),
        ContactAccount(kind: AccountKind.bank, title: 'Eastern Bank', number: '104106001234', branch: 'Gulshan'),
        ContactAccount(kind: AccountKind.card, title: 'Standard Chartered credit card', number: '4417000000004417'),
        ContactAccount(kind: AccountKind.card, title: 'Prime Zero credit card', number: '5240000000000921'),
      ],
    ),
    Contact(
      id: 6,
      name: 'Deepto Office',
      phone: '01718090090',
      color: contactPastels[0],
      accounts: const [
        ContactAccount(kind: AccountKind.bank, title: 'Eastern Bank', number: '104106001234', branch: 'Gulshan'),
      ],
    ),
    Contact(
      id: 7,
      name: 'Rafi Hasan',
      phone: '01712004410',
      color: const Color(0xFFB9A7FF),
      favourite: true,
      accounts: const [
        ContactAccount(kind: AccountKind.prime, title: ownBank, number: '29012230004410', holder: 'RAFI HASAN'),
      ],
    ),
    Contact(
      id: 8,
      name: 'Mitu Akter',
      phone: '01815882231',
      color: const Color(0xFFFFB3C7),
      favourite: true,
      accounts: const [
        ContactAccount(kind: AccountKind.bank, title: 'BRAC Bank', number: '15010099882231', branch: 'Banani'),
      ],
    ),
    Contact(
      id: 9,
      name: 'Ammu',
      phone: '01713556600',
      color: const Color(0xFFFFC2D6),
      favourite: true,
      accounts: const [
        ContactAccount(kind: AccountKind.wallet, title: bkash, number: '01713556600'),
        ContactAccount(kind: AccountKind.topup, title: 'Grameenphone', number: '01713556600', type: 'Prepaid'),
      ],
    ),
    Contact(
      id: 10,
      name: 'Abbu',
      phone: '01711990011',
      color: const Color(0xFF9EE6C4),
      favourite: true,
      accounts: const [
        ContactAccount(kind: AccountKind.topup, title: 'Grameenphone', number: '01711990011', type: 'Postpaid'),
      ],
    ),
    Contact(
      id: 11,
      name: 'Nabila Islam',
      phone: '01922345566',
      color: const Color(0xFFFFD59E),
      accounts: const [
        ContactAccount(kind: AccountKind.bank, title: 'City Bank', number: '10470012345566', branch: 'Dhanmondi'),
        ContactAccount(kind: AccountKind.wallet, title: bkash, number: '01922345566'),
      ],
    ),
    Contact(
      id: 12,
      name: 'Arif Khan',
      phone: '01733344556',
      color: const Color(0xFF9ED8FF),
      accounts: const [
        ContactAccount(kind: AccountKind.bank, title: 'Dutch-Bangla Bank', number: '20501020334455', branch: 'Mirpur'),
      ],
    ),
    Contact(
      id: 13,
      name: 'Rubel Mia',
      phone: '01819556677',
      color: const Color(0xFFFFD3A8),
      accounts: const [
        ContactAccount(kind: AccountKind.wallet, title: nagad, number: '01819556677'),
        ContactAccount(kind: AccountKind.topup, title: 'Robi', number: '01819556677', type: 'Prepaid'),
      ],
    ),
    Contact(
      id: 14,
      name: 'Tania Sultana',
      phone: '01912001122',
      color: const Color(0xFFF5B0F0),
      accounts: const [
        ContactAccount(kind: AccountKind.prime, title: ownBank, number: '29012230001122', holder: 'TANIA SULTANA'),
      ],
    ),
  ];
}
