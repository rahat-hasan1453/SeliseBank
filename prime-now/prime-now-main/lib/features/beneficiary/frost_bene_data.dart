import 'package:flutter/material.dart';

import '../../brand/brand_config.dart';
import '../transfer/frost/frost_bank_directory.dart';
import '../transfer/frost/frost_other_steps.dart';
import '../topup/frost/frost_operator.dart';
import '../transfer/frost/frost_transfer_data.dart';

/// The kinds of beneficiary, in the order of the page's tabs. [mobile] is a
/// number saved for Mobile recharge.
enum BeneKind { own, otherBank, wallet, card, mobile }

extension BeneKindText on BeneKind {
  /// The tab label.
  String get tab => switch (this) {
    BeneKind.own => '${kBrandBankShort.replaceAll(' Bank', '')} banks', // "NCC banks", from the brand's short name
    BeneKind.otherBank => 'Other banks',
    BeneKind.wallet => 'Wallets',
    BeneKind.card => 'Cards',
    BeneKind.mobile => 'Mobile',
  };

  /// "No saved … yet" and the add flow's first answer.
  String get noun => switch (this) {
    BeneKind.own => '${kBrandBankShort.replaceAll(' Bank', '')} account', // "NCC account"
    BeneKind.otherBank => 'Other bank account',
    BeneKind.wallet => 'MFS wallet',
    BeneKind.card => 'Card',
    BeneKind.mobile => 'Mobile number',
  };

  String get sub => switch (this) {
    BeneKind.own => 'Name shows up as soon as you type the number',
    BeneKind.otherBank => 'Any bank in Bangladesh, by NPSB or BEFTN',
    BeneKind.wallet => 'bKash, Nagad, Rocket, Upay and more',
    BeneKind.card => 'Visa or Mastercard, any bank',
    BeneKind.mobile => 'For mobile recharge, any operator',
  };
}

/// One saved beneficiary (demo data until the beneficiary API).
@immutable
class FrostBene {
  const FrostBene({
    required this.id,
    required this.kind,
    required this.name,
    required this.number,
    this.nickname,
    this.inst,
    this.branch,
    this.cardType,
    this.photo,
    this.fav = false,
    this.added,
    this.postpaid = false,
  });

  /// Mobile numbers: a postpaid connection (else prepaid).
  final bool postpaid;

  final String id;
  final BeneKind kind;

  /// The holder's name, as the bank or wallet has it.
  final String name;

  /// Digits only: account, wallet mobile, card or mobile number.
  final String number;

  /// What the user calls them ("Ammu"); shown before the name when set.
  final String? nickname;

  /// The other bank, the wallet, or the card's bank; null is our own bank.
  final FrostInst? inst;

  /// Other bank accounts: "Gulshan Avenue · Routing 060261726".
  final String? branch;

  /// Cards: 'Debit' or 'Credit'.
  final String? cardType;

  final String? photo;
  final bool fav;
  final DateTime? added;

  String get title => (nickname?.isNotEmpty ?? false) ? nickname! : name;

  String get bankName => inst?.name ?? Brand.bank;

  /// 'visa' or 'mastercard', from the card number's first digit.
  String get network => number.startsWith('4') ? 'visa' : 'mastercard';

  /// The list row's second line.
  String get line => switch (kind) {
    BeneKind.own => 'A/C ${groupDigits(number)}',
    BeneKind.otherBank => '${inst!.label} · A/C ${groupDigits(number)}',
    BeneKind.wallet => '${inst!.name} · ${person.accountLabel}',
    BeneKind.card => '${inst?.label ?? Brand.bank} · $cardType · ${person.accountLabel}',
    BeneKind.mobile => '${frostMobileLabel(number)} · $operator $connection',
  };

  /// Mobile numbers: the operator from the number, and the connection.
  String get operator => frostOperator(number) ?? 'Unknown';
  String get connection => postpaid ? 'Postpaid' : 'Prepaid';

  /// As someone the transfer flow can send to.
  FrostPerson get person => FrostPerson(
    name: name,
    short: title.split(' ').first,
    account: number,
    photo: photo,
    starred: fav,
    bank: kind == BeneKind.own || kind == BeneKind.mobile || (kind == BeneKind.card && inst == null) ? null : inst!.name,
    wallet: kind == BeneKind.wallet,
    card: kind == BeneKind.card,
    branch: branch,
  );

  FrostBene copyWith({String? nickname, bool? fav}) => FrostBene(
    id: id,
    kind: kind,
    name: name,
    number: number,
    nickname: nickname ?? this.nickname,
    inst: inst,
    branch: branch,
    cardType: cardType,
    photo: photo,
    fav: fav ?? this.fav,
    added: added,
    postpaid: postpaid,
  );
}

/// The saved beneficiaries; every screen that lists people reads this, so an
/// add, edit or delete shows up everywhere at once.
class FrostBeneStore extends ChangeNotifier {
  FrostBeneStore(List<FrostBene> seed) : _all = List.of(seed);

  final List<FrostBene> _all;
  int _next = 100;

  List<FrostBene> get all => List.unmodifiable(_all);

