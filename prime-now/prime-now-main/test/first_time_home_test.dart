import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/upcoming/upcoming_data.dart';
import 'package:prime_now/features/card/card_state.dart';
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/data/home_data_state.dart';
import 'package:prime_now/features/dashboard/widgets/first_time_widgets.dart';
import 'package:prime_now/features/dashboard/widgets/home_tiles.dart' show homeNow, transferCandidates, transferPeople;
import 'package:prime_now/features/transfer/recent_recipients.dart';
import 'package:prime_now/features/transfer/transfer_data.dart' show Favorite;
import 'package:prime_now/brand/brand_config.dart';

class _MemoryStore implements HomeStore {
  String? saved;
  @override
  Future<String?> read() async => saved;
  @override
  Future<void> write(String json) async => saved = json;
}

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
}

Future<void> _pumpHome(WidgetTester t, HomeStage stage, {CardController? card}) async {
  _phone(t);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: DashboardScreen(stage: stage, card: card, homeStore: _MemoryStore()),
    ),
  );
  await _settle(t);
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Goldens: wait for asset images and SVGs to decode so renders are stable.
Future<void> _loadImages(WidgetTester t) async {
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  await _settle(t);
}

Finder _control(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label).first;

Future<void> _reveal(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  final y = t.getCenter(f).dy;
  await t.drag(find.byType(SingleChildScrollView).first, Offset(0, 422 - y));
  await _settle(t);
}

