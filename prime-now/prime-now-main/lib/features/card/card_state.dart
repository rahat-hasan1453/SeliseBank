import 'package:flutter/foundation.dart';

/// Where the customer's card is. [cancelled] and [suspended] are set by the
/// bank; the customer can't change them from the app.
enum CardStatus { none, inactive, active, blocked, blockedForGood, cancelled, suspended }

/// The customer's Prime NOW card and whether its pocket is open on Home.
class CardController extends ChangeNotifier {
  CardController({
    this.status = CardStatus.active,
    this.number = '5293 6051 0158 9621',
    this.expiry = '05/31',
    this.cvv = '443',
    this.holder = 'MARIAH KHATUN',
    this.issued = '09/24',
    this.arrives = '12 Oct',
    this.virtualCard = false,
  });

  CardStatus status;

  /// Full card number, grouped in fours.
  String number;
  String expiry;
  String cvv;

  /// The name on the card, in capitals as printed.
  String holder;

  /// Date of issue, MM/YY. A re-issued card has its own.
  String issued;

  String get last4 => number.substring(number.length - 4);

  /// "Mariah Khatun": [holder] as a name, for the line under the card.
  String get holderName => holder
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => w[0] + w.substring(1).toLowerCase())
      .join(' ');

  /// Delivery date shown while [CardStatus.inactive].
  String arrives;

  /// "Online, right away" was chosen: the virtual card works before the
  /// plastic one is activated, so Card Info is on.
  bool virtualCard;

  /// A temporary block: when and why (Unblock shows them).
  DateTime? blockedSince;
  String? blockReason;

  bool open = false;

  /// Card Info: full number, expiry and CVV shown on the face. Hidden again
  /// whenever the pocket closes.
  bool revealed = false;

  bool get canOpen => status != CardStatus.none;

  /// Stopped: blocked (either way), cancelled or suspended.
  bool get stopped => switch (status) {
    CardStatus.blocked || CardStatus.blockedForGood || CardStatus.cancelled || CardStatus.suspended => true,
    _ => false,
  };

  /// Card Info works on an active card, or an inactive one with a virtual card.
  bool get canReveal => status == CardStatus.active || (status == CardStatus.inactive && virtualCard);

  void setOpen(bool v) {
    if (!canOpen && v) return;
    if (open == v) return;
    open = v;
    if (!v) revealed = false;
    notifyListeners();
  }

  void toggleOpen() => setOpen(!open);

  void toggleReveal() {
    if (!canReveal && !revealed) return;
    revealed = !revealed;
    notifyListeners();
  }

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  /// Orders a card (onboarding): inactive until it arrives and is activated.
  void order(DateTime arrival, {bool virtual = false}) {
    if (status != CardStatus.none) return;
    arrives = '${arrival.day} ${_months[arrival.month - 1]}';
    virtualCard = virtual;
    status = CardStatus.inactive;
    notifyListeners();
  }

  void _set(CardStatus s) {
    status = s;
    revealed = false;
    notifyListeners();
  }

  /// Activate succeeded.
  void activate() => _set(CardStatus.active);

  /// Block succeeded: temporary keeps when and why for Unblock.
  void block({required bool permanent, required String reason, required DateTime now}) {
    blockedSince = permanent ? null : now;
    blockReason = permanent ? null : reason;
    _set(permanent ? CardStatus.blockedForGood : CardStatus.blocked);
  }

  /// Unblock succeeded.
  void unblock() {
    blockedSince = null;
    blockReason = null;
    _set(CardStatus.active);
  }

  /// A new card replaces this one (re-issue or New Card): inactive, arriving
  /// in three days, issued today.
  void reissue({required DateTime now, required String nameOnCard, required bool virtual}) {
    final arrival = now.add(const Duration(days: 3));
    arrives = '${arrival.day} ${_months[arrival.month - 1]}';
    issued = '${now.month.toString().padLeft(2, '0')}/${(now.year % 100).toString().padLeft(2, '0')}';
    number = '5293 6051 0158 4417';
    expiry = '${now.month.toString().padLeft(2, '0')}/${((now.year + 5) % 100).toString().padLeft(2, '0')}';
    cvv = '218';
    holder = nameOnCard;
    virtualCard = virtual;
    blockedSince = null;
    blockReason = null;
    _set(CardStatus.inactive);
  }

  /// Demo: sets the state straight away (including the bank's own).
  void setStatus(CardStatus s) {
    if (s == CardStatus.blocked) {
      blockedSince ??= DateTime.now();
      blockReason ??= 'Misplaced it';
    }
    _set(s);
  }

  // ── Demo: make the next attempt fail (each one resets once it's used) ──

  bool failQr = false;
  bool cameraOff = false;
  bool lowBalance = false;

  void setDemo({bool? qr, bool? camera, bool? balance}) {
    failQr = qr ?? failQr;
    cameraOff = camera ?? cameraOff;
    lowBalance = balance ?? lowBalance;
    notifyListeners();
  }
}
