import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/brand/brand_config.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/beneficiary/frost_bene_add_page.dart';
import 'package:prime_now/features/beneficiary/frost_bene_data.dart';
import 'package:prime_now/features/beneficiary/frost_bene_page.dart';
import 'package:prime_now/features/transfer/frost/frost_bank_directory.dart';
import 'package:prime_now/features/transfer/frost/frost_other_steps.dart';
import 'package:prime_now/features/transfer/frost/frost_transfer_data.dart';

void main() {
  setUp(frostBenes.reset);

  test('store: kinds, favourites first, find, add and remove', () {
    final own = frostBenes.ofKind(BeneKind.own);
    expect(own.first.fav, isTrue);
    expect(own.last.fav, isFalse);
    expect(frostBenes.ofKind(BeneKind.card), isNotEmpty);
    expect(frostBenes.find(BeneKind.own, '102144670912')?.name, 'Sonia Khan');

    final before = frostSaved.length;
    final b = frostBenes.add(
      const FrostBene(id: 'x', kind: BeneKind.own, name: 'Test Person', number: '5550001112223'),
    );
    expect(frostSaved.length, before + 1); // Fund Transfer's saved list reads the store
    frostBenes.remove(b);
    expect(frostSaved.length, before);
  });

  test('card beneficiaries show only the last four digits', () {
    final c = frostBenes.ofKind(BeneKind.card).first;
    expect(c.person.accountLabel, '•••• ${c.number.substring(12)}');
    expect(c.line, isNot(contains(c.number)));
  });

  Future<void> pump(WidgetTester t, Widget page) async {
    t.view.physicalSize = const Size(402, 874);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: PNTheme.dark(skin: PNSkin.blue), home: page));
    await t.pump(const Duration(milliseconds: 400));
  }

  testWidgets('page: tabs, search and the detail sheet', (t) async {
    await pump(t, const FrostBenePage());
    expect(find.text('Beneficiaries'), findsOneWidget);
    for (final k in BeneKind.values) {
      expect(find.text(k.tab), findsOneWidget);
    }
    expect(find.text('Sonia Khan'), findsOneWidget);
    expect(find.text('FAVOURITES'), findsOneWidget);

    await t.tap(find.text('Wallets'));
    await t.pumpAndSettle();
    expect(find.text('Ammu'), findsOneWidget); // nickname comes first
    await t.enterText(find.byType(TextField), 'nagad');
    await t.pump();
    expect(find.text('Nabila Islam'), findsOneWidget);
    expect(find.text('Ammu'), findsNothing);

    await t.tap(find.text('Nabila Islam'));
    await t.pumpAndSettle();
    expect(find.text('Send money'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Remove'), findsOneWidget);
  });

  testWidgets('add: our bank finds the name, then OTP is asked', (t) async {
    await pump(t, const FrostBeneAddPage(kind: BeneKind.own));
    // The type is always the first question, even when opened from a tab.
    expect(find.text('What are you adding?'), findsOneWidget);
    for (final k in BeneKind.values) {
      expect(find.text(k.noun), findsOneWidget);
    }
    await t.tap(find.text(BeneKind.own.noun));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Their ${Brand.bank} account'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '102144670912');
    await t.pump();
    expect(find.text('Already saved as Sonia Khan.'), findsOneWidget);

    await t.enterText(find.byType(TextField).first, '3221448870');
    await t.pump();
    expect(find.text('Shafiq Rahman'), findsOneWidget);
    await t.tap(find.text('Continue'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Check and save'), findsOneWidget);
    await t.tap(find.text('Confirm & verify'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text("Confirm it's you"), findsOneWidget);
    expect(find.textContaining('then tap Save'), findsOneWidget);
  });

  testWidgets('add other bank: one details step, the bank is an input', (t) async {
    await pump(t, const FrostBeneAddPage(kind: BeneKind.otherBank));
    await t.tap(find.text(BeneKind.otherBank.noun));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Their account details'), findsOneWidget);
    expect(find.text('Select bank'), findsOneWidget);
    expect(find.text('Pick a bank first'), findsOneWidget);
    expect(find.text('Bank'), findsNothing); // no separate bank step in the trail
    await t.tap(find.text('Select bank'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('YOUR BANKS'), findsOneWidget);
    await t.tap(find.text('BRAC').first);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('BRAC Bank'), findsOneWidget);
    expect(find.text('Pick a bank first'), findsNothing);
  });

  test('your banks: saved + sent counts, BRAC first, popular fills the row', () {
    final top = frostBankShortcuts();
    expect(top.yours, isTrue);
    expect(top.banks.length, 4);
    expect(top.banks.first.name, 'BRAC Bank'); // 4 transfers in the demo history

    final none = frostBankShortcuts(history: const []);
    // Without history only the three saved other-bank accounts count.
    expect(none.banks.take(3).map((b) => b.name).toSet(), {'City Bank', 'Eastern Bank', 'Dutch-Bangla Bank'});
    expect(none.banks.length, 4);
  });

  test('branch suggestions: by name or routing number', () {
    final brac = frostAllBanks.firstWhere((b) => b.name == 'BRAC Bank');
    expect(frostBranchSuggestions(brac, ''), isEmpty);
    expect(frostBranchSuggestions(brac, 'gul').map((b) => b.name), containsAll(['Gulshan Avenue', 'Gulshan 1']));
    expect(frostBranchSuggestions(brac, 'chatto').first.name, 'Agrabad, Chattogram');
    final r = frostBranchIn(brac, 'Uttara').routing;
    expect(r.length, 9);
    expect(frostBranchSuggestions(brac, r).single.name, 'Uttara');
  });

  testWidgets('which bank: your banks row, search, no match', (t) async {
    await pump(t, Scaffold(body: FrostBankPickStep(onPick: (_) {})));
    expect(find.text('YOUR BANKS'), findsOneWidget);
    expect(find.text('BRAC'), findsOneWidget); // tile label
    await t.enterText(find.byType(TextField), 'bank a');
    await t.pump();
    expect(find.text('YOUR BANKS'), findsNothing);
    expect(find.text('1 FOUND'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'zzz');
    await t.pump();
    expect(find.text('No bank found'), findsOneWidget);
  });

  testWidgets('other bank: account number opens only after a branch is picked', (t) async {
    final brac = frostAllBanks.firstWhere((b) => b.name == 'BRAC Bank');
    FrostBranch? branch;
    final acct = TextEditingController(), name = TextEditingController();
    await pump(
      t,
      Scaffold(
        body: StatefulBuilder(
          builder: (c, set) => FrostAccountDetailsStep(
            bank: brac,
            account: acct,
            name: name,
            branch: branch,
            onBranch: (b) => set(() => branch = b),
            onChanged: () {},
            onChangeBank: () {},
          ),
        ),
      ),
    );
    TextField field(String hint) => t.widget<TextField>(
      find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == hint),
    );
    expect(field('Pick the branch first').enabled, isFalse);
    await t.enterText(find.byType(TextField).first, 'dhan');
    await t.pump();
    expect(find.text('Dhanmondi'), findsOneWidget); // a suggestion, not a list
    await t.tap(find.text('Dhanmondi'));
    await t.pump();
    expect(branch?.name, 'Dhanmondi');
    expect(field('e.g. 15010099007126').enabled, isTrue);

    await t.pump();
    await t.tap(find.byType(TextField).first);
    await t.pump();
    await t.enterText(find.byType(TextField).first, 'Dhanmond');
    await t.pump();
    expect(branch, isNull); // editing the branch clears it and locks the account again
  });
}
