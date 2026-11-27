import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/account/account_state.dart';
import 'package:prime_now/features/card/card_flows.dart';
import 'package:prime_now/features/card/card_pocket.dart';
import 'package:prime_now/features/card/card_state.dart';
import 'package:prime_now/features/onboarding/onboarding_data.dart' show easyCardPin;
import 'package:prime_now/features/settings/settings_data.dart';
import 'package:prime_now/features/transfer/transfer_keypad.dart' show SlideToSend;
import 'package:prime_now/brand/brand_config.dart';

/// Card Management: the card's states on Home and its five flows.

late CardController _card;
late AccountState _account;
var _addMoney = 0;

Future<void> _pump(
  WidgetTester t,
  CardFlowKind kind, {
  CardStatus status = CardStatus.active,
  double? balance,
  bool quick = false,
}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  _card = CardController(status: status);
  _account = AccountState(balance: balance ?? 86000.35);
  _addMoney = 0;
  final host = CardHost(
    card: _card,
    account: _account,
    profile: const SettingsProfile(),
    onAddMoney: () => _addMoney++,
    clock: () => DateTime(2026, 10, 20),
  );
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: TextButton(onPressed: () => openCardFlow(context, host, kind), child: const Text('open')),
          ),
        ),
      ),
    ),
  );
  await t.tap(find.text('open'));
  await _settle(t, quick ? 3 : 12);
}

Future<void> _pumpQuick(WidgetTester t, CardFlowKind kind, {CardStatus status = CardStatus.active}) =>
    _pump(t, kind, status: status, quick: true);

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

Future<void> _keys(WidgetTester t, String digits) async {
  for (final d in digits.split('')) {
    await t.tap(_all(d).last);
    await t.pump(const Duration(milliseconds: 50));
  }
  await _settle(t, 6);
}

Future<void> _otp(WidgetTester t) async {
  await t.enterText(find.byKey(const ValueKey('otp-field')), '123456');
  await _settle(t, 14);
}

/// Taps, and stops before a check (~0.9–1s) finishes.
Future<void> _tapQuick(WidgetTester t, Finder f) async {
  await t.tap(f.last);
  await t.pump();
  await t.pump(const Duration(milliseconds: 300));
}

String _texts(WidgetTester t) => [
  for (final w in t.widgetList<Widget>(find.byWidgetPredicate((w) => w is Text || w is RichText)))
    if (w is Text) w.data ?? w.textSpan?.toPlainText() ?? '' else (w as RichText).text.toPlainText(),
].join('\n');

/// The mPIN sheet, then the code sheet (both open by themselves).
Future<void> _itsYou(WidgetTester t) async {
  expect(find.text('Enter your mPIN'), findsOneWidget);
  await _keys(t, '246810');
  expect(find.text('Enter the code'), findsOneWidget);
  await _otp(t);
}

Future<void> _slide(WidgetTester t) async {
  final knob = find.descendant(of: find.byType(SlideToSend), matching: find.byType(GestureDetector)).first;
  await t.drag(knob, const Offset(400, 0));
  await _settle(t);
}

