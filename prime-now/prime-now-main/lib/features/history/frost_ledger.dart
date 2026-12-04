import 'package:flutter/foundation.dart';

import 'frost_history_data.dart';

/// The demo bank's books: what every completed flow (transfer, bill, add
/// money, recharge, scan) did to the balances, and the transactions it left.
/// One place, so Home, Account details, "Send from" and History agree, until
/// the bank's API replaces it.
class FrostLedger extends ChangeNotifier {
  FrostLedger._();
  static final instance = FrostLedger._();

  final Map<String, double> _delta = {};
  final List<FrostTxn> _txns = [];

  /// A seeded balance, moved by everything recorded since.
  double adjust(String last4, double seed) => seed + (_delta[last4] ?? 0);

  /// Recorded this session, oldest first.
  List<FrostTxn> get txns => List.unmodifiable(_txns);

  /// Books a transaction: the amount (signed) and any fee move the account.
  void record(FrostTxn t) {
    _txns.add(t);
    _delta[t.accountNo] = (_delta[t.accountNo] ?? 0) + t.amount - t.fee;
    notifyListeners();
  }

  /// Money leaving [account] (a positive [amount]) for [title].
  FrostTxn pay({
    required String account,
    required String title,
    required String sub,
    required int amount,
    required HType type,
    HMethod method = HMethod.own,
    int fee = 0,
    String? bank,
    DateTime? when,
    String? id,
  }) {
    final t = FrostTxn(
      id: id ?? ledgerId(when ?? DateTime.now()),
      title: title,
      sub: sub,
      amount: -amount,
      date: when ?? DateTime.now(),
      type: type,
      method: method,
      accountNo: account,
      fee: fee,
      bank: bank,
    );
    record(t);
    return t;
  }

  /// Money arriving in [account].
  FrostTxn receive({
    required String account,
    required String title,
    required String sub,
    required int amount,
    required HType type,
    HMethod method = HMethod.own,
    DateTime? when,
    String? id,
  }) {
    final t = FrostTxn(
      id: id ?? ledgerId(when ?? DateTime.now()),
      title: title,
      sub: sub,
      amount: amount,
      date: when ?? DateTime.now(),
      type: type,
      method: method,
      accountNo: account,
    );
    record(t);
    return t;
  }

  /// Back to the seeded books (tests, sign-out).
  void reset() {
    _delta.clear();
    _txns.clear();
    notifyListeners();
  }
}

/// A new transaction's id, "TRX" + 10 digits, the same shape as the demo ones.
String ledgerId(DateTime now) => 'TRX${(now.millisecondsSinceEpoch ~/ 10) % 10000000000}';

/// The demo history with what this session recorded on top.
List<FrostTxn> allHistory([DateTime? now]) => [...FrostLedger.instance.txns, ...demoHistory(now)];
