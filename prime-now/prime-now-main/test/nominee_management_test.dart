import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/nominees/nominee_data.dart';
import 'package:prime_now/features/nominees/nominee_screen.dart';
import 'package:prime_now/features/onboarding/onboarding_data.dart';
import 'package:prime_now/features/onboarding/onboarding_flow.dart';
import 'package:prime_now/features/savings/savings_data.dart';
import 'package:prime_now/features/services/services_data.dart' show ServiceAccount;

late NomineeBook _book;
late SavingsBook _savings;

/// A screen with a button into Nominee Management (so it can close back).
Future<void> _pump(WidgetTester t, {NomineeCase kase = NomineeCase.photosAdded, bool hasAccount = true}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  _book = NomineeBook()..reset(kase: kase);
  _savings = SavingsBook(fixedToday: DateTime(2026, 10, 18));
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () =>
                  openNomineeManagement(context, hasAccount: hasAccount, nominees: _book, savings: _savings),
              child: const Text('App Settings'),
            ),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('App Settings'));
  await _settle(t);
}

Future<void> _settle(WidgetTester t, [int n = 14]) async {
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

Finder _button(String label) => find.widgetWithText(PNButton, label);

Future<void> _type(WidgetTester t, String text) async {
  await t.enterText(find.byKey(const ValueKey('nominee-field')).last, text);
  await t.pump();
  await _tap(t, _button('Continue'));
}

ServiceAccount _txn() => _book.accounts(_savings).first;

List<(String, int)> _set(String title) {
  final a = _book.accounts(_savings).firstWhere((a) => a.title == title);
  return [for (final s in _book.setFor(a)) (_book.people[s.person]!.name, s.share)];
}

void main() {
  testWidgets('photos missing: Action required opens first; add, the rest later, then Done', (t) async {
    await _pump(t, kase: NomineeCase.oldApp);
    expect(find.text('Add your nominees’ photos'), findsOneWidget);
    expect(find.text('A photo of every nominee is now required. 2 of yours don’t have one yet.'), findsOneWidget);
    expect(find.textContaining('Sister · on Transaction Account'), findsOneWidget);
    expect(_all('I’ll do this later'), findsOneWidget);

    // Not closed by tapping outside.
    await t.tapAt(const Offset(195, 80));
    await _settle(t);
    expect(find.text('Add your nominees’ photos'), findsOneWidget);

    await _tap(t, find.bySemanticsLabel('Add photo of Sumaiya Akter'));
    await t.tap(find.text('Take a photo'));
    await _settle(t);
    expect(find.text('Added'), findsOneWidget);
    expect(_all('I’ll add the rest later'), findsOneWidget);
    await _tap(t, find.bySemanticsLabel('Add photo of Salma Akter'));
    await t.tap(find.text('Choose a photo'));
    await _settle(t);
    expect(_button('Done'), findsOneWidget);
    await _tap(t, _button('Done'));
    expect(find.text('Add your nominees’ photos'), findsNothing);
    expect(find.text('2 nominees need a photo'), findsNothing);
    expect(_book.missingPhotos(_book.accounts(_savings)), isEmpty);
  });

  testWidgets('skipping keeps the reminders; the bar reopens it', (t) async {
    await _pump(t, kase: NomineeCase.oldApp);
    await _tap(t, _all('I’ll do this later'));
    expect(find.text('2 nominees need a photo'), findsOneWidget);
    expect(find.text('Photo needed'), findsOneWidget); // Sumaiya, on the Transaction Account
    await _tap(t, _startsWith('2 nominees need a photo'));
    expect(find.text('Add your nominees’ photos'), findsOneWidget);
  });

  testWidgets('the page: account, the box with Manage first, rows, the note', (t) async {
    await _pump(t);
    expect(find.text('Transaction Account •• 9621'), findsOneWidget);
    expect(find.text('2 nominees'), findsOneWidget);
    expect(find.text('Shares add up to 100%'), findsOneWidget);
    expect(_all('Manage'), findsOneWidget);
    expect(_startsWith('Sumaiya Akter, Sister, 60%'), findsOneWidget);
    expect(_startsWith('Abir Rahman, Brother, 40%'), findsOneWidget);
    expect(
      find.text('Each account has its own nominees and shares. Tap a person to see or edit their details.'),
      findsOneWidget,
    );
  });

  testWidgets('switching account shows its own nominees', (t) async {
    await _pump(t);
    await _tap(t, _startsWith('Account, Transaction Account'));
    expect(find.text('Which account?'), findsOneWidget);
    expect(find.text('Sumaiya 60% · Abir 40%'), findsOneWidget);
    await _tap(t, _startsWith('Fixed DPS'));
    expect(find.text('Which account?'), findsNothing);
    expect(find.textContaining('Fixed DPS · 2105503317846'), findsOneWidget);
    expect(find.text('Daughter · under 18'), findsOneWidget);
    expect(_startsWith('Salma Akter, Daughter, 50%'), findsOneWidget);
  });

  testWidgets('a shared person: one record, edited once, changed on every account', (t) async {
    await _pump(t);
    await _tap(t, _startsWith('Abir Rahman'));
    expect(
      find.text(
        'Abir is also a nominee on your Fixed DPS · 2105503317846 and Flexi DPS · 2106607712059. '
        'Changes to these details apply there too.',
      ),
      findsOneWidget,
    );
    await _tap(t, _button('Edit details'));
    expect(find.text('Edit details'), findsOneWidget);
    expect(find.text('Abir’s details'), findsOneWidget);
    expect(_all('Remove nominee'), findsNothing);
    await _tap(t, _startsWith('Name: Abir Rahman'));
    await _type(t, 'Abir Hossain');
    await _tap(t, _button('Save changes'));
    expect(find.text('Saved on every account they’re on'), findsOneWidget);
    expect(_set('Flexi DPS · 2106607712059'), [('Abir Hossain', 100)]);
    expect(_set('Transaction Account').last.$1, 'Abir Hossain');
    await _settle(t, 30);
  });

  testWidgets('a minor’s sheet shows the guardian', (t) async {
    await _pump(t);
    await _tap(t, _startsWith('Account, Transaction Account'));
    await _tap(t, _startsWith('Fixed DPS'));
    await _tap(t, _startsWith('Salma Akter'));
    expect(find.text('GUARDIAN'), findsOneWidget);
    expect(find.text('Nazma Khatun'), findsOneWidget);
    expect(find.text('Relationship to Salma'), findsOneWidget);
    expect(find.text('Birth certificate'), findsOneWidget);
  });

  testWidgets('Manage: −/+ change the total; Save only at 100% and changed', (t) async {
    await _pump(t);
    await _tap(t, _all('Manage'));
    expect(find.text('Your nominees'), findsOneWidget);
    expect(find.text('Total 100% ✓'), findsOneWidget);
    PNButton save() => t.widget<PNButton>(_button('Save changes'));
    expect(save().onPressed, isNull); // nothing changed yet
    await _tap(t, _all('More for Sumaiya Akter'));
    expect(find.text('Total 105% · needs to be 100%'), findsOneWidget);
    expect(save().onPressed, isNull);
    await _tap(t, _all('Less for Abir Rahman'));
    expect(find.text('Total 100% ✓'), findsOneWidget);
    expect(save().onPressed, isNotNull);
    await _tap(t, _button('Save changes'));
    expect(find.text('Nominees saved'), findsOneWidget);
    expect(_set('Transaction Account'), [('Sumaiya Akter', 65), ('Abir Rahman', 35)]);
    await _settle(t, 30);
  });

  testWidgets('add someone already a nominee, then someone new under 18 with a guardian', (t) async {
    await _pump(t);
    await _tap(t, _startsWith('Account, Transaction Account'));
    await _tap(t, _startsWith(_book.accounts(_savings)[2].label));
    await _tap(t, _all('Manage'));
    expect(find.text('Sumaiya gets 100%. Add another to share it, or tap to edit.'), findsOneWidget);
    await _tap(t, _all('+ Add another nominee · 1 of 10'));
    expect(find.text('Nominee 2'), findsOneWidget);
    expect(find.text('Who’s your nominee?'), findsOneWidget);
    await _tap(t, _startsWith('Abir Rahman'));
    expect(find.text('Add Abir as your nominee?'), findsOneWidget);
    expect(find.text('Their details are already with us, so there’s nothing to fill in.'), findsOneWidget);
    await _tap(t, _button('Add nominee'));
    expect(find.text('Abir added. Shares reset to equal.'), findsOneWidget);
    expect(find.text('Total 100% ✓'), findsOneWidget);
    await _settle(t, 30);

    await _tap(t, _all('+ Add another nominee · 2 of 10'));
    await _tap(t, _startsWith('Someone new'));
    await _type(t, 'Rina Akter');
    await _tap(t, _startsWith('Daughter'));
    await _type(t, '01012015');
    expect(find.text('Rina’s birth certificate number?'), findsOneWidget);
    await _type(t, '20152690447115');
    await _tap(t, _button('Take a photo'));
    expect(find.text('Rina is under 18. Who’s their guardian?'), findsOneWidget);
    await _type(t, 'Nazma Khatun');
    await _tap(t, _startsWith('Grandparent'));
    await _type(t, '8152602521001');
    await _tap(t, _button('Add nominee'));
    expect(find.text('Rina added. Shares reset to equal.'), findsOneWidget);
    expect(find.text('Daughter · guardian Nazma · tap to edit'), findsOneWidget);
    await _tap(t, _button('Save changes'));
    final fd = _book.accounts(_savings)[2];
    expect([for (final s in _book.setFor(fd)) s.share], [34, 33, 33]);
    await _settle(t, 30);
  });

  testWidgets('remove: 2 → the other gets 100%; the last one can’t go; 3+ → equal', (t) async {
    await _pump(t);
    await _tap(t, _all('Manage'));
    await _tap(t, _all('Edit Abir Rahman'));
    await _tap(t, _all('Remove nominee'));
    expect(find.text('Remove Abir?'), findsOneWidget);
    expect(find.text('The other nominee will get 100%.'), findsOneWidget);
    await _tap(t, _button('Remove'));
    expect(find.text('Abir removed. Shares reset to equal.'), findsOneWidget);
    expect(find.text('Sumaiya gets 100%. Add another to share it, or tap to edit.'), findsOneWidget);
    await _settle(t, 30);

    await _tap(t, _all('Edit Sumaiya Akter'));
    await _tap(t, _all('Remove nominee'));
    expect(find.text('This account needs at least one nominee.'), findsOneWidget);
    expect(_button('Remove'), findsNothing);
    await _tap(t, _button('Cancel'));
    await t.tapAt(const Offset(195, 120));
    await _settle(t);

    // Three: the others reset to equal.
    await _tap(t, _all('+ Add another nominee · 1 of 10'));
    await _tap(t, _startsWith('Abir Rahman'));
    await _tap(t, _button('Add nominee'));
    await _settle(t, 30);
    await _tap(t, _all('+ Add another nominee · 2 of 10'));
    await _tap(t, _startsWith('Salma Akter'));
    await _tap(t, _button('Add nominee'));
    await _settle(t, 30);
    await _tap(t, _all('Edit Sumaiya Akter'));
    await _tap(t, _all('Remove nominee'));
    expect(
      find.text('The other nominees’ shares will be reset to equal. You can change them after.'),
      findsOneWidget,
    );
    await _settle(t, 30);
  });

  testWidgets('✕ with changes asks to discard; without, it just closes', (t) async {
    await _pump(t);
    await _tap(t, _all('Manage'));
    await _tap(t, _all('Close'));
    expect(find.byType(ManageNominees), findsNothing);

    await _tap(t, _all('Manage'));
    await _tap(t, _all('Share equally'));
    await _tap(t, _all('Close'));
    expect(find.text('Discard your changes?'), findsOneWidget);
    expect(find.text('The nominees and shares stay as they were.'), findsOneWidget);
    await _tap(t, _button('Keep editing'));
    expect(find.byType(ManageNominees), findsOneWidget);
    await _tap(t, _all('Close'));
    await _tap(t, _button('Discard'));
    expect(find.byType(ManageNominees), findsNothing);
    expect(_set('Transaction Account'), [('Sumaiya Akter', 60), ('Abir Rahman', 40)]);
  });

  testWidgets('ten nominees: no more can be added', (t) async {
    await _pump(t);
    final txn = _txn();
    final ids = <String>[];
    for (var i = 0; i < 10; i++) {
      final id = 'x$i';
      _book.people[id] =
          Nominee(name: 'Person $i', relation: 'Cousin', dob: DateTime(1990), idNumber: '199000000000$i');
      ids.add(id);
    }
    _book.saveSet(txn, [for (final id in ids) NomineeShare(id, 10)], const {});
    await _settle(t);
    expect(find.text('10 nominees'), findsOneWidget);
    await _tap(t, _all('Manage'));
    expect(find.textContaining('+ Add another nominee'), findsNothing);
  });

  testWidgets('the demo: hold the title; photos all added closes the reminders', (t) async {
    await _pump(t, kase: NomineeCase.oldApp);
    await _tap(t, _all('I’ll do this later'));
    await t.longPress(find.byType(PNAccentTitle).last);
    await _settle(t);
    expect(find.text('Demo only'), findsOneWidget);
    await _tap(t, _startsWith('Photos all added'));
    expect(find.text('2 nominees need a photo'), findsNothing);
    expect(find.text('Add your nominees’ photos'), findsNothing);
  });

  testWidgets('stage guard: without an account it closes back', (t) async {
    await _pump(t, hasAccount: false);
    expect(find.byType(NomineeManagementPage), findsNothing);
    expect(find.text('App Settings'), findsOneWidget);
  });

  testWidgets('the Settings row: the split, and a red tag while photos are missing', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    addTearDown(t.view.reset);
    final f = Onboarding(clock: () => DateTime(2026, 10, 15))..showHome(DemoHome.stage1);
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: OnboardingFlow(flow: f)));
    await _settle(t);
    // Settings is a Home icon (My QR took its Dock slot).
    final settings = find.widgetWithText(PNAppIcon, 'Settings');
    await t.scrollUntilVisible(settings, 300, scrollable: find.byType(Scrollable).first);
    await t.tap(settings);
    await _settle(t);
    // Opening's nominee (Sumaiya) is on the Transaction Account.
    expect(find.text('1 nominee · 100%'), findsOneWidget);
    expect(find.text('2 photos needed'), findsOneWidget);
    await _tap(t, _startsWith('Nominees'));
    expect(find.byType(NomineeManagementPage), findsOneWidget);
    expect(find.text('Add your nominees’ photos'), findsOneWidget);
    await _settle(t, 30);
  });
}
