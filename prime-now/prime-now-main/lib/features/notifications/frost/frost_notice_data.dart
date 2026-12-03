import 'package:flutter/foundation.dart';

/// Notifications, the content: from the PrimeNOW UX Figma ("Notification/
/// Toasts" → Notifications). Demo data until the bank's feed is wired in.

/// What a notification is about. It decides the section, the filter and
/// the look.
enum FrostNoticeKind {
  /// Must be done (a new rule): amber, pinned under "Needs your action".
  urgent,

  /// A due date coming up: blue, pinned under "Needs your action".
  reminder,

  /// Products and offers: art on the right.
  offer,

  /// Support chat.
  chat,

  /// Something finished (verified, updated).
  update,
}

/// The filter chips over the list.
enum FrostNoticeFilter {
  all('All'),
  action('Action'),
  offers('Offers'),
  updates('Updates');

  const FrostNoticeFilter(this.label);
  final String label;

  bool shows(FrostNoticeKind k) => switch (this) {
    all => true,
    action => k == FrostNoticeKind.urgent || k == FrostNoticeKind.reminder,
    offers => k == FrostNoticeKind.offer,
    updates => k == FrostNoticeKind.chat || k == FrostNoticeKind.update,
  };
}

class FrostNotice {
  FrostNotice({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.time,
    this.today = true,
    this.cta,
    this.amount,
    this.art,
    this.read = false,
  });

  final String id;
  final FrostNoticeKind kind;
  final String title;
  final String body;

  /// "10:30 PM", or "28 Nov" for older ones.
  final String time;

  /// Today, or earlier.
  final bool today;

  /// The button ("Add photos"), if any.
  final String? cta;

  /// A bill's amount, shown large (reminders).
  final num? amount;

  /// An offer's picture.
  final String? art;

  bool read;

  bool get needsAction => kind == FrostNoticeKind.urgent || kind == FrostNoticeKind.reminder;
}

/// The list while the app runs: read and removed stay so until restart.
class FrostNoticeStore extends ChangeNotifier {
  FrostNoticeStore._() : notices = _demo();

  static final instance = FrostNoticeStore._();

  final List<FrostNotice> notices;

  int get unread => notices.where((n) => !n.read).length;

  void markRead(FrostNotice n) {
    if (n.read) return;
    n.read = true;
    notifyListeners();
  }

  void markAllRead() {
    for (final n in notices) {
      n.read = true;
    }
    notifyListeners();
  }

  void remove(FrostNotice n) {
    notices.remove(n);
    notifyListeners();
  }

  /// Puts a removed one back where it was (Undo).
  void restore(FrostNotice n, int at) {
    notices.insert(at.clamp(0, notices.length), n);
    notifyListeners();
  }

  /// Back to the demo list (tests).
  @visibleForTesting
  void reset() {
    notices
      ..clear()
      ..addAll(_demo());
    notifyListeners();
  }

  static List<FrostNotice> _demo() => [
    FrostNotice(
      id: 'nominee-photo',
      kind: FrostNoticeKind.urgent,
      title: 'Add a photo for your nominees',
      body: 'Required by a new rule',
      time: '10:30 PM',
      cta: 'Add photos',
    ),
    FrostNotice(
      id: 'agent',
      kind: FrostNoticeKind.chat,
      title: 'An agent has joined your chat',
      body: 'Rahim from support is ready to help.',
      time: '9:48 PM',
      cta: 'Open chat',
    ),
    FrostNotice(
      id: 'fd-rates',
      kind: FrostNoticeKind.offer,
      title: 'Higher FD rates are here',
      body: 'Earn up to 9.75% on a 3 year FD.',
      time: '6:15 PM',
      cta: 'See FD rates',
      art: 'assets/home_frost/grow_fdr.png',
    ),
    FrostNotice(
      id: 'card-bill',
      kind: FrostNoticeKind.reminder,
      title: 'Credit card bill due in 3 days',
      body: 'Due by 6 Dec',
      time: '9:00 AM',
      cta: 'Pay now',
      amount: 8400,
    ),
    FrostNotice(
      id: 'doc-verified',
      kind: FrostNoticeKind.update,
      title: 'Your document is verified',
      body: 'Your transaction profile update is complete.',
      time: 'Yesterday',
      today: false,
      read: true,
    ),
    FrostNotice(
      id: 'address',
      kind: FrostNoticeKind.update,
      title: 'Address updated',
      body: 'Your address was changed successfully.',
      time: 'Yesterday',
      today: false,
      read: true,
    ),
    FrostNotice(
      id: 'free-transfers',
      kind: FrostNoticeKind.offer,
      title: 'Free bank transfers until 31 Dec',
      body: 'Send to any bank at zero charge.',
      time: '28 Nov',
      today: false,
      cta: 'Learn more',
      art: 'assets/home_frost/ic_transfer.png',
      read: true,
    ),
  ];
}
