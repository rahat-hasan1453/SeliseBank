import 'package:flutter/foundation.dart';

import '../transactions/data/transactions.dart';
import '../transfer/transfer_data.dart' show bkash, nagad;
import '../business/business_mode.dart' show businessData, inBusiness;
import 'benny_money.dart';
import 'contacts_data.dart';

/// The Bennys widget's dev preview (Profile).
enum BennysDemo { normal, none, pinned }

/// The customer's Bennys as Home and My Bennys share them: the people, who's
/// pinned to Home, and the money history the ordering reads.
class BennyBook extends ChangeNotifier {
  BennyBook({List<Contact>? contacts, this.fixedHistory, this.clock, this.historyOf})
    : contacts = contacts ?? devContacts();

  final List<Contact> contacts;

  /// The account's transactions (tests); otherwise the sample history.
  final List<Txn>? fixedHistory;

  /// Today (tests fix it).
  final DateTime Function()? clock;
  DateTime get now => clock?.call() ?? DateTime.now();

  /// Another account's history (Business), in place of the sample one.
  final List<Txn> Function(DateTime now)? historyOf;

  List<Txn> get history => fixedHistory ?? historyOf?.call(now) ?? bennyHistory(now);

  /// Pinned to Home, in the order pinned.
  final pins = <int>[];

  bool isPinned(Contact c) => pins.contains(c.id);

  void togglePin(Contact c) {
    isPinned(c) ? pins.remove(c.id) : pins.add(c.id);
    notifyListeners();
  }

  /// Saved from a receipt's heart: for a few minutes its row on the Benny's
  /// page says "Just added", with what was paid.
  ({ContactAccount account, int? paid, DateTime at})? _saved;

  void noteSaved(ContactAccount a, {int? paid}) => _saved = (account: a, paid: paid, at: now);

  ({ContactAccount account, int? paid})? get recentlySaved {
    final s = _saved;
    if (s == null || now.difference(s.at) > const Duration(minutes: 5)) return null;
    return (account: s.account, paid: s.paid);
  }

  /// Something changed in My Bennys (an account added, a Benny edited).
  void changed() => notifyListeners();

  BennysDemo demo = BennysDemo.normal;
  void setDemo(BennysDemo d) {
    demo = d;
    pins.clear();
    if (d == BennysDemo.pinned && contacts.length > 1) pins.add(contacts[1].id);
    notifyListeners();
  }

  /// Who Home shows: everyone, or nobody in the "No Bennys" preview.
  List<Contact> get shown => demo == BennysDemo.none ? const [] : contacts;

  /// Sent to [c] (not received), newest first.
  List<BennyTxn> sentTo(Contact c) => [
    for (final t in moneyWith(c, history, MoneyPeriod.all, now).txns)
      if (!t.received) t,
  ];

  /// Pinned first, then the most paid in the last 90 days (by count, then
  /// amount), then everyone else; Bennys with no saved account always last.
  List<Contact> get ordered {
    final since = now.subtract(const Duration(days: 90));
    ({int count, int amount}) paid(Contact c) {
      final recent = sentTo(c).where((t) => t.at.isAfter(since));
      return (count: recent.length, amount: recent.fold(0, (s, t) => s + t.amount));
    }

    int group(Contact c) => c.accounts.isEmpty ? 2 : (isPinned(c) ? 0 : 1);
    final list = [...shown];
    final stats = {for (final c in list) c.id: paid(c)};
    list.sort((a, b) {
      final g = group(a).compareTo(group(b));
      if (g != 0) return g;
      if (group(a) == 0) return pins.indexOf(a.id).compareTo(pins.indexOf(b.id));
      final x = stats[a.id]!, y = stats[b.id]!;
      final n = y.count.compareTo(x.count);
      return n != 0 ? n : y.amount.compareTo(x.amount);
    });
    return list;
  }

  /// This month with [c]: what was sent and received.
  ({int sent, int received}) thisMonth(Contact c) {
    final n = now;
    final txns = moneyWith(
      c,
      history,
      MoneyPeriod.all,
      n,
    ).txns.where((t) => t.at.year == n.year && t.at.month == n.month);
    return (
      sent: txns.where((t) => !t.received).fold(0, (s, t) => s + t.amount),
      received: txns.where((t) => t.received).fold(0, (s, t) => s + t.amount),
    );
  }

  /// The account last paid, if any of [c]'s saved ones was.
  ContactAccount? lastUsed(Contact c) {
    final t = history
        .where(
          (t) =>
              !t.credit &&
              t.category == TxnCategory.transfer &&
              c.isCalled(t.partyName) &&
              c.accounts.any((a) => a.number == t.fullId),
        )
        .fold<Txn?>(null, (best, t) => best == null || t.at.isAfter(best.at) ? t : best);
    if (t == null) return null;
    final fits = c.accounts.where((a) => a.number == t.fullId).toList();
    final wallet = switch (t.logo) {
      TxnLogo.bkash => bkash,
      TxnLogo.nagad => nagad,
      _ => null,
    };
    return fits.where((a) => wallet == null || a.title == wallet).firstOrNull ?? fits.first;
  }

  /// "Pick how": the last used first, then in section order.
  List<ContactAccount> ways(Contact c) {
    final last = lastUsed(c);
    final rest = [
      for (final k in AccountKind.values)
        for (final a in c.accounts)
          if (a.kind == k) a,
    ];
    return [?last, ...rest.where((a) => !identical(a, last))];
  }
}

/// The personal Bennys (mock, in memory).
final personalBennyBook = BennyBook();

/// The Bennys of the mode the app is in: a business Benny never shows in
/// personal mode, nor the reverse.
BennyBook get bennyBook => inBusiness ? businessData.bennys : personalBennyBook;
