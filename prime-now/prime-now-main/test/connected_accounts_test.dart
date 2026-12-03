import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/addmoney/add_money_data.dart' show AddMoneyBook;
import 'package:prime_now/features/contacts/contacts_data.dart';
import 'package:prime_now/features/contacts/contacts_screen.dart';
import 'package:prime_now/features/topup/topup_data.dart' show mockTopUpFavorites, mockTopUpRecent;
import 'package:prime_now/features/transactions/data/transactions.dart' show mockTransactions;
import 'package:prime_now/features/transfer/account_directory.dart';
import 'package:prime_now/features/transfer/qr_scanner.dart' show sampleQr;
import 'package:prime_now/features/transfer/transfer_data.dart';
import 'package:prime_now/features/transfer/transfer_screen.dart';
import 'package:prime_now/features/upcoming/upcoming_data.dart' show PayKind, seedSchedules;
import 'package:prime_now/brand/brand_config.dart';

/// Connected dummy data: every account number belongs to one person across
/// the app, the lookup answers with that person, and a Prime NOW / Prime
/// Bank number that's nobody's says so ("No Prime NOW account found").

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _all(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label)).last;

Future<void> _type(WidgetTester t, String text) async {
  await t.showKeyboard(find.byType(TextField).last);
  t.testTextInput.updateEditingValue(TextEditingValue(text: text));
  await t.pump();
}

Future<void> _continue(WidgetTester t) async {
  await t.tap(find.widgetWithText(PNButton, 'Continue'));
  await _settle(t);
}

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
}

Future<void> _bennys(WidgetTester t) async {
  _phone(t);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: ContactsScreen(book: AddMoneyBook.sample()),
    ),
  );
  await _settle(t);
}

/// Whether [person] is how the app's people name the holder of [number].
bool _isHolder(String number, String person) {
  final h = accountDirectory[digitsOf(number)];
  if (h == null) return false;
  final p = person.toLowerCase();
  return h.name.toLowerCase() == p || h.aka.any((a) => a.toLowerCase() == p);
}

