import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/account/account_state.dart';
import 'package:prime_now/features/family/family_data.dart';
import 'package:prime_now/features/family/family_screen.dart';
import 'package:prime_now/features/family/family_task_sheet.dart';
import 'package:prime_now/features/family/family_ui.dart';
import 'package:prime_now/features/transfer/done_step.dart' show SuccessPage;

/// Family (part 1): the approved prototype's audit (family-audit.js), as
/// widget tests, plus the layout checks the user asked for.

late FamilyState _f;
late AccountState _account;
var _addMoney = 0;
var _locked = 0;

Future<void> _pump(
  WidgetTester t, {
  FamilyMode mode = FamilyMode.four,
  Size size = const Size(390, 2600),
  double text = 1,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  _f = FamilyState()..mode = mode;
  _account = AccountState(balance: 86000.35);
  _addMoney = 0;
  _locked = 0;
  final host = FamilyHost(
    family: _f,
    account: _account,
    onAddMoney: () => _addMoney++,
    onSendMoney: (_) {},
    onLocked: () => _locked++,
  );
  await t.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        textScaler: TextScaler.linear(text),
        padding: const EdgeInsets.only(top: 59, bottom: 34),
      ),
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

FamilyTask _task(String id) => _f.tasks.firstWhere((t) => t.id == id);

String _texts(WidgetTester t) => [
  for (final w in t.widgetList<Widget>(find.byWidgetPredicate((w) => w is Text || w is RichText)))
    if (w is Text) w.data ?? w.textSpan?.toPlainText() ?? '' else (w as RichText).text.toPlainText(),
].join('\n');

/// Taps a profile tab, scrolling only the tab row to reach it (as a person would).
Future<void> _tab(WidgetTester t, String label, {int settle = 8}) async {
  final pill = _starts(label).first;
  await t.scrollUntilVisible(
    pill,
    80,
    scrollable: find.descendant(of: find.byKey(const ValueKey('kid-tabs')), matching: find.byType(Scrollable)),
  );
  await t.tap(pill);
  await _settle(t, settle);
}

/// Opens a task's sheet from wherever its card is.
Future<void> _open(WidgetTester t, String name) => _tap(t, _starts(name));

/// A test that lets any toast run out before it ends.
void _test(String name, Future<void> Function(WidgetTester t) body) => testWidgets(name, (t) async {
  await body(t);
  await t.pump(const Duration(seconds: 4));
  await t.pump(const Duration(seconds: 1));
});

void main() {
  group('landing', () {
    _test('children with their waiting badges, then the three most urgent tasks', (t) async {
      await _pump(t);
      // Tasks, goals, loans and lessons waiting add up.
      // Shakir: two tasks, a loan and a lesson. Zarin: a task and two lessons.
      expect(find.text('4 to review'), findsOneWidget);
      expect(find.text('3 to review'), findsOneWidget);
      expect(find.text('1 to review'), findsNWidgets(2));
      expect(find.byType(TaskCard), findsNWidgets(3));
      // The first is waiting for review: its rim is amber.
      final first = t.widget<TaskCard>(find.byType(TaskCard).first);
      expect(first.task.topStatus(_f.kidsOn(first.task)), KidStatus.review);
      expect(find.text('Goals'), findsOneWidget);
      expect(find.text('Borrow Cash'), findsOneWidget);
      expect(find.text('Learning'), findsOneWidget);
      // Circle is a separate app.
      expect(_texts(t), isNot(contains('Circle')));
    });

    _test('All Tasks: in place, every task in its group, History at the top', (t) async {
      await _pump(t);
      await _tap(t, _all('See all Tasks'));
      expect(find.text('All Tasks', findRichText: true), findsOneWidget);
      expect(_all('Back'), findsOneWidget);
      expect(_all('Close'), findsNothing);
      expect(find.byType(TaskCard), findsNWidgets(8));
      final labels = [
        for (final l in ['TO REVIEW', 'OVERDUE', 'TO DO', 'ALL PAID']) t.getTopLeft(find.text(l)).dy,
      ];
      expect(labels, [...labels]..sort());
      await _tap(t, _all('Task history'));
      expect(find.text('Task history'), findsOneWidget);
      expect(find.textContaining('Missed · no reward', findRichText: true), findsWidgets);
    });

    _test('one child opens straight on their profile; none shows what Family is', (t) async {
      await _pump(t, mode: FamilyMode.one);
      expect(find.text('Overview'), findsOneWidget);
      expect(find.text('Family'), findsOneWidget);
      expect(_all('Close'), findsOneWidget);
      expect(_all('Add a child'), findsOneWidget);
      _f.setMode(FamilyMode.none);
      await _settle(t);
      expect(find.textContaining('Their own app.', findRichText: true), findsOneWidget);
      expect(find.text('Add your first child'), findsOneWidget);
    });
  });

  group('review and pay', () {
    _test('review swaps inside the same sheet, then mPIN → paid, and everything closes', (t) async {
      await _pump(t);
      await _open(t, 'Clean your room');
      // Someone has finished a one-off: no Edit, no Cancel, no Stop.
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Cancel task'), findsNothing);
      expect(find.text('Stop repeating'), findsNothing);
      await _tap(t, _all('Review Shakir'));
      expect(find.byType(TaskSheet), findsOneWidget);
      expect(find.text('Review'), findsOneWidget);
      expect(find.text('SHAKIR TICKED'), findsOneWidget);
      expect(find.text('Plus 25★ for Shakir'), findsOneWidget);
      await _tap(t, find.text('Approve and pay ৳100'));
      expect(find.text('Pay ৳100 to Shakir'), findsOneWidget);
      await _mpin(t);
      expect(_task('room').who['shakir'], KidStatus.paid);
      expect(find.byType(TaskSheet), findsNothing);
      // The app's success page, not a toast: who got what, and for which task.
      expect(find.byType(SuccessPage), findsOneWidget);
      expect(find.text('Reward paid'), findsOneWidget);
      expect(find.text('Clean your room'), findsWidgets);
      expect(find.text('+25★'), findsOneWidget);
      await _tap(t, find.text('Done'));
      expect(find.byType(SuccessPage), findsNothing);
      expect(_account.balance, closeTo(86000.35 - 100, .001));
    });

    _test('low balance: the alert, and the task keeps waiting', (t) async {
      await _pump(t);
      _f.lowBalance = true;
      await _open(t, 'Make your bed');
      await _tap(t, _all('Review Arshia'));
      await _tap(t, find.text('Approve and pay ৳20'));
      expect(find.text('Not enough to pay ৳20'), findsOneWidget);
      expect(find.text('Your balance is ৳60. Add money, then approve. It stays waiting for you.'), findsOneWidget);
      await _tap(t, find.text('Later'));
      expect(_task('bed').who['arshia'], KidStatus.review);
      expect(_f.lowBalance, isFalse, reason: 'one-shot');
    });

    _test('ask to redo: the note is kept and shows on the row', (t) async {
      await _pump(t);
      await _open(t, 'Make your bed');
      await _tap(t, _all('Review Arshia'));
      await _tap(t, _all('Ask Arshia to redo it'));
      expect(find.text('Ask to redo'), findsOneWidget);
      await t.enterText(find.byKey(const ValueKey('redo-note')), 'Sheet is crooked');
      await _tap(t, find.text('Send back to Arshia'));
      expect(_task('bed').who['arshia'], KidStatus.redo);
      expect(_task('bed').notes['arshia'], 'Sheet is crooked');
      expect(find.text('Redo asked · “Sheet is crooked”'), findsOneWidget);
    });

    _test('a failed automatic payment explains itself, has no redo, and approving pays it', (t) async {
      await _pump(t);
      await _open(t, 'Walk the dog');
      await _tap(t, _all('Review Zarin'));
      expect(find.textContaining('balance was too low'), findsOneWidget);
      expect(find.text('Ask Zarin to redo it'), findsNothing);
      await _tap(t, find.text('Approve and pay ৳50'));
      await _mpin(t);
      expect(_task('dog').who['zarin'], KidStatus.paid);
      expect(_task('dog').failed, isEmpty);
    });

    _test('a stars-only auto-paid child reads "Rewarded automatically"', (t) async {
      await _pump(t);
      await _tap(t, _all('See all Tasks'));
      await _open(t, 'Do homework');
      expect(find.text('Rewarded automatically'), findsOneWidget);
      expect(find.text('Redo asked · “Maths was missing”'), findsOneWidget);
      expect(find.text('THIS WEEK'), findsOneWidget);
    });
  });

  group('changing a task', () {
    _test('Edit and Cancel only while everyone is still to do; Edit opens the review', (t) async {
      await _pump(t);
      await _tap(t, _all('See all Tasks'));
      await _open(t, 'Set the table');
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Cancel task'), findsOneWidget);
      await _tap(t, find.text('Edit'));
      expect(find.text('Edit Task', findRichText: true), findsOneWidget);
      expect(find.text('Ready to assign'), findsOneWidget);
      await _tap(t, _starts('For: '));
      await _tap(t, _starts('Raiha'));
      await _tap(t, find.text('Continue'));
      expect(find.text('Ready to assign'), findsOneWidget);
      await _tap(t, find.text('Save changes'));
      expect(_task('table').who.containsKey('raiha'), isFalse);
      expect(_task('table').who.containsKey('shakir'), isTrue);
    });

    _test('a complete task says so and offers nothing', (t) async {
      await _pump(t);
      await _tap(t, _all('See all Tasks'));
      await _open(t, 'Take out the trash');
      expect(find.text('Everyone’s done and paid. This task is complete.'), findsOneWidget);
      expect(find.text('Edit'), findsNothing);
      expect(find.text('Stop repeating'), findsNothing);
    });

    _test('Stop repeating asks; what still waits for you stays, the rest goes', (t) async {
      await _pump(t);
      await _tap(t, _all('See all Tasks'));
      await _open(t, 'Do homework');
      await _tap(t, _all('Stop repeating'));
      expect(find.text('Stop repeating this task?'), findsOneWidget);
      await _tap(t, find.text('Stop repeating').last);
      expect(find.text('It won’t repeat after today'), findsOneWidget);
      // Shakir's review and Arshia's redo stay; Zarin (paid) is done.
      final hw = _f.tasks.firstWhere((x) => x.id == 'hw');
      expect(hw.stopped, isTrue);
      expect(hw.who.keys, unorderedEquals(['shakir', 'arshia']));
      // Once nothing waits, it leaves the list.
      _f.approve(hw, 'shakir');
      _f.approve(hw, 'arshia');
      expect(_f.tasks.any((x) => x.id == 'hw'), isFalse);
    });

    _test('a task with nobody waiting is gone as soon as it stops', (t) async {
      await _pump(t);
      final dog = _f.tasks.firstWhere((x) => x.id == 'dog');
      _f.approve(dog, 'zarin');
      _f.stop(dog);
      expect(_f.tasks.contains(dog), isFalse);
    });
  });

  group('new task', () {
    _test('a preset, two children, money, stars, every day, the checklist, then assign', (t) async {
      await _pump(t);
      await _tap(t, find.text('Add new'));
      await _tap(t, find.text('A task'));
      expect(find.text('What should they do?'), findsOneWidget);
      await _tap(t, _all('Help with the dishes'));
      await _tap(t, _starts('Shakir'));
      await _tap(t, _starts('Zarin'));
      await _tap(t, find.text('Continue'));
      expect(find.text('How much will they earn?'), findsOneWidget);
      expect(t.widget<PNButton>(find.widgetWithText(PNButton, 'Continue')).onPressed, isNull);
      await _tap(t, find.text('৳50'));
      await _tap(t, find.text('Continue'));
      expect(find.text('Add stars too?'), findsOneWidget);
      expect(find.text('No stars'), findsOneWidget);
      await _tap(t, find.text('10★'));
      expect(find.text('When?'), findsOneWidget);
      await _tap(t, _starts('Repeats'));
      await _tap(t, find.text('Every day'));
      await _tap(t, find.text('Continue'));
      expect(find.text('What should they tick off?'), findsOneWidget);
      await _tap(t, find.text('Continue'));
      expect(find.text('Ready to assign'), findsOneWidget);
      final text = _texts(t);
      expect(text, contains('paid straight away'));
      expect(text, contains('you check first, then pay'));
      expect(text, contains('Up to ৳700 a week from your account.'));
      await _tap(t, find.text('Assign task'));
      expect(find.textContaining('Task', findRichText: true), findsWidgets);
      expect(_f.tasks.first.name, 'Help with the dishes');
      expect(_f.tasks.first.who['shakir'], KidStatus.todo);
      expect(_f.tasks.first.daily, isTrue);
    });

    _test('from a child’s profile, "Who’s doing it?" is asked with that child already chosen', (t) async {
      await _pump(t);
      await _tap(t, _starts('Shakir, 14 years'));
      await _tap(t, find.text('Add new'));
      await _tap(t, find.text('A task'));
      await _tap(t, _all('Water the plants'));
      expect(find.text('Who’s doing it?'), findsOneWidget);
      expect(_all('Shakir, chosen'), findsOneWidget);
      expect(_all('Zarin'), findsOneWidget);
      await _tap(t, find.text('Continue'));
      expect(find.text('How much will they earn?'), findsOneWidget);
    });

    _test('no money, just stars: "How many stars?" without "No stars"', (t) async {
      await _pump(t);
      await _tap(t, find.text('Add new'));
      await _tap(t, find.text('A task'));
      await _tap(t, _all('Make your bed'));
      await _tap(t, _starts('Raiha'));
      await _tap(t, find.text('Continue'));
      await _tap(t, find.text('No money, just stars'));
      expect(find.text('How many stars?'), findsOneWidget);
      expect(find.text('No stars'), findsNothing);
    });
  });

  group('a child’s profile', () {
    _test('tabs, activity whose money it is, the child-only task sheet, score and account', (t) async {
      await _pump(t);
      await _tap(t, _starts('Shakir, 14 years'));
      for (final tab in ['Overview', 'Tasks', 'Goals', 'Borrow Cash', 'Learning', 'Activity']) {
        expect(find.text(tab), findsWidgets, reason: tab);
      }
      await _tab(t, 'Activity');
      expect(find.textContaining('Shakir’s account', findRichText: true), findsOneWidget);
      expect(find.text('+৳20'), findsOneWidget);
      expect(find.text('−৳240'), findsOneWidget);

      await _tab(t, 'Tasks');
      await _open(t, 'Clean your room');
      expect(find.byKey(const ValueKey('row-shakir')), findsOneWidget);
      expect(find.byKey(const ValueKey('row-raiha')), findsNothing);
      expect(find.text('1 more on this task'), findsOneWidget);
      expect(find.text('Stop repeating'), findsNothing);
      expect(find.text('Edit'), findsNothing);
      await _tap(t, _starts('1 more on this task'));
      expect(find.byKey(const ValueKey('row-raiha')), findsOneWidget);
      await t.tapAt(const Offset(195, 80));
      await _settle(t);

      await _tab(t, 'Overview');
      await _tap(t, _starts('Performance score'));
      expect(find.text('WHEN SHAKIR REACHES 10'), findsOneWidget);
      await _tap(t, _all('Close'));
      await _tap(t, _starts('Shakir’s balance'));
      expect(find.text('Send money'), findsOneWidget);
      expect(find.text('See money in and out'), findsOneWidget);
      expect(find.text('Agora Gulshan'), findsNothing, reason: 'no activity list in the sheet');
    });

    _test('switching tabs never moves the page sideways, before or after going back', (t) async {
      await _pump(t, size: const Size(320, 900));
      await _tap(t, _starts('Shakir, 14 years'));
      final page = find.byKey(const ValueKey('kid-page'));
      final hero = find.text('14 years · Prime First Account');
      final x0 = t.getTopLeft(page).dx;
      final h0 = t.getTopLeft(hero).dx;
      for (final tab in ['Learning', 'Activity', 'Overview', 'Borrow Cash', 'Tasks', 'Goals', 'Learning']) {
        await _tab(t, tab);
        expect(_all('$tab, selected'), findsOneWidget, reason: tab);
        expect(t.getTopLeft(page).dx, x0, reason: tab);
        expect(t.getTopLeft(hero).dx, h0, reason: tab);
      }
      await _tap(t, _all('Back'));
      await _tap(t, _starts('Shakir, 14 years'));
      expect(t.getTopLeft(find.byKey(const ValueKey('kid-page'))).dx, x0);
    });
  });

  group('settings', () {
    Future<void> settings(WidgetTester t, {String kid = 'Shakir'}) async {
      await _pump(t);
      await _tap(t, _starts('$kid, '));
      await _tap(t, _all('$kid’s Settings'));
      expect(find.text('$kid’s Settings', findRichText: true), findsOneWidget);
    }

    _test('limits: raising asks for the mPIN, lowering doesn’t, above the bank maximum is held', (t) async {
      await settings(t);
      await _tap(t, _starts('Weekly spending limit'));
      expect(find.text('৳1,240 used so far'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await t.tap(_all('Delete').last);
      }
      await t.pump();
      for (final d in '3000'.split('')) {
        await t.tap(_all(d).last);
      }
      await t.pump();
      await _tap(t, find.text('Continue'));
      expect(find.text('Enter your mPIN'), findsOneWidget);
      await _mpin(t);
      expect(_f.settingsOf(sampleKids.first).spendLimit, 3000);

      await _tap(t, _starts('Weekly spending limit'));
      for (final _ in '3000'.split('')) {
        await t.tap(_all('Delete').last);
      }
      for (final d in '9000'.split('')) {
        await t.tap(_all(d).last);
      }
      await t.pump();
      expect(find.text('The bank allows up to ৳5,000'), findsOneWidget);
      expect(t.widget<PNButton>(find.widgetWithText(PNButton, 'Continue')).onPressed, isNull);
      for (final _ in '9000'.split('')) {
        await t.tap(_all('Delete').last);
      }
      for (final d in '1000'.split('')) {
        await t.tap(_all(d).last);
      }
      await _tap(t, find.text('Continue'));
      expect(find.text('Enter your mPIN'), findsNothing);
      expect(_f.settingsOf(sampleKids.first).spendLimit, 1000);
    });

    _test('loosening approval, online on and unblock ask for the mPIN; tightening doesn’t', (t) async {
      await settings(t);
      await _tap(t, _starts('Finished tasks'));
      await _tap(t, find.text('Pay as soon as done'));
      expect(find.text('Enter your mPIN'), findsOneWidget);
      await _mpin(t);
      expect(_f.settingsOf(sampleKids.first).approveTasks, isFalse);

      final online = find.byType(CupertinoSwitch);
      await t.ensureVisible(online.first);
      await t.tap(online.first);
      await _settle(t);
      expect(find.text('Enter your mPIN'), findsNothing);
      expect(_f.settingsOf(sampleKids.first).online, isFalse);
      await t.tap(online.first);
      await _settle(t);
      expect(find.text('Enter your mPIN'), findsOneWidget);
      await _mpin(t);
      expect(_f.settingsOf(sampleKids.first).online, isTrue);

      await _tap(t, _all('Block'));
      await _tap(t, find.text('Block').last);
      expect(find.text('Enter your mPIN'), findsNothing);
      expect(_f.settingsOf(sampleKids.first).card, KidCard.blocked);
      await _tap(t, _all('Unblock'));
      await _tap(t, find.text('Unblock').last);
      expect(find.text('Enter your mPIN'), findsOneWidget);
      await _mpin(t);
      expect(_f.settingsOf(sampleKids.first).card, KidCard.active);
    });

    _test('a child with no card: Order a card, and no card-only settings', (t) async {
      await settings(t, kid: 'Zarin');
      expect(find.text('Zarin doesn’t have a card yet'), findsOneWidget);
      expect(find.text('Next branch'), findsNothing);
      for (final gone in ['Online payments', 'Monthly ATM limit', 'Card PIN', 'Card Info']) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      expect(find.text('Weekly spending limit'), findsOneWidget);
      expect(find.text('QR payments'), findsOneWidget);
      await _tap(t, find.text('Order a card'));
      expect(find.text('A card for Zarin'), findsOneWidget);
    });
  });

  group('layout', () {
    for (final (name, size, text) in [
      ('narrowest', const Size(320, 900), 1.0),
      ('largest text', const Size(390, 1400), 2.0),
    ]) {
      _test('no overflow at the $name: landing, all tasks, a sheet, the profile and settings', (t) async {
        await _pump(t, size: size, text: text);
        // Down the landing: goals, loans and the lesson library.
        await t.drag(find.byType(ListView).first, const Offset(0, -900));
        await _settle(t, 4);
        expect(t.takeException(), isNull);
        await t.drag(find.byType(ListView).first, const Offset(0, -900));
        await _settle(t, 4);
        expect(t.takeException(), isNull);
        await t.drag(find.byType(ListView).first, const Offset(0, 4000));
        await _settle(t, 6);
        await _tap(t, _all('See all Tasks'));
        await _open(t, 'Make your bed');
        // Above the sheet: the scrim closes it.
        await t.tapAt(const Offset(160, 30));
        await _settle(t);
        await _tap(t, _all('Back'));
        await _tap(t, _starts('Shakir, 14 years'));
        for (final tab in ['Tasks', 'Goals', 'Borrow Cash', 'Learning', 'Activity', 'Overview']) {
          await _tab(t, tab, settle: 6);
        }
        await _tap(t, _all('Shakir’s Settings'));
        expect(t.takeException(), isNull);
      });
    }
  });

  _test('demo: fewer children while on a child’s profile goes back to Family, no crash', (t) async {
    await _pump(t);
    await _tap(t, _starts('Zarin'));
    _f.setMode(FamilyMode.one);
    await _settle(t);
    expect(t.takeException(), isNull);
    expect(find.text('Shakir'), findsWidgets);
  });

  _test('one child: their task sheets can still be stopped, edited and cancelled', (t) async {
    await _pump(t, mode: FamilyMode.one);
    await _tab(t, 'Tasks');
    await _open(t, 'Set the table');
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Cancel task'), findsOneWidget);
  });

  _test('demo: picking children again starts everything over', (t) async {
    await _pump(t);
    final room = _f.tasks.firstWhere((x) => x.id == 'room');
    _f.approve(room, 'shakir');
    _f.remove(_f.tasks.firstWhere((x) => x.id == 'table'));
    _f.setDemo(low: true);
    _f.setMode(FamilyMode.four);
    await _settle(t);
    expect(_f.tasks.firstWhere((x) => x.id == 'room').who['shakir'], KidStatus.review);
    expect(_f.tasks.any((x) => x.id == 'table'), isTrue);
    expect(_f.lowBalance, isFalse);
  });

  _test('demo: account not open closes Family and asks Home for its lock', (t) async {
    await _pump(t);
    _f.setDemo(account: false);
    await _settle(t);
    expect(find.text('open'), findsOneWidget);
    expect(_locked, 1);
    // Once: Family opens again next time.
    expect(_f.accountOpen, isTrue);
  });
}
