import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/features/buddy/buddy_data.dart';
import 'package:prime_now/features/buddy/nova/nova_orb.dart';
import 'package:prime_now/features/buddy/nova/nova_sheet.dart';

void main() {
  testWidgets('Nova opens on the welcome, sends a message and shows the reply', (tester) async {
    final c = BuddyController(firstName: 'Tasnim');
    addTearDown(c.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => openNovaSheet(context, controller: c, openFlow: (_, _) async => null),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    // The orb never stops moving, so pump a fixed time instead of settling.
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.textContaining('Hi Tasnim,', findRichText: true), findsOneWidget);
    expect(find.byType(NovaOrb), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('nova-field')), 'qwerty');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('qwerty'), findsOneWidget);
    expect(tester.widget<NovaOrb>(find.byType(NovaOrb)).mood, NovaMood.thinking);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1)); // the reply writes itself
    expect(find.textContaining('I’m not sure I’ve got that yet'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('Hi Tasnim,', findRichText: true), findsNothing);
    expect(c.open, hasLength(1)); // the unfinished chat is kept
  });

  testWidgets('A person takes over: Nova sleeps in the header, the person tops the sheet, Back to Nova', (tester) async {
    final c = BuddyController(firstName: 'Tasnim');
    addTearDown(c.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => openNovaSheet(context, controller: c, openFlow: (_, _) async => null),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.text('Talk to a person').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Connect me'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    NovaMood mood() => tester.widget<NovaOrb>(find.byType(NovaOrb)).mood;
    expect(mood(), NovaMood.happy); // the nod
    await tester.pump(const Duration(seconds: 1));
    expect(mood(), NovaMood.asleep);
    expect(find.text('Connecting…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300)); // the queue moves up: no second nod
    expect(mood(), NovaMood.asleep);

    await tester.pump(const Duration(milliseconds: 1200)); // joined
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('${c.agentName} · Support'), findsOneWidget);
    expect(find.bySemanticsLabel('Typing'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1)); // the greeting
    expect(find.bySemanticsLabel('Typing'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Back to Nova'));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.textContaining('Hi Tasnim,', findRichText: true), findsOneWidget);
    expect(mood(), isNot(NovaMood.asleep));
    expect(c.open, hasLength(1)); // the person chat stays open
  });

  testWidgets('Nova answers hello and shows its thinking steps first', (tester) async {
    final c = BuddyController(firstName: 'Tasnim');
    addTearDown(c.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => openNovaSheet(context, controller: c, openFlow: (_, _) async => null),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.enterText(find.byKey(const ValueKey('nova-field')), 'hi');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Thinking'), findsOneWidget);
    expect(find.text('Reading your message'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(seconds: 2)); // the reply writes itself
    expect(find.textContaining('I’m Nova, your banking assistant'), findsOneWidget);
    expect(find.text('Nova'), findsOneWidget); // the pill is back to the name
  });
}
