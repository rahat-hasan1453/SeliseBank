import 'dart:math';

import 'package:flutter/foundation.dart';

import 'transfer_data.dart';

/// Each question the transfer asks, in order.
enum TransferStep { who, bank, verify, name, amount, speed, note, review, done }

enum TransferSpeed {
  instant('Instant', 'NPSB', instantFee),
  nextDay('Next working day', 'BEFTN', 0);

  const TransferSpeed(this.label, this.rail, this.fee);
  final String label;
  final String rail;
  final int fee;
}

/// Who the money goes to. One record that grows as questions are answered:
/// number → number + bank → verified name.
@immutable
class Payee {
  const Payee({
    required this.account,
    required this.source,
    this.bank,
    this.branch,
    this.name,
    this.verified = false,
    this.color,
  });

  final String account;
  final ToSource source;
  final String? bank;

  /// Known when the bank came from a routing number ("Gulshan"); BEFTN uses
  /// it, so it's never asked for separately.
  final String? branch;
  final String? name;
  final bool verified;

  /// Avatar fill (favourites).
  final int? color;

  String get last4 => account.length <= 4 ? account : account.substring(account.length - 4);

  Payee copyWith({String? bank, String? name, bool? verified}) => Payee(
    account: account,
    source: source,
    bank: bank ?? this.bank,
    branch: bank == null ? branch : null,
    name: name ?? this.name,
    verified: verified ?? this.verified,
    color: color,
  );
}

/// The transfer's answers and which question is up. A question is "up" when
/// it's the first unanswered one, or when the user taps its pinned card.
/// Rewinding clears only the answers that depend on what changed.
class TransferFlow extends ChangeNotifier {
  TransferFlow({this.balance = 86000.35, this.dailyLimit = 50000, Favorite? to}) {
    if (to != null) pickFavorite(to);
  }

  final double balance;
  final double dailyLimit;

  Payee? payee;

  /// Text to put back in the Q1 field ("No, edit number" keeps the number).
  String draft = '';

  /// A mobile number entered without a wallet: "Which wallet?" comes next,
  /// not "Which bank?".
  bool walletNumber = false;

  /// A number typed, pasted or scanned without a channel: "Where should it
  /// go?" (a wallet, Prime, or another bank) comes before anything else.
  bool askChannel = false;

  /// "Another bank" was the answer to "Where should it go?": it stays pinned,
  /// and "Which bank?" leaves out Prime Bank and Prime NOW.
  bool viaOtherBank = false;

  /// Back at the field for an account number ("Another bank" for a mobile):
  /// it's focused.
  bool wantsAccountNumber = false;

  /// Looked-up name awaiting "Is this the right person?".
  String? candidateName;

  /// The lookup found no account with that number (Prime NOW / Prime Bank).
  bool notFound = false;

  /// From the favourite (for the "Last ৳500" chip).
  int? lastAmount;
  int? amount;

  /// The chosen speed; null = the default. Other banks default to Instant
  /// (NPSB) without asking; the Speed card can change it.
  TransferSpeed? _speed;

  /// The speed for this transfer (null for Prime Bank, the own bank).
  TransferSpeed? get speed => needsSpeed ? (_speed ?? TransferSpeed.instant) : null;

  /// null = not asked yet; '' = skipped ("No note").
  String? note;

  /// A pinned card the user tapped to change.
  TransferStep? editing;

  bool sent = false;
  String? reference;

  // Other banks go over NPSB/BEFTN; Prime Bank (same bank) and mobile wallets have no speed to pick.
  bool get needsSpeed => payee?.bank != null && !isOwnBank(payee!.bank) && !isWallet(payee!.bank);
  int get fee => needsSpeed ? (speed?.fee ?? 0) : 0;
  int get total => (amount ?? 0) + fee;

  /// The step to show now.
  TransferStep get step {
    if (sent) return TransferStep.done;
    if (editing != null) return editing!;
    final p = payee;
    if (p == null) return TransferStep.who;
    if (p.bank == null) return TransferStep.bank;
    // Names can only be looked up inside Prime Bank; for other banks the
    // sender types the beneficiary's name. A wallet's name is looked up in the
    // background and fills the To card, so it goes straight to the amount.
    if (!p.verified && p.name == null && !isWallet(p.bank)) {
      return isOwnBank(p.bank) ? TransferStep.verify : TransferStep.name;
    }
    if (amount == null) return TransferStep.amount;
    if (note == null) return TransferStep.note;
    return TransferStep.review;
  }

  void _set(VoidCallback f) {
    f();
    notifyListeners();
  }

  // ── Who ──

  void pickFavorite(Favorite f) => _set(() {
    payee = Payee(
      account: f.account,
      source: ToSource.favorite,
      bank: f.bank,
      name: f.name,
      verified: true,
      color: f.color.toARGB32(),
    );
    lastAmount = f.lastAmount;
    _recipientChanged();
  });

  /// Account digits from the field (typed / pasted / Live Text). A Prime NOW
  /// share also carries the bank. [wallet]: a mobile number whose wallet
  /// isn't known yet.
  void enterAccount(String digits, {required ToSource source, String? bank, bool wallet = false}) => _set(() {
    payee = Payee(account: digits, source: source, bank: bank);
    lastAmount = null;
    _recipientChanged();
    walletNumber = wallet && bank == null;
    askChannel = bank == null;
    viaOtherBank = false;
  });

  /// "Another bank" for a typed account number: "Which bank?" next.
  void otherBank() => _set(() {
    askChannel = false;
    viaOtherBank = true;
  });