  /// Favourites first, then A–Z.
  List<FrostBene> ofKind(BeneKind k) {
    final l = _all.where((b) => b.kind == k).toList()
      ..sort((a, b) {
        if (a.fav != b.fav) return a.fav ? -1 : 1;
        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });
    return l;
  }

  /// The one already saved with this number, if any.
  FrostBene? find(BeneKind k, String number) {
    for (final b in _all) {
      if (b.kind == k && b.number == number) return b;
    }
    return null;
  }

  /// Whoever this transfer went to, if they are saved.
  FrostBene? forPerson(FrostPerson p) {
    for (final b in _all) {
      if (b.number == p.account) return b;
    }
    return null;
  }

  FrostBene add(FrostBene b) {
    final saved = FrostBene(
      id: 'b${_next++}',
      kind: b.kind,
      name: b.name,
      number: b.number,
      nickname: b.nickname,
      inst: b.inst,
      branch: b.branch,
      cardType: b.cardType,
      photo: b.photo,
      fav: b.fav,
      added: DateTime.now(),
      postpaid: b.postpaid,
    );
    _all.add(saved);
    notifyListeners();
    return saved;
  }

  void update(FrostBene b) {
    final i = _all.indexWhere((x) => x.id == b.id);
    if (i < 0) return;
    _all[i] = b;
    notifyListeners();
  }

  void remove(FrostBene b) {
    _all.removeWhere((x) => x.id == b.id);
    notifyListeners();
  }

  /// Back to the demo list (tests).
  @visibleForTesting
  void reset() {
    _all
      ..clear()
      ..addAll(_demo);
    notifyListeners();
  }
}

FrostInst _bank(String name) => frostAllBanks.firstWhere((b) => b.name == name);
FrostInst _wallet(String name) => frostWallets.firstWhere((w) => w.name == name);

const _p = 'assets/transfer_frost/';

final _demo = [
  FrostBene(id: 'b1', kind: BeneKind.own, name: 'Sonia Khan', number: '102144670912', photo: '${_p}sk.jpg', fav: true),
  FrostBene(
    id: 'b2',
    kind: BeneKind.own,
    name: 'Minhaz Chowdhury',
    number: '214033987710',
    photo: '${_p}mc.jpg',
    fav: true,
  ),
  FrostBene(id: 'b3', kind: BeneKind.own, name: 'Mostofa Ahmed', number: '32451231238', photo: '${_p}rh.jpg'),
  FrostBene(
    id: 'b4',
    kind: BeneKind.otherBank,
    name: 'Sarah Thompson',
    number: '1501009900712',
    inst: _bank('City Bank'),
    branch: frostBranchIn(_bank('City Bank'), 'Gulshan Avenue').text,
    fav: true,
  ),
  FrostBene(
    id: 'b5',
    kind: BeneKind.otherBank,
    name: 'Carlos Ramirez',
    number: '2031445566001',
    inst: _bank('Eastern Bank'),
    branch: frostBranchIn(_bank('Eastern Bank'), 'Dhanmondi').text,
  ),
  FrostBene(
    id: 'b6',
    kind: BeneKind.otherBank,
    name: 'Aisha Khan',
    nickname: 'Aisha (rent)',
    number: '7012233445566',
    inst: _bank('Dutch-Bangla Bank'),
    branch: frostBranchIn(_bank('Dutch-Bangla Bank'), 'Motijheel').text,
  ),
  FrostBene(
    id: 'b7',
    kind: BeneKind.wallet,
    name: 'Minhaz Chowdhury',
    number: '01712889001',
    inst: _wallet('bKash'),
    fav: true,
  ),
  FrostBene(id: 'b8', kind: BeneKind.wallet, name: 'Nabila Islam', number: '01819456120', inst: _wallet('Nagad')),
  FrostBene(
    id: 'b9',
    kind: BeneKind.wallet,
    name: 'Rahima Begum',
    nickname: 'Ammu',
    number: '01911334455',
    inst: _wallet('Rocket'),
  ),
  FrostBene(
    id: 'b10',
    kind: BeneKind.card,
    name: 'Sonia Khan',
    number: '4532015112830366',
    cardType: 'Debit',
    photo: '${_p}sk.jpg',
  ),
  FrostBene(
    id: 'b11',
    kind: BeneKind.card,
    name: 'Emily Zhang',
    number: '5425233430109903',
    cardType: 'Credit',
    inst: _bank('City Bank'),
  ),
  // Mobile numbers, saved for recharge (were Recharge's "Recent numbers").
  FrostBene(id: 'b12', kind: BeneKind.mobile, name: 'Sonia Khan', number: '01821445190', photo: '${_p}sk.jpg', fav: true),
  FrostBene(
    id: 'b13',
    kind: BeneKind.mobile,
    name: 'Minhaz Chowdhury',
    number: '01711302876',
    photo: '${_p}mc.jpg',
    postpaid: true,
    fav: true,
  ),
  FrostBene(id: 'b14', kind: BeneKind.mobile, name: 'Sarah Thompson', number: '01915778043'),
  FrostBene(id: 'b15', kind: BeneKind.mobile, name: 'Emily Zhang', number: '01632519907'),
];

/// The app's one beneficiary store.
final frostBenes = FrostBeneStore(_demo);

/// Brand-neutral colour for an initials avatar.
const beneInk = Color(0xFF2B3563);
