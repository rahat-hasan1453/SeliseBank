import 'package:flutter/foundation.dart';

import '../account/account_state.dart';
import '../onboarding/onboarding_data.dart' show Nominee, firstName, shareEqually;
import '../savings/savings_data.dart';
import '../services/services_data.dart';
import '../dashboard/data/latest_release.dart' show inLatest;
import '../business/business_mode.dart' show inBusiness;

/// Nominees, per account. Each account (the Transaction Account, and each
/// FD / Fixed DPS / Flexi DPS) has its own people and shares adding up to
/// 100%. A person is one record however many accounts they're on, so their
/// details change everywhere at once; shares stay per account. Mocked until
/// the nominee API.

/// A person on an account, and their share (%).
class NomineeShare {
  NomineeShare(this.person, this.share);
  final String person;
  int share;

  NomineeShare copy() => NomineeShare(person, share);
}

/// The two demo customers.
enum NomineeCase {
  /// Two nominees from the old app have no photo: Action required opens first.
  oldApp('Old-app customer', 'Two nominees have no photo; Action required opens first'),

  /// Every nominee has a photo: the normal page.
  photosAdded('Photos all added', 'The normal page');

  const NomineeCase(this.label, this.line);
  final String label;
  final String line;
}

/// Everyone's nominees, app-wide (Settings and Savings share it).
class NomineeBook extends ChangeNotifier {
  NomineeBook() {
    reset();
  }

  /// Every person, by id.
  final people = <String, Nominee>{};

  /// Each account's people and shares, by account id ("txn", a holding's id).
  final _sets = <String, List<NomineeShare>>{};

  NomineeCase kase = NomineeCase.oldApp;

  /// Action required was shown on this visit to Nominee Management.
  bool actionSeen = false;

  /// The Transaction Account's number and balance (Home's account).
  String transactionNo = '2901 2230 9621';
  double transactionBalance = 86000.35;

  // ── Mock people ──

  static Nominee _sumaiya() =>
      Nominee(name: 'Sumaiya Akter', relation: 'Sister', dob: DateTime(1994, 3, 2), idNumber: '1990321456789');

  static Nominee _abir() =>
      Nominee(name: 'Abir Rahman', relation: 'Brother', dob: DateTime(1990, 7, 11), idNumber: '1988267100934');

  static Nominee _salma() => Nominee(
    name: 'Salma Akter',
    relation: 'Daughter',
    dob: DateTime(2012, 5, 14),
    idNumber: '20122690447115',
    guardianName: 'Nazma Khatun',
    guardianRelation: 'Grandmother',
    guardianNid: '8152602521001',
  );

  /// The demo: Sumaiya, Abir and Salma (under 18) on the Transaction Account
  /// and My Savings. The old-app customer's Sumaiya and Salma have no photo.
  /// [onboarding]: the nominees added when opening the account, on the
  /// Transaction Account (someone with a mock's name is that person).
  void reset({NomineeCase kase = NomineeCase.oldApp, List<Nominee>? onboarding}) {
    if (onboarding != null) _onboarding = onboarding;
    this.kase = kase;
    actionSeen = false;
    people
      ..clear()
      ..addAll({'sumaiya': _sumaiya(), 'abir': _abir(), 'salma': _salma()});
    final old = kase == NomineeCase.oldApp;
    people['sumaiya']!.photo = !old;
    people['salma']!.photo = !old;
    _sets
      ..clear()
      ..['txn'] = [NomineeShare('sumaiya', 60), NomineeShare('abir', 40)];
    if (_onboarding.isNotEmpty) {
      final set = <NomineeShare>[];
      for (final (i, n) in _onboarding.indexed) {
        final id = people.entries.where((e) => e.value.name == n.name).map((e) => e.key).firstOrNull ?? 'o$i';
        // Their own copy: onboarding's list goes on changing its shares.
        people.putIfAbsent(
          id,
          () => Nominee(
            name: n.name,
            relation: n.relation,
            dob: n.dob,
            idNumber: n.idNumber,
            guardianName: n.guardianName,
            guardianRelation: n.guardianRelation,
            guardianNid: n.guardianNid,
          ),
        );
        set.add(NomineeShare(id, n.share));
      }
      _sets['txn'] = set;
    }
    notifyListeners();
  }

  /// The nominees added when opening the account (seed for the Transaction
  /// Account).
  List<Nominee> _onboarding = const [];

  /// The Transaction Account's nominees and shares (SME's "Same as my
  /// personal account").
  List<(Nominee, int)> get personal => [
    for (final s in _sets['txn'] ?? const <NomineeShare>[])
      if (people[s.person] case final n?) (n, s.share),
  ];

  /// Demo: switch customer (from the Demo sheet).
  void setCase(NomineeCase k) => reset(kase: k);

