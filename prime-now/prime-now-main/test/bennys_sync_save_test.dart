import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/contacts/bennys_save.dart';
import 'package:prime_now/features/contacts/contacts_data.dart';

Widget host(Widget w) => MaterialApp(theme: PNTheme.dark(), home: w);

void main() {
  testWidgets('bank transfer: name, then mobile number is required', (t) async {
    final all = <Contact>[];
    const a = ContactAccount(kind: AccountKind.bank, title: 'BRAC Bank', number: '1501009900112233');
    await t.pumpWidget(host(SaveToBennysScreen(item: (account: a, name: 'KARIM UDDIN'), all: all)));
    await t.tap(find.text('Someone new'));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('What’s their name?'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Next'));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('What’s Karim’s mobile number?'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('phone')), '0171');
    await t.pump();
    expect(find.textContaining('(4/11)'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('phone')), '01711000222');
    await t.pump();
    final create = find.byWidgetPredicate((w) => w is PNPrimaryCircle && w.label == 'Create Benny');
    expect(t.widget<PNPrimaryCircle>(create).onTap, isNotNull);
    await t.tap(create);
    await t.pump(const Duration(milliseconds: 500));
    expect(all.single.phone, '01711000222');
    expect(all.single.name, 'Karim Uddin');
  });

  testWidgets('wallet transfer: the wallet number is offered', (t) async {
    final all = <Contact>[];
    const a = ContactAccount(kind: AccountKind.wallet, title: 'bKash', number: '01911334455');
    await t.pumpWidget(host(SaveToBennysScreen(item: (account: a, name: 'SHUVO AHMED'), all: all)));
    await t.tap(find.text('Someone new'));
    await t.pump(const Duration(milliseconds: 600));
    await t.tap(find.bySemanticsLabel('Next'));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('We filled in their bKash number'), findsOneWidget);
    final create = find.byWidgetPredicate((w) => w is PNPrimaryCircle && w.label == 'Create Benny');
    expect(t.widget<PNPrimaryCircle>(create).onTap, isNotNull);
    await t.tap(create);
    await t.pump(const Duration(milliseconds: 500));
    expect(all.single.phone, '01911334455');
  });
}
