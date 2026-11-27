import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/buddy/buddy_data.dart';
import 'package:prime_now/features/buddy/buddy_screen.dart';
import 'package:prime_now/brand/brand_config.dart';

/// NOW Buddy: the welcome, a chat, sending you to existing flows, a person,
/// open and past chats.

final _now = DateTime(2026, 10, 21, 15);
late BuddyController _b;
final _opened = <BuddyCard>[];

/// What the fake flows say when they're finished (null: left part-way).
BuddyReturn? Function(BuddyCard) _result = (_) => null;

Future<void> _pump(WidgetTester t, {int open = 0, bool past = false, bool online = true}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  _opened.clear();
  _b = BuddyController(firstName: 'Mariah', now: () => _now)
    ..seedOpen(open)
    ..setHasPast(past)
    ..setOnline(online);
  addTearDown(_b.dispose);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Builder(
        builder: (context) => Center(
          child: TextButton(
            onPressed: () => openNowBuddy(
              context,
              controller: _b,
              openFlow: (_, card) async {
                _opened.add(card);
                return _result(card);
              },
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await _settle(t);
}

Future<void> _settle(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _all(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f.last);
  await t.pump();
  await t.tap(f.last);
  await _settle(t);
}

Future<void> _say(WidgetTester t, String text) async {
  await t.enterText(find.byKey(const ValueKey('buddy-field')), text);
  await t.pump();
  await _tap(t, _all('Send'));
}

void main() {
  setUp(() => _result = (_) => null);

  testWidgets('welcome: greeting, Talk to a person, chips; no open chats, no group', (t) async {
    await _pump(t);
    expect(find.textContaining('Hi Mariah,', findRichText: true), findsOneWidget);
    expect(find.textContaining('how can I help?', findRichText: true), findsOneWidget);
    expect(_startsWith('Talk to a person, Our team usually replies in a few minutes'), findsOneWidget);
    expect(find.text('OPEN CHATS'), findsNothing);
    expect(find.text('How do I add a payee?'), findsOneWidget);
    expect(find.text('Ask Assistant'), findsOneWidget);
  });

  testWidgets('two open chats: both rows, no See all; a person’s reply first, with its dot', (t) async {
    await _pump(t, open: 2);
    expect(find.text('OPEN CHATS'), findsOneWidget);
    expect(find.textContaining('See all'), findsNothing);
    final refund = t.getTopLeft(_startsWith('Refund for a transfer'));
    final bill = t.getTopLeft(_startsWith('Bill payment'));
    expect(refund.dy, lessThan(bill.dy));
    expect(_all('Refund for a transfer, Nusrat replied · 10 minutes ago, new reply'), findsOneWidget);
    expect(_all('Bill payment, Not finished · 1 hours ago'), findsOneWidget);
  });

  testWidgets('four open chats: two rows and See all 4 ›, which lists all four', (t) async {
    await _pump(t, open: 4);
    expect(find.text('See all 4 ›'), findsOneWidget);
    expect(_startsWith('Complaint about a fee'), findsNothing);
    await _tap(t, _all('See all 4 open chats'));
    expect(find.text('Still going. Pick up where you left off.'), findsOneWidget);
    // The sheet lists all four (the first two also sit on the welcome behind it).
    for (final title in ['Complaint about a fee', 'Card PIN']) {
      expect(_startsWith(title), findsOneWidget);
    }
    for (final title in ['Refund for a transfer', 'Bill payment']) {
      expect(_startsWith(title), findsNWidgets(2));
    }
  });

  testWidgets('a balance question shows no number, and the way to My Account', (t) async {
    await _pump(t);
    await _say(t, 'What’s my balance?');
    expect(find.textContaining('For your safety I don’t show balances'), findsOneWidget);
    expect(find.textContaining('৳'), findsNothing);
    expect(_all('See your balance, My Account'), findsOneWidget);
  });

  testWidgets('a card opens the existing flow; finishing it adds the note; the chat is then past', (t) async {
    _result = (card) => card == BuddyCard.complaint
        ? const BuddyReturn(
            note: 'Complaint CM000000194900 submitted',
            followUp: 'Done. You’ll find it in Feedback & Support.',
          )
        : null;
    await _pump(t);
    await _tap(t, find.text('Raise a complaint'));
    await _tap(t, _all('A transfer'));
    await _tap(t, _all('Raise a complaint, Feedback & Support · about a transfer'));
    expect(_opened, [BuddyCard.complaint]);
    expect(find.text('Complaint CM000000194900 submitted'), findsOneWidget);
    expect(find.textContaining('Done. You’ll find it in Feedback & Support'), findsWidgets);
    expect(_b.current!.finished, isTrue);
    expect(_b.past.single.title, 'Raise a complaint');
  });

  testWidgets('left part-way: no note; ✕ mid-chat keeps it in Open chats', (t) async {
    await _pump(t);
    await _say(t, 'How do I add a payee?');
    await _tap(t, _all('Add someone to My Bennys, My Bennys'));
    expect(_opened, [BuddyCard.bennys]);
    expect(find.textContaining('added to My Bennys'), findsNothing);
    await _tap(t, _all('Close'));
    expect(_b.current, isNull);
    expect(_b.open.single.title, 'How do I add a payee?');
    expect(_b.statusOf(_b.open.single), startsWith('Not finished'));
  });

  testWidgets('a person: waiting, joined, two replies, closed; Reopen; one person chat at a time', (t) async {
    await _pump(t);
    await _tap(t, _startsWith('Talk to a person'));
    expect(find.text('They’ll never ask for your mPIN or a code'), findsOneWidget);
    await _tap(t, _all('Connect me'));
    expect(find.text('Connecting you to a person'), findsOneWidget);
    await _settle(t, 30);
    expect(find.text('Nusrat from ${Brand.bank} joined the chat'), findsOneWidget);
    expect(find.textContaining('Hi Mariah, I’m Nusrat'), findsOneWidget);
    expect(find.text('Message Nusrat'), findsOneWidget);

    // Leave and come back by Talk to a person: the same chat, no sheet.
    await _tap(t, _all('Close'));
    await _tap(t, find.text('open'));
    // The chat waits in Open chats, with the person.
    expect(_startsWith('Talk to a person, With Nusrat'), findsOneWidget);
    await _tap(t, _startsWith('Talk to a person, Our team'));
    expect(find.text('Connect me'), findsNothing);
    expect(find.text('Nusrat from ${Brand.bank} joined the chat'), findsOneWidget);

    await _say(t, 'I was charged twice');
    await _settle(t, 16);
    await _say(t, 'For a transfer yesterday');
    await _settle(t, 50);
    expect(find.text('Nusrat closed this chat.'), findsOneWidget);
    expect(find.byKey(const ValueKey('buddy-field')), findsNothing);
    await _tap(t, _all('Reopen'));
    expect(find.text('You asked to reopen. Nusrat will be back shortly.'), findsOneWidget);
    expect(find.byKey(const ValueKey('buddy-field')), findsOneWidget);
  });

  testWidgets('after hours: call ${Brand.hotline}, or a message for the morning', (t) async {
    await _pump(t, online: false);
    expect(_startsWith('Talk to a person, Back at 9 AM · or call ${Brand.hotline}'), findsOneWidget);
    await _tap(t, _startsWith('Talk to a person'));
    expect(find.text('Our chat team is back at 9 AM. For something urgent, call us any time.'), findsOneWidget);
    expect(_all('Call ${Brand.hotline}'), findsOneWidget);
    await _tap(t, _all('Leave a message for the morning'));
    expect(find.text('We’ll reply here after 9 AM. We’ll let you know.'), findsOneWidget);
  });

  testWidgets('past chats: the clock lists them; one opens read-only', (t) async {
    await _pump(t, past: true);
    await _tap(t, _all('Past chats'));
    expect(_startsWith('Card block, Done'), findsOneWidget);
    expect(_startsWith('Refund for a transfer, Closed by Nusrat'), findsOneWidget);
    await _tap(t, _startsWith('Adding a payee'));
    expect(find.text('This chat is finished.'), findsOneWidget);
    expect(find.byKey(const ValueKey('buddy-field')), findsNothing);
    await _tap(t, _all('Start a new chat'));
    expect(find.textContaining('how can I help?', findRichText: true), findsOneWidget);
  });

  testWidgets('no past chats: the sheet says so', (t) async {
    await _pump(t);
    await _tap(t, _all('Past chats'));
    expect(find.text('Nothing here yet. Chats you finish show up here.'), findsOneWidget);
  });

  testWidgets('demo: hold the title for the switches and the open chats', (t) async {
    await _pump(t);
    await t.longPress(find.textContaining('NOW', findRichText: true).first);
    await _settle(t);
    expect(find.text('Demo only'), findsOneWidget);
    expect(find.text('Has past chats'), findsOneWidget);
    expect(find.text('Chat team is online'), findsOneWidget);
    await _tap(t, _all('Four'));
    expect(_b.open.length, 4);
  });

  testWidgets('demo: Start over with None clears every open chat, your own included', (t) async {
    await _pump(t, open: 2, past: true);
    // A chat of your own on top of the two examples (one with a person).
    await _say(t, 'How do I add a payee?');
    await _tap(t, _all('Close'));
    await _tap(t, find.text('open'));
    expect(_b.open.length, 3);
    await t.longPress(find.textContaining('NOW', findRichText: true).first);
    await _settle(t);
    await _tap(t, _all('None'));
    await _tap(t, _all('Start over'));
    expect(_b.open, isEmpty);
    expect(_b.current, isNull);
    expect(find.text('OPEN CHATS'), findsNothing);
    expect(find.textContaining('how can I help?', findRichText: true), findsOneWidget);
    // Has past chats is still on; nothing comes back later.
    expect(_b.past.length, 3);
    await _settle(t, 40);
    expect(_b.open, isEmpty);
  });
}
