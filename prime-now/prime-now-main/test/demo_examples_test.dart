import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/bills/paybills_status.dart';
import 'package:prime_now/features/contacts/benny_book.dart';
import 'package:prime_now/features/contacts/bennys_widget.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart' show TileSize;
import 'package:prime_now/features/dashboard/demo_examples.dart';
import 'package:prime_now/features/dashboard/widgets/home_tiles.dart' show HomeGrid;
import 'package:prime_now/features/feedback/feedback_data.dart';
import 'package:prime_now/features/feedback/feedback_widget.dart';
import 'package:prime_now/features/loan/loan_data.dart';
import 'package:prime_now/features/loan/loan_widget.dart';
import 'package:prime_now/features/onboarding/onboarding_data.dart';
import 'package:prime_now/features/onboarding/onboarding_flow.dart';
import 'package:prime_now/features/savings/savings_data.dart';
import 'package:prime_now/features/settings/settings_data.dart' show AppRelease;
import 'package:prime_now/features/topup/topup_history.dart';
import 'package:prime_now/features/topup/topup_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:prime_now/brand/brand_config.dart';

/// The audit of the Demo sheet's Examples: every switch that used to be in
/// Profile is here with every one of its choices, and every choice really
/// changes the app.

final _now = DateTime(2026, 10, 15, 15, 15);

Future<void> _settle(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

/// Home (personal, funded), as the real app shows it after the login.
Future<void> _home(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  final f = Onboarding(clock: () => _now)
    ..owner = PhoneOwner.fresh
    ..faceId = false
    ..stage = HomeStage.two
    ..screen = ObScreen.home;
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: OnboardingFlow(flow: f)));
  await _settle(t);
}

/// Every text on screen, in order: what Home looks like right now.
List<String> _texts(WidgetTester t) => [
  for (final w in t.widgetList<Text>(find.byType(Text))) w.data ?? w.textSpan?.toPlainText() ?? '',
];

/// The topics Home registered, by title.
Map<String, DemoTopic> _topics() => {for (final x in demoExamples!()) x.title: x};

void _reset() {
  // Home saves its layout (Test build moves the Feedback widget): start clean.
  SharedPreferences.setMockInitialValues({});
  personalPayBillsBook.setDemo(PayBillsDemo.normal);
  personalTopUpHistory.force(null);
  personalBennyBook.setDemo(BennysDemo.normal);
  feedbackBook.force(null);
  personalSavingsBook.hasDemo = true;
  personalLoanBook.load(LoanDemo.normal);
  AppRelease.override = null;
}

