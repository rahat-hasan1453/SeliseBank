import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/circle/circle_data.dart';
import 'package:prime_now/features/circle/circle_screen.dart';
import 'package:prime_now/features/circle/circle_sheets.dart';
import 'package:prime_now/features/circle/circle_ui.dart';
import 'package:prime_now/features/circle/new_request.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/widgets/home_widgets.dart';

/// The ported checks of the prototype's audit (Read/mockups/circle-audit.js):
/// the ledger, tags, Pay / Even Up, cancel, disconnect, connect, the solar
/// system, history, and the screens' words. One version: no "settled
/// another way".

CircleBook _book({bool empty = false}) => CircleBook(clock: () => DateTime(2026, 10, 19, 11, 7), empty: empty);


CirclePart _find(CircleBook b, String other, String why) => b.parts.firstWhere((r) => r.other == other && r.why == why);

/// What each side expects, worked out independently of the book.
(num, num) _expected(CircleBook b) {
  num inn = 0, out = 0;
  for (final r in b.parts) {
    final st = r.state;
    if (st == PartState.open) {
      if (r.by == me) inn += r.amount;
      if (r.to == me) out += r.amount;
    } else if (r.kind == CircleKind.borrow && st == PartState.lent) {
      if (r.to == me) inn += r.amount;
      if (r.by == me) out += r.amount;
    }
  }
  return (inn, out);
}

Future<void> _settle(WidgetTester t, [int n = 14]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _all(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));

/// Rows off screen are built once scrolled to: up first, then down.
Future<void> _scrollTo(WidgetTester t, Finder f) async {
  for (final dy in [300.0, -300.0]) {
    for (var i = 0; i < 30 && f.evaluate().isEmpty; i++) {
      final lists = find.byType(Scrollable);
      if (lists.evaluate().isEmpty) return;
      await t.drag(lists.first, Offset(0, dy), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 300));
    }
  }
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await _scrollTo(t, f);
  await t.ensureVisible(f.last);
  await t.pump();
  await t.tap(f.last);
  await _settle(t);
}

/// A screen with a button into Split NOW (so it can close back).
Future<void> _pump(WidgetTester t, CircleBook b, {bool hasAccount = true, String? action}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => openMyCircle(context, book: b, hasAccount: hasAccount, action: action),
              child: const Text('Home'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('Home'));
  await _settle(t);
}

/// Every piece of text on screen.
String _screen(WidgetTester t) => [
  for (final w in t.widgetList<Widget>(find.byWidgetPredicate((w) => w is Text || w is RichText)))
    if (w is Text) w.data ?? w.textSpan?.toPlainText() ?? '' else (w as RichText).text.toPlainText(),
].join('\n');

