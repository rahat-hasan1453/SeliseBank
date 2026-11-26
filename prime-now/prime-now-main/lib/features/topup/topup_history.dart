import 'package:flutter/foundation.dart';

import 'topup_data.dart';
import '../business/business_mode.dart' show inBusiness;
import '../dashboard/data/latest_release.dart' show inLatest;

/// One top-up made in PrimeNOW: an amount, or a pack (with its validity).
/// We only know packs bought here, so Home shows a pack's validity, never
/// what's left on the SIM.
class TopUpRecord {
  const TopUpRecord({required this.number, required this.price, required this.at, this.packId});
  final String number;

  /// What was paid: the amount, or the pack's price.
  final int price;
  final DateTime at;
  final String? packId;

  Pack? get pack => packId == null ? null : mockPackById(packId!);
  bool get isPack => pack != null;

  /// A pack's last day.
  DateTime? get endsAt => pack == null ? null : at.add(Duration(days: pack!.days));
}

/// Where the Top Up flow opens from the Home widget.
enum TopUpStart { auto, search, amount, packs }

/// What the Top Up widget shows, forced from Profile for review.
enum TopUpCard { packEnding, rhythm, plain }

/// A number that usually tops up about now.
typedef TopUpRhythm = ({String number, int gap, int amount, int daysAgo});

/// Past top-ups, newest last (mock until the history API). Feeds the
/// widget's "pack ending" and "usually tops up now".
class TopUpHistory extends ChangeNotifier {
  TopUpHistory({this.clock, bool demo = true}) {
    if (demo) records.addAll(mockTopUpHistory(now));
  }

  /// Today (tests fix it).
  final DateTime Function()? clock;
  DateTime get now => clock?.call() ?? DateTime.now();

  final records = <TopUpRecord>[];

  /// Dev (Profile): the widget's state whatever applies.
  TopUpCard? forced;
  void force(TopUpCard? c) {
    forced = c;
    notifyListeners();
  }

  void add(TopUpRecord r) {
    records.add(r);
    notifyListeners();
  }

  List<TopUpRecord> forNumber(String n) =>
      records.where((r) => r.number == n).toList()..sort((a, b) => a.at.compareTo(b.at));

  TopUpRecord? lastFor(String n) => forNumber(n).lastOrNull;

  int daysAgo(DateTime d) => DateTime(now.year, now.month, now.day).difference(DateTime(d.year, d.month, d.day)).inDays;

  /// Whole days until [d] (0 = today).
  int daysUntil(DateTime d) =>
      DateTime(d.year, d.month, d.day).difference(DateTime(now.year, now.month, now.day)).inDays;

  /// The number's pack still running: its newest pack (renewing replaces it).
  TopUpRecord? currentPack(String n) {
    final p = forNumber(n).where((r) => r.isPack).lastOrNull;
    return p != null && p.endsAt!.isAfter(now) ? p : null;
  }

  /// A pack bought here that ends within 3 days (the soonest).
  TopUpRecord? get packEnding {
    final ending = [
      for (final n in {for (final r in records) r.number})
        if (currentPack(n) case final p? when daysUntil(p.endsAt!) <= 3) p,
    ]..sort((a, b) => a.endsAt!.compareTo(b.endsAt!));
    return ending.firstOrNull;
  }

  final _snoozed = <String, DateTime>{};

  /// A number with 3+ top-ups whose usual gap (the median) has nearly come
  /// round again (2 days early), once per cycle.
  TopUpRhythm? get rhythm {
    for (final n in {for (final r in records) r.number}) {
      final list = forNumber(n);
      if (list.length < 3) continue;
      final gaps = [for (var i = 1; i < list.length; i++) list[i].at.difference(list[i - 1].at).inDays]..sort();
      final gap = gaps[gaps.length ~/ 2];
      final last = list.last;
      if (_snoozed[n] == last.at) continue;
      if (daysAgo(last.at) >= gap - 2) {
        return (number: n, gap: gap, amount: last.price, daysAgo: daysAgo(last.at));
      }
    }
    return null;
  }

  /// The ×: not until the next cycle.
  void snooze(String number) {
    if (lastFor(number) case final l?) _snoozed[number] = l.at;
    notifyListeners();
  }

  /// The contextual state, the first that applies (or the forced one).
  TopUpCard get card {
    if (forced case final f?) return f;
    if (packEnding != null) return TopUpCard.packEnding;
    if (rhythm != null) return TopUpCard.rhythm;
    return TopUpCard.plain;
  }
}

/// The app's top-ups (mock, in memory).
final personalTopUpHistory = TopUpHistory();

/// Business tops up nobody yet: its own history, empty.
final businessTopUpHistory = TopUpHistory(demo: false);

/// The top-ups of the mode the app is in.
TopUpHistory get topUpHistory => inBusiness
    ? businessTopUpHistory
    : inLatest
    ? latestTopUpHistory
    : personalTopUpHistory;

/// Latest release: no top-ups yet, so the widget offers My number.
final latestTopUpHistory = TopUpHistory(demo: false);

/// My number: 10 GB · 30 days 28 days ago (ends in 2 days), then ৳200 six
/// days ago; Ammu ৳500 about every 14 days (last 12 days ago); a few others.
List<TopUpRecord> mockTopUpHistory(DateTime now) {
  DateTime ago(int d) => DateTime(now.year, now.month, now.day - d, 11);
  return [
    TopUpRecord(number: myNumber.number, price: 298, packId: 'gp-i30', at: ago(28)),
    TopUpRecord(number: myNumber.number, price: 200, at: ago(6)),
    TopUpRecord(number: '01713556600', price: 500, at: ago(40)),
    TopUpRecord(number: '01713556600', price: 500, at: ago(26)),
    TopUpRecord(number: '01713556600', price: 500, at: ago(12)),
    TopUpRecord(number: '01819556677', price: 100, at: ago(20)),
    TopUpRecord(number: '01911334455', price: 100, at: ago(3)),
  ];
}