void main() {
  group('the lookup', () {
    test('answers with the holder: Farhan, Nadia, you; nobody for …1110', () {
      expect(accountHolder('2901229004219', primeNow), 'FARHAN KABIR');
      expect(accountHolder('2901 2230 0044 1', primeNow), 'NADIA ISLAM');
      expect(accountHolder('290122309621', primeNow), 'MARIAH KHATUN');
      expect(accountHolder('2118214066304', ownBank), 'MD. SHAFAYAT ISLAM');
      expect(accountHolder('2901229911110', primeNow), isNull);
      expect(accountHolder('2118214011110', ownBank), isNull);
    });

    test('an unknown number has a steady name that no one in the app uses', () {
      final a = accountHolder('01689998769', bkash);
      expect(a, isNotNull);
      expect(accountHolder('01689998769', bkash), a); // the same every time
      expect(accountHolder('017119991110', bkash), isNotNull); // …1110 is only for ${Brand.app} / ${Brand.bank}
      final everyone = accountDirectory.values.map((h) => h.name).toSet();
      expect(everyone.contains(a), isFalse);
    });

    test('the lookup keeps its 350 ms', () async {
      final sw = Stopwatch()..start();
      expect(await lookupName('2901229004219', primeNow), 'FARHAN KABIR');
      expect(sw.elapsedMilliseconds, greaterThanOrEqualTo(340));
    });
  });

  test('you are Mariah Khatun everywhere: no old names or second ${Brand.app} account in lib', () {
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final s = f.readAsStringSync();
      for (final old in ['Turjo', 'TURJO', 'ANUVOB', '2901223004397']) {
        expect(s.contains(old), isFalse, reason: '${f.path}: $old');
      }
    }
  });

  test('no account number belongs to two people anywhere in the mock data', () {
    final uses = <String, Set<String>>{};
    void use(String number, String person, String where) {
      final d = digitsOf(number);
      expect(_isHolder(d, person), isTrue, reason: '$where: $person ↔ $d ${accountDirectory[d]?.name}');
      uses.putIfAbsent(d, () => {}).add(accountDirectory[d]!.name);
    }

    for (final c in devContacts()) {
      for (final a in c.accounts) {
        if (a.kind == AccountKind.card) continue; // card numbers aren't accounts
        use(a.number, c.name, 'Benny ${c.name}');
      }
    }
    for (final f in [...mockFavorites, ...mockRecent]) {
      use(f.account, f.name, 'Transfer');
    }
    for (final s in AddMoneyBook.sample().accounts) {
      use(s.number, 'MARIAH KHATUN', 'Add Money');
    }
    for (final x in mockTransactions()) {
      if (!['Transfer', 'bKash', 'Nagad'].contains(x.channel)) continue;
      use(x.fullId, x.name, 'Transactions');
    }
    for (final p in seedSchedules((y, m, d) => DateTime(y, m, d))) {
      if (p.kind == PayKind.transfer) use(p.account!, p.name, 'Upcoming');
    }
    // The scanner's sample QR: a Prime Bank customer, not you.
    final qr = Uri.parse(sampleQr).queryParameters;
    use(qr['ac']!, qr['name']!, 'QR sample');
    for (final p in [...mockTopUpFavorites, ...mockTopUpRecent]) {
      // A top-up number that's also a wallet account is the same person's.
      if (accountDirectory.containsKey(p.number)) use(p.number, p.name, 'Top Up');
    }
    for (final e in uses.entries) {
      expect(e.value.length, 1, reason: '${e.key}: ${e.value}');
    }
    // Your own accounts are never anyone else's.
    for (final mine in ['290122309621', '2118214035267']) {
      expect(accountDirectory[mine]!.aka, contains('Mariah Khatun'), reason: mine);
    }
  });

  group('My Bennys', () {
    testWidgets('Farhan’s own ${Brand.app} again: already saved under Farhan', (t) async {
      await _bennys(t);
      await t.tap(_startsWith('Farhan Kabir'));
      await _settle(t);
      await t.tap(_startsWith('Add an account'));
      await _settle(t);
      await t.tap(_all('Bank account').last);
      await _settle(t);
      await _type(t, '2901229004219');
      expect(find.text('This account is already saved under Farhan'), findsOneWidget);
    });

    testWidgets('a number that isn’t anyone’s: No ${Brand.app} account found; Edit number keeps it', (t) async {
      await _bennys(t);
      await t.tap(_startsWith('Imran Talukdar'));
      await _settle(t);
      await t.tap(_all('Bank account').last);
      await _settle(t);
      await _type(t, '2901229911110');
      await _continue(t);
      await t.tap(_all('${Brand.app}').first);
      await _settle(t);
      expect(find.text('Is this the right person?'), findsOneWidget);
      expect(find.text('No ${Brand.app} account found'), findsOneWidget);
      expect(find.text('2901 2299 1111 0 isn’t a ${Brand.app} account. Check the number with Imran.'), findsOneWidget);
      expect(find.text('Yes, save it'), findsNothing);
      await t.tap(find.widgetWithText(PNButton, 'Edit number'));
      await _settle(t);
      expect(find.text('What’s the account number?'), findsOneWidget);
      expect(find.text('2901 2299 1111 0'), findsWidgets);
    });

    testWidgets('editing to such a number: the panel in the name’s place, Save off, Edit number', (t) async {
      await _bennys(t);
      await t.tap(_startsWith('Farhan Kabir'));
      await _settle(t);
      final row = find.byWidgetPredicate(
        (w) => w is PNPressable && (w.semanticLabel ?? '').startsWith('${Brand.app}, 2901'),
      );
      await t.scrollUntilVisible(row, 120, scrollable: find.byType(Scrollable).first);
      await t.pump();
      await t.longPress(row.first);
      await _settle(t);
      await t.tap(find.text('Edit account'));
      await _settle(t);
      await t.tap(_startsWith('Account number:'));
      await _settle(t);
      await _type(t, '2901229911110');
      await _continue(t);
      expect(find.text('No ${Brand.app} account found'), findsOneWidget);
      expect(find.text('2901 2299 1111 0 isn’t a ${Brand.app} account. Check the number with Farhan.'), findsOneWidget);
      expect(t.widget<PNButton>(find.widgetWithText(PNButton, 'Save changes')).onPressed, isNull);
      await t.tap(find.widgetWithText(PNButton, 'Edit number'));
      await _settle(t);
      expect(find.text('What’s the account number?'), findsOneWidget);
    });
  });

  testWidgets('Transfer: Is this the right person? says no account found; Edit number keeps the number', (t) async {
    _phone(t);
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: const TransferScreen()));
    await _settle(t);
    await t.showKeyboard(find.byType(TextField));
    t.testTextInput.updateEditingValue(const TextEditingValue(text: '2901229911110'));
    await t.pump();
    await t.tap(_startsWith('Send to 2901 2299 1111 0'));
    await _settle(t);
    // Prime NOW accounts are Prime Bank's: "Another bank" no longer lists it.
    await t.tap(_startsWith('${Brand.bank} account'));
    await _settle(t);
    expect(find.text('Is this the right person?'), findsOneWidget);
    expect(find.text('No ${Brand.bank} account found'), findsOneWidget);
    expect(find.text('2901 2299 1111 0 isn’t a ${Brand.bank} account. Check the number and try again.'), findsOneWidget);
    await t.tap(find.widgetWithText(PNButton, 'Edit number'));
    await _settle(t);
    // Back at "Whom are you sending to?" with the number in the field (its card shows).
    expect(_all('Send to 2901 2299 1111 0, choose how'), findsOneWidget);
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '2901 2299 1111 0');
  });
}
