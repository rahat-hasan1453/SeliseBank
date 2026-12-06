import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../design_system/design_system.dart';
import '../../brand/brand_config.dart';

/// NOW Buddy (the Dock's assistant): a chat that answers simple questions and
/// sends you to the right place in the app. Mock: scripted replies and a
/// scripted person ("Nusrat"), behind [BuddyController], so a real bot and
/// support desk can replace them without touching the screen.

/// Where Buddy can send you: each opens a flow that already exists.
enum BuddyCard {
  complaint('Raise a complaint', 'Feedback & Support · about a transfer', PNGlyph.messageSquare),
  problem('Report a problem', 'Feedback & Support · Pay Bill', PNGlyph.bug),
  balance('See your balance', 'My Account', PNGlyph.eye),
  bennys('Add someone to My Bennys', 'My Bennys', PNGlyph.users),
  bill('Pay a bill', 'Pay Bill', PNGlyph.fileText),
  block('Block your card', 'Card', PNGlyph.card);

  const BuddyCard(this.title, this.line, this.glyph);
  final String title;
  final String line;
  final PNGlyph glyph;
}

/// What a flow reported when it was finished: the note under its card (with
/// an optional link, like View for a complaint) and Buddy's follow-up. No
/// [note] for flows that only show something (My Account).
class BuddyReturn {
  const BuddyReturn({this.note, this.link, required this.followUp});
  final String? note;
  final ({String label, VoidCallback onTap})? link;
  final String followUp;

  /// A note means the job is done: the chat moves to Past chats.
  bool get finishes => note != null;
}

/// One thing in a chat.
sealed class BuddyItem {
  const BuddyItem();
}

/// You.
class BuddyMine extends BuddyItem {
  const BuddyMine(this.text);
  final String text;
}

/// A file you sent.
class BuddyFile extends BuddyItem {
  const BuddyFile(this.name, this.detail);
  final String name;

  /// "PDF · 240 KB".
  final String detail;
}

/// Buddy.
class BuddyBot extends BuddyItem {
  const BuddyBot(this.text);
  final String text;
}

/// The person from the bank.
class BuddyAgent extends BuddyItem {
  const BuddyAgent(this.text);
  final String text;
}

/// Answers to tap under Buddy's question: (label, script key).
class BuddyQuick extends BuddyItem {
  const BuddyQuick(this.options);
  final List<(String, String)> options;
}

/// A way into an existing flow.
class BuddyCardItem extends BuddyItem {
  const BuddyCardItem(this.card);
  final BuddyCard card;
}

/// What happened when you came back from a flow (not a message).
class BuddyNote extends BuddyItem {
  const BuddyNote(this.text, {this.link});
  final String text;
  final ({String label, VoidCallback onTap})? link;
}

/// "Nusrat from Prime Bank joined the chat" (centred, small).
class BuddyEvent extends BuddyItem {
  const BuddyEvent(this.text);
  final String text;
}

/// Waiting for a person: your place in line and about how long.
class BuddyWaiting extends BuddyItem {
  const BuddyWaiting({required this.place, required this.minutes});
  final int place;
  final int minutes;
}

/// "Nusrat closed this chat." with Reopen / Start a new chat.
class BuddyEnd extends BuddyItem {
  const BuddyEnd();
}

/// Where the person is in a chat.
enum AgentState { none, waiting, live, closed }

/// One conversation: open (still going) or past (finished).
class BuddyChat {
  BuddyChat({required this.id, required this.title, required this.updated, List<BuddyItem>? items})
    : items = items ?? [];

  final String id;

  /// Your first message, shortened (~28 characters).
  String title;
  final List<BuddyItem> items;
  DateTime updated;
  AgentState agent = AgentState.none;

  /// A flow it opened finished, or a person closed it.
  bool finished = false;
  bool closedByAgent = false;

  /// The person replied and you haven't opened it since (the green dot).
  bool unread = false;

  /// Replies the person has sent since joining (the mock closes after two).
  int agentReplies = 0;

  /// The person is writing (the three dots under their last bubble).
  bool agentTyping = false;

  bool get withPerson => agent == AgentState.waiting || agent == AgentState.live;
}

/// The chat's state and its scripted mock. One chat is on screen
/// ([current]; null is the welcome). Open and past chats are kept while Home
/// is up. A real backend replaces [_reply], [connect] and the timers.
/// Where NOW Buddy was opened from, when that place has its own questions.
class BuddyTopic {
  const BuddyTopic({required this.intro, required this.questions});
  final String intro;
  final List<String> questions;

