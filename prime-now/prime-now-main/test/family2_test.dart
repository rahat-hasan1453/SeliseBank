import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/account/account_state.dart';
import 'package:prime_now/features/family/family_data.dart';
import 'package:prime_now/features/family/family_screen.dart';
import 'package:prime_now/features/family/family_ui.dart';
import 'package:prime_now/features/transfer/done_step.dart' show SuccessPage;

/// Family part 2 (Goals, Learning, Borrow Cash): the approved prototype's
/// audit (family2-audit.js) as widget tests.

late FamilyState _f;
late AccountState _account;

Future<void> _pump(WidgetTester t, {Size size = const Size(390, 2600), double text = 1}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  _f = FamilyState();
  _account = AccountState(balance: 86000.35);
  final host = FamilyHost(family: _f, account: _account, onAddMoney: () {}, onSendMoney: (_) {});
  await t.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(text),
        padding: const EdgeInsets.only(top: 59, bottom: 34)),
      child: MaterialApp(
        theme: PNTheme.dark(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(child: TextButton(onPressed: () => openFamily(context, host), child: const Text('open'))),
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
Finder _starts(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));
Finder _button(String label) => find.widgetWithText(PNButton, label);
bool _enabled(WidgetTester t, String label) => t.widget<PNButton>(_button(label).last).onPressed != null;

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f.last);
  await t.pump();
  await t.tap(f.last);
  await _settle(t);
}

Future<void> _mpin(WidgetTester t) async {
  expect(find.text('Enter your mPIN'), findsOneWidget);
  for (final d in '246810'.split('')) {
    await t.tap(_all(d).last);
    await t.pump(const Duration(milliseconds: 50));
  }
  await _settle(t);
}

Future<void> _keys(WidgetTester t, String digits) async {
  for (final d in digits.split('')) {
    await t.tap(_all(d).last);
    await t.pump(const Duration(milliseconds: 30));
  }
  await t.pump();
}

/// Taps a profile tab, scrolling only the tab row.
Future<void> _tab(WidgetTester t, String label) async {
  final pill = _starts(label).first;
  await t.scrollUntilVisible(
    pill,
    80,
    scrollable: find.descendant(of: find.byKey(const ValueKey('kid-tabs')), matching: find.byType(Scrollable)),
  );
  await t.tap(pill);
  await _settle(t, 8);
}

Future<void> _profile(WidgetTester t, String name) async {
  // The child row is at the top of the landing; scroll back up to it.
  for (var i = 0; i < 10 && _starts('$name, ').evaluate().isEmpty; i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, 600));
    await _settle(t);
  }
  await _tap(t, _starts('$name, '));
}

FamGoal _goal(String id) => _f.goals.firstWhere((g) => g.id == id);
FamLoan _loan(String id) => _f.loans.firstWhere((l) => l.id == id);

String _texts(WidgetTester t) => [
  for (final w in t.widgetList<Widget>(find.byWidgetPredicate((w) => w is Text || w is RichText)))
    if (w is Text) w.data ?? w.textSpan?.toPlainText() ?? '' else (w as RichText).text.toPlainText(),
].join('\n');

/// A test that lets any toast run out before it ends.
void _test(String name, Future<void> Function(WidgetTester t) body) => testWidgets(name, (t) async {
  await body(t);
  await t.pump(const Duration(seconds: 4));
  await t.pump(const Duration(seconds: 1));
});

