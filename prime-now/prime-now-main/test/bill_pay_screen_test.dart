import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/contacts/benny_book.dart';
import 'package:prime_now/features/contacts/contacts_data.dart';
import 'package:prime_now/features/bills/bill_data.dart';
import 'package:prime_now/features/bills/bill_pay_screen.dart';
import 'package:prime_now/features/bills/biller_picker.dart' show savedLine;
import 'package:prime_now/features/bills/otp_sheet.dart';
import 'package:prime_now/features/transfer/flow_ui.dart' show PinnedCard;
import 'package:prime_now/features/transfer/transfer_keypad.dart';
import 'package:prime_now/brand/brand_config.dart';

final _today = DateTime(2026, 10, 8);

Future<void> _pump(WidgetTester t) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: BillPayScreen(
        directory: MockBillDirectory(delay: const Duration(milliseconds: 300), today: _today),
        today: _today,
      ),
    ),
  );
  await _settle(t);
}

/// Rows below the fold (a narrow phone, large text) are built once scrolled to.
Future<void> _reveal(WidgetTester t, Finder f) async {
  bool missing() {
    try {
      return f.evaluate().isEmpty;
    } on StateError {
      return true;
    }
  }

  for (var i = 0; i < 20 && missing(); i++) {
    await t.drag(find.byType(Scrollable).first, const Offset(0, -200), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _all(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _control(String label) => _all(label).last;
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label)).first;

/// A row in the All Billers sheet (over any same-named row on the first screen).
Finder _inSheet(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label)).last;

Future<void> _type(WidgetTester t, String text) async {
  await t.showKeyboard(find.byType(TextField).last);
  t.testTextInput.updateEditingValue(TextEditingValue(text: text));
  await _settle(t);
}

/// See all: every biller, in the All Billers sheet.
Future<void> _showAll(WidgetTester t) async {
  await t.tap(_control('See all billers'));
  await _settle(t);
}

/// The Recent rows (each says what was paid).
Finder _recents() => find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').contains(', paid ৳'));

/// Whether a kind chip in All Billers is the selected one (the primary gradient).
bool _chipOn(WidgetTester t, String label) {
  final box = t.widget<AnimatedContainer>(
    find.descendant(of: _control(label), matching: find.byType(AnimatedContainer)),
  );
  return (box.decoration! as BoxDecoration).gradient != null;
}

Future<void> _slideAndPin(WidgetTester t) async {
  final knob = find.descendant(of: find.byType(SlideToSend), matching: find.byType(GestureDetector)).first;
  await t.drag(knob, const Offset(400, 0));
  await _settle(t);
  expect(find.text('Enter your PIN'), findsOneWidget);
  expect(find.textContaining('to pay ৳'), findsOneWidget); // a bill is paid, not sent
  for (final d in '1234'.split('')) {
    await t.tap(_control(d));
    await t.pump();
  }
  await _settle(t);
}

void main() {
  // Bills paid in one test aren't another's history.
  setUp(() {
    billSessionPaid.clear();
    billHistoryDemo = null;
    bennyBook.demo = BennysDemo.normal;
    bennyBook.contacts
      ..clear()
      ..addAll(devContacts());
  });

  const saveLine = 'Save a bill from its receipt to keep it here.';

  testWidgets('Q1: Favorites (Bennys), Saved bills, Pay a new bill (7 kinds + See all), then every recent', (t) async {
    await _pump(t);
    expect(find.text('Which bill are you paying?'), findsOneWidget);
    expect(find.text('Favorite billers'), findsNothing); // the old bar is gone
    expect(_all('Show all'), findsNothing);
    final fav = t.getRect(find.text('FAVORITES')).top;
    final saved = t.getRect(find.text('SAVED BILLS')).top;
    final kinds = t.getRect(find.text('PAY A NEW BILL')).top;
    expect(fav, lessThan(saved));
    expect(saved, lessThan(kinds));
    expect(kinds, lessThan(t.getRect(find.text('RECENT')).top));
    // Seven kinds in order, then See all as the 8th tile.
    final tiles = [
      for (final k in ['Electricity', 'Gas', 'Water', 'Internet', 'Phone', 'Credit Card', 'Education']) _control(k),
      _control('See all billers'),
    ];
    for (var i = 1; i < tiles.length; i++) {
      final a = t.getRect(tiles[i - 1]);
      final b = t.getRect(tiles[i]);
      expect(b.top > a.top || (b.top == a.top && b.left > a.left), isTrue, reason: '$i');
    }
    expect(t.getRect(tiles[4]).top, greaterThan(t.getRect(tiles[3]).top)); // 4 × 2
    expect(_all('Insurance'), findsNothing); // only under See all
    // Every recent, no cap: eight different bills.
    expect(_recents(), findsNWidgets(8));
    expect(_startsWith('BTCL, account ending 0034, paid ৳450'), findsOneWidget);
    // No stars on Recent: a bill is saved from its receipt.
    expect(_startsWith('Home, DPDC, account ending 4471, paid ৳1,240, 3 days ago'), findsOneWidget);
    expect(_all('Favourite'), findsNothing);
    expect(_all('Add to favourites'), findsNothing);
  });

  testWidgets('a recent opens with its account filled in', (t) async {
    await _pump(t);
    final wasa = _startsWith('Dhaka WASA, account ending 1945');
    await t.ensureVisible(wasa);
    await _settle(t);
    await t.tap(wasa);
    await _settle(t);
    await _settle(t);
    expect(find.text('Account 7002 1945'), findsOneWidget);
    expect(find.text('Your October bill'), findsOneWidget);
    expect(find.byType(TextField), findsNothing); // nothing to type
  });

  testWidgets('Favorites: You (your Mastercard) first, then starred Bennys with a card pill', (t) async {
    await _pump(t);
    expect(_all('You, your own'), findsOneWidget);
    // Pritom (a card only) and Deepto (two cards) are starred Bennys with cards.
    expect(_all('Pritom'), findsOneWidget);
    expect(_all('Deepto'), findsOneWidget);
    expect(_startsWith('All Bennys with a credit card'), findsOneWidget);
    await t.tap(_control('Deepto'));
    await _settle(t);
    expect(find.text('Pay Deepto’s card'), findsOneWidget);
    expect(find.text('Pick a card'), findsOneWidget);
  });

  testWidgets('All Billers: a sheet on All or a kind’s chip; chips switch; ✕, scrim and back close it', (t) async {
    await _pump(t);
    expect(_all('Close'), findsOneWidget); // the first screen: ✕ leaves Pay Bill
    expect(_all('Back'), findsNothing);
    await t.tap(_control('See all billers'));
    await _settle(t);
    expect(find.text('All Billers'), findsOneWidget);
    expect(find.text('Search billers'), findsOneWidget);
    expect(t.widget<TextField>(find.byType(TextField).last).autocorrect, isFalse); // names aren't words
    // A sheet over the first screen: Pay Bill's header keeps its ✕ (the sheet has its own), never ‹.
    expect(_all('Close'), findsNWidgets(2));
    expect(_all('Back'), findsNothing);
    expect(find.text('Which bill are you paying?'), findsOneWidget); // still there, behind
    expect(_chipOn(t, 'Show all billers'), isTrue);
    expect(find.text('CREDIT CARD'), findsOneWidget);
    expect(find.text('ELECTRICITY'), findsOneWidget);

    // Chips switch in the sheet.
    await t.ensureVisible(_control('Show Water billers'));
    await _settle(t);
    await t.tap(_control('Show Water billers'));
    await _settle(t);
    expect(_chipOn(t, 'Show Water billers'), isTrue);
    expect(_chipOn(t, 'Show all billers'), isFalse);
    expect(find.text('WATER'), findsOneWidget);
    expect(find.text('ELECTRICITY'), findsNothing);

    // ✕ closes it to the first screen as it was.
    await t.tap(_control('Close'));
    await _settle(t);
    expect(find.text('All Billers'), findsNothing);
    expect(find.text('PAY A NEW BILL'), findsOneWidget);
    expect(_all('Close'), findsOneWidget);

    // A kind tile opens on that kind's chip, selected and in view.
    await t.tap(_control('Internet'));
    await _settle(t);
    expect(_chipOn(t, 'Show Internet billers'), isTrue);
    final chip = t.getRect(_control('Show Internet billers'));
    expect(chip.left, greaterThanOrEqualTo(0));
    expect(chip.right, lessThanOrEqualTo(390));
    expect(find.text('INTERNET'), findsOneWidget);
    expect(find.text('WATER'), findsNothing);

    // A tap on the scrim (above the sheet) closes it.
    await t.tapAt(const Offset(195, 40));
    await _settle(t);
    expect(find.text('All Billers'), findsNothing);
    expect(find.text('PAY A NEW BILL'), findsOneWidget);

    // So does the system back (iOS edge swipe, Android back): Pay Bill stays.
    await t.tap(_control('See all billers'));
    await _settle(t);
    await t.binding.handlePopRoute();
    await _settle(t);
    expect(find.text('All Billers'), findsNothing);
    expect(find.byType(BillPayScreen), findsOneWidget);
    expect(find.text('PAY A NEW BILL'), findsOneWidget);
    expect(_all('Close'), findsOneWidget);
  });

  testWidgets('a biller picked in All Billers closes the sheet once and opens the bill', (t) async {
    await _pump(t);
    await t.tap(_control('Water'));
    await _settle(t);
    await t.tap(_inSheet('Dhaka WASA'));
    await _settle(t);
    expect(find.text('All Billers'), findsNothing);
    expect(find.byType(BillPayScreen), findsOneWidget); // one pop: Pay Bill is still there
    expect(find.byType(PinnedCard), findsWidgets);
    expect(_all('Close'), findsOneWidget); // inside a bill: ✕ as ever
    expect(_all('Back'), findsNothing);
    // Back from the bill lands on the first screen, the sheet doesn't come back.
    await t.tap(find.byType(PinnedCard).first);
    await _settle(t);
    expect(find.text('PAY A NEW BILL'), findsOneWidget);
    expect(find.text('All Billers'), findsNothing);
  });

  testWidgets('All Billers search: inside the chip, Search all billers widens it, no saved numbers', (t) async {
    await _pump(t);
    await t.tap(_control('Water'));
    await _settle(t);
    await _type(t, 'wasa');
    expect(find.text('WATER'), findsOneWidget);
    expect(find.text('ELECTRICITY'), findsNothing);
    await _type(t, 'desco');
    expect(find.text('No Water biller matches “desco”.'), findsOneWidget);
    await t.tap(_control('Search all billers'));
    await _settle(t);
    expect(_chipOn(t, 'Show all billers'), isTrue);
    expect(t.widget<TextField>(find.byType(TextField).last).controller!.text, 'desco'); // the text is kept
    expect(find.text('ELECTRICITY'), findsOneWidget);
    expect(find.text('WATER'), findsNothing); // kinds with no match are hidden
    expect(find.textContaining('No biller matches'), findsNothing);
    // Digits: a saved account number isn't searched here (the docked field does that).
    await _type(t, '10234471');
    expect(find.text('No biller matches “10234471”.'), findsOneWidget);
  });

  testWidgets('Home’s Category entry: Pay Bill slides in, then the sheet on that kind, once', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => BillPayScreen(
                    kind: BillCategory.values.firstWhere((k) => k.label == 'Electricity'),
                    directory: MockBillDirectory(today: _today),
                    today: _today,
                  ),
                ),
              ),
              child: const Text('Pay'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Pay'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 50));
    // Mid-transition: the first screen is coming in, the sheet waits.
    expect(find.text('PAY A NEW BILL'), findsOneWidget);
    expect(find.text('All Billers'), findsNothing);
    await _settle(t);
    expect(find.text('All Billers'), findsOneWidget);
    expect(_chipOn(t, 'Show Electricity billers'), isTrue);
    expect(find.text('ELECTRICITY'), findsOneWidget);
    expect(find.text('WATER'), findsNothing);
    // Closing it leaves Pay Bill's first screen, not Home; it doesn't open again.
    await t.tap(_control('Close'));
    await _settle(t);
    expect(find.text('All Billers'), findsNothing);
    expect(find.text('PAY A NEW BILL'), findsOneWidget);
    await _settle(t);
    expect(find.text('All Billers'), findsNothing);
  });

  group('keyboard', () {
    bool focused(WidgetTester t) =>
        t.widgetList<EditableText>(find.byType(EditableText)).any((e) => e.focusNode.hasFocus);

    testWidgets('a tap outside the docked field closes it; a kind tile opens the sheet in that one tap', (t) async {
      await _pump(t);
      await t.showKeyboard(find.byType(TextField));
      await t.pump();
      expect(focused(t), isTrue);
      await t.tap(find.text('Which bill are you paying?'));
      await t.pump();
      expect(focused(t), isFalse);

      await t.showKeyboard(find.byType(TextField));
      await t.pump();
      await t.tap(_control('Internet'));
      await _settle(t);
      expect(find.text('All Billers'), findsOneWidget);
      expect(_chipOn(t, 'Show Internet billers'), isTrue);
      expect(focused(t), isFalse); // the keyboard doesn't follow into the sheet
    });

    testWidgets('the clear ✕ keeps the keyboard; Search closes it and keeps the results', (t) async {
      await _pump(t);
      await _type(t, 'desco');
      expect(focused(t), isTrue);
      await t.tap(_control('Clear'));
      await t.pump();
      expect(focused(t), isTrue);
      await _type(t, 'desco');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pump();
      expect(focused(t), isFalse);
      expect(_startsWith('DESCO'), findsOneWidget);
    });

    testWidgets('the sheet’s field: a chip closes the keyboard; Search keeps the results', (t) async {
      await _pump(t);
      await t.tap(_control('See all billers'));
      await _settle(t);
      await _type(t, 'dhaka');
      expect(focused(t), isTrue);
      await t.tap(_control('Clear search'));
      await t.pump();
      expect(focused(t), isTrue);
      await _type(t, 'dhaka');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await t.pump();
      expect(focused(t), isFalse);
      expect(find.text('WATER'), findsOneWidget);
      await t.showKeyboard(find.byType(TextField).last);
      await t.pump();
      await t.ensureVisible(_control('Show Water billers'));
      await t.pump();
      await t.tap(_control('Show Water billers'));
      await _settle(t);
      expect(focused(t), isFalse);
      expect(_chipOn(t, 'Show Water billers'), isTrue);
    });
  });

  testWidgets('Demo: holding Pay Bill switches between the four cases', (t) async {
    await _pump(t);
    Future<void> choose(String label) async {
      await t.longPress(find.textContaining('Pay', findRichText: true).first);
      await _settle(t);
      expect(find.text('Demo only'), findsOneWidget);
      await t.tap(find.text(label));
      await _settle(t);
    }

    expect(_recents(), findsNWidgets(8));
    await choose('No bills yet');
    expect(find.text(saveLine), findsOneWidget);
    expect(find.text('Bills you pay will show up here.'), findsOneWidget);
    expect(t.getRect(find.text('PAY A NEW BILL')).top, lessThan(t.getRect(find.text('SAVED BILLS')).top));

    await choose('Recent bills, nothing saved');
    expect(find.text(saveLine), findsOneWidget);
    expect(_recents(), findsNWidgets(8));

    await choose('Saved bills, no recent bills');
    expect(find.text('Mom’s DPDC'), findsOneWidget);
    expect(find.text('RECENT'), findsNothing);

    await choose('Saved bills and recent');
    expect(find.text('Mom’s DPDC'), findsWidgets);
    expect(_recents(), findsNWidgets(8));

    // Only on the first screen: inside a bill, holding the title does nothing.
    await t.tap(_startsWith('Mom’s DPDC'));
    await _settle(t);
    await t.longPress(find.textContaining('Pay', findRichText: true).first);
    await _settle(t);
    expect(find.text('Demo only'), findsNothing);
  });

  testWidgets('a narrow phone fits the grid (no overflow), light theme too', (t) async {
    for (final theme in [PNTheme.dark(), PNTheme.light()]) {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: theme,
          home: BillPayScreen(
            directory: MockBillDirectory(today: _today),
            today: _today,
          ),
        ),
      );
      await _settle(t);
      expect(t.takeException(), isNull);
      expect(_control('See all billers'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    }
  });

  testWidgets('All Billers fits a narrow phone and large text, dark and light; light has no dark overlay', (t) async {
    for (final theme in [PNTheme.dark(), PNTheme.light()]) {
      for (final scale in [1.0, 1.3]) {
        t.view.physicalSize = const Size(320, 640);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            theme: theme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: BillPayScreen(
              directory: MockBillDirectory(today: _today),
              today: _today,
            ),
          ),
        );
        await _settle(t);
        // The Bennys strip comes first now: on a small screen See all is further down.
        await _reveal(t, _control('See all billers'));
        await t.ensureVisible(_control('See all billers'));
        await _settle(t);
        await t.tap(_control('See all billers'));
        await _settle(t);
        await _type(t, 'zzz');
        await t.ensureVisible(_control('Show Water billers'));
        await _settle(t);
        await t.tap(_control('Show Water billers'));
        await _settle(t);
        expect(find.text('No Water biller matches “zzz”.'), findsOneWidget);
        expect(t.takeException(), isNull);
        // History's theming: the 25% black overlay in dark mode only.
        final overlays = find.byWidgetPredicate(
          (w) =>
              w is DecoratedBox &&
              w.decoration is BoxDecoration &&
              (w.decoration as BoxDecoration).color == Colors.black.withValues(alpha: .25),
        );
        expect(overlays, theme.brightness == Brightness.dark ? findsOneWidget : findsNothing);
        await t.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('your card in Recent says its number once', (t) async {
    await _pump(t);
    await _reveal(t, find.text('Mastercard •• 3346'));
    expect(find.text('Mastercard •• 3346'), findsWidgets);
    expect(find.text('Credit Card Bill Payment · Mastercard •• 3346'), findsNothing);
    expect(find.text('Credit Card Bill Payment', skipOffstage: false), findsOneWidget);
  });

  test('a one-time card reads by its last 4', () {
    const once = SavedBiller(
      nickname: 'Card',
      billerId: 'card',
      values: {'card': 'new', 'cardNumber': '4111111111114242'},
    );
    expect(savedLine(once), 'Card •• 4242');
    expect(mockSavedBillers.where((s) => s.billerId == 'card'), isEmpty); // cards aren't saved bills
  });

  group('empty, like Transfer', () {
    Future<void> pumpWith(WidgetTester t, {required List<SavedBiller> saved, List<RecentBill>? recent}) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: PNTheme.dark(),
          home: BillPayScreen(
            saved: saved,
            recent: recent,
            directory: MockBillDirectory(today: _today),
            today: _today,
          ),
        ),
      );
      await _settle(t);
    }

    testWidgets('first time: the grid first, then the two lines', (t) async {
      await pumpWith(t, saved: const [], recent: const []);
      final grid = t.getRect(find.text('PAY A NEW BILL')).top;
      expect(grid, lessThan(t.getRect(find.text('SAVED BILLS')).top));
      expect(t.getRect(find.text('SAVED BILLS')).top, lessThan(t.getRect(find.text('RECENT')).top));
      expect(find.text(saveLine), findsOneWidget);
      expect(find.text('Bills you pay will show up here.'), findsOneWidget);
      expect(_recents(), findsNothing);
    });

    testWidgets('first time: See all and the kind tiles open the same sheet', (t) async {
      await pumpWith(t, saved: const [], recent: const []);
      await t.tap(_control('See all billers'));
      await _settle(t);
      expect(find.text('All Billers'), findsOneWidget);
      expect(_chipOn(t, 'Show all billers'), isTrue);
      await t.tap(_control('Close'));
      await _settle(t);
      await t.tap(_control('Gas'));
      await _settle(t);
      expect(find.text('All Billers'), findsOneWidget);
      expect(_chipOn(t, 'Show Gas billers'), isTrue);
    });

    testWidgets('recents, no favourites: the star line, the grid, the list', (t) async {
      await pumpWith(t, saved: const []);
      final line = t.getRect(find.text(saveLine)).top;
      expect(line, lessThan(t.getRect(find.text('PAY A NEW BILL')).top));
      expect(t.getRect(find.text('PAY A NEW BILL')).top, lessThan(t.getRect(find.text('RECENT')).top));
      expect(_recents(), findsNWidgets(8));
      expect(_all('Favourite'), findsNothing);
    });

    testWidgets('favourites, no recents: no Recent section', (t) async {
      await pumpWith(t, saved: mockSavedBillers, recent: const []);
      expect(find.text('SAVED BILLS'), findsOneWidget);
      expect(find.text('Mom’s DPDC'), findsOneWidget);
      expect(find.text('PAY A NEW BILL'), findsOneWidget);
      expect(find.text('RECENT'), findsNothing);
      expect(find.text('Bills you pay will show up here.'), findsNothing);
    });

    testWidgets('a bill paid on Day 1 shows in Recent next time', (t) async {
      await pumpWith(t, saved: const [], recent: const []);
      await t.tap(_control('See all billers'));
      await _settle(t);
      await t.tap(_startsWith('DPDC, postpaid'));
      await _settle(t);
      await _type(t, '10234471');
      await t.tap(find.widgetWithText(PNButton, 'Continue'));
      await _settle(t);
      await t.tap(_control('Yes, pay ৳1,350'));
      await _settle(t);
      await t.tap(_control('Skip'));
      await _settle(t);
      await _slideAndPin(t);
      expect(find.text('Payment successful'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await pumpWith(t, saved: const [], recent: const []);
      expect(find.text('Bills you pay will show up here.'), findsNothing);
      expect(_recents(), findsOneWidget);
      expect(_startsWith('DPDC, account ending 4471, paid ৳1,350, today'), findsOneWidget);
    });
  });

  testWidgets('Mom’s DPDC: the oldest unpaid bill straight away, no month question', (t) async {
    await _pump(t);
    await t.tap(_startsWith('Mom’s DPDC'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('Fetching your bill…'), findsOneWidget);
    expect(find.text('Checking DPDC for the latest unpaid bill.'), findsOneWidget);
    await _settle(t);
    expect(find.text('Which month?'), findsNothing);
    expect(find.text('Mom’s DPDC · Electricity'), findsOneWidget);
    expect(find.text('Your September bill'), findsOneWidget);
    expect(find.text('Your oldest unpaid bill. October is also unpaid.'), findsOneWidget);
    expect(find.textContaining('late fee'), findsOneWidget);
    expect(find.text('✓ ROKEYA BEGUM'), findsOneWidget);
    expect(_all('Pay a different month'), findsOneWidget);
  });

  testWidgets('DPDC: account, then the October bill; No changes the account', (t) async {
    await _pump(t);
    await _showAll(t);
    await t.tap(_startsWith('DPDC, postpaid'));
    await _settle(t);
    await _type(t, '10234471');
    await t.tap(find.widgetWithText(PNButton, 'Continue'));
    await _settle(t);
    expect(find.text('Your October bill'), findsOneWidget);
    expect(find.text('Latest unpaid bill, fetched automatically.'), findsOneWidget);
    expect(find.text('৳1,350'), findsOneWidget);
    expect(_all('Yes, pay ৳1,350'), findsOneWidget);
    await t.tap(_control('No, change account'));
    await _settle(t);
    expect(find.text('Account number'), findsWidgets); // back to the field, number kept
    expect(find.text('1023 4471'), findsOneWidget);
  });

  testWidgets('year grid: dots, future months off; a paid month shows View receipt', (t) async {
    await _pump(t);
    await t.tap(_startsWith('Home,'));
    await _settle(t);
    await t.tap(_control('Pay a different month'));
    await _settle(t);
    expect(find.text('Which month?'), findsOneWidget);
    expect(find.text('Dots show what’s paid and what’s due.'), findsOneWidget);
    expect(_all('October 2026, due, selected'), findsOneWidget);
    expect(_all('August 2026, paid'), findsOneWidget);
    expect(_all('Get Oct 2026 bill'), findsOneWidget);
    await t.tap(_control('November 2026'));
    await t.pump();
    expect(_all('Get Oct 2026 bill'), findsOneWidget); // future: no change
    await t.tap(_control('August 2026, paid'));
    await t.pump();
    await t.tap(_control('Get Aug 2026 bill'));
    await _settle(t);
    expect(find.text('Already paid'), findsOneWidget);
    expect(find.text('Paid on 18 Aug'), findsOneWidget);
    expect(find.text('Account 1023 4471 · Aug 2026'), findsOneWidget);
    expect(_all('View receipt'), findsOneWidget);
    expect(_all('Pick another month'), findsOneWidget);
  });

  testWidgets('all paid up: Done, and Pay a different month', (t) async {
    await _pump(t);
    await _type(t, 'wasa');
    await t.tap(_startsWith('Dhaka WASA'));
    await _settle(t);
    await _type(t, '12349999');
    await t.tap(find.widgetWithText(PNButton, 'Continue'));
    await _settle(t);
    expect(find.text('You’re all paid up'), findsOneWidget);
    expect(find.text('September paid on 18 Sep'), findsOneWidget);
    expect(_all('Done'), findsOneWidget);
  });

  testWidgets('credit card: the amount is typed (no statement figures), then PIN and OTP', (t) async {
    await _pump(t);
    await t.tap(_control('You, your own')); // your Mastercard •• 3346
    await _settle(t);
    // Straight onto the keypad: nothing from a statement, no round-number chips.
    expect(find.text('How much?'), findsOneWidget);
    expect(find.text('How much to pay?'), findsNothing);
    for (final gone in ['Total due', 'Minimum due', 'Other amount…', 'Minimum', 'Total', '৳500', '৳48,250']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    expect(find.textContaining('Due '), findsNothing);
    expect(find.textContaining('Available'), findsOneWidget);
    final go = find.widgetWithText(PNButton, 'Continue');
    expect(t.widget<PNButton>(go).onPressed, isNull);
    for (final d in '2413'.split('')) {
      await t.tap(_control(d));
      await t.pump();
    }
    await t.tap(go);
    await _settle(t);
    expect(find.text('Amount'), findsOneWidget); // the pinned card: no "· minimum due"
    await t.tap(_control('Skip'));
    await _settle(t);
    expect(find.text('BEFTN · next working day'), findsOneWidget);
    await _slideAndPin(t);
    expect(find.byType(OtpSheet), findsOneWidget); // always for credit card
    await t.showKeyboard(find.byKey(const ValueKey('otp-field')));
    t.testTextInput.updateEditingValue(const TextEditingValue(text: '123456'));
    await _settle(t);
    // Transfer's success layout: status, amount, when it lands, From → To, details.
    expect(find.text('Payment successful'), findsOneWidget);
    expect(find.text('৳2,413'), findsOneWidget);
    expect(find.text('Reaches the card next working day · BEFTN'), findsOneWidget);
    expect(find.text('${Brand.app} Transaction Account'), findsOneWidget);
    expect(find.text('Mastercard •• 3346'), findsOneWidget);
    expect(find.text('MARIAH KHATUN · City Bank credit card'), findsOneWidget);
    expect(find.text('Transaction ID'), findsOneWidget);
    expect(find.text('Date & time'), findsOneWidget);
    for (final gone in ['৳2,413 paid to Mastercard •• 3346', 'Biller', 'Paid via', 'Card', 'Reference', 'Token']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
    // Share and Schedule, as in Transfer.
    for (final gone in ['Pay another', 'Remind monthly', 'Save biller', 'Share receipt']) {
      expect(_all(gone), findsNothing, reason: gone);
    }
    expect(_all('Share'), findsOneWidget);
    expect(_all('Schedule'), findsOneWidget);
    // Your own card: nothing to save (it's on the You page; cards aren't saved bills).
    expect(_all('Add to favorites'), findsNothing);
    expect(_all('Save this bill'), findsNothing);
    // Schedule (Remind monthly's place) opens the sheet with when to pay.
    await t.tap(_control('Schedule'));
    await _settle(t);
    expect(find.text('Schedule this bill payment'), findsOneWidget);
    expect(_all('Repeats, Just once'), findsOneWidget);
  });

  testWidgets('prepaid under ৳5,000: PIN only, success shows the recharge token', (t) async {
    await _pump(t);
    await t.tap(_startsWith('Office meter'));
    await _settle(t);
    expect(find.text('How much?'), findsOneWidget);
    await t.tap(_control('৳500'));
    await t.pump();
    await t.tap(find.widgetWithText(PNButton, 'Continue'));
    await _settle(t);
    await t.tap(_control('Skip'));
    await _settle(t);
    await _slideAndPin(t);
    expect(find.byType(OtpSheet), findsNothing);
    expect(find.text('Payment successful'), findsOneWidget);
    expect(find.text('৳500'), findsOneWidget);
    expect(find.text('Paid just now'), findsOneWidget);
    expect(find.text('Office meter · DESCO Prepaid'), findsOneWidget); // nickname · biller type
    expect(find.text('Meter 9876 5432'), findsOneWidget);
    // The token leads the details, green and copyable.
    expect(t.getRect(find.text('Token')).top, lessThan(t.getRect(find.text('Transaction ID')).top));
    expect(_startsWith('Copy token '), findsOneWidget);
    expect(find.text('Customer'), findsNothing); // not a fetched bill
    expect(_all('Saved'), findsOneWidget); // a saved bill already
    expect(_all('Remind monthly'), findsNothing);
    expect(_all('Pay another'), findsNothing);
  });

  testWidgets('a biller that isn’t saved: Save this bill asks a nickname, then Saved; again removes it', (
    t,
  ) async {
    await _pump(t);
    await _showAll(t);
    await t.tap(_startsWith('DPDC, postpaid'));
    await _settle(t);
    await _type(t, '10234471');
    await t.tap(find.widgetWithText(PNButton, 'Continue'));
    await _settle(t);
    await t.tap(_control('Yes, pay ৳1,350'));
    await _settle(t);
    await t.tap(_control('Skip'));
    await _settle(t);
    await _slideAndPin(t);
    expect(find.text('Payment successful'), findsOneWidget);
    expect(find.text('DPDC · Postpaid'), findsOneWidget);
    expect(find.text('Account 1023 4471'), findsOneWidget);
    // A fetched bill: who and which month, above the transaction ID.
    expect(find.text('Customer'), findsOneWidget);
    expect(find.text('Bill month'), findsOneWidget);
    expect(t.getRect(find.text('Bill month')).top, lessThan(t.getRect(find.text('Transaction ID')).top));
    // A bill (not a card) is saved, not starred: "Save this bill" goes to Saved bills.
    // The receipt header makes the card taller: scroll to the button, as a person would.
    await t.ensureVisible(_control('Save this bill'));
    await _settle(t);
    await t.tap(_control('Save this bill'));
    await _settle(t);
    expect(find.text('What should we call it?'), findsOneWidget); // the nickname sheet
    await t.tap(_control('Save'));
    await _settle(t);
    expect(_all('Saved'), findsOneWidget);
    expect(_all('Save this bill'), findsNothing);
    await t.pump(const Duration(seconds: 3));
    await t.tap(_control('Saved'));
    await t.pump();
    expect(_all('Save this bill'), findsOneWidget);
  });

  testWidgets('the code sheet sits above the keyboard, not behind it', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    t.view.viewInsets = const FakeViewPadding(bottom: 336); // the number keyboard
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: Builder(
          builder: (context) => Center(
            child: TextButton(onPressed: () => showOtpSheet(context), child: const Text('open')),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await _settle(t);
    final sheet = t.getRect(find.byType(OtpSheet));
    expect(sheet.bottom, lessThanOrEqualTo(844 - 336));
    expect(sheet.top, greaterThan(59)); // and whole, under the status bar
    // Close it so its resend timer stops.
    Navigator.of(t.element(find.byType(OtpSheet))).pop();
    await _settle(t);
  });
}