  /// The accounts that have nominees: the Transaction Account and My Savings'
  /// FD / DPS (running and matured, not closed).
  List<ServiceAccount> accounts(SavingsBook book) => (AccountServices()..onlyTransaction = false).accounts(
    transactionNo: transactionNo,
    transactionBalance: transactionBalance,
    book: book,
  );

  /// [account]'s people and shares (a savings account without any yet gets
  /// the demo's: FD → Sumaiya, Fixed DPS → Salma and Abir, Flexi → Abir).
  List<NomineeShare> setFor(ServiceAccount account) => _sets.putIfAbsent(account.id, () {
    if (account.title.startsWith('Fixed DPS')) return [NomineeShare('salma', 50), NomineeShare('abir', 50)];
    if (account.title.startsWith('Flexi')) return [NomineeShare('abir', 100)];
    return [NomineeShare('sumaiya', 100)];
  });

  /// "Sumaiya 60% · Abir 40%".
  String split(ServiceAccount account) =>
      [for (final s in setFor(account)) '${firstName(people[s.person]!.name)} ${s.share}%'].join(' · ');

  /// The accounts [person] is on, by title, other than [except].
  List<ServiceAccount> accountsOf(String person, List<ServiceAccount> all, {ServiceAccount? except}) => [
    for (final a in all)
      if (a.id != except?.id && setFor(a).any((s) => s.person == person)) a,
  ];

  /// Everyone across [all] accounts without a photo.
  List<String> missingPhotos(List<ServiceAccount> all) {
    final seen = <String>{};
    for (final a in all) {
      for (final s in setFor(a)) {
        if (!people[s.person]!.photo) seen.add(s.person);
      }
    }
    return seen.toList();
  }

  /// A photo for [person] (on every account they're on).
  void addPhoto(String person) {
    people[person]!.photo = true;
    notifyListeners();
  }

  /// New details for [person]: one record, so every account sees them.
  void updatePerson(String person, Nominee details) {
    details.photo = details.photo || people[person]!.photo;
    people[person] = details;
    notifyListeners();
  }

  /// Saves Manage Nominees: [set] for [account], with any [changed] or new
  /// people.
  void saveSet(ServiceAccount account, List<NomineeShare> set, Map<String, Nominee> changed) {
    people.addAll(changed);
    _sets[account.id] = [for (final s in set) s.copy()];
    notifyListeners();
  }

  /// A savings just opened: its nominees ([named], name and relation, with
  /// shares) become its set. Someone already known by name is that person.
  void seedSavings(String accountId, List<({String name, String relation, int share})> named) {
    if (named.isEmpty) return;
    final set = <NomineeShare>[];
    for (final n in named) {
      var id = people.entries.where((e) => e.value.name == n.name).map((e) => e.key).firstOrNull;
      if (id == null) {
        id = newId();
        people[id] = Nominee(name: n.name, relation: n.relation, dob: DateTime(1990), idNumber: '');
      }
      set.add(NomineeShare(id, n.share));
    }
    if (set.length > 1) splitSet(set);
    _sets[accountId] = set;
    notifyListeners();
  }

  /// A new person's id.
  String newId() {
    var i = people.length;
    while (people.containsKey('p$i')) {
      i++;
    }
    return 'p$i';
  }
}

/// Equal shares for [set] (34, 33, 33), as account opening splits them.
void splitSet(List<NomineeShare> set) {
  final list = [
    for (var i = 0; i < set.length; i++) Nominee(name: '', relation: '', dob: DateTime(2000), idNumber: ''),
  ];
  shareEqually(list);
  for (final (i, s) in set.indexed) {
    s.share = list[i].share;
  }
}

/// "Fixed DPS and Flexi DPS" (titles, joined as a sentence). Two of the same
/// kind are told apart by their last digits ("Fixed Deposit •• 4106").
String accountTitles(List<ServiceAccount> accounts) {
  final t = [for (final a in accounts) accounts.where((b) => b.title == a.title).length > 1 ? a.label : a.title];
  if (t.length <= 1) return t.join();
  return '${t.sublist(0, t.length - 1).join(', ')} and ${t.last}';
}

/// The personal nominees (mock, in memory).
final personalNomineeBook = NomineeBook();

/// The business account's nominees. Opening the business can't finish
/// without each nominee's photo, so none is ever missing here.
final businessNomineeBook = NomineeBook()..reset(kase: NomineeCase.photosAdded);

/// The nominees of the mode the app is in.
NomineeBook get nomineeBook => inBusiness
    ? businessNomineeBook
    : inLatest
    ? latestNomineeBook
    : personalNomineeBook;

/// Latest release (marketing): every nominee has a photo, so nothing asks for
/// action. Returning keeps the old-app case.
final latestNomineeBook = NomineeBook()..reset(kase: NomineeCase.photosAdded);

/// Keeps [nomineeBook]'s Transaction Account in step with Home's account.
void syncTransactionAccount(AccountState a) {
  nomineeBook
    ..transactionNo = a.accountNo
    ..transactionBalance = a.balance;
}