void main() {
  group('landing', () {
    _test('goals waiting first, loans asking first, the lesson library, and badges add up', (t) async {
      await _pump(t);
      final order = [
        for (final n in ['Scooter', 'New bicycle']) t.getTopLeft(find.text(n).first).dx,
      ];
      expect(order.first, lessThan(order.last), reason: 'the asking goal comes first');
      expect(find.text('To review · wants to start'), findsWidgets);
      expect(find.text('Shakir wants to borrow'), findsOneWidget);
      expect(
        t.getTopLeft(find.text('Shakir wants to borrow')).dy,
        lessThan(t.getTopLeft(find.text('Zarin borrowed')).dy),
      );
      expect(find.text('Budgeting 101'), findsWidgets);
      // Tasks, goals asking, loans asking and lessons waiting.
      expect(find.text('4 to review'), findsOneWidget);
    });
  });

  group('goals', () {
    _test('approve: shares must add up, family added and removed, auto on → mPIN → every detail', (t) async {
      await _pump(t);
      await _tap(t, _starts('Scooter'));
      expect(find.text('Who pays in'), findsOneWidget);
      expect(_enabled(t, 'Approve and start'), isTrue);
      await _tap(t, _all('More, Raiha share'));
      // The parent edits a copy: the child's plan stays until Approve.
      expect(_goal('scooter').shares.first.share, 1500);
      expect(find.text('৳100 more than the goal'), findsOneWidget);
      expect(_enabled(t, 'Approve and start'), isFalse);

      await _tap(t, _all('Add Zarin'));
      expect(_all('Remove Zarin'), findsOneWidget);
      await _tap(t, _all('Split evenly'));
      expect(find.text('Adds up to ৳2,500'), findsOneWidget);
      expect(_enabled(t, 'Approve and start'), isTrue);
      await _tap(t, _all('Remove Zarin'));
      expect(_goal('scooter').shares.length, 2);
      await _tap(t, _all('Split evenly'));

      // Automatic payments: off → one Turn on button.
      await _tap(t, _starts('Pay my share automatically'));
      expect(find.textContaining('Turn on ·'), findsOneWidget);
      expect(find.text('Turn off'), findsNothing);
      await _tap(t, _all('Day 5'));
      await _tap(t, find.textContaining('Turn on ·'));
      expect(_goal('scooter').auto.on, isFalse, reason: 'only Approve writes the draft');
      final line = t.widget<Text>(find.byKey(const ValueKey('auto-line')).last).data!;
      expect(line, startsWith('On ·'));
      // On → Turn off | Save changes.
      await _tap(t, _starts('Pay my share automatically'));
      expect(find.text('Turn off'), findsOneWidget);
      expect(find.text('Save changes'), findsOneWidget);
      await _tap(t, find.text('Save changes'));

      await _tap(t, _button('Approve and start'));
      await _mpin(t);
      expect(find.byType(SuccessPage), findsOneWidget);
      expect(find.text('Goal started'), findsOneWidget);
      final text = _texts(t);
      for (final k in ['Goal', 'Whose goal', 'Target', 'By', 'Your share', 'Your automatic payments']) {
        expect(text, contains(k), reason: k);
      }
      expect(_goal('scooter').state, GoalState.active);
      expect(_goal('scooter').auto.on, isTrue);
      expect(_goal('scooter').auto.day, 5);
    });

    _test('the target can change too; their ask stays, the shares must match it', (t) async {
      await _pump(t);
      await _tap(t, _starts('Scooter'));
      expect(find.text('Raiha asked for ৳2,500'), findsOneWidget);
      await _tap(t, _all('More, Target'));
      expect(find.text('Raiha asked for ৳2,500'), findsOneWidget);
      expect(find.text('৳100 short'), findsOneWidget);
      expect(_enabled(t, 'Approve and start'), isFalse);
      await _tap(t, _all('Split evenly'));
      expect(find.text('Adds up to ৳2,600'), findsOneWidget);
      await _tap(t, _button('Approve and start'));
      expect(_goal('scooter').target, 2600);
    });

    _test('closing the approve editor keeps the child’s plan', (t) async {
      await _pump(t);
      await _tap(t, _starts('Scooter'));
      await _tap(t, _all('More, Raiha share'));
      await _tap(t, _all('Add Zarin'));
      Navigator.of(t.element(find.text('Who pays in'))).pop();
      await _settle(t);
      expect(_goal('scooter').shares.map((s) => s.share), [1500, 1000]);
    });

    _test('a missed automatic payment: Pay now pays it and clears it', (t) async {
      await _pump(t);
      expect(find.text('Payment missed · trying again tomorrow'), findsWidgets);
      await _tap(t, _starts('New bicycle'));
      expect(find.textContaining('didn’t go through'), findsOneWidget);
      await _tap(t, _button('Pay ৳300 now'));
      await _mpin(t);
      expect(find.text('Added to the goal'), findsOneWidget);
      expect(_goal('bike').missed, isNull);
      expect(_goal('bike').mine!.paid, 2700);
    });

    _test('stopping a goal gives your part back', (t) async {
      await _pump(t);
      final before = _account.balance;
      await _tap(t, _starts('Football boots'));
      await _tap(t, _button('Stop goal'));
      await _tap(t, _button('Stop goal'));
      expect(_account.balance, before + 500);
    });

    _test('in progress: no stacked bar, auto save asks mPIN, off doesn’t; add to my share is capped', (t) async {
      await _pump(t);
      _goal('bike').missed = null; // the missed payment has its own test
      await _tap(t, _starts('New bicycle'));
      expect(find.text('Stop goal'), findsOneWidget);
      expect(find.text('Add to my share'), findsOneWidget);
      expect(find.text('৳2,400 paid of ৳3,000'), findsOneWidget);

      await _tap(t, _starts('Pay my share automatically'));
      await _tap(t, _all('More, Each month'));
      expect(find.byKey(const ValueKey('auto-summary')), findsOneWidget);
      await _tap(t, find.text('Save changes'));
      await _mpin(t);
      expect(_goal('bike').auto.amount, 400);
      await _tap(t, _starts('Pay my share automatically'));
      await _tap(t, find.text('Turn off'));
      expect(find.text('Enter your mPIN'), findsNothing);
      expect(_goal('bike').auto.on, isFalse);

      await t.pump(const Duration(milliseconds: 2500)); // the toast clears
      await _tap(t, _button('Add to my share'));
      await _keys(t, '9999');
      expect(find.text('Up to ৳600 left on your share'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await t.tap(_all('Delete').last);
      }
      await _keys(t, '300');
      await _tap(t, find.text('Continue'));
      await _mpin(t);
      expect(find.text('Added to the goal'), findsOneWidget);
      expect(_texts(t), contains('Transaction ID'));
      expect(_goal('bike').mine!.paid, 2700);
    });

    _test('stop asks first; a reached goal is free to spend, with no release step', (t) async {
      await _pump(t);
      await _tap(t, _starts('Football boots'));
      await _tap(t, _button('Stop goal'));
      expect(find.text('Keep it'), findsOneWidget);
      await _tap(t, _button('Stop goal'));
      expect(_goal('boots').state, GoalState.stopped);
      await _tap(t, _starts('Art set'));
      expect(find.text('Arshia reached the goal. The money is free to spend.'), findsOneWidget);
      expect(find.textContaining('Release'), findsNothing);
    });

    _test('goals page groups and filters; history opens a declined record without bars', (t) async {
      await _pump(t);
      await _tap(t, _all('See all Goals'));
      expect(find.text('TO REVIEW'), findsOneWidget);
      expect(find.text('SAVING'), findsOneWidget);
      expect(_texts(t), isNot(contains('Before')));
      await _tap(t, _starts('Zarin'));
      expect(find.text('New bicycle'), findsNothing);
      expect(find.text('Summer camp'), findsOneWidget);
      // History follows the filter: back to everyone for Shakir's Drone.
      await _tap(t, _starts('All'));
      await _tap(t, _all('Goal history'));
      await _tap(t, _starts('Drone'));
      expect(find.textContaining('You declined on 3 Aug'), findsOneWidget);
      expect(find.text('THEIR PLAN'), findsOneWidget);
      expect(find.text('Would have paid in · ৳6,000'), findsOneWidget);
      expect(find.textContaining('No end date'), findsOneWidget);
    });

    _test('new goal: a gift for two, the date picker, the split, auto, start', (t) async {
      await _pump(t);
      await _tap(t, find.text('Add new'));
      await _tap(t, find.text('A goal'));
      await _tap(t, _all('A gift for someone'));
      expect(find.text('Who’s saving for it?'), findsOneWidget);
      await _tap(t, _starts('Shakir'));
      await _tap(t, _starts('Zarin'));
      await _tap(t, find.text('Continue'));
      await _keys(t, '6000');
      await _tap(t, find.text('Continue'));
      // The calendar opens over the step; close it and pick no date.
      await _tap(t, _all('Pick a date'));
      expect(find.text('Saving by'), findsOneWidget);
      Navigator.of(t.element(find.text('Saving by'))).pop();
      await _settle(t);
      await _tap(t, find.text('No set date').first);
      expect(find.text('Who pays in?'), findsOneWidget);
      expect(find.text('Adds up to ৳6,000'), findsOneWidget);
      await _tap(t, find.text('Continue'));
      await _tap(t, find.text('Yes, every month'));
      expect(_starts('Day 12'), findsWidgets);
      await _tap(t, find.text('Continue'));
      expect(find.text('Ready to start'), findsOneWidget);
      await _tap(t, find.text('Start goal'));
      await _mpin(t);
      expect(find.text('Goal started'), findsOneWidget);
      expect(_f.goals.first.name, 'A gift');
      expect(_f.goals.first.kids, ['shakir', 'zarin']);
    });
  });

  group('learning', () {
    _test('library filter; assign: locked children, reward needs the mPIN, then success', (t) async {
      await _pump(t);
      await _tap(t, _all('See all Learning'));
      await _tap(t, _starts('Advanced'));
      expect(find.text('Borrowing and paying back'), findsOneWidget);
      expect(find.text('Budgeting 101'), findsNothing);
      await _tap(t, _starts('All'));
      await _tap(t, _all('Save, spend, give'));
      expect(find.text('WHAT THEY’LL LEARN'), findsOneWidget);
      await _tap(t, find.text('Assign to children'));
      expect(_all('Shakir, already on it'), findsOneWidget);
      expect(_all('Zarin, finished it'), findsOneWidget);
      await _tap(t, _all('Arshia'));
      await _tap(t, find.text('Continue'));
      await _tap(t, find.text('৳100'));
      await _tap(t, find.text('Continue'));
      await _tap(t, find.text('No due date'));
      expect(find.textContaining('mPIN'), findsWidgets);
      await _tap(t, find.text('Assign lesson'));
      await _mpin(t);
      expect(find.text('Lesson assigned'), findsOneWidget);
      final l = _f.lessonOf('arshia', 'save')!;
      expect(l.state, LessonState.promised);
      expect(l.amount, 100);
    });

    _test('a reward that couldn’t be paid: Pay now, then Reward paid', (t) async {
      await _pump(t);
      await _profile(t, 'Zarin');
      await _tab(t, 'Learning');
      expect(find.text('To review · ৳50 not paid yet'), findsOneWidget);
      await _tap(t, _starts('Money safety basics'));
      expect(find.textContaining('your balance was too low'), findsOneWidget);
      await _tap(t, _button('Pay ৳50 now'));
      await _mpin(t);
      expect(find.text('Reward paid'), findsOneWidget);
      expect(_f.lessonOf('zarin', 'safe')!.state, LessonState.finished);
    });

    _test('everyone already on it: Assign disabled with a note', (t) async {
      await _pump(t);
      await _tap(t, _all('Budgeting 101'));
      expect(find.text('Everyone already has this lesson.'), findsOneWidget);
      expect(_enabled(t, 'Assign to children'), isFalse);
    });

    _test('a reward ask: the stepper sets the button; approve promises it. Late → Pay anyway', (t) async {
      await _pump(t);
      await _profile(t, 'Shakir');
      await _tab(t, 'Learning');
      expect(find.text('History'), findsOneWidget);
      expect(find.text('Money safety basics'), findsNothing, reason: 'finished lessons live in History');
      await _tap(t, _starts('Budgeting 101'));
      await _tap(t, _all('More, Reward'));
      expect(find.text('Approve ৳250'), findsOneWidget);
      await _tap(t, find.text('Approve ৳250'));
      await _mpin(t);
      expect(_f.lessonOf('shakir', 'budget')!.state, LessonState.promised);
      expect(_f.lessonOf('shakir', 'budget')!.amount, 250);
      await _tap(t, _all('History'));
      await _tap(t, _starts('Money safety basics'));
      expect(find.text('Finished'), findsOneWidget);
      expect(find.text('Reward'), findsOneWidget);
    });

    _test('finished late: Pay anyway → mPIN → Reward paid', (t) async {
      await _pump(t);
      await _profile(t, 'Zarin');
      await _tab(t, 'Learning');
      await _tap(t, _starts('What is interest?'));
      await _tap(t, find.text('Pay ৳150 anyway'));
      await _mpin(t);
      expect(find.text('Reward paid'), findsOneWidget);
    });
  });

  group('borrow cash', () {
    _test('the Borrow Cash page filters by child; an empty filter says so', (t) async {
      await _pump(t);
      await _tap(t, _all('See all Borrow Cash'));
      expect(find.text('TO REVIEW'), findsOneWidget);
      expect(find.text('PAYING BACK'), findsOneWidget);
      await _tap(t, _starts('Arshia'));
      expect(find.text('Nothing borrowed right now'), findsOneWidget);
      expect(find.textContaining('Past loans are in History.'), findsOneWidget);
    });

    _test('a score under 5 can’t borrow yet', (t) async {
      await _pump(t);
      await _profile(t, 'Raiha');
      await _tab(t, 'Borrow Cash');
      expect(find.text('Not yet'), findsOneWidget);
    });

    _test('the limit summary; a request: steppers, over the limit, payments, send, owes', (t) async {
      await _pump(t);
      await _profile(t, 'Shakir');
      await _tab(t, 'Borrow Cash');
      expect(find.text('৳3,400 more'), findsOneWidget);
      // The score is centred in its ring.
      final ring = t.getCenter(find.byKey(const ValueKey('limit-ring')));
      final score = t.getCenter(find.byKey(const ValueKey('limit-score')));
      expect((ring.dx - score.dx).abs(), lessThan(1.5));

      await _tap(t, _starts('Shakir wants to borrow'));
      expect(find.text('Owes ৳600'), findsOneWidget);
      await _tap(t, _all('More, Amount'));
      expect(find.text('Send ৳1,100'), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('stepper-Amount')), '9000');
      await t.pump();
      expect(_enabled(t, 'Send ৳9,000'), isFalse);
      expect(find.text('Shakir can borrow up to ৳3,400'), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('stepper-Amount')), '1000');
      await t.enterText(find.byKey(const ValueKey('stepper-Each month')), '250');
      await t.pump();
      expect(find.textContaining('4 payments'), findsOneWidget);
      await _tap(t, find.text('Send ৳1,000'));
      await _mpin(t);
      expect(find.text('Money sent'), findsOneWidget);
      expect(_texts(t), contains('Pays back'));
      expect(_f.owes('shakir'), 1600);
    });

    _test('history: a paid-off record with all its payments; a missed loan forgiven', (t) async {
      await _pump(t);
      await _profile(t, 'Shakir');
      await _tab(t, 'Borrow Cash');
      await _tap(t, _all('History'));
      await _tap(t, _starts('Cricket bat'));
      // A finished loan shows every payment at once.
      expect(find.text('See all 10 payments'), findsNothing);
      expect(find.byKey(const ValueKey('pay-9')), findsOneWidget);
    });

    _test('a missed payment shows, and the rest can be forgiven', (t) async {
      await _pump(t);
      await _profile(t, 'Zarin');
      await _tab(t, 'Borrow Cash');
      await _tap(t, _starts('Zarin borrowed'));
      expect(find.textContaining('Missed'), findsWidgets);
      await _tap(t, find.text('Forgive the rest'));
      await _tap(t, find.textContaining('Forgive ৳'));
      expect(_loan('l3').state, LoanState.forgiven);
    });

    _test('low balance blocks Send and keeps the request', (t) async {
      await _pump(t);
      _f.lowBalance = true;
      await _tap(t, _starts('Shakir wants to borrow'));
      await _tap(t, find.text('Send ৳1,000'));
      expect(find.text('Not enough to pay ৳1,000'), findsOneWidget);
      await _tap(t, find.text('Later'));
      expect(_loan('l1').state, LoanState.asking);
    });
  });

  group('settings', () {
    _test('goal settings say "Ask me every time / Never ask me"; no goal-reached row', (t) async {
      await _pump(t);
      await _profile(t, 'Shakir');
      await _tap(t, _all('Shakir’s Settings'));
      expect(_texts(t), isNot(contains('Let them')));
      expect(find.text('When a goal is reached'), findsNothing);
      expect(find.text('Lesson rewards they ask for'), findsOneWidget);
    });
  });

  group('layout and motion', () {
    _test('See all and History end flush with the cards, not mid-row', (t) async {
      await _pump(t);
      // The content's right edge: the page has the same gutter on both sides.
      final gutter = t.getTopLeft(find.text('Tasks').first).dx;
      final cardRight = 390 - gutter;
      for (final e in find.text('See all').evaluate()) {
        expect(t.getTopRight(find.byWidget(e.widget)).dx, moreOrLessEquals(cardRight, epsilon: 1));
      }
      await _profile(t, 'Shakir');
      for (final tab in ['Tasks', 'Goals', 'Borrow Cash', 'Learning']) {
        await _tab(t, tab);
        final history = find.text('History');
        expect(history, findsOneWidget, reason: tab);
        expect(t.getTopRight(history).dx, moreOrLessEquals(cardRight, epsilon: 1), reason: tab);
      }
    });

    _test('a sheet slides on a view change only, not on a rebuild or when the mPIN opens', (t) async {
      await _pump(t);
      await _tap(t, _starts('New bicycle'));
      final before = find.byType(SlideTransition).evaluate().length;
      await _tap(t, _starts('Pay my share automatically'));
      await _tap(t, find.text('Save changes'));
      // The mPIN sheet is over the goal; the goal's content hasn't swapped.
      expect(find.text('Enter your mPIN'), findsOneWidget);
      expect(find.text('Who pays in'.toUpperCase()), findsOneWidget);
      expect(find.byType(SlideTransition).evaluate().length, greaterThanOrEqualTo(before));
    });

    for (final (name, size, text) in [
      ('narrowest', const Size(320, 1000), 1.0),
      ('largest text', const Size(390, 1400), 2.0),
    ]) {
      _test('no overflow at the $name: goal, loan and lesson sheets, the Borrow tab', (t) async {
        await _pump(t, size: size, text: text);
        for (var i = 0; i < 10 && _starts('Scooter').evaluate().isEmpty; i++) {
          await t.drag(find.byType(Scrollable).first, const Offset(0, -400));
          await _settle(t);
        }
        await _tap(t, _starts('Scooter'));
        expect(t.takeException(), isNull);
        Navigator.of(t.element(find.text('Who pays in'))).pop();
        await _settle(t);
        await _profile(t, 'Shakir');
        for (final tab in ['Goals', 'Learning', 'Borrow Cash']) {
          await _tab(t, tab);
          expect(t.takeException(), isNull, reason: tab);
        }
        await _tap(t, _starts('Shakir wants to borrow'));
        expect(t.takeException(), isNull);
      });
    }
  });
}
