import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/feedback/feedback_data.dart';
import 'package:prime_now/features/feedback/feedback_screen.dart';
import 'package:prime_now/features/feedback/feedback_widget.dart';
import 'package:prime_now/features/feedback/submission_screen.dart';
import 'package:prime_now/features/settings/settings_data.dart' show AppRelease;
import 'package:prime_now/features/transfer/transfer_keypad.dart' show SlideToSend;
import 'package:prime_now/brand/brand_config.dart';

final _now = DateTime(2026, 10, 18, 10);

Future<void> _settle(WidgetTester t, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _pump(WidgetTester t, Widget child) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(theme: PNTheme.dark(), home: child));
  await _settle(t);
}

Finder _pressable(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label)).last;

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.tap(f);
  await _settle(t);
}

Future<void> _slide(WidgetTester t) async {
  await t.drag(
    find.descendant(of: find.byType(SlideToSend), matching: find.byType(GestureDetector)).first,
    const Offset(400, 0),
  );
  await _settle(t);
}

FeedbackBook _book({bool demo = true}) => FeedbackBook(demo: demo, clock: () => _now);

void main() {
  group('data', () {
    test('two kinds, newest first; every status is the bank’s "Submitted"', () {
      final b = _book();
      expect(b.of(SubmissionKind.complaint).map((s) => s.id), [
        'CM739142718493',
        'CM387081497916',
        'CM027543581446',
        'CM116524817890',
      ]);
      expect(b.of(SubmissionKind.feedback).single.id, 'FB241921438706');
      expect(b.submissions.map((s) => s.status).toSet(), {'Submitted'});
      expect(submittedLine(DateTime(2026, 8, 20, 13, 21)), '20 Aug, 13:21');
    });

    test('a new submission gets a CM or FB ID with 12 digits', () {
      final b = _book(demo: false);
      final c = b.submit(
        kind: SubmissionKind.complaint,
        category: 'Card',
        sub: 'Card PIN',
        reason: 'PIN not working',
        text: 'PIN fails at the ATM',
      );
      final f = b.submit(kind: SubmissionKind.feedback, category: 'App experience', text: 'Love the widgets');
      expect(c.id, matches(RegExp(r'^CM\d{12}$')));
      expect(f.id, matches(RegExp(r'^FB\d{12}$')));
      expect(c.id.substring(2), isNot(f.id.substring(2)));
      expect(c.status, 'Submitted');
    });

    test('attachments: one image, 5 MB at most', () {
      expect(attachmentError((name: 'a.HEIC', mb: 2)), isNull);
      expect(attachmentError((name: 'a.avif', mb: 5)), isNull);
      expect(attachmentError((name: 'a.pdf', mb: 1)), contains('isn’t an image'));
      expect(attachmentError((name: 'a.png', mb: 7.8)), contains('over 5 MB'));
      expect(attachTypes.length, 12);
    });

    test('MOCK tree: every complaint category has 2–4 sub-categories with 3–5 reasons', () {
      expect(complaintTree.keys, [
        'FD or DPS',
        'Payment or Bill Issues',
        'Add Money (From MFS)',
        'Fund Transfer',
        'Card',
        'Account',
        'Other',
      ]);
      for (final MapEntry(:key, :value) in complaintTree.entries) {
        if (key == 'Other') continue;
        expect(value.length, inInclusiveRange(2, 4), reason: key);
        for (final r in value.values) {
          expect(r.length, inInclusiveRange(3, 5), reason: key);
        }
      }
      expect(feedbackCategories.length, 6);
    });

    test('Feedback & Support offers S, M and L', () {
      expect(widgetSizesFor(PNApp.support), [TileSize.s, TileSize.m, TileSize.l]);
      expect(PNApp.support.label, 'Feedback & Support');
    });
  });

  testWidgets('hub: two ways in; Complaints | Feedback, complaints first; copy; empty', (t) async {
    final copied = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (c) async {
        if (c.method == 'Clipboard.setData') copied.add((c.arguments as Map)['text'] as String);
        return null;
      },
    );
    final b = _book();
    await _pump(t, FeedbackScreen(book: b));
    expect(find.text('How can we help?'), findsOneWidget);
    expect(find.text('Share feedback'), findsOneWidget);
    expect(find.text('Raise a complaint'), findsOneWidget);
    expect(find.text('Report a problem'), findsNothing);
    expect(find.text('All'), findsNothing);
    expect(find.text('20 Aug, 13:21'), findsOneWidget);
    expect(find.text('Submitted'), findsNWidgets(4));
    await _tap(t, _pressable('Copy CM739142718493'));
    expect(copied.single, 'CM739142718493');
    expect(find.text('Copied'), findsOneWidget);
    await _tap(t, _pressable('Feedback'));
    expect(find.text('FB241921438706'), findsOneWidget);
    expect(find.text('20 Aug, 13:20'), findsOneWidget);
    b.submissions.removeWhere((s) => s.kind == SubmissionKind.feedback);
    await _tap(t, _pressable('Complaints'));
    await _tap(t, _pressable('Feedback'));
    expect(find.text('No feedback yet'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets(
    'complaint: category, sub-category, reason, describe (short, 255), image (fails, then ok), review, submit',
    (t) async {
      final b = _book();
      await _pump(t, FeedbackScreen(book: b));
      await _tap(t, _pressable('Raise a complaint'));
      expect(find.text('What is it about?'), findsOneWidget);
      await _tap(t, _pressable('Payment or Bill Issues'));
      expect(find.text('Which one?'), findsOneWidget);
      await _tap(t, _pressable('Electricity bill'));
      expect(find.text('What went wrong?'), findsOneWidget);
      expect(find.text('Pick the closest reason.'), findsOneWidget);
      await _tap(t, _pressable('Money deducted, bill not paid'));

      expect(find.text('Tell us what happened'), findsOneWidget);
      expect(find.text('Never share your PIN, OTP or password.'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Hi');
      await _tap(t, _pressable('Send'));
      expect(find.text('Add a few words so we can help'), findsOneWidget);
      expect(find.text('2 / 255'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'x' * 300);
      await t.pump();
      expect(find.text('255 / 255'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Paid DPDC ৳2,410 on 18 Oct, still shows due.');
      await _tap(t, _pressable('Send'));

      expect(find.text('Add a screenshot?'), findsOneWidget);
      await _tap(t, _pressable('Choose from photos'));
      await _tap(t, _pressable('Receipt.pdf'));
      expect(find.textContaining('isn’t an image'), findsOneWidget);
      expect(find.text('Add a screenshot?'), findsOneWidget);
      await _tap(t, _pressable('Your latest screenshot'));

      expect(find.text('Ready to submit'), findsOneWidget);
      expect(find.text('Payment or Bill Issues · Electricity bill'), findsOneWidget);
      expect(find.text('44 / 255'), findsOneWidget);
      expect(find.text('Screenshot.png · 1.2 MB'), findsOneWidget);
      expect(find.textContaining('You’ll get a complaint ID'), findsOneWidget);
      expect(find.text('Slide to submit'), findsOneWidget);
      await _slide(t);

      expect(find.text('Complaint received'), findsOneWidget);
      final sent = b.submissions.last;
      expect(sent.reason, 'Money deducted, bill not paid');
      expect(sent.attachment?.name, 'Screenshot.png');
      expect(find.textContaining(sent.id, findRichText: true), findsOneWidget);
      await _tap(t, _pressable('View submission'));
      expect(find.byType(SubmissionScreen), findsOneWidget);
      expect(find.text('Electricity bill · Money deducted, bill not paid'), findsOneWidget);
    },
  );

  testWidgets('feedback: category, describe, skip the image, submit; Done back to the hub on Feedback', (t) async {
    final b = _book();
    await _pump(t, FeedbackScreen(book: b));
    await _tap(t, _pressable('Share feedback'));
    await _tap(t, _pressable('App experience'));
    expect(find.text('Tell us more'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'Let me pin Bill pay to the Dock');
    await _tap(t, _pressable('Send'));
    await _tap(t, _pressable('Skip'));
    expect(find.text('Nothing'), findsOneWidget);
    expect(find.textContaining('You’ll get a feedback ID'), findsOneWidget);
    await _slide(t);
    expect(find.text('Thanks, we got it'), findsOneWidget);
    expect(find.textContaining('Feedback ID', findRichText: true), findsOneWidget);
    await _tap(t, _pressable('Done'));
    expect(find.text('How can we help?'), findsOneWidget);
    expect(find.text('App experience'), findsOneWidget); // on the Feedback tab, newest first
  });

  testWidgets('detail: read only, no reply field', (t) async {
    final b = _book();
    await _pump(t, SubmissionScreen(submission: b.byId('CM387081497916')!));
    expect(find.text('Complaint'), findsWidgets);
    expect(find.text('Payment or Bill Issues'), findsOneWidget);
    expect(find.text('Submitted'), findsOneWidget);
    expect(find.text('We’re reviewing this. Any update will show here.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await _tap(t, _pressable('Attachment Screenshot.png'));
    expect(find.text('1.2 MB'), findsOneWidget);
  });

  testWidgets('after a flow: Share feedback lands on Describe with the category pinned', (t) async {
    await _pump(
      t,
      FeedbackScreen(book: _book(), start: SubmissionKind.feedback, category: flowCategories['Add Money']!.feedback),
    );
    expect(find.text('Tell us more'), findsOneWidget);
    expect(find.text('Add Money'), findsOneWidget);
  });

  testWidgets('after Top up: Something went wrong lands on the reason, Mobile top up set', (t) async {
    final c = flowCategories['Top up']!;
    await _pump(t, FeedbackScreen(book: _book(), start: SubmissionKind.complaint, category: c.complaint, sub: c.sub));
    expect(find.text('What went wrong?'), findsOneWidget);
    expect(find.text('Mobile top up'), findsOneWidget);
    expect(find.text('Money deducted, no top up'), findsOneWidget);
  });

  group('widget v3: data', () {
    final t0 = DateTime(2026, 10, 18, 10);
    var now = t0;
    FeedbackBook book({bool demo = false}) => FeedbackBook(demo: demo, clock: () => now);
    setUp(() => now = t0);

    test('the card: after a flow, then the latest submission, then the default', () {
      final b = book();
      expect(b.card, FeedbackCard.empty);
      b.submit(kind: SubmissionKind.feedback, category: 'Other', text: 'Nice app');
      expect(b.card, FeedbackCard.latest);
      b.noteCompleted('Add Money');
      expect(b.card, FeedbackCard.afterFlow);
      expect(b.justUsed, 'Add Money');
    });

    test('after a flow: within 30 minutes, once per feature per 30 days', () {
      final b = book();
      b.noteCompleted('Top up');
      now = t0.add(const Duration(minutes: 12));
      expect(b.justUsed, 'Top up');
      now = t0.add(const Duration(minutes: 31));
      expect(b.justUsed, isNull);
      b.noteCompleted('Top up');
      b.dismissCheck();
      now = t0.add(const Duration(days: 10));
      b.noteCompleted('Top up');
      expect(b.justUsed, isNull); // handled in the last 30 days
      now = t0.add(const Duration(days: 31));
      b.noteCompleted('Top up');
      expect(b.justUsed, 'Top up');
      b.noteCompleted('Settings');
      expect(b.justUsed, isNull); // not a checked flow
    });

    test('dev: Empty hides the submissions; Latest with none falls back', () {
      final b = book(demo: true)..force(FeedbackCard.empty);
      expect(b.shown, isEmpty);
      expect(b.card, FeedbackCard.empty);
      final none = book()..force(FeedbackCard.latest);
      expect(none.card, FeedbackCard.empty);
    });
  });

  group('widget', () {
    Future<List<String?>> pumpW(WidgetTester t, TileSize size, FeedbackBook b) async {
      final opened = <String?>[];
      await _pump(
        t,
        Scaffold(
          body: Center(
            child: SizedBox(
              width: size == TileSize.s ? 170 : 358,
              height: size == TileSize.l ? 380 : 170,
              child: FeedbackWidget(size: size, book: b, open: ([a]) => opened.add(a)),
            ),
          ),
        ),
      );
      return opened;
    }

    tearDown(() => AppRelease.override = null);

    testWidgets('S empty: the prompt opens the hub', (t) async {
      final opened = await pumpW(t, TileSize.s, _book(demo: false));
      expect(find.text('Share an idea or a complaint'), findsOneWidget);
      await t.tap(find.text('Feedback'));
      expect(opened.single, isNull);
    });

    testWidgets('S: the last submission, short ID and date, the pill', (t) async {
      await pumpW(t, TileSize.s, _book());
      expect(find.text('Last: FD or DPS'), findsOneWidget);
      expect(find.text('CM…8493 · 20 Aug'), findsOneWidget);
      expect(find.text('Submitted'), findsOneWidget);
    });

    testWidgets('M default: the alpha prompt; released drops alpha', (t) async {
      final opened = await pumpW(t, TileSize.m, _book(demo: false));
      expect(find.text(alphaTag), findsOneWidget);
      expect(find.text('${Brand.app} is in alpha. Tell us what to fix or improve.'), findsOneWidget);
      await t.tap(_pressable('Raise complaint'));
      expect(opened.last, FeedbackAction.complain);
      AppRelease.override = false;
      await pumpW(t, TileSize.m, _book(demo: false));
      expect(find.text(alphaTag), findsNothing);
      expect(find.text('Tell us what to fix or improve.'), findsOneWidget);
    });

    testWidgets('M latest: the row opens its detail; See all the hub', (t) async {
      final opened = await pumpW(t, TileSize.m, _book());
      expect(find.text('CM739142718493 · Complaint · 20 Aug'), findsOneWidget);
      expect(find.textContaining('matured'), findsNothing); // never the description
      await t.tap(_pressable('FD or DPS, Submitted'));
      expect(opened.last, FeedbackAction.submission('CM739142718493'));
      await t.tap(_pressable('See all'));
      expect(opened.last, isNull);
    });

    testWidgets('M after a flow: both buttons open the flow and count as handled', (t) async {
      final b = _book()..noteCompleted('Add Money');
      final opened = await pumpW(t, TileSize.m, b);
      expect(find.text('Just used Add Money?'), findsOneWidget);
      await t.tap(_pressable('Something went wrong'));
      expect(opened.last, FeedbackAction.fromFlow(SubmissionKind.complaint, 'Add Money'));
      await t.pump();
      expect(b.justUsed, isNull);
      expect(find.text('Just used Add Money?'), findsNothing);
    });

    testWidgets('L: two ways in, the last three, newest first', (t) async {
      final opened = await pumpW(t, TileSize.l, _book());
      expect(find.text('Formal, tracked'), findsOneWidget);
      expect(find.text('CM739142718493 · Complaint · 20 Aug'), findsOneWidget);
      expect(find.text('FB241921438706 · Feedback · 20 Aug'), findsOneWidget);
      expect(find.text('CM387081497916 · Complaint · 13 Aug'), findsOneWidget);
      expect(find.text('Submitted'), findsNWidgets(3));
      await t.tap(_pressable('Raise a complaint'));
      expect(opened.last, FeedbackAction.complain);
    });

    testWidgets('L empty', (t) async {
      await pumpW(t, TileSize.l, _book(demo: false));
      expect(find.text('Nothing submitted yet. What you send shows here with its ID.'), findsOneWidget);
    });
  });
}
