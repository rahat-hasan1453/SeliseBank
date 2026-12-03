import 'package:flutter/foundation.dart';

/// The two cards on the dark Home (Debit VISA 0989, Credit VISA 5678), their
/// details and whether each is blocked. Demo data: the Credit card starts
/// blocked for now; the rest follows main's card (card_state.dart) and the
/// PrimeNOW UX Figma.

/// Route names, so Done can go back past both pages to Home.
const frostCardDetailsRoute = 'card-details';
const frostCardBlockRoute = 'card-block';

enum FrostCardStatus { active, blocked, blockedForGood }

/// The re-issue fee (main and Figma: BDT 575).
const frostReissueFee = 575;

/// Why the card is being blocked (main's lists; the client's list comes later).
const frostTempReasons = ['Travelling abroad', 'Misplaced it', 'Not using it for now', 'Something else'];
const frostPermReasons = ['Lost it', 'It was stolen', 'It’s damaged', 'Someone knows my PIN', 'Something else'];

/// Where the customer lives now (Figma "Delivery Address for New Card").
const frostHomeAddress = 'House 5, SELISE Bangladesh Limited, Road No. 16, Dhaka 1209';

class FrostPayCard {
  FrostPayCard({
    required this.look,
    required this.kind,
    required this.number,
    required this.expiry,
    required this.cvv,
    required this.issued,
    required this.linkedName,
    required this.linkedNo,
    required this.linkedBalance,
    required this.balance,
    this.holder = 'MARIAH KHATUN',
    this.network = 'Visa',
    this.status = FrostCardStatus.active,
    this.blockReason,
  });

  /// Which card art (see FrostCardArt): 0 Aurora, 1 Ruby, 2 Gold.
  final int look;

  /// "Debit" or "Credit", as printed on the card.
  final String kind;

  /// Full number, grouped in fours.
  final String number;
  final String expiry;
  final String cvv;
  final String issued;
  final String holder;
  final String network;

  /// The account the card draws on; the re-issue fee comes from it.
  final String linkedName;
  final String linkedNo;
  final int linkedBalance;

  /// What the card face shows, as Home's card tile does: the Debit card's
  /// available balance, the Credit card's available limit.
  final int balance;
  String get balanceLabel => kind == 'Credit' ? 'Available limit' : 'Available balance';

  FrostCardStatus status;
  String? blockReason;
  DateTime? blockedAt;

  /// A replacement was ordered when it was blocked for good.
  bool replacementOrdered = false;

  String get last4 => number.substring(number.length - 4);
  String get title => '$kind card';
  String get masked => '•••• •••• •••• $last4';

  /// "Mariah Khatun".
  String get holderName =>
      holder.split(' ').where((w) => w.isNotEmpty).map((w) => w[0] + w.substring(1).toLowerCase()).join(' ');
}

/// What the new card looks like and where it goes (the three set-up steps).
class FrostNewCard {
  FrostNewCard({
    required this.design,
    required this.nameOnCard,
    required this.address,
    this.email = '',
    required this.onlineNow,
  });

  /// Card art index, as [FrostPayCard.look].
  int design;
  String nameOnCard;
  String address;
  String email;

  /// Virtual card for online payments right away, or everything after the
  /// plastic card arrives and is activated.
  bool onlineNow;

  String get activation => onlineNow ? 'Online payments work right away' : 'Card activates after physical card arrives';
}

class FrostCardStore extends ChangeNotifier {
  FrostCardStore._();

  static final instance = FrostCardStore._();

  final cards = [
    FrostPayCard(
      look: 0,
      kind: 'Debit',
      number: '4211 3356 7820 0989',
      expiry: '05/31',
      cvv: '443',
      issued: '09/24',
      linkedName: 'Smart Savers',
      linkedNo: '4135',
      linkedBalance: 970800,
      balance: 970800,
    ),
    // Home's second card: blocked for now, so Unblock is the way back in.
    FrostPayCard(
      look: 1,
      kind: 'Credit',
      number: '4389 5521 7730 5678',
      expiry: '11/29',
      cvv: '208',
      issued: '11/24',
      linkedName: 'Smart Savers',
      linkedNo: '4135',
      linkedBalance: 970800,
      balance: 150000,
      status: FrostCardStatus.blocked,
      blockReason: 'Not using it for now',
    ),
  ];

  void block(FrostPayCard c, {required bool permanent, required String reason, required bool replacement}) {
    c
      ..status = permanent ? FrostCardStatus.blockedForGood : FrostCardStatus.blocked
      ..blockReason = reason
      ..blockedAt = DateTime.now()
      ..replacementOrdered = replacement;
    notifyListeners();
  }

  void unblock(FrostPayCard c) {
    c
      ..status = FrostCardStatus.active
      ..blockReason = null
      ..blockedAt = null;
    notifyListeners();
  }
}