  /// Wealth Management, on the picked month.
  factory BuddyTopic.money(String month) => BuddyTopic(
    intro: 'Ask about your money in $month: what came in, where it went, and what to do next.',
    questions: [
      'Where did my money go in $month?',
      'Why did I spend more than last month?',
      'How can I save more?',
      'What’s coming up this month?',
    ],
  );
}

class BuddyController extends ChangeNotifier {
  BuddyController({required this.firstName, DateTime Function()? now, this.agentName = 'Nusrat'})
    : _now = now ?? DateTime.now;

  final String firstName;
  final String agentName;
  final DateTime Function() _now;

  DateTime get now => _now();

  final List<BuddyChat> chats = [];
  BuddyChat? current;

  /// Opened from Past chats: read-only.
  bool readOnly = false;

  /// Buddy is writing (the three dots).
  bool typing = false;

  /// What Buddy is doing while [typing], shown one after another.
  List<String> steps = const [];

  /// The chat team's hours (the demo switches it).
  bool online = true;

  /// Asks the screen to show the Talk to a person sheet.
  VoidCallback? onPersonRequested;

  final _timers = <Timer>[];
  var _ids = 0;
  bool _disposed = false;

  List<BuddyChat> get open {
    final list = chats.where((c) => !c.finished).toList()
      // A person's reply first, then the newest.
      ..sort((a, b) {
        if (a.unread != b.unread) return a.unread ? -1 : 1;
        return b.updated.compareTo(a.updated);
      });
    return list;
  }

  List<BuddyChat> get past => chats.where((c) => c.finished).toList()..sort((a, b) => b.updated.compareTo(a.updated));

  /// An open chat with a person (only one at a time).
  BuddyChat? get personChat => chats.where((c) => !c.finished && c.withPerson).firstOrNull;

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  void _later(Duration d, VoidCallback f) => _timers.add(
    Timer(d, () {
      if (_disposed) return;
      f();
      _changed();
    }),
  );