void main() {
  group('Home', () {
    Future<void> under(WidgetTester t, CardController card) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: PNTheme.dark(),
          home: Scaffold(
            body: ListenableBuilder(
              listenable: card,
              builder: (_, _) => Column(
                children: [
                  PocketCard(card: card, onTap: () {}),
                  CardActions(card: card, onAction: (_) {}),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // A disabled button reads as "…, not available".
    bool enabled(WidgetTester t, String label) => _all(label).evaluate().isNotEmpty;

    testWidgets('each state has its chip, buttons and line', (t) async {
      final card = CardController(status: CardStatus.inactive, arrives: '23 Oct');
      await under(t, card);
      expect(find.text('Inactive'), findsOneWidget);
      expect(find.textContaining('Card on the way'), findsNothing);
      expect(find.text('Arriving by 23 Oct. Got it? Tap Activate and scan the QR on its letter.'), findsOneWidget);
      expect(find.text('Activate'), findsOneWidget);
      expect(enabled(t, 'Card Info'), isFalse, reason: 'no virtual card');
      expect(find.text('Mariah Khatun'), findsOneWidget);
      expect(find.text('MARIAH KHATUN'), findsOneWidget);
      expect(find.text('09/24'), findsOneWidget);
      expect(find.text('Linked account'), findsNothing);

      card
        ..virtualCard = true
        ..setStatus(CardStatus.inactive);
      await t.pump();
      expect(find.textContaining('Until then, your virtual card works online.'), findsOneWidget);
      expect(enabled(t, 'Card Info'), isTrue);

      card.setStatus(CardStatus.active);
      await t.pump();
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Change PIN'), findsOneWidget);
      expect(find.textContaining('Arriving'), findsNothing);

      card.setStatus(CardStatus.blocked);
      await t.pump();
      expect(find.text('Blocked'), findsOneWidget);
      expect(enabled(t, 'Unblock'), isTrue);
      expect(find.text('Card Info'), findsOneWidget);
      expect(_all('Card Info, not available'), findsOneWidget);
      expect(_all('Change PIN, not available'), findsOneWidget);

      card.setStatus(CardStatus.blockedForGood);
      await t.pump();
      expect(find.text('New Card'), findsOneWidget);
      expect(find.text('Card Info'), findsNothing);
      expect(find.text('This card is blocked for good. Get a new one anytime.'), findsOneWidget);

      for (final (s, chip, line) in [
        (CardStatus.cancelled, 'Cancelled', 'The bank has cancelled this card.'),
        (CardStatus.suspended, 'Suspended', 'The bank has paused this card for now.'),
      ]) {
        card.setStatus(s);
        await t.pump();
        expect(find.text(chip), findsOneWidget);
        expect(find.text(line), findsOneWidget);
        expect(find.text('Contact support'), findsOneWidget);
        expect(find.text('Block'), findsNothing);
        expect(find.text('Mariah Khatun'), findsOneWidget);
      }
    });

    test('card PINs like 1234 or 1111 are refused', () {
      for (final p in ['1111', '1234', '4321', '6789', '9876']) {
        expect(easyCardPin(p), isTrue, reason: p);
      }
      for (final p in ['1357', '2468', '1123', '9021']) {
        expect(easyCardPin(p), isFalse, reason: p);
      }
    });
  });

  group('Activate', () {
    testWidgets('by the typed code: a wrong code, then mPIN, code, PIN twice', (t) async {
      await _pump(t, CardFlowKind.activate, status: CardStatus.inactive);
      expect(find.text('Scan '), findsNothing); // a Text.rich
      expect(find.text('Point at the QR on the letter that came with your card'), findsOneWidget);
      await _tap(t, _all('Type the code instead'));
      expect(find.text('Enter the code under the QR'), findsOneWidget);

      // Capitals, letters and numbers, a space after four.
      await t.enterText(find.byKey(const ValueKey('ob-field')).last, 'aaaa-aaaa9');
      await t.pump();
      expect(t.widget<TextField>(find.byKey(const ValueKey('ob-field')).last).controller!.text, 'AAAA AAAA');
      await _tap(t, find.widgetWithText(PNButton, 'Continue'));
      await _settle(t);
      expect(find.text('That code doesn’t match your card'), findsOneWidget);
      await _tap(t, find.text('Try again'));
      expect(find.text('Enter the code under the QR'), findsOneWidget);

      await t.enterText(find.byKey(const ValueKey('ob-field')).last, 'k7q2m9xa');
      await t.pump();
      await _tapQuick(t, find.widgetWithText(PNButton, 'Continue'));
      expect(find.text('Checking your card…'), findsOneWidget);
      await _settle(t);
      expect(find.text('Code K7Q2 M9XA'), findsOneWidget);
      expect(find.text('Confirm it’s you'), findsOneWidget);
      await _itsYou(t);
      expect(find.text('mPIN and code checked'), findsOneWidget);

      expect(find.text('Set a 4-digit card PIN'), findsOneWidget);
      expect(find.text('0 of 4 digits'), findsOneWidget);
      await _keys(t, '1234');
      expect(find.text('PINs like 1234 or 1111 aren’t allowed. Pick another.'), findsOneWidget);
      await _keys(t, '2580');
      expect(find.text('Enter it once more'), findsOneWidget);
      expect(find.text('Set a different PIN'), findsOneWidget);
      await _keys(t, '2581');
      expect(find.text('That doesn’t match. 2 tries left.'), findsOneWidget);
      await _keys(t, '2580');
      expect(_texts(t), contains('Your card is\nactive'));
      expect(_card.status, CardStatus.active);
    });

    testWidgets('three misses start the PIN over', (t) async {
      await _pump(t, CardFlowKind.activate, status: CardStatus.inactive);
      await _tap(t, _all('Use the sample card QR'));
      await _settle(t);
      expect(find.text('Found from the QR'), findsOneWidget);
      await _settle(t);
      await _itsYou(t);
      await _keys(t, '2580');
      for (var i = 0; i < 3; i++) {
        await _keys(t, '1111');
      }
      expect(find.text('They didn’t match three times. Choose a new PIN.'), findsOneWidget);
      expect(find.text('Set a 4-digit card PIN'), findsOneWidget);
    });

    testWidgets('a QR for another card, and the camera turned off', (t) async {
      await _pump(t, CardFlowKind.activate, status: CardStatus.inactive);
      _card.setDemo(qr: true);
      await _tap(t, _all('Use the sample card QR'));
      expect(find.text('This QR isn’t for your card'), findsOneWidget);
      expect(_card.failQr, isFalse, reason: 'one-shot');
      await _tap(t, find.text('Type the code instead'));
      expect(find.text('Enter the code under the QR'), findsOneWidget);
    });

    testWidgets('the camera turned off offers the code', (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final card = CardController(status: CardStatus.inactive)..setDemo(camera: true);
      final host = CardHost(
        card: card,
        account: AccountState(),
        profile: const SettingsProfile(),
        onAddMoney: () {},
      );
      await t.pumpWidget(
        MaterialApp(
          theme: PNTheme.dark(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => openCardFlow(context, host, CardFlowKind.activate),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await _settle(t);
      expect(find.text('Allow ${Brand.app} to use the camera'), findsOneWidget);
      await _tap(t, find.text('Type the code instead'));
      expect(find.text('Enter the code under the QR'), findsOneWidget);
    });
  });

  testWidgets('Change PIN never asks for the old one', (t) async {
    await _pump(t, CardFlowKind.changePin);
    expect(find.text('Debit card'), findsOneWidget);
    expect(find.text('Ending 9621'), findsOneWidget);
    expect(find.text('Forgot your PIN? This sets a new one. You won’t need the old one.'), findsOneWidget);
    expect(find.text('To change your card PIN'), findsOneWidget);
    // Dismissed: Continue reopens it.
    await t.tapAt(const Offset(195, 120));
    await _settle(t);
    expect(find.text('Enter your mPIN'), findsNothing);
    await _tap(t, find.widgetWithText(PNButton, 'Continue'));
    await _itsYou(t);
    expect(find.text('Set a new 4-digit card PIN'), findsOneWidget);
    await _keys(t, '7531');
    await _keys(t, '7531');
    expect(_texts(t), contains('Card PIN\nchanged'));
    expect(_card.status, CardStatus.active);
  });

  testWidgets('temporary block, then unblock', (t) async {
    await _pump(t, CardFlowKind.block);
    expect(find.text('How do you want to block it?'), findsOneWidget);
    // ✕ with nothing answered closes straight away.
    await _tap(t, _all('Close'));
    expect(find.text('How do you want to block it?'), findsNothing);

    await _tap(t, find.text('open'));
    await _tap(t, find.text('Temporary'));
    expect(find.text('Why are you blocking it?'), findsOneWidget);
    expect(find.text('Lost it'), findsNothing);
    await _tap(t, find.text('Travelling abroad'));
    expect(find.text('Ready to block'), findsOneWidget);
    expect(find.text('Re-issue fee'), findsNothing);
    // ✕ after an answer asks.
    await _tap(t, _all('Close'));
    expect(find.text('Stop now?'), findsOneWidget);
    await _tap(t, find.text('Keep going'));
    await _slide(t);
    expect(find.text('Enter the code'), findsOneWidget);
    await _otp(t);
    expect(_texts(t), contains('Card\nblocked'));
    expect(_card.status, CardStatus.blocked);
    expect(_card.blockReason, 'Travelling abroad');
    await _tap(t, find.widgetWithText(PNButton, 'Go to Home'));

    // Unblock, from the same card.
    final card = _card;
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => openCardFlow(
              context,
              CardHost(
                card: card,
                account: _account,
                profile: const SettingsProfile(),
                onAddMoney: () {},
              ),
              CardFlowKind.unblock,
            ),
            child: const Text('unblock'),
          ),
        ),
      ),
    );
    await _tap(t, find.text('unblock'));
    expect(find.text('Temporary · since 20 Oct 2026'), findsOneWidget);
    expect(find.text('Travelling abroad'), findsOneWidget);
    expect(find.text('Unblock your card?'), findsOneWidget);
    await _tap(t, find.widgetWithText(PNButton, 'Unblock'));
    await _otp(t);
    expect(_texts(t), contains('Card\nunblocked'));
    expect(card.status, CardStatus.active);
  });

  testWidgets('too many wrong codes: nothing is blocked, the review stays', (t) async {
    await _pump(t, CardFlowKind.block);
    await _tap(t, find.text('Temporary'));
    await _tap(t, find.text('Misplaced it'));
    await _slide(t);
    for (var i = 0; i < 3; i++) {
      await t.enterText(find.byKey(const ValueKey('otp-field')), '000000');
      await _settle(t);
    }
    expect(find.text('Too many wrong codes'), findsOneWidget);
    await _tap(t, find.text('OK'));
    expect(find.text('Ready to block'), findsOneWidget);
    expect(find.text('Slide to block'), findsOneWidget);
    expect(_card.status, CardStatus.active);
  });

  testWidgets('changing the block type clears the reason', (t) async {
    await _pump(t, CardFlowKind.block);
    await _tap(t, find.text('Temporary'));
    await _tap(t, find.text('Misplaced it'));
    await _tap(t, _starts('Block: '));
    await _tap(t, find.text('Permanent'));
    expect(find.text('Why are you blocking it?'), findsOneWidget);
    expect(find.text('Lost it'), findsOneWidget);
  });

  testWidgets('permanent block without a new card', (t) async {
    await _pump(t, CardFlowKind.block);
    await _tap(t, find.text('Permanent'));
    await _tap(t, find.text('It was stolen'));
    expect(find.text('Want a new card?'), findsOneWidget);
    await _tap(t, find.text('Not now'));
    expect(find.text('Your card stops working the moment you slide. This can’t be undone.'), findsOneWidget);
    await _slide(t);
    await _otp(t);
    expect(_texts(t), contains('Card blocked\nfor good'));
    expect(_card.status, CardStatus.blockedForGood);
    expect(_account.balance, 86000.35);
  });

  testWidgets('permanent block with a new card: the card questions, the fee, a new inactive card', (t) async {
    await _pump(t, CardFlowKind.block);
    await _tap(t, find.text('Permanent'));
    await _tap(t, find.text('Lost it'));
    await _tapQuick(t, find.text('Yes, send me a new card'));
    expect(find.text('Checking your balance…'), findsOneWidget);
    await _settle(t);
    expect(find.text('Pick your card'), findsOneWidget);
    final name = t.widget<TextField>(find.byKey(const ValueKey('ob-field')).last).controller!.text;
    expect(name, 'MARIAH KHATUN');
    await _tap(t, find.widgetWithText(PNButton, 'Continue'));
    expect(find.text('Where should we send it?'), findsOneWidget);
    await _tap(t, find.text('Where I live now'));
    await _tap(t, find.text('Online, right away'));
    expect(find.text('Ready to block'), findsOneWidget);
    expect(find.text('Re-issue fee'), findsOneWidget);
    expect(find.text('From your account · balance ৳86,000.35'), findsOneWidget);
    await _slide(t);
    await _otp(t);
    expect(_texts(t), contains('Your new card is\non its way'));
    expect(find.text('Your old card is blocked for good.'), findsOneWidget);
    expect(_card.status, CardStatus.inactive);
    expect(_card.virtualCard, isTrue);
    expect(_card.issued, '10/26');
    expect(_card.arrives, '23 Oct');
    expect(_account.balance, closeTo(86000.35 - 575, .001));
  });

  testWidgets('low balance: continue without a new card, or Add Money', (t) async {
    await _pump(t, CardFlowKind.block, balance: 200);
    await _tap(t, find.text('Permanent'));
    await _tap(t, find.text('Lost it'));
    await _tap(t, find.text('Yes, send me a new card'));
    await _settle(t);
    expect(find.text('Not enough for a new card'), findsOneWidget);
    await _tap(t, find.text('Continue without a new card'));
    expect(find.text('Ready to block'), findsOneWidget);
    expect(find.text('Not now'), findsOneWidget);

    await _tap(t, _starts('New card: '));
    await _tap(t, find.text('Yes, send me a new card'));
    await _settle(t);
    await _tap(t, find.text('Add Money'));
    expect(_addMoney, 1);
    expect(find.text('Ready to block'), findsNothing);
    expect(_card.status, CardStatus.active);
  });

  testWidgets('New Card from a card blocked for good', (t) async {
    await _pumpQuick(t, CardFlowKind.newCard, status: CardStatus.blockedForGood);
    expect(find.text('Checking your balance…'), findsOneWidget);
    await _settle(t);
    await _tap(t, find.widgetWithText(PNButton, 'Continue'));
    await _tap(t, find.text('Where I live now'));
    await _tap(t, find.text('When the card arrives'));
    expect(find.text('Ready to order'), findsOneWidget);
    expect(find.text('Slide to pay ৳575'), findsOneWidget);
    await _slide(t);
    await _otp(t);
    expect(_texts(t), contains('Your new card is\non its way'));
    expect(find.text('Your old card is blocked for good.'), findsNothing);
    expect(_card.status, CardStatus.inactive);
    expect(_card.virtualCard, isFalse);
  });
}