  /// The pinned "Another bank" card, tapped: "Where should it go?" again.
  void channelAgain() => _set(() {
    payee = Payee(account: payee!.account, source: payee!.source);
    viaOtherBank = false;
    askChannel = true;
    editing = null;
  });

  /// "Another bank" for a mobile number: back to the field, empty, for
  /// their account number.
  void askAccountNumber() => _set(() {
    payee = null;
    draft = '';
    wantsAccountNumber = true;
    askChannel = false;
    walletNumber = false;
    editing = null;
  });

  /// "Prime NOW account · Linked to this mobile": the account the lookup
  /// found takes the mobile number's place.
  void linkedPrimeNow(String account) => _set(() {
    payee = Payee(account: account, source: payee!.source, bank: primeNow);
    _recipientChanged();
  });

  /// "It's a bank account number": the same number, asked "Which bank?".
  void treatAsBank() => _set(() {
    payee = Payee(account: payee!.account, source: payee!.source);
    walletNumber = false;
    _recipientChanged();
  });

  /// A scanned QR: Prime NOW QRs are verified and may carry an amount.
  void scanned(QrPayee q) => _set(() {
    payee = Payee(
      account: q.account,
      source: ToSource.qr,
      bank: q.bank,
      name: q.verified ? q.name : null,
      verified: q.verified && q.name != null,
    );
    lastAmount = null;
    _recipientChanged();
    askChannel = q.bank == null;
    if (q.amount != null && q.amount! > 0) amount = q.amount;
  });

  void _recipientChanged() {
    walletNumber = false;
    askChannel = false;
    candidateName = null;
    notFound = false;
    _speed = null;
    editing = null;
  }

  void pickBank(String bank, {String? branch}) => _set(() {
    payee = Payee(account: payee!.account, source: payee!.source, bank: bank, branch: branch);
    askChannel = false;
    candidateName = null;
    notFound = false;
    _finding = null;
    _speed = null;
    if (editing == TransferStep.bank) editing = null;
  });

  /// Whether a wallet's name is being looked up.
  bool get findingName => _finding != null;
  Payee? _finding;

  /// Runs the name lookup: for "Is this the right person?" (Prime Bank), or
  /// straight onto the To card (bKash / Nagad know their account holders).
  Future<void> lookup() async {
    final p = payee;
    if (p == null) return;
    if (isWallet(p.bank)) {
      if (p.name != null || _finding == p) return;
      _finding = p;
      final name = await lookupName(p.account, p.bank!);
      if (payee != p) return;
      _set(() {
        _finding = null;
        payee = p.copyWith(name: name, verified: name != null);
      });
      return;
    }
    if (!isOwnBank(p.bank) || candidateName != null || notFound) return;
    final name = await lookupName(p.account, p.bank!);
    if (payee == p) {
      _set(() {
        candidateName = name;
        notFound = name == null;
      });
    }
  }

  void confirmName() => _set(() {
    payee = payee!.copyWith(name: candidateName, verified: true);
    candidateName = null;
  });

  /// The beneficiary's name, typed (other banks: no lookup there).
  void setName(String name) => _set(() {
    payee = payee!.copyWith(name: name.trim().toUpperCase());
    if (editing == TransferStep.name) editing = null;
  });

  /// "No, edit number": back to "Whom are you sending to?" with the number
  /// still in the field.
  void rejectName() => _set(() {
    draft = group4(payee?.account ?? '');
    payee = null;
    candidateName = null;
    notFound = false;
    _speed = null;
    editing = null;
  });

  // ── Amount, speed, note ──

  /// Why the amount can't be sent, or null when it can.
  String? amountProblem(int value) {
    if (value <= 0) return null;
    if (value > dailyLimit) return 'limit';
    if (value > balance) return 'balance';
    return null;
  }

  void setAmount(int value) => _set(() {
    amount = value;
    if (editing == TransferStep.amount) editing = null;
  });

  void setSpeed(TransferSpeed s) => _set(() {
    _speed = s;
    if (editing == TransferStep.speed) editing = null;
  });

  void setNote(String n) => _set(() {
    note = n.trim();
    if (editing == TransferStep.note) editing = null;
  });

  // ── Rewind ──

  /// Re-opens a pinned card's question. Changing the recipient clears what
  /// depends on it (bank, name check, speed); the amount and note stay.
  void edit(TransferStep s) => _set(() {
    if (s == TransferStep.who) {
      payee = null;
      draft = '';
      candidateName = null;
      _speed = null;
      editing = null;
      return;
    }
    editing = s;
  });

  void cancelEdit() => _set(() => editing = null);

  // ── Send ──

  /// When the transfer went through.
  DateTime? sentAt;

  void markSent({DateTime? now, Random? random}) => _set(() {
    sent = true;
    sentAt = now ?? DateTime.now();
    reference = transactionId(sentAt!, random ?? Random());
  });

  /// "Send again": same recipient, new amount.
  void sendAgain() => _set(() {
    sent = false;
    sentAt = null;
    reference = null;
    amount = null;
    note = null;
    editing = null;
  });
}

/// A transaction ID like "FT26281HFH58": FT, the year, the day of the year,
/// then five letters and digits.
String transactionId(DateTime at, Random random) {
  final day = at.difference(DateTime(at.year)).inDays + 1;
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ0123456789';
  final tail = List.generate(5, (_) => chars[random.nextInt(chars.length)]).join();
  return 'FT${(at.year % 100).toString().padLeft(2, '0')}${day.toString().padLeft(3, '0')}$tail';
}

/// "11 Oct 2026, 6:48 PM".
String receiptDateTime(DateTime d) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${d.day} ${months[d.month - 1]} ${d.year}, $h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}