void main() {
  group('the ledger', () {
    test('totals are the expected money, worked out independently', () {
      final b = _book();
      final (inn, out) = _expected(b);
      expect(sumOf(b.comingIn), inn);
      expect(sumOf(b.goingOut), out);
      // Contributions and loans asked of you are in Going Out.
      expect(b.goingOut.any((r) => r.kind == CircleKind.contrib), isTrue);
      expect(b.goingOut.any((r) => r.isLoanAsk), isTrue);
      // The solar nets add up to Coming In − Going Out.
      expect(b.people.fold<num>(0, (a, p) => a + b.net(p.id)), inn - out);
    });

    test('tags come only from the allowed set; Pay Now waits on me, Unpaid on them', () {
      final b = _book();
      const allowed = {'Paid', 'Unpaid', 'Declined', 'Pay Now'};
      for (final r in b.parts.where((r) => r.state != PartState.cancelled)) {
        final tag = r.tag!;
        expect(allowed, contains(tag.label));
        if (tag == CircleTag.payNow) expect(r.needsMe, isTrue, reason: r.why);
        if (tag == CircleTag.unpaid) expect(r.needsMe, isFalse, reason: r.why);
      }
      expect(b.parts.where((r) => r.state == PartState.cancelled).every((r) => r.tag == null), isTrue);
    });

    test('direction words match the state, incl. repayments', () {
      final b = _book();
      expect(_find(b, 'abir', 'Bridge till salary').direction, 'Repayment To');
      expect(_find(b, 'shaila', 'Fuel').direction, 'Repayment From');
      expect(_find(b, 'tanvir', 'Weekend trip gas money').direction, 'You Requested From');
      expect(_find(b, 'abir', 'Concert tickets').direction, 'Requested By');
      expect(_find(b, 'abir', 'Bridge till salary').lineKind, 'Borrow Cash · Repayment');
      expect(_find(b, 'ayesha', 'Emergency medical fund').lineKind, 'Borrow Cash · Loan to give');
      expect(_find(b, 'nayana', 'Rent this month').lineKind, 'Borrow Cash · Loan to receive');
    });

    test('declined and cancelled leave both totals; cancelled shows nowhere', () {
      final b = _book();
      final sal = _find(b, 'salma', 'Community fund for this month');
      final before = sumOf(b.goingOut);
      b.decline(sal);
      expect(sal.state, PartState.declined);
      expect(sumOf(b.goingOut), before - 1000);
      expect(b.activity().expand((rs) => rs).any((r) => r.state == PartState.cancelled), isFalse);
    });

    test('Pending keeps every card with something open, and misses nothing open', () {
      final b = _book();
      final pending = b.activity(pending: true);
      for (final rs in pending) {
        expect(rs.any((r) => const {PartState.open, PartState.lent}.contains(r.state)), isTrue);
      }
      final flat = pending.expand((rs) => rs).toSet();
      bool open(CirclePart r) => r.needsMe || (r.mine && r.state == PartState.open);
      for (final r in b.parts.where((r) => r.state != PartState.cancelled && open(r))) {
        expect(flat, contains(r), reason: r.why);
      }
    });

    test('Team lunch group: Paid : ৳4,000; cancel touches only who hasn’t paid', () {
      final b = _book();
      final g = b.parts.firstWhere((r) => r.why == 'Team lunch').group;
      expect(CircleBook.groupPaid(b.groupParts(g)), 4000);
      b.cancel(b.groupParts(g));
      expect([for (final r in b.parts.where((r) => r.group == g)) r.state],
          [PartState.cancelled, PartState.paid, PartState.paid]);
    });
  });

  group('pay and even up', () {
    test('Abir: four payable items, the loan to give unticked; untick one more and the total drops', () {
      final b = _book();
      final items = b.payable('abir');
      expect(items.length, 4);
      final plan = b.payPlan('abir', items, PayVerb.pay);
      expect(b.payTotal(plan), 3100);
      plan.on.remove(items.firstWhere((r) => r.why == 'Bridge till salary').id);
      expect(b.payTotal(plan), 1600);
    });

    test('loans to give start unticked in Pay Your Side', () {
      final b = _book();
      final plan = b.payPlan('ayesha', b.payable('ayesha'), PayVerb.pay);
      expect(plan.items.any((r) => r.isLoanAsk), isTrue);
      expect(plan.on.every((id) => !b.part(id).isLoanAsk), isTrue);
      expect(b.payTotal(plan), 450);
    });

    test('Tanvir: Even Up · Pay ৳800 pays split bills off both ways, loans untouched', () {
      final b = _book();
      expect(b.evenNet('tanvir'), -800);
      expect(b.canEven('tanvir'), isTrue);
      expect(b.canEven('sabbir'), isFalse);
      final loans = [for (final r in b.parts.where((r) => r.isLoan)) r.state];
      final plan = b.evenUpPlan('tanvir');
      expect(b.payTotal(plan), 800);
      b.pay(plan);
      expect(b.evenIn('tanvir'), isEmpty);
      expect(b.evenOut('tanvir'), isEmpty);
      expect([for (final r in b.parts.where((r) => r.isLoan)) r.state], loans);
      // Evened parts read as Paid in history, never "another way".
      expect(b.history('tanvir').any((x) => x.how.contains('another way')), isFalse);
    });

    test('in the demo data, Tanvir is the one with Even Up', () {
      final b = _book();
      expect(_find(b, 'tanvir', 'Puja gift').state, PartState.declined);
      expect([for (final p in b.people) if (b.canEven(p.id)) p.id], ['tanvir']);
    });

    test('lending flips sides; paying a loan back clears it', () {
      final b = _book();
      final ay = _find(b, 'ayesha', 'Emergency medical fund');
      final inn = sumOf(b.comingIn), out = sumOf(b.goingOut);
      b.pay(b.payPlan('ayesha', [ay], PayVerb.lend));
      expect(ay.state, PartState.lent);
      expect(b.comingInFrom('ayesha'), contains(ay));
      expect(b.goingOutTo('ayesha'), isNot(contains(ay)));
      expect(sumOf(b.comingIn), inn + 2000);
      expect(sumOf(b.goingOut), out - 2000);
      final ab = _find(b, 'abir', 'Bridge till salary');
      b.pay(b.payPlan('abir', [ab], PayVerb.payBack));
      expect(ab.state, PartState.paid);
      expect(b.goingOutTo('abir'), isNot(contains(ab)));
    });
  });

  group('one version', () {
    test('no claims or settled states; tags from the four; totals still work', () {
      final b = _book();
      expect(PartState.values.map((v) => v.name), ['open', 'lent', 'paid', 'declined', 'cancelled']);
      expect(CircleTag.values.map((v) => v.label), ['Pay Now', 'Unpaid', 'Paid', 'Declined']);
      for (final r in b.parts.where((r) => r.state != PartState.cancelled)) {
        expect(const {'Paid', 'Unpaid', 'Declined', 'Pay Now'}, contains(r.tag!.label));
      }
      expect(sumOf(b.comingIn), greaterThan(0));
      expect(sumOf(b.goingOut), greaterThan(0));
    });

    test('the spend kind is Split Your Bills, its chip Split Bills', () {
      expect(CircleKind.spend.title, 'Split Your Bills');
      expect(CircleKind.spend.short, 'Split Bills');
      expect(CircleKind.borrow.line, isNot(contains('circle')));
    });
  });

  group('people', () {
    test('disconnect is blocked while anything is open; disconnecting keeps history', () {
      final b = _book();
      expect(b.canRemove('tanvir'), isFalse);
      final clear = b.people.firstWhere((p) => b.canRemove(p.id), orElse: () {
        // Settle everyone with Sumaiya so she can go.
        for (final r in b.parts.where((r) => r.other == 'sumaiya')) {
          if (r.state == PartState.open || r.state == PartState.lent) {
            r.state = PartState.paid;
          }
        }
        return b.person('sumaiya');
      });
      expect(b.canRemove(clear.id), isTrue);
      b.remove(clear.id);
      expect(b.people, isNot(contains(clear)));
      expect(b.parts.any((r) => r.other == clear.id), isTrue);
    });

    test('connect is mutual and never adds twice', () {
      final b = _book();
      final n = b.people.length;
      expect(b.connect().already, isFalse);
      expect(b.connect().already, isTrue);
      expect(b.people.length, n + 1);
      expect(b.people.where((p) => p.id == 'arnob').length, 1);
    });

    test('solar: up to six by largest net; +N takes the bottom-right slot', () {
      final b = _book();
      final (:shown, :more) = b.solar();
      expect(shown.length, 6);
      expect(more, b.people.length - 6);
      for (var i = 1; i < shown.length; i++) {
        expect(shown[i - 1].net.abs(), greaterThanOrEqualTo(shown[i].net.abs()));
      }
      final slot = CircleBook.slot(0, shown.length + 1);
      expect(slot.dx, greaterThan(0));
      expect(slot.dy, greaterThan(0));
      // Evenly balanced around you.
      var x = 0.0;
      for (var k = 0; k <= shown.length; k++) {
        x += CircleBook.slot(k, shown.length + 1).dx;
      }
      expect(x.abs(), lessThan(1e-9));
    });

    test('history: only money that moved; the card totals match the page', () {
      final b = _book();
      for (final p in b.people) {
        final h = b.history(p.id);
        for (final x in h.where((x) => x.ref != null)) {
          final r = b.part(x.ref!);
          expect(const {PartState.paid, PartState.lent}.contains(r.state), isTrue);
        }
      }
      // A loan shows twice: lent, then repaid.
      final h = b.history('nayana').where((x) => x.why == 'Wedding shopping').map((x) => x.how).toList();
      expect(h, ['Repaid', 'Lent']);
      expect(b.months.last.month, 10);
      expect(b.history('nayana').where((x) => x.month == 5).every((x) => x.ref != null), isTrue);
    });

    test('an equal split never loses a taka', () {
      expect(equalSplit(1001, 3), [334, 334, 333]);
      expect(equalSplit(3000, 2), [1500, 1500]);
    });

    test('a new request goes into Coming In right away (borrow too)', () {
      final b = _book();
      final inn = sumOf(b.comingIn), out = sumOf(b.goingOut);
      b.send(kind: CircleKind.spend, shares: [('nayana', 1500), ('shaila', 1500)], why: 'Team lunch');
      expect(sumOf(b.comingIn), inn + 3000);
      b.send(kind: CircleKind.borrow, shares: [('abir', 2000)], why: 'Medical');
      expect(sumOf(b.comingIn), inn + 5000);
      expect(sumOf(b.goingOut), out);
    });

    test('New to Split NOW starts with nobody and nothing', () {
      final b = _book(empty: true);
      expect(b.people, isEmpty);
      expect(b.parts, isEmpty);
    });
  });

  group('screens', () {
    testWidgets('every request opens with the right actions for its state', (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
      addTearDown(t.view.reset);
      final b = _book();
      late BuildContext page;
      await t.pumpWidget(
        MaterialApp(
          theme: PNTheme.dark(),
          home: Builder(
            builder: (context) {
              page = context;
              return const Scaffold();
            },
          ),
        ),
      );
      for (final r in b.parts.where((r) => r.state != PartState.cancelled).toList()) {
        final f = b.person(r.other).firstName;
        final why = '${r.kind.short} · ${r.why} · ${r.state.name}';
        unawaited(openPart(page, b, r));
        await _settle(t, 8);
        final text = _screen(t);
        if (r.to == me && r.state == PartState.open) {
          final verb = switch (r.kind) {
            CircleKind.borrow => 'Lend to $f',
            CircleKind.contrib => 'Give to $f',
            CircleKind.spend => 'Pay $f',
          };
          expect(text, contains(verb), reason: why);
          expect(_all('Decline'), findsOneWidget, reason: why);
        } else if (r.isLoan && r.mine && r.state == PartState.lent) {
          expect(text, contains('Pay $f back'), reason: why);
        } else if (r.mine && r.state == PartState.open) {
          expect(_all('Cancel Request'), findsOneWidget, reason: why);
        } else if (r.mine && r.state == PartState.declined) {
          expect(_all('Request Again'), findsOneWidget, reason: why);
        } else {
          for (final a in ['Cancel Request', 'Request Again', 'Decline']) {
            expect(_all(a), findsNothing, reason: '$why · $a');
          }
        }
        for (final gone in ['another way', 'Yes, I got it', 'Not yet', 'Awaiting', 'Confirm']) {
          expect(text, isNot(contains(gone)), reason: '$why · $gone');
        }
        expect(text.toLowerCase(), isNot(contains('owe')), reason: why);
        expect(text.toLowerCase(), isNot(contains('circle')), reason: why);
        Navigator.of(page).pop();
        await _settle(t, 6);
      }
    });

    testWidgets('the profile’s money card shows the same totals as its history page', (t) async {
      final b = _book();
      await _pump(t, b, action: '${CircleAction.person}nayana');
      final h = b.history('nayana');
      final tin = h.where((x) => x.incoming).fold<num>(0, (a, x) => a + x.amount);
      final tout = h.where((x) => !x.incoming).fold<num>(0, (a, x) => a + x.amount);
      final card = _startsWith('Money with Nayana, came in ${circleTaka(tin)}, went out ${circleTaka(tout)}');
      await _tap(t, card);
      expect(find.byType(HistoryPage), findsOneWidget);
      expect(find.text(circleTaka(tin)), findsOneWidget);
      expect(find.text(circleTaka(tout)), findsOneWidget);
      // This month: October only.
      await _tap(t, _all('This month'));
      expect(_screen(t), isNot(contains(' Sep\n')));
      await _settle(t, 30);
    });

    testWidgets('landing: tiles match the ledger, the word “owe” is nowhere, cards open their sheets', (t) async {
      final b = _book();
      await _pump(t, b);
      expect(find.byType(MyCirclePage), findsOneWidget);
      expect(_startsWith('Coming In, ${circleTaka(sumOf(b.comingIn))}'), findsOneWidget);
      expect(_startsWith('Going Out, ${circleTaka(sumOf(b.goingOut))}'), findsOneWidget);
      expect(_all('2 more people'), findsOneWidget);
      expect(_screen(t).toLowerCase(), isNot(contains('owe')));

      // Pending.
      await _tap(t, _all('Pending'));
      expect(find.text('Office cake'), findsNothing); // declined, nothing open
      await _tap(t, _all('All'));

      // Coming In page: same total; every person opens their profile.
      await _tap(t, _startsWith('Coming In'));
      expect(find.text('Expected Incoming'), findsOneWidget);
      expect(find.text(circleTaka(sumOf(b.comingIn))), findsOneWidget);
      expect(_screen(t).toLowerCase(), isNot(contains('owe')));
      await _tap(t, _all('Back'));

      // Going Out: Pay Now opens Abir's pay sheet with all three ticked.
      await _tap(t, _startsWith('Going Out'));
      await _tap(t, find.widgetWithText(PNButton, 'Pay Now').first);
      expect(find.text('Pay Abir'), findsOneWidget);
      expect(find.text('Slide to pay ৳3,100'), findsOneWidget);
      await _tap(t, _startsWith('Borrow Cash, Bridge till salary'));
      expect(find.text('Slide to pay ৳1,600'), findsOneWidget);
      await t.tapAt(const Offset(200, 80));
      await _settle(t);
      await _settle(t, 30);
    });

    testWidgets('profile: Even Up for Tanvir; Money with; Disconnect says Settle up first', (t) async {
      final b = _book();
      await _pump(t, b, action: '${CircleAction.person}tanvir');
      expect(find.byType(ProfilePage), findsOneWidget);
      expect(find.text('Tanvir Hassan'), findsOneWidget);
      expect(_startsWith('Money with Tanvir'), findsOneWidget);
      // Even Up shows on Tanvir's profile with the demo data as shipped.
      expect(_all('Even Up · Pay ৳800'), findsOneWidget);
      await _tap(t, _all('Even Up · Pay ৳800'));
      expect(find.text('Even up with Tanvir'), findsOneWidget);
      expect(find.text('Loans aren’t part of Even Up. Lend or repay them on their own.'), findsOneWidget);
      await t.tapAt(const Offset(200, 80));
      await _settle(t);
      await _tap(t, _all('More'));
      expect(find.textContaining('settled'), findsNothing);
      await t.tap(find.text('Disconnect from Tanvir'));
      await _settle(t);
      expect(find.text('Settle up first'), findsOneWidget);
      await _settle(t, 30);
    });

    testWidgets('a request asked of you opens Pay; Decline asks first', (t) async {
      final b = _book();
      await _pump(t, b);
      final card = _startsWith('Contribution · Requested By, Salma');
      await _tap(t, card);
      expect(find.text('Give to Salma'), findsOneWidget);
      expect(_screen(t), isNot(contains('another way')));
      await _tap(t, _all('Decline'));
      expect(find.text('Decline Salma’s request?'), findsOneWidget);
      expect(_find(b, 'salma', 'Community fund for this month').state, PartState.open);
      await _tap(t, _all('Decline'));
      expect(_find(b, 'salma', 'Community fund for this month').state, PartState.declined);
      await _settle(t, 30);
    });

    testWidgets('disconnecting someone with nothing open: the confirm, then the toast', (t) async {
      final b = _book();
      for (final r in b.parts.where((r) => r.other == 'sumaiya')) {
        if (r.state == PartState.open || r.state == PartState.lent) r.state = PartState.paid;
      }
      await _pump(t, b, action: '${CircleAction.person}sumaiya');
      await _tap(t, _all('More'));
      await t.tap(find.text('Disconnect from Sumaiya'));
      await _settle(t);
      expect(find.text('Disconnect from Sumaiya?'), findsOneWidget);
      expect(find.textContaining('won’t see each other in Split NOW any more'), findsOneWidget);
      await t.tap(find.text('Disconnect').last);
      await _settle(t);
      expect(find.text('Disconnected from Sumaiya'), findsOneWidget);
      expect(b.people.any((p) => p.id == 'sumaiya'), isFalse);
      await _settle(t, 30);
    });

    testWidgets('no user-visible “Circle” on the landing, Your People or the demo sheet', (t) async {
      final b = _book();
      await _pump(t, b);
      bool clean(String text) => !text.toLowerCase().contains('circle');
      final title = find.text('Split NOW', findRichText: true);
      expect(title, findsWidgets);
      expect(clean(_screen(t)), isTrue, reason: _screen(t));
      // The spend chip on the activity cards.
      final chip = find.textContaining('Split Bills · ', findRichText: true);
      await _scrollTo(t, chip);
      expect(chip, findsWidgets);
      // The demo sheet: press and hold the title; only "New to Split NOW".
      await t.longPress(title.first);
      await _settle(t);
      expect(find.text('New to Split NOW'), findsOneWidget);
      expect(find.text('Someone opening Split NOW for the first time'), findsOneWidget);
      expect(find.textContaining('version'), findsNothing);
      expect(find.text('Label every scenario'), findsNothing);
      expect(clean(_screen(t)), isTrue);
      await t.tap(find.byType(CupertinoSwitch));
      await _settle(t);
      expect(b.empty, isTrue);
      expect(find.text('Connect your first person'), findsOneWidget);
      expect(clean(_screen(t)), isTrue, reason: _screen(t));
      await _settle(t, 30);
    });

    testWidgets('Your People: title, search and the "+N people" label', (t) async {
      final b = _book();
      await _pump(t, b);
      await _tap(t, _all('2 more people'));
      expect(find.text('Your People', findRichText: true), findsOneWidget);
      expect(find.text('Search your people'), findsOneWidget);
      expect(_screen(t).toLowerCase(), isNot(contains('circle')));
      await _settle(t, 30);
    });

    testWidgets('New to Split NOW: the welcome, then the first person and the first-request card', (t) async {
      final b = _book(empty: true);
      await _pump(t, b);
      expect(find.text('Connect your first person'), findsOneWidget);
      expect(find.text('Show my QR so they can scan me'), findsNothing); // people use My QR
      b.connect();
      await _settle(t);
      expect(find.text('Make your first request'), findsOneWidget);
      expect(find.text('You’re connected with Arnob. What do you want to do?'), findsOneWidget);
      expect(find.text('Nothing yet'), findsNWidgets(2));
      await _tap(t, find.widgetWithText(PNButton, 'Ask for a Contribution'));
      expect(find.byType(NewRequestPage), findsOneWidget);
      expect(find.text('Who will pay?'), findsOneWidget);
      await _settle(t, 30);
    });

    testWidgets('Enter Manually: the keypad is there at once; it says who it types for; Continue once all are in',
        (t) async {
      final b = _book();
      await _pump(t, b, action: CircleAction.newRequest);
      Future<void> keys(String ds) async {
        for (final d in ds.split('')) {
          final label = d == 'D' ? 'Delete' : d;
          await t.tap(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label).last);
          await t.pump(const Duration(milliseconds: 30));
        }
        await _settle(t, 4);
      }

      bool on(String label) => _all(label).evaluate().isNotEmpty;
      bool canContinue() => t.widget<PNButton>(find.widgetWithText(PNButton, 'Continue')).onPressed != null;

      await _tap(t, find.text('Split Your Bills'));
      await _tap(t, _startsWith('Tanvir'));
      await _tap(t, _startsWith('Nayana'));
      await _tap(t, find.text('Continue with 2'));
      await _tap(t, find.text('Enter Manually'));
      // No system keyboard: the app's keypad, the first person already chosen.
      expect(find.byType(TextField), findsNothing);
      expect(on('Tanvir Hassan, no amount yet, typing'), isTrue);
      expect(find.text('Typing for Tanvir'), findsOneWidget);
      expect(find.text('Add amount'), findsNWidgets(2));
      // Only the person being typed for is ever named: no "Next: …".
      expect(find.textContaining('Next'), findsNothing);
      expect(find.textContaining('Still to enter'), findsNothing);
      expect(canContinue(), isFalse);
      await keys('1200');
      expect(on('Tanvir Hassan, ৳1,200, typing'), isTrue);
      expect(canContinue(), isFalse);
      // Tap the next person, type, and Continue turns on.
      await _tap(t, _startsWith('Nayana Rahman'));
      expect(find.text('Typing for Nayana'), findsOneWidget);
      await keys('300');
      expect(find.text('৳1,500'), findsWidgets);
      expect(canContinue(), isTrue);
      // Back to Tanvir to change his.
      await _tap(t, _startsWith('Tanvir Hassan'));
      await keys('D');
      expect(on('Tanvir Hassan, ৳120, typing'), isTrue);
      await _tap(t, find.widgetWithText(PNButton, 'Continue'));
      expect(find.text('What’s it for?'), findsOneWidget);
      await _settle(t, 30);
    });

    testWidgets('stage guard: without an account it closes back', (t) async {
      await _pump(t, _book(), hasAccount: false);
      expect(find.byType(MyCirclePage), findsNothing);
      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('the Home widget shows the module’s totals and opens Split NOW’s flows', (t) async {
      final b = circleBook..setEmpty(false);
      addTearDown(() => b.setEmpty(false));
      for (final size in [TileSize.s, TileSize.m, TileSize.l]) {
        final opened = <String?>[];
        await t.pumpWidget(
          MaterialApp(
            theme: PNTheme.dark(),
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: size == TileSize.s ? 163 : 342,
                  height: size == TileSize.l ? 320 : 163,
                  child: CircleWidget(size: size, book: b, hooks: WidgetHooks(open: (app, [a]) => opened.add(a))),
                ),
              ),
            ),
          ),
        );
        expect(t.takeException(), isNull, reason: '$size');
        expect(_screen(t).toLowerCase(), isNot(contains('circle')), reason: '$size');
        if (size != TileSize.m) {
          expect(find.text(circleTaka(sumOf(b.comingIn))), findsOneWidget);
          expect(find.text(circleTaka(sumOf(b.goingOut))), findsOneWidget);
        }
        if (size == TileSize.l) {
          await t.tap(find.text('New Request'));
          expect(opened.last, CircleAction.newRequest);
          await t.tap(find.text('Connect'));
          expect(opened.last, CircleAction.connect);
          expect(find.byType(CircleSolar), findsOneWidget);
        }
        if (size == TileSize.m) {
          final top = b.solar().shown.first.person;
          await t.tap(find.text(top.firstName));
          expect(opened.last, '${CircleAction.person}${top.id}');
        }
      }
    });
  });
}