void main() {
  // The goldens' day: Upcoming's due dates and the card order follow it.
  setUp(() => homeNow = () => DateTime(2026, 10, 14));
  tearDown(() => homeNow = DateTime.now);

  // A new customer's book: nothing scheduled until they schedule something.
  setUp(() => upcomingBook = UpcomingBook(now: () => DateTime(2026, 10, 14, 9))..showSeed = false);
  tearDown(() => upcomingBook = UpcomingBook());

  group('HomeDataState', () {
    test('Day 1: every widget empty, card not ordered, 0 of 3 done', () {
      final d = HomeDataState.day1(CardController());
      expect(d.flow, FlowDataState.empty);
      expect(d.hasRecipients, isFalse);
      expect(d.hasBills, isFalse);
      expect(d.loanEligible, isFalse);
      expect(d.hasCard, isFalse);
      expect([for (final t in d.tasks) t.id], ['addmoney', 'faceid', 'bill']);
      expect(d.checklistDone, 0);
      expect(d.wantsChecklist, isTrue);
    });

    test('after the first Add Money: the deposit shows, spending doesn’t yet', () {
      final d = HomeDataState(card: CardController())..apply(HomeStage.funded);
      expect(d.flow, FlowDataState.firstDeposit);
      expect(d.firstDeposit, 5000);
      expect(d.checklistDone, 1);
    });

    test('returning: everything filled, no checklist', () {
      final d = HomeDataState(card: CardController())..apply(HomeStage.returning);
      expect(d.flow, FlowDataState.normal);
      expect(d.loanEligible, isTrue);
      expect(d.hasCard, isTrue);
      expect(d.checklistComplete, isTrue);
      expect(d.wantsChecklist, isFalse);
    });

    test('rows tick as things happen: money, Face ID, a scheduled bill (the card is not a task)', () {
      final d = HomeDataState.day1(CardController());
      d.markFunded(2500);
      expect(d.firstDeposit, 2500);
      d.orderCard(DateTime(2026, 10, 14));
      expect(d.card.status, CardStatus.inactive);
      expect(d.card.arrives, '21 Oct');
      expect(d.checklistDone, 1);
      d.turnOnFaceId();
      expect(d.checklistDone, 2);
      expect(d.tasks.length, 3); // turned on here: the row stays, ticked
      upcomingBook.add(
        ScheduledPayment(
          id: 'desco',
          kind: PayKind.bill,
          name: 'DESCO Prepaid',
          sub: 'Meter 31231222',
          amount: 1200,
          start: DateTime(2026, 11, 5),
          hour: 10,
          minute: 0,
        ),
      );
      expect(d.checklistComplete, isTrue);
    });

    test('Face ID on from sign-up: no Face ID row, "n of 2"', () {
      final d = HomeDataState.day1(CardController())
        ..faceIdOn = true
        ..faceIdTask = false;
      expect([for (final t in d.tasks) t.id], ['addmoney', 'bill']);
      d.markFunded(100);
      expect((d.checklistDone, d.tasks.length), (1, 2));
    });

    test('Get started shows from stage 1 (account open), not before', () {
      final d = HomeDataState.day1(CardController());
      for (final (s, wants) in [
        (OnboardingStage.openAccount, false),
        (OnboardingStage.resume, false),
        (OnboardingStage.orderCard, true),
        (OnboardingStage.none, true),
      ]) {
        d.setOnboarding(s);
        expect(d.wantsChecklist, wants, reason: '$s');
      }
    });

    test('once everything’s done and celebrated, the checklist leaves; hiding it does too', () {
      final d = HomeDataState.day1(CardController());
      d.setChecklistHidden(true);
      expect(d.wantsChecklist, isFalse);
      d.setChecklistHidden(false);
      d
        ..markFunded(5000)
        ..orderCard(DateTime(2026, 10, 14))
        ..turnOnFaceId()
        ..hasBills = true;
      expect(d.wantsChecklist, isTrue); // "You're all set" shows this visit
      d.markCelebrated();
      expect(d.wantsChecklist, isTrue); // and stays for the rest of it
      // Next visit (a new Home): celebrated before, so it's gone.
      final next = HomeDataState.day1(CardController())
        ..markFunded(5000)
        ..turnOnFaceId()
        ..hasBills = true
        ..celebrated = true;
      expect(next.wantsChecklist, isFalse);
    });
  });

  group('HomeController checklist', () {
    test('shown first, hidden with a toast, and saved', () async {
      final store = _MemoryStore();
      final h = HomeController(store: store)..showChecklist();
      expect(h.layout.first, isA<ChecklistItem>());
      h.showChecklist();
      expect(h.layout.whereType<ChecklistItem>().length, 1);
      final b = HomeController(store: store);
      await b.load();
      expect(b.hasChecklist, isTrue);
      expect(h.hideChecklist(), HomeController.checklistHidden);
      expect(h.hasChecklist, isFalse);
      expect(h.remove(ChecklistItem.key), '');
    });
  });

  testWidgets('Getting started says “You’re all set” when everything is done', (t) async {
    final d = HomeDataState(card: CardController())..apply(HomeStage.returning);
    _phone(t);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: Center(
          child: SizedBox(width: 366, height: 184, child: GettingStartedWidget(data: d)),
        ),
      ),
    );
    expect(find.text('You’re all set'), findsOneWidget);
    expect(d.celebrated, isTrue);
  });

  testWidgets('Day 1: no greeting; the card slot, Get started and every widget’s empty state', (t) async {
    await _pumpHome(t, HomeStage.day1, card: CardController(status: CardStatus.none));
    expect(find.textContaining('Welcome'), findsNothing);
    expect(find.text('Get your free debit card'), findsOneWidget);
    expect(find.text('Get started · 0 of 3'), findsOneWidget);
    expect(find.text('People you send money to will show up here.'), findsOneWidget);
    await _reveal(t, find.text('Your money in and out will show here.'));
    expect(_control('Add money'), findsOneWidget);
    expect(find.text('Nothing due'), findsOneWidget);
    expect(find.text('Transfers and bills that pay themselves'), findsOneWidget);
    // Loan is an icon; NOW Advance (in App NOW, as released) says when it unlocks.
    final appNow = find.byWidgetPredicate((w) => w is PNAppIcon && w.app == PNApp.appnow);
    await _reveal(t, appNow);
    expect(find.byWidgetPredicate((w) => w is PNAppIcon && w.app == PNApp.loan), findsOneWidget);
    await t.tap(appNow);
    await _settle(t);
    await t.tap(find.byWidgetPredicate((w) => w is PNAppIcon && w.app == PNApp.nowadvance));
    await _settle(t);
    expect(find.text('Instant loans'), findsOneWidget);
  });

  testWidgets('every Small widget fills its cell, empty or not', (t) async {
    await _pumpHome(t, HomeStage.day1);
    await _reveal(t, find.text('Nothing due'));
    double width(String text) =>
        t.getSize(find.ancestor(of: find.text(text), matching: find.byType(PNCard)).first).width;
    final upcoming = width('Nothing due');
    expect(upcoming, width('Your money in and out will show here.'));
  });

  testWidgets('the card slot orders the card: none → on the way; Get started doesn’t change', (t) async {
    final card = CardController(status: CardStatus.none);
    await _pumpHome(t, HomeStage.day1, card: card);
    await t.tap(find.text('Get your free debit card'));
    await _settle(t);
    expect(find.text('Get your free debit card?'), findsOneWidget);
    await t.tap(find.text('Order card'));
    await _settle(t);
    expect(card.status, CardStatus.inactive);
    expect(find.text('Inactive'), findsWidgets);
    expect(find.text('Get started · 0 of 3'), findsOneWidget);
    await t.pump(const Duration(seconds: 4)); // the toast leaves
  });

  test('Day 1: Home\'s Transfer people are only those paid since, pins first', () {
    final d = HomeDataState.day1(CardController());
    expect(transferCandidates(d), isEmpty);
    const karim = Favorite(
      name: 'Karim Uddin',
      account: '1234567890',
      bank: '$kBrandBank',
      color: Color(0xFFB9A7FF),
      lastAmount: 500,
    );
    const joy = Favorite(
      name: 'Joy Das',
      account: '9876543210',
      bank: '$kBrandBank',
      color: Color(0xFFB9A7FF),
      lastAmount: 650,
    );
    d
      ..addPaid(karim)
      ..addPaid(joy)
      ..addPaid(karim); // paid again: back on top, once
    expect([for (final r in transferCandidates(d)) r.name], ['Karim Uddin', 'Joy Das']);
    final pinned = const HomeSettings(pinned: ['9876543210']);
    expect([for (final r in transferPeople(pinned, data: d)) r.name], ['Joy Das', 'Karim Uddin']);
    // A returning customer: everyone paid before, as today.
    expect(transferCandidates(null), mockRecentRecipients);
  });

  testWidgets('Day 1: Transfer opens with nobody yet (the two plain lines)', (t) async {
    await _pumpHome(t, HomeStage.day1);
    // The Transfer widget's New transfer (Day 1 has nobody to tap).
    await _reveal(t, _control('New transfer'));
    await t.tap(_control('New transfer'));
    await _settle(t);
    expect(find.text('Whom are you sending to?'), findsOneWidget);
    expect(find.text('Star Bennys you pay often to keep them here.'), findsOneWidget);
    expect(find.text('People you pay will show up here.'), findsOneWidget);
  });

  testWidgets('a checklist row is the whole button: Face ID turns on and ticks', (t) async {
    await _pumpHome(t, HomeStage.day1);
    // Tap the row's left edge, away from the text.
    final row = find.ancestor(of: find.text('Turn on Face ID'), matching: find.byType(TaskRow));
    await t.tapAt(t.getTopLeft(row) + const Offset(6, 10));
    await _settle(t);
    expect(find.text('Turn on Face ID?'), findsOneWidget);
    await t.tap(find.text('Turn on'));
    await _settle(t);
    expect(find.text('Get started · 1 of 3'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
  });

  testWidgets('Getting started: big rows, done tasks folded away, the next one highlighted', (t) async {
    await _pumpHome(t, HomeStage.funded);
    expect(find.text('Get started · 1 of 3'), findsOneWidget);
    // Three segments; done ones are a single "✓ 1 done" line, not rows.
    for (var i = 0; i < 3; i++) {
      expect(find.byKey(ValueKey('segment-$i')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('segment-3')), findsNothing);
    expect(find.text('1 done'), findsOneWidget);
    expect(find.text('Add money'), findsNothing);
    final rows = t.widgetList<TaskRow>(find.byType(TaskRow)).toList();
    expect(rows.map((r) => r.task.id), ['faceid', 'bill']);
    expect([for (final r in rows) r.next], [true, false]);
    for (final e in find.byType(TaskRow).evaluate()) {
      expect(e.size!.height, greaterThanOrEqualTo(GettingStartedWidget.rowMinHeight));
    }
    // Full hints, not cut off.
    expect(find.text('Log in and approve payments faster'), findsOneWidget);
    // "1 done" opens to show it.
    await t.tap(find.text('1 done'));
    await _settle(t);
    expect(find.text('Add money'), findsOneWidget);
  });

  testWidgets('Hide removes Getting started; Customize brings it back', (t) async {
    await _pumpHome(t, HomeStage.day1);
    await t.tap(_control('Hide Get started'));
    await _settle(t);
    expect(find.text('Checklist hidden · bring it back from Customize'), findsOneWidget);
    expect(find.textContaining('Get started ·'), findsNothing);

    // Empty Home space → Customize → Show.
    await t.longPressAt(const Offset(6, 420));
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Customize'));
    await _settle(t);
    await t.tap(find.text('Get started checklist'));
    await _settle(t);
    expect(find.text('Get started · 0 of 3'), findsOneWidget);
  });

  testWidgets('after the first Add Money: Money Flow names the deposit, no Add money pill', (t) async {
    await _pumpHome(t, HomeStage.funded);
    expect(find.text('Get started · 1 of 3'), findsOneWidget);
    await _reveal(t, find.textContaining('Your first ৳5,000 is in.'));
    expect(find.text('Your money in and out will show here.'), findsNothing);
  });

  testWidgets('returning: no greeting or checklist, the filled widgets', (t) async {
    await _pumpHome(t, HomeStage.returning);
    expect(find.textContaining('Welcome,'), findsNothing);
    expect(find.textContaining('Get started ·'), findsNothing);
    expect(find.text('People you send money to will show up here.'), findsNothing);
    await _reveal(t, find.textContaining('Net · '));
    expect(find.text('Instant loans'), findsNothing);
  });

  testWidgets('golden: card on the way, Get started 1 of 3', (t) async {
    await _pumpHome(t, HomeStage.funded, card: CardController(status: CardStatus.none));
    await t.tap(find.text('Get your free debit card'));
    await _settle(t);
    await t.tap(find.text('Order card'));
    await t.pump(const Duration(seconds: 4));
    await _settle(t);
    expect(find.text('Get started · 1 of 3'), findsOneWidget);
    await _loadImages(t);
    await expectLater(find.byType(DashboardScreen), matchesGoldenFile('goldens/home_get_started_1of3.png'));
  });

  for (final stage in HomeStage.values) {
    testWidgets('golden: ${stage.label}', (t) async {
      await _pumpHome(t, stage);
      await _loadImages(t);
      await expectLater(find.byType(DashboardScreen), matchesGoldenFile('goldens/home_${stage.name}.png'));
    });
  }
}
