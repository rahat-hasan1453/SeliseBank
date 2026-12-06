import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/features/home/frost_sections.dart';
import 'package:prime_now/features/onboarding/opening_pending.dart';

void main() {
  testWidgets('the finish-opening block shows the next skipped step and the checklist opens', (tester) async {
    tester.view.physicalSize = const Size(402, 874) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    String? resumed = 'unset';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: OpeningHero(pending: {'NID', 'Details'}, resume: (s) => resumed = s)),
    ));
    expect(find.text('Next: NID · about 4 min left'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);
    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();
    expect(find.text('Resume at NID'), findsOneWidget);
    expect(find.text('5 of 7 done'), findsOneWidget); // 7 - 2 skipped
    await tester.tap(find.text('Resume at NID'));
    await tester.pumpAndSettle();
    expect(resumed, 'NID');
  });

  testWidgets('locked Home shows empty cards and income/expense, not demo data', (tester) async {
    tester.view.physicalSize = const Size(402, 2400) * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: FrostSections(balance: 970800, hidden: false, onToggleHidden: () {}, onTap: (_) {}, locked: true),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('No card yet'), findsOneWidget);
    expect(find.text('No income or spending yet this month'), findsOneWidget);
    expect(find.text('Groceries'), findsNothing);
  });
}