  @override
  void dispose() {
    _disposed = true;
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  // ── Opening and leaving ──

  void openChat(BuddyChat c, {bool readOnly = false}) {
    current = c;
    this.readOnly = readOnly;
    c.unread = false;
    _changed();
  }

  /// Back to the welcome. The chat stays where it is (open or past).
  void startNew() {
    _leave();
    _changed();
  }

  /// ✕: the screen closes; an unfinished chat stays in Open chats.
  void close() => _leave();

  void _leave() {
    current = null;
    readOnly = false;
    typing = false;
  }

  BuddyChat _ensureChat(String firstText) {
    final c = current;
    if (c != null) return c;
    final t = firstText.trim();
    final chat = BuddyChat(
      id: 'chat-${_ids++}',
      title: t.length > 28 ? '${t.substring(0, 27).trimRight()}…' : t,
      updated: now,
    );
    chats.add(chat);
    current = chat;
    return chat;
  }

  // ── Talking ──

  /// You say [text] (and/or send [file]); Buddy or the person answers.
  /// [key]: a quick reply's script key.
  void send(String text, {String? key, BuddyFile? file}) {
    if (readOnly) return;
    final chat = _ensureChat(text.isEmpty ? (file?.name ?? '') : text);
    if (text.trim().isNotEmpty) chat.items.add(BuddyMine(text.trim()));
    if (file != null) chat.items.add(file);
    chat.updated = now;
    _changed();
    if (chat.agent == AgentState.live) return _agentReply(chat);
    if (chat.withPerson) return; // waiting: the person will answer
    final k = key ?? _match(text);
    if (k == 'person') {
      _later(const Duration(milliseconds: 300), () => onPersonRequested?.call());
      return;
    }
    typing = true;
    steps = _steps(k);
    _later(Duration(milliseconds: 500 + 300 * steps.length), () {
      typing = false;
      steps = const [];
      chat.items.addAll(_smallTalk(k) ?? _reply(k));
      chat.updated = now;
    });
  }

  /// What the thinking line says for each kind of question (demo text).
  static List<String> _steps(String key) => switch (key) {
    'balance' => const ['Opening your accounts', 'Checking what I can share'],
    'block' => const ['Finding your cards'],
    'payee' => const ['Looking at My Bennys'],
    'money' => const ['Reading Wealth Management', 'Putting it together'],
    'complaint' || 'c-transfer' => const ['Reading your message', 'Finding the right form'],
    _ when key.startsWith('bill') => const ['Looking at Pay Bill'],
    _ => const ['Reading your message'],
  };

  /// Hello, thanks, bye: the everyday lines.
  List<BuddyItem>? _smallTalk(String key) {
    final name = Brand.assistant;
    final part = switch (now.hour) {
      < 12 => 'morning',
      < 17 => 'afternoon',
      _ => 'evening',
    };
    return switch (key) {
      'hi' => [
        BuddyBot(
          'Hello $firstName, I’m $name, your banking assistant. I can help with payments, bills, cards and '
          'your account, or connect you to a person. What would you like to do?',
        ),
        const BuddyQuick([('Pay a bill', 'bill'), ('Block my card', 'block'), ('Talk to a person', 'person')]),
      ],
      'greet' => [BuddyBot('Good $part, $firstName. How can I help?')],
      'how' => [const BuddyBot('I’m doing well, thanks for asking. How can I help today?')],
      'who' => [
        BuddyBot('I’m $name, ${Brand.bank}’s assistant. I can take you to the right place for any of these:'),
        const BuddyQuick([
          ('Pay a bill', 'bill'),
          ('Add someone to pay', 'payee'),
          ('Block a card', 'block'),
          ('Raise a complaint', 'complaint'),
          ('Talk to a person', 'person'),
        ]),
      ],
      'thanks' => [const BuddyBot('You’re welcome. Anything else I can help with?')],
      'bye' => [BuddyBot('Bye, $firstName. I’m here whenever you need me.')],
      _ => null,
    };
  }

  /// What a typed message is about (the mock's keywords).
  static String _match(String t) {
    final s = t.toLowerCase();
    if (RegExp('balance|how much').hasMatch(s)) return 'balance';
    if (s.contains('complain')) return 'complaint';
    if (RegExp('block|lost|stolen|card').hasMatch(s)) return 'block';
    if (s.contains('bill')) return 'bill';
    if (RegExp('payee|benny|beneficiar|add someone').hasMatch(s)) return 'payee';
    if (RegExp('person|agent|human|someone real').hasMatch(s)) return 'person';
    if (RegExp('spend|spent|money go|save|saving|income|expense|payday').hasMatch(s)) return 'money';
    // Small talk last, so "hi, my card is lost" still goes to the card.
    if (RegExp(r'good (morning|afternoon|evening)').hasMatch(s)) return 'greet';
    if (RegExp(r'how are (you|u)|how r u').hasMatch(s)) return 'how';
    if (RegExp(r'who are you|what are you|what can you do|^help\b').hasMatch(s)) return 'who';
    if (RegExp(r'thank|thx').hasMatch(s)) return 'thanks';
    if (RegExp(r'\bbye\b|see you|good night').hasMatch(s)) return 'bye';
    if (RegExp(r'^(hi|hello|hey|hlw|salam|assalamu)\b').hasMatch(s)) return 'hi';
    return 'other';
  }

  /// Buddy's scripted answers. Never account data: a balance question gets
  /// the way to My Account, not a number.
  static List<BuddyItem> _reply(String key) => switch (key) {
    'payee' => const [
      BuddyBot(
        'People you pay live in My Bennys. Add their bank account or wallet once, and you can pay them in a tap from Transfer.',
      ),
      BuddyCardItem(BuddyCard.bennys),
    ],
    'bill' => const [
      BuddyBot('Sorry about that. What’s happening?'),
      BuddyQuick([
        ('It won’t go through', 'bill-fail'),
        ('I paid but it shows unpaid', 'bill-unpaid'),
        ('I can’t find my biller', 'bill-find'),
      ]),
    ],
    'bill-fail' => const [
      BuddyBot(
        'Most failed bill payments go through on a second try. If it fails again, report it and our team will look into it with the details from your app.',
      ),
      BuddyCardItem(BuddyCard.bill),
      BuddyCardItem(BuddyCard.problem),
    ],
    'bill-unpaid' => const [
      BuddyBot(
        'Billers can take up to 2 working days to update. If it’s been longer, raise a complaint and we’ll chase it with them.',
      ),
      BuddyCardItem(BuddyCard.complaint),
    ],
    'bill-find' => const [
      BuddyBot('In Pay Bill, search by the biller’s name or the type of bill. Most billers in Bangladesh are there.'),
      BuddyCardItem(BuddyCard.bill),
    ],
    'complaint' => const [
      BuddyBot('Sorry to hear that. What’s it about?'),
      BuddyQuick([
        ('A transfer', 'c-transfer'),
        ('A bill payment', 'bill-unpaid'),
        ('My card', 'block'),
        ('Charges or fees', 'c-transfer'),
      ]),
    ],
    'c-transfer' => const [
      BuddyBot(
        'I’ll open a complaint about a transfer for you. You pick the transfer there, so the team sees exactly which one.',
      ),
      BuddyCardItem(BuddyCard.complaint),
    ],
    'balance' => const [
      BuddyBot(
        'For your safety I don’t show balances or transactions in chat. You can see your balance in My Account, behind the eye.',
      ),
      BuddyCardItem(BuddyCard.balance),
    ],
    'block' => const [
      BuddyBot('I can take you straight there. Blocking stops every payment on the card until you unblock it.'),
      BuddyCardItem(BuddyCard.block),
    ],
    // No figures: Wealth Management shows them; Buddy says where to look.
    'money' => const [
      BuddyBot(
        'Wealth Management has your month: tap Details for Income and Expenses by feature, where each tile '
        'opens its payments. Tap a month’s bar to compare, and Coming up shows what’s due in the next 30 days.',
      ),
    ],
    _ => const [
      BuddyBot('I’m not sure I’ve got that yet. Could you say a bit more? Or pick one of these.'),
      BuddyQuick([
        ('Raise a complaint', 'complaint'),
        ('Trouble paying a bill', 'bill'),
        ('Talk to a person', 'person'),
      ]),
    ],
  };

  /// A flow Buddy opened came back. Finished: its note and Buddy's
  /// follow-up, and (with a note) the chat is done. Left part-way: nothing.
  void flowReturned(BuddyReturn? r) {
    final chat = current;
    if (chat == null || r == null) return;
    if (r.note case final n?) chat.items.add(BuddyNote(n, link: r.link));
    chat.items.add(BuddyBot(r.followUp));
    if (r.finishes) chat.finished = true;
    chat.updated = now;
    _changed();
  }

  // ── A person ──

  /// Talk to a person: back to the open chat with a person if there is one
  /// (true), otherwise the sheet should show (false).
  bool goToPersonChat() {
    final c = personChat;
    if (c == null) return false;
    openChat(c);
    return true;
  }

  /// Connect me: waiting, then the person joins and says hello.
  void connect() {
    final chat = _ensureChat('Talk to a person');
    chat
      ..agent = AgentState.waiting
      ..items.add(const BuddyWaiting(place: 2, minutes: 3));
    chat.updated = now;
    _changed();
    _later(const Duration(milliseconds: 1200), () {
      final i = chat.items.indexWhere((x) => x is BuddyWaiting);
      if (i >= 0 && chat.agent == AgentState.waiting) chat.items[i] = const BuddyWaiting(place: 1, minutes: 1);
    });
    _later(const Duration(milliseconds: 2400), () {
      chat.items.removeWhere((x) => x is BuddyWaiting);
      chat.items.add(BuddyEvent('$agentName from ${Brand.bank} joined the chat'));
      chat.agent = AgentState.live;
      chat.agentTyping = true;
      chat.updated = now;
      _later(const Duration(milliseconds: 900), () {
        _agentSays(chat, 'Hi $firstName, I’m $agentName. I can see your chat with ${Brand.assistant}. How can I help?');
      });
    });
  }

  void _agentSays(BuddyChat chat, String text) {
    chat.agentTyping = false;
    chat.items.add(BuddyAgent(text));
    chat.updated = now;
    // Read when it's on screen; otherwise the green dot on its row.
    if (!identical(current, chat)) chat.unread = true;
  }

  /// Mock: the person answers each message, and closes after the second.
  void _agentReply(BuddyChat chat) {
    chat.agentTyping = true;
    _later(const Duration(milliseconds: 1400), () {
      if (chat.agent != AgentState.live) return;
      _agentSays(chat, 'Thanks. I’ve got that. Give me a moment to check.');
      chat.agentReplies++;
      if (chat.agentReplies >= 2) {
        _later(const Duration(seconds: 3), () {
          if (chat.agent != AgentState.live) return;
          chat
            ..agent = AgentState.closed
            ..agentTyping = false
            ..closedByAgent = true
            ..finished = true
            ..items.add(const BuddyEnd());
          chat.updated = now;
        });
      }
    });
  }

  /// After hours: a message for the morning (the chat stays open).
  void leaveMessage() {
    final chat = _ensureChat('Message for the team');
    chat.items.add(const BuddyNote('We’ll reply here after 9 AM. We’ll let you know.'));
    chat.updated = now;
    _changed();
  }

  /// Reopen a chat the person closed.
  void reopen() {
    final chat = current;
    if (chat == null) return;
    chat.items.removeWhere((x) => x is BuddyEnd);
    chat.items.add(BuddyEvent('You asked to reopen. $agentName will be back shortly.'));
    chat
      ..agent = AgentState.live
      ..closedByAgent = false
      ..finished = false
      ..agentReplies = 0
      ..updated = now;
    readOnly = false;
    _changed();
  }

  /// "Nusrat replied · 10 min ago", "Waiting in line", "With Nusrat",
  /// "Not finished · 1 hr ago"; for past chats "Done" or "Closed by Nusrat".
  String statusOf(BuddyChat c) {
    if (c.finished) return c.closedByAgent ? 'Closed by $agentName' : 'Done';
    if (c.unread) return '$agentName replied · ${ago(c.updated)}';
    if (c.agent == AgentState.waiting) return 'Waiting in line';
    if (c.agent == AgentState.live) return 'With $agentName';
    return 'Not finished · ${ago(c.updated)}';
  }

  /// "just now", "10 min ago", "1 hr ago", "yesterday", "14 Oct".
  String ago(DateTime t) {
    final d = now.difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inMinutes < 60) return '${d.inMinutes} min ago';
    final today = DateTime(now.year, now.month, now.day);
    if (!t.isBefore(today)) return '${d.inHours} hr ago';
    if (!t.isBefore(today.subtract(const Duration(days: 1)))) return 'yesterday';
    return dayMonth(t);
  }

