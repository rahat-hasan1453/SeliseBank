import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/account/account_state.dart';
import 'package:prime_now/features/family/family_data.dart';
import 'package:prime_now/features/family/family_screen.dart';
import 'package:prime_now/features/family/family_ui.dart';
import 'package:prime_now/features/onboarding/address_sheet.dart' show SheetInput;
import 'package:prime_now/brand/brand_config.dart';

/// Family: adding a child with their document (birth certificate or NID),
/// your face check and, with an NID, theirs; then their side as you see it.

late FamilyState _f;

Future<void> _pump(WidgetTester t, {FamilyMode mode = FamilyMode.four}) async {
  const size = Size(390, 1600);
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  _f = FamilyState()..mode = mode;
  final host = FamilyHost(
    family: _f,
    account: AccountState(balance: 86000.35),
    onAddMoney: () {},
    onSendMoney: (_) {},
  );
  await t.pumpWidget(
    MediaQuery(
      data: const MediaQueryData(size: size, padding: EdgeInsets.only(top: 59, bottom: 34)),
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

Finder _press(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f.last);
  await t.pump();
  await t.tap(f.last);
  await _settle(t);
}

/// Person+, pick the document, then "choose from photos" (no camera).
Future<void> _toReview(WidgetTester t, {bool nid = false}) async {
  await _tap(t, _press('Add a child'));
  await _tap(t, find.text(nid ? 'NID' : 'Birth certificate'));
  await _tap(t, find.text(nid ? 'Choose from photos' : 'Choose from photos or files'));
}

/// Continue → your face check (→ theirs with an NID) → setting up → ready.
Future<void> _toReady(WidgetTester t, {bool nid = false}) async {
  await _tap(t, find.text('Continue'));
  await _tap(t, find.text('Start face check'));
  await _settle(t, 60);
  if (nid) {
    expect(find.textContaining('face check', findRichText: true), findsWidgets);
    await _tap(t, find.textContaining('’s check'));
    await _settle(t, 60);
  }
  await _settle(t, 40);
}

void main() {
  testWidgets('person+ asks which document first; the old form is gone', (t) async {
    await _pump(t);
    await _tap(t, _press('Add a child'));
    expect(find.text('Which document does your child have?'), findsOneWidget);
    expect(find.text('Birth certificate'), findsOneWidget);
    expect(find.text('NID'), findsOneWidget);
    expect(find.text('About your child'), findsNothing);
  });

  testWidgets('birth certificate: read-out, Mother picked for you, then ready and Not signed in', (t) async {
    await _pump(t);
    await _toReview(t);
    expect(find.text('Is this Nayeem?'), findsOneWidget);
    for (final s in ['Nayeem Rahman', '20142691234567891', 'Male', 'Mariah Khatun', 'Karim Rahman', 'Dhaka']) {
      expect(find.text(s), findsWidgets, reason: s);
    }
    expect(find.textContaining('your name matches the mother'), findsOneWidget);
    await _toReady(t);
    expect(find.text('Done'), findsOneWidget);
    await _tap(t, find.text('Done'));
    expect(find.text('Not signed in'), findsOneWidget);
  });

  testWidgets('NID: no parents on it, so you pick; then the child’s own playful check', (t) async {
    await _pump(t);
    await _toReview(t, nid: true);
    expect(find.text('Is this Tahmid?'), findsOneWidget);
    expect(find.text('6014285137'), findsOneWidget);
    expect(find.text('Still needed: Mother or Father'), findsOneWidget);
    await _tap(t, find.text('Mother'));
    await _toReady(t, nid: true);
    expect(find.text('Done'), findsOneWidget);
    expect(_f.added.single.name, 'Tahmid');
  });

  testWidgets('Fix a detail changes the name; the number stays', (t) async {
    await _pump(t);
    await _toReview(t);
    await _tap(t, find.text('Fix a detail'));
    final field = find.descendant(
      of: find.byWidgetPredicate((w) => w is SheetInput && w.label == 'Name'),
      matching: find.byType(TextField),
    );
    await t.enterText(field, 'Nayim Rahman');
    await _settle(t, 3);
    await _tap(t, find.text('Save'));
    await _settle(t, 30);
    expect(find.text('Nayim Rahman'), findsOneWidget);
    expect(find.text('20142691234567891'), findsOneWidget);
  });

  testWidgets('an old 16-digit certificate stops with what to do', (t) async {
    await _pump(t);
    _f.docOld = true;
    await _toReview(t);
    expect(find.textContaining('old', findRichText: true), findsWidgets);
    expect(find.text('Use their NID instead'), findsOneWidget);
    expect(_f.docOld, isFalse);
  });

  testWidgets('a certificate not in the birth register stops', (t) async {
    await _pump(t);
    _f.docNotFound = true;
    await _toReview(t);
    expect(find.textContaining('birth register'), findsOneWidget);
  });

  testWidgets('18 or over is refused after the scan', (t) async {
    await _pump(t);
    _f.docTooOld = true;
    await _toReview(t);
    expect(find.textContaining('under-18s', findRichText: true), findsWidgets);
    expect(find.text('Scan again'), findsNothing);
  });

  testWidgets('a document already used comes back to the read-out with the error', (t) async {
    await _pump(t);
    _f.createFails = true;
    await _toReview(t);
    await _toReady(t);
    expect(find.textContaining('already has a ${Brand.app} Kids account'), findsOneWidget);
    expect(find.text('Is this Nayeem?'), findsOneWidget);
  });

  testWidgets('the camera asks to try again when it can’t read the document', (t) async {
    await _pump(t);
    _f.docUnreadable = true;
    await _tap(t, _press('Add a child'));
    await _tap(t, find.text('Birth certificate'));
    await _tap(t, find.text('Scan the certificate'));
    await _settle(t, 25);
    expect(find.text('We couldn’t read it'), findsOneWidget);
    await _tap(t, find.text('Try again'));
    await _settle(t, 30);
    expect(find.text('Is this Nayeem?'), findsOneWidget);
  });

  testWidgets('their side: wants to sign in, approve with mPIN, setting up', (t) async {
    await _pump(t);
    _f.addChild(
      const Kid(
        id: 'new-1',
        name: 'Nayeem',
        age: 11,
        color: Color(0xFFB9A7FF),
        balance: 0,
        approveTasks: true,
        card: KidCard.none,
        account: '7891',
        score: 0,
      ),
      KidInvite(username: 'nayeem.7891', password: 'Tiger-482', stage: InviteStage.asking),
    );
    await _settle(t);
    expect(find.text('Wants to sign in'), findsOneWidget);
    expect(_f.invites['new-1']!.stage, InviteStage.asking);
  });

  testWidgets('the same document can’t add a child twice', (t) async {
    await _pump(t);
    await _toReview(t);
    await _toReady(t);
    await _tap(t, find.text('Done'));
    await _toReview(t);
    expect(find.textContaining('in your family', findRichText: true), findsWidgets);
    expect(find.text('Is this Nayeem?'), findsNothing);
    expect(_f.added.length, 1);
  });

  test('starting the demo over clears the document switches', () {
    final f = FamilyState()
      ..docOld = true
      ..docNotFound = true
      ..docTooOld = true
      ..docUnreadable = true;
    f.setMode(FamilyMode.four);
    expect([f.docOld, f.docNotFound, f.docTooOld, f.docUnreadable], everyElement(isFalse));
  });
}