void main() {
  setUp(_reset);
  tearDown(_reset);

  testWidgets('every switch Profile had is an Example, with all of its choices and nothing lost', (t) async {
    await _home(t);
    final topics = _topics();
    // Profile had exactly these seven demo switches (Appearance and Skin went
    // to Settings → Preferences; Notifications was dropped on purpose).
    expect(topics.keys, [
      'Pay Bills widget',
      'Top Up widget',
      'My Bennys widget',
      'Feedback widget',
      'Savings',
      'Loan',
      'Test build',
    ]);
    List<String> names(String k) => [for (final o in topics[k]!.options) o.$1];
    // The same choices as before, in the same order, renamed where asked.
    expect(names('Pay Bills widget'), ['Normal', 'All paid', 'No billers']);
    expect(names('Top Up widget'), ['Auto', 'Pack ending', 'Usual top-up', 'Plain']);
    expect(names('My Bennys widget'), ['Normal', 'No Bennys', 'Pinned']);
    expect(names('Feedback widget'), ['Auto', 'Empty', 'Latest', 'After a payment']);
    expect(names('Savings'), ['Has savings', 'No savings']);
    expect(names('Loan'), ['Normal', 'Due soon', 'Overdue', 'Nothing owed', 'Not set up']);
    expect(names('Test build'), ['Alpha', 'Released']);
    // Every value each demo can take is reachable: nothing left behind.
    expect(topics['Pay Bills widget']!.options.length, PayBillsDemo.values.length);
    expect(topics['Top Up widget']!.options.length, TopUpCard.values.length + 1); // + Auto
    expect(topics['My Bennys widget']!.options.length, BennysDemo.values.length);
    expect(topics['Feedback widget']!.options.length, FeedbackCard.values.length + 1); // + Auto
    expect(topics['Loan']!.options.length, LoanDemo.values.length);
    // Every choice has its plain line.
    for (final x in topics.values) {
      expect(x.line, isNotEmpty, reason: x.title);
      for (final o in x.options) {
        expect(o.$2, isNotEmpty, reason: '${x.title}: ${o.$1}');
      }
    }
  });

  testWidgets('every choice of every topic sets its demo, reads back, and Home redraws without errors', (t) async {
    await _home(t);
    final topics = _topics();
    for (final x in topics.values) {
      for (var i = 0; i < x.options.length; i++) {
        x.pick(i);
        await _settle(t, 6);
        expect(x.picked(), i, reason: '${x.title}: ${x.options[i].$1}');
        expect(t.takeException(), isNull, reason: '${x.title}: ${x.options[i].$1}');
      }
      x.pick(0);
      await _settle(t, 4);
    }
    // And the books really hold what was picked.
    topics['Pay Bills widget']!.pick(2);
    expect(personalPayBillsBook.demo, PayBillsDemo.none);
    topics['Top Up widget']!.pick(1);
    expect(personalTopUpHistory.forced, TopUpCard.packEnding);
    topics['My Bennys widget']!.pick(1);
    expect(personalBennyBook.demo, BennysDemo.none);
    topics['Feedback widget']!.pick(3);
    expect(feedbackBook.forced, FeedbackCard.afterFlow);
    topics['Savings']!.pick(1);
    expect(personalSavingsBook.hasDemo, isFalse);
    topics['Loan']!.pick(2);
    expect(personalLoanBook.demo, LoanDemo.overdue);
    topics['Test build']!.pick(1);
    expect(AppRelease.isAlpha, isFalse);
    await _settle(t, 6);
    // Back to Alpha: the Feedback widget comes back to Home.
    topics['Test build']!.pick(0);
    await _settle(t, 6);
    expect(find.byType(FeedbackWidget), findsOneWidget);
  });

  testWidgets('the choices for widgets on Home change what Home shows', (t) async {
    await _home(t);
    final topics = _topics();
    // Each choice of a topic whose widget is on the default Home gives a
    // different Home (Auto may match one forced choice: it picks one).
    // (Top Up is small on Home, and the small widget only has a pack-ending
    // look: its choices are checked at medium below.)
    for (final k in ['Pay Bills widget', 'Feedback widget', 'Savings', 'Test build']) {
      final x = topics[k]!;
      final seen = <String>{};
      for (var i = 0; i < x.options.length; i++) {
        x.pick(i);
        await _settle(t, 8);
        seen.add(_texts(t).join('|'));
      }
      final auto = x.options.first.$1 == 'Auto' ? 1 : 0;
      expect(seen.length, greaterThanOrEqualTo(x.options.length - auto), reason: k);
      x.pick(0);
      await _settle(t, 6);
    }
    // Test build: Released takes the Feedback widget off the default Home.
    topics['Test build']!.pick(1);
    await _settle(t, 8);
    expect(find.text('Your feedback shapes ${Brand.app}.'), findsNothing);
    expect(find.textContaining('alpha'), findsNothing);
    topics['Test build']!.pick(0);
    await _settle(t, 8);
  });

  testWidgets('My Bennys, Loan and Top Up (medium) change their widgets', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const row = 390.0 - 2 * PNSpace.edge;
    Future<String> show(Widget w) async {
      await t.pumpWidget(
        MaterialApp(
          theme: PNTheme.dark(),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: HomeGrid.width(TileSize.m, row),
                height: HomeGrid.height(TileSize.m, row) - HomeGrid.labelHeight,
                child: w,
              ),
            ),
          ),
        ),
      );
      await _settle(t, 4);
      expect(t.takeException(), isNull);
      return _texts(t).join('|');
    }

    final bennys = <String>{};
    for (final d in BennysDemo.values) {
      personalBennyBook.setDemo(d);
      bennys.add(await show(BennysWidget(size: TileSize.m, book: personalBennyBook, open: ([_]) {})));
    }
    expect(bennys.length, BennysDemo.values.length);
    final loans = <String>{};
    for (final d in LoanDemo.values) {
      personalLoanBook.load(d);
      loans.add(await show(LoanWidget(size: TileSize.m, book: personalLoanBook, open: ([_]) {})));
    }
    expect(loans.length, LoanDemo.values.length);
    final topUps = <String>{};
    for (final c in TopUpCard.values) {
      personalTopUpHistory.force(c);
      topUps.add(await show(TopUpWidget(size: TileSize.m, history: personalTopUpHistory, open: ([_]) {})));
    }
    expect(topUps.length, TopUpCard.values.length);
  });

  testWidgets('in the Demo sheet: each topic shows its value; picking one sets it, says so and updates the row', (
    t,
  ) async {
    await _home(t);
    Future<void> hold() async {
      final g = await t.startGesture(t.getCenter(find.bySemanticsLabel('${Brand.app}').first));
      await t.pump(const Duration(milliseconds: 800));
      await g.up();
      await _settle(t);
    }

    Finder row(String k) => find.descendant(of: find.byType(DemoExamples), matching: find.text(k));
    final picks = {
      'Pay Bills widget': 'No billers',
      'Top Up widget': 'Usual top-up',
      'My Bennys widget': 'Pinned',
      'Feedback widget': 'Latest',
      'Savings': 'No savings',
      'Loan': 'Due soon',
      'Test build': 'Released',
    };
    await hold();
    for (final MapEntry(key: k, value: v) in picks.entries) {
      final r = row(k);
      await t.scrollUntilVisible(r, 100, scrollable: find.byType(Scrollable).last);
      await t.tap(r);
      await _settle(t);
      expect(find.text(_topics()[k]!.line), findsOneWidget, reason: k);
      await t.tap(find.text(v).last);
      await _settle(t, 6);
      expect(find.text('$k: $v'), findsOneWidget, reason: k);
      // The row now shows the new choice.
      final shown = find.descendant(
        of: find.ancestor(of: r, matching: find.byType(Row)).first,
        matching: find.text(v),
      );
      expect(shown, findsOneWidget, reason: k);
      await _settle(t, 30); // let the toast go
    }
    expect(personalPayBillsBook.demo, PayBillsDemo.none);
    expect(personalTopUpHistory.forced, TopUpCard.rhythm);
    expect(personalBennyBook.demo, BennysDemo.pinned);
    expect(feedbackBook.forced, FeedbackCard.latest);
    expect(personalSavingsBook.hasDemo, isFalse);
    expect(personalLoanBook.demo, LoanDemo.dueSoonShort);
    expect(AppRelease.isAlpha, isFalse);
  });
}