  static String dayMonth(DateTime t) {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${t.day} ${m[t.month - 1]}';
  }

  // ── Demo (hold the title): seeds, for testers ──

  bool get hasPast => past.isNotEmpty;

  void setHasPast(bool on) {
    chats.removeWhere((c) => c.finished && c.id.startsWith('seed-past'));
    if (on) {
      final n = now;
      final today = DateTime(n.year, n.month, n.day, 10);
      BuddyChat seed(String id, String title, DateTime at, {bool byAgent = false}) =>
          BuddyChat(
              id: 'seed-past-$id',
              title: title,
              updated: at,
              items: [BuddyMine(title), const BuddyBot('Here’s where to do that.'), if (byAgent) const BuddyEnd()],
            )
            ..finished = true
            ..closedByAgent = byAgent
            ..agent = byAgent ? AgentState.closed : AgentState.none;
      chats.addAll([
        seed('1', 'Card block', today.subtract(const Duration(days: 1))),
        seed('2', 'Adding a payee', DateTime(n.year, 10, 14, 11)),
        seed('3', 'Refund for a transfer', DateTime(n.year, 10, 2, 15), byAgent: true),
      ]);
    }
    _changed();
  }

  void setOnline(bool v) {
    online = v;
    _changed();
  }

  /// None / One / Two / Four open chats.
  void seedOpen(int count) {
    chats.removeWhere((c) => c.id.startsWith('seed-open'));
    final n = now;
    final yesterday = DateTime(n.year, n.month, n.day - 1, 16);
    final seeds = [
      BuddyChat(
          id: 'seed-open-1',
          title: 'Refund for a transfer',
          updated: n.subtract(const Duration(minutes: 10)),
          items: [
            const BuddyMine('I was charged twice for a transfer'),
            const BuddyBot('Sorry about that. I can open a complaint, or connect you to our team.'),
            BuddyEvent('$agentName from ${Brand.bank} joined the chat'),
            BuddyAgent(
              'Hi $firstName, I can see the two charges. I’ve started the refund; it should reach you today. Anything else?',
            ),
          ],
        )
        ..agent = AgentState.live
        ..unread = true,
      BuddyChat(
        id: 'seed-open-2',
        title: 'Bill payment',
        updated: n.subtract(const Duration(hours: 1)),
        items: [const BuddyMine('Trouble paying a bill'), ..._reply('bill')],
      ),
      BuddyChat(
        id: 'seed-open-3',
        title: 'Complaint about a fee',
        updated: yesterday,
        items: [const BuddyMine('Raise a complaint'), ..._reply('complaint')],
      ),
      BuddyChat(
        id: 'seed-open-4',
        title: 'Card PIN',
        updated: yesterday,
        items: [const BuddyMine('I forgot my card PIN'), ..._reply('other')],
      ),
    ];
    chats.addAll(seeds.take(count));
    if (current != null && !chats.contains(current)) _leave();
    _changed();
  }

  int get seededOpen => chats.where((c) => c.id.startsWith('seed-open')).length;

  /// Start over: a clean slate. Every chat goes (open ones, and past ones you
  /// made), along with a person still on the way; the switches keep their
  /// settings, so the seeded past chats stay if Has past chats is on.
  void startOver() {
    for (final t in _timers) {
      t.cancel();
    }
    _timers.clear();
    chats.removeWhere((c) => !c.id.startsWith('seed-past'));
    _leave();
    _changed();
  }
}
