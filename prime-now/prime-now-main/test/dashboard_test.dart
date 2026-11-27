import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/features/account/my_qr_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:prime_now/app.dart';
import 'package:prime_now/app_scope.dart';
import 'package:prime_now/features/upcoming/upcoming_data.dart';
import 'package:prime_now/features/card/card_pocket.dart';
import 'package:prime_now/features/card/card_state.dart';
import 'package:prime_now/features/dashboard/overlays/home_menu.dart';
import 'package:prime_now/features/circle/circle_data.dart';
import 'package:prime_now/features/dashboard/widgets/home_tiles.dart' show FolderTray, HomeGrid;
import 'package:prime_now/features/dashboard/widgets/home_widgets.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/overlays/app_now_overlay.dart';
import 'package:prime_now/features/dashboard/data/quick_actions.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/dashboard/widgets/edit_mode.dart';
import 'package:prime_now/features/dashboard/widgets/home_dock.dart';
import 'package:prime_now/features/dashboard/widgets/home_grid.dart';
import 'package:prime_now/features/transfer/transfer_data.dart' show ContactFilter;
import 'package:prime_now/features/transfer/transfer_screen.dart';
import 'package:prime_now/brand/brand_config.dart';

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
}

/// A Home already saved on the device.
class _SavedHome implements HomeStore {
  _SavedHome(this.json);
  final String json;
  @override
  Future<String?> read() async => json;
  @override
  Future<void> write(String json) async {}
}

Future<void> _pumpHome(WidgetTester t, {ThemeData? theme, void Function(PNApp)? onOpen}) async {
  _phone(t);
  await t.pumpWidget(
    MaterialApp(
      theme: theme ?? PNTheme.dark(),
      home: DashboardScreen(onOpenApp: onOpen == null ? null : (_, app, _) => onOpen(app)),
    ),
  );
  await t.pump(const Duration(milliseconds: 100));
}

/// Lets route transitions and toasts finish (the jiggle never settles).
Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 30; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _control(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label).first;

Finder _app(String label) => find.widgetWithText(PNAppIcon, label);

/// Scrolls [f] to the middle of the screen, clear of the top bar and dock.
Future<void> _reveal(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  final y = t.getCenter(f).dy;
  await t.drag(find.byType(SingleChildScrollView), Offset(0, 422 - y));
  await t.pump(const Duration(milliseconds: 400));
}

/// Long-presses empty Home space: the gutter beside the last row of icons.
Future<void> _longPressEmptySpace(WidgetTester t) async {
  await t.drag(find.byType(SingleChildScrollView), const Offset(0, -3000));
  await _settle(t);
  final last = t.getRect(find.ancestor(of: _app('All Apps'), matching: find.byType(HomeCell)));
  await t.longPressAt(Offset(4, last.center.dy));
}

Future<void> _enterEdit(WidgetTester t, String via) async {
  await _reveal(t, _app(via));
  await t.longPress(_app(via));
  await t.pump(const Duration(milliseconds: 400));
  await t.tap(find.text('Edit Home Screen'));
  await _settle(t);
}

void main() {
  // Home is saved between launches; every test starts from the default.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('renders the Figma top and the widget grid in dark and light', (t) async {
    for (final theme in [PNTheme.dark(), PNTheme.light()]) {
      await _pumpHome(t, theme: theme);
      expect(find.text('Tap to order Card'), findsNothing);
      for (final text in [
        'My Account',
        'Transfer Money',
        'Favorites',
        'bKash',
        'Nagad',
        'Bank',
        'Pay',
        'Top Up',
        'Add Money',
        'Wealth',
        'Transactions',
        'Loan',
        'My QR', // a Home app now
      ]) {
        expect(find.text(text), findsWidgets, reason: text);
      }
      expect(find.text('Loans'), findsNothing); // no default folders
      expect(find.text('WeGrow'), findsNothing); // inside Loan now
      expect(find.byType(HomeDock), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('default Home on the cell grid: widgets alternate with icon rows, the same spacing', (t) async {
    await _pumpHome(t);
    Rect tile(String id) => t.getRect(find.byKey(ValueKey(id)));
    final transfer = tile('transfer');
    final (pay, topup) = (tile('pay'), tile('topup'));
    // Pay Bills and Top Up (Small) side by side under Transfer.
    expect(pay.top, transfer.bottom + HomeGrid.rowGap);
    expect(topup.top, pay.top);
    expect(topup.left, pay.right + HomeGrid.gap);
    expect(pay.size, topup.size);
    // An icon row: Add Money, My Bennys, Statement, Expenditure.
    final icons = ['addmoney', 'contacts', 'statement', 'expenditure'].map(tile).toList();
    expect(icons.map((r) => r.top).toSet(), {pay.bottom + HomeGrid.rowGap});
    expect(icons.first.left, pay.left);
    // Transactions and Upcoming (Small), then My Savings (Medium) across.
    final (txn, upcoming, savings) = (tile('transactions'), tile('upcoming'), tile('savings'));
    expect(txn.top, icons.first.bottom + HomeGrid.rowGap);
    expect(upcoming.top, txn.top);
    expect(savings.top, txn.bottom + HomeGrid.rowGap);
    expect(savings.width, transfer.width);
    // Loan, Split NOW, App NOW and Settings in a row, then My QR and Business.
    final loan = tile('loan');
    expect(loan.top, savings.bottom + HomeGrid.rowGap);
    expect(loan.left, savings.left);
    for (final id in ['circle', 'appnow', 'settings']) {
      expect(tile(id).top, loan.top, reason: id);
    }
    // Business starts the next icon row; App NOW and Settings follow it.
    expect(tile('myQr').left, loan.left);
    expect(tile('myQr').top, loan.bottom + HomeGrid.rowGap);
    expect(tile('business').top, tile('myQr').top);
    expect(t.takeException(), isNull);
  });

  testWidgets('NOW Advance: the short name wherever it is icon-sized, a folder included', (t) async {
    Future<void> pump(Widget child, {Size size = const Size(163, 163)}) => t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: Scaffold(
          body: Align(alignment: Alignment.topLeft, child: SizedBox.fromSize(size: size, child: child)),
        ),
      ),
    );
    FolderTray folder(List<PNApp> apps) =>
        FolderTray(folder: FolderItem('f', name: 'Loans', apps: apps), onOpen: (_, [_]) {});
    // In a folder, whatever it holds and wherever it sits.
    for (final apps in const [
      [PNApp.nowadvance, PNApp.wegrow],
      [PNApp.nowadvance, PNApp.wegrow, PNApp.pay],
      [PNApp.pay, PNApp.wegrow, PNApp.nowadvance],
      [PNApp.pay, PNApp.topup, PNApp.nowadvance, PNApp.wegrow],
    ]) {
      await pump(folder(apps));
      expect(find.text('NOW Adv.'), findsOneWidget, reason: '${apps.length} apps');
      expect(find.text('NOW Advance'), findsNothing, reason: '${apps.length} apps');
      expect(find.text('WeGrow'), findsOneWidget); // one name everywhere
    }
    // A plain app icon, and a Quick actions cell.
    await pump(const PNAppIcon(PNApp.nowadvance), size: const Size(90, 110));
    expect(find.text('NOW Adv.'), findsOneWidget);
    await pump(
      QuickActionsWidget(size: TileSize.s, actions: QuickAction.defaults, hooks: WidgetHooks(open: (_, [_]) {})),
    );
    expect(find.text('NOW Adv.'), findsOneWidget);
    expect(find.text('NOW Advance'), findsNothing);
    // Titles and lists keep the full name.
    expect(PNApp.nowadvance.label, 'NOW Advance');
    expect(AppItem(PNApp.nowadvance).title, 'NOW Advance');
    expect(QuickAction.nowadvance.label, 'NOW Advance');
  });

  testWidgets('Transparent is the default; Colorful brings liquid icon tiles and is saved', (t) async {
    _phone(t);
    await t.pumpWidget(const PrimeNowApp(onboarding: false));
    await t.pump();
    final dash = find.byType(DashboardScreen);
    expect(Theme.of(t.element(dash)).brightness, Brightness.dark);
    expect(t.element(dash).pn.colors.liquidIcons, isFalse);
    // Appearance lives in Settings › Preferences now (settings_test taps it).
    AppScope.of(t.element(dash)).appTheme = AppTheme.colorful;
    await _settle(t);
    // Colorful is Transparent with coloured glyphs: same dark look.
    expect(Theme.of(t.element(dash)).brightness, Brightness.dark);
    expect(t.element(dash).pn.colors.canvas, PNColors.dark.canvas);
    expect(t.element(dash).pn.colors.liquidIcons, isTrue);
    expect(find.byType(PNLiquidBlob), findsWidgets);
    // Saved: a fresh launch restores Colorful.
    final again = AppSettings();
    await again.load();
    expect(again.appTheme, AppTheme.colorful);
    SharedPreferences.setMockInitialValues({}); // the rest start Transparent
  });

  testWidgets('My Account shows the balance for 3 seconds, then masks it', (t) async {
    await _pumpHome(t);
    expect(find.text('86,000.35'), findsNothing);
    await t.tap(_control('My Account'));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Main account'), findsNothing);
    expect(find.textContaining('Upgrade', findRichText: true), findsOneWidget); // tier chip where the title was
    expect(find.text('86,000.35'), findsOneWidget);
    await _settle(t); // past 3s
    expect(find.text('86,000.35'), findsNothing);
    expect(find.text('••••••'), findsOneWidget);
    expect(find.text('•••• 9621'), findsOneWidget);
    expect(find.text('View card'), findsNothing); // no Card action
    expect(find.text('This month'), findsWidgets); // Statement action
    await t.tap(_control('Show balance'));
    await _settle(t);
    expect(find.text('86,000.35'), findsOneWidget); // shown by hand: stays
  });

  testWidgets('large detent: QR with receive details, limits, add money', (t) async {
    await _pumpHome(t);
    await t.tap(_control('My Account'));
    await _settle(t);
    // Drag the sheet up to the large detent.
    await t.drag(find.text('Available balance'), const Offset(0, -500));
    await _settle(t);
    expect(_control('Close'), findsOneWidget);
    expect(find.text('Receive money'), findsNothing);
    expect(find.text('Copy all'), findsNothing);
    expect(find.text('Copy link'), findsNothing);
    expect(find.text('Your QR'), findsOneWidget); // first section of the large detent
    final sheet = find.byType(Scrollable).last;
    await t.scrollUntilVisible(find.text('Routing Number'), 120, scrollable: sheet);
    await t.pump(const Duration(milliseconds: 100));
    // The bank's receive details sit under the QR, without copy buttons.
    expect(
      t.getRect(find.text('Account No')).top,
      greaterThan(t.getRect(find.byType(MyQrCard)).bottom), // the code is taller now, so may be scrolled away
    );
    for (final v in [
      '290122309621',
      '${Brand.legal}',
      'Head Office',
      'Dhaka South',
      '170272689',
    ]) {
      expect(find.text(v), findsOneWidget, reason: v);
    }
    expect(find.text('MARIAH KHATUN'), findsNWidgets(2)); // on the QR card and in the details
    expect(
      find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith('Copy Account')),
      findsNothing,
    );

    Future<void> see(String text) async {
      await t.scrollUntilVisible(find.text(text), 120, scrollable: sheet);
      await t.pump(const Duration(milliseconds: 100));
      expect(find.text(text), findsOneWidget, reason: text);
    }

    await see('Account limits');
    expect(find.text('Add amount'), findsNothing); // the QR has no amount switch
    await see('৳12,500 of ৳50,000');
    await see('৳1,60,000 of ৳2,00,000'); // lakh grouping
    await see('From card');
    await see('bKash / Nagad');
  });

  testWidgets('card pocket: tap opens with actions; Block toggles the chip, Card Info reveals details', (t) async {
    final card = CardController();
    _phone(t);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: DashboardScreen(card: card),
      ),
    );
    await t.pump();
    expect(find.text('Active'), findsOneWidget);
    expect(find.text('Card Info'), findsOneWidget); // present but hidden while closed
    expect(find.text('443'), findsNothing);
    // Tap the visible strip of the card (the pocket covers the rest).
    final strip = t.getTopLeft(_control('Open card')) + const Offset(180, 30);
    await t.tapAt(strip);
    await _settle(t);
    expect(card.open, isTrue);
    await t.tap(_control('Card Info'));
    await t.pump();
    expect(card.revealed, isTrue);
    expect(find.text('443'), findsOneWidget);
    expect(find.text('05/31'), findsOneWidget);
    expect(find.text('Hide Info'), findsOneWidget);
    // Block opens its flow: nothing changes on the card until it's done.
    await t.tap(_control('Block'));
    await _settle(t);
    expect(find.text('How do you want to block it?'), findsOneWidget);
    expect(card.status, CardStatus.active);
    await t.tap(_control('Close'));
    await _settle(t);
    expect(find.text('How do you want to block it?'), findsNothing);
    card.setStatus(CardStatus.blocked);
    await t.pump();
    expect(find.text('Blocked'), findsOneWidget);
    expect(find.text('Unblock'), findsOneWidget);
    await t.tapAt(t.getTopLeft(_control('Close card')) + const Offset(180, 30));
    await _settle(t);
    expect(card.open, isFalse);
    expect(card.revealed, isFalse); // closing the pocket hides the details again
  });

  testWidgets('card pocket opens from anywhere on the visible strip', (t) async {
    final card = CardController();
    _phone(t);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: DashboardScreen(card: card),
      ),
    );
    await t.pump();
    final top = t.getTopLeft(_control('Open card'));
    // Just under the chip, mid-strip, and a few points above the pocket lip.
    for (final y in [10.0, 40.0, CardPocket.peek - 4]) {
      card.setOpen(false);
      await _settle(t);
      await t.tapAt(Offset(195, top.dy + y));
      await _settle(t);
      expect(card.open, isTrue, reason: 'tap at strip y=$y');
    }
  });

  testWidgets('no card: pocket offers the free debit card and does not open', (t) async {
    final card = CardController(status: CardStatus.none);
    _phone(t);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: DashboardScreen(card: card),
      ),
    );
    await t.pump();
    expect(find.text('Get your free debit card'), findsOneWidget);
    await t.tapAt(t.getTopLeft(_control('Get your free debit card')) + const Offset(180, 30));
    await _settle(t);
    expect(card.open, isFalse);
    expect(find.text('Get your free debit card?'), findsOneWidget); // the order prompt
  });

  testWidgets('Home: every “New” opens Transfer with the field focused; the icon and shortcuts do not', (t) async {
    bool focused() => t.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus;
    // Home with Transfer at [size], opened by tapping [entry].
    Future<void> open(TileSize size, Finder entry, {required bool focus, ContactFilter? filter}) async {
      final saved = (HomeController()..setSize('transfer', size)).toJson();
      _phone(t);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        MaterialApp(
          theme: PNTheme.dark(),
          home: DashboardScreen(homeStore: _SavedHome(saved)),
        ),
      );
      await t.pump(const Duration(milliseconds: 100));
      await t.ensureVisible(entry); // the Large tile reaches under the Dock
      await t.pump(const Duration(milliseconds: 100));
      await t.tap(entry);
      await _settle(t);
      final reason = '${size.name}: $entry';
      expect(find.text('Who are you sending to?'), findsOneWidget, reason: reason);
      expect(t.widget<TransferScreen>(find.byType(TransferScreen)).filter, filter, reason: reason);
      expect(focused(), focus, reason: reason);
    }

    final tile = find.byKey(const ValueKey('transfer'));
    Finder inTile(Finder f) => find.descendant(of: tile, matching: f);
    await open(TileSize.s, inTile(find.text('New')), focus: true);
    await open(TileSize.m, inTile(_control('New transfer')), focus: true);
    await open(TileSize.l, inTile(find.text('New')), focus: true); // the dashed + cell
    await open(TileSize.l, inTile(find.text('Name, account or wallet number')), focus: true); // as before
    // The app icon and the filtered shortcuts: keyboard closed.
    await open(TileSize.icon, tile, focus: false);
    await open(TileSize.s, inTile(find.text('bKash')), focus: false, filter: ContactFilter.bkash);
    await open(TileSize.m, inTile(find.text('Favorites')), focus: false, filter: ContactFilter.favorites);
    await open(TileSize.m, inTile(find.text('Bank')), focus: false, filter: ContactFilter.bank);
    await open(TileSize.l, inTile(find.text('Wallet')), focus: false, filter: ContactFilter.anyWallet);
  });

  testWidgets('Transfer M: “+ New transfer” in the header, the four shortcuts, no Send', (t) async {
    final opened = <String?>[];
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: Scaffold(
          body: SizedBox(
            width: 378,
            height: 183,
            child: TransferWidget(
              size: TileSize.m,
              people: const [],
              hooks: WidgetHooks(open: (_, [action]) => opened.add(action)),
            ),
          ),
        ),
      ),
    );
    expect(find.text('See all'), findsNothing);
    expect(find.text('Send'), findsNothing);
    // Plain text where "See all" was: the plus before the words, no chevron after.
    final header = _control('New transfer');
    final words = t.getRect(find.text('New transfer'));
    expect(find.descendant(of: header, matching: find.byType(PNIcon)), findsOneWidget);
    expect(t.getRect(find.descendant(of: header, matching: find.byType(PNIcon))).right, lessThan(words.left));
    expect(words.right, greaterThan(378 - 20)); // against the tile's right edge
    expect(find.descendant(of: header, matching: find.byType(PNGlass)), findsNothing); // not a pill
    await t.tap(header);
    await t.tap(find.text('Favorites'));
    expect(opened, ['New transfer', 'Favorites']);
    // Shortcuts instead of people: the same with or without history.
    for (final label in ['Favorites', 'bKash', 'Nagad', 'Bank']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  testWidgets('Transfer S and L: New starts a new transfer; L says Wallet', (t) async {
    final opened = <String?>[];
    Future<void> pump(TileSize size, Size box) => t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: Scaffold(
          body: SizedBox.fromSize(
            size: box,
            child: TransferWidget(
              size: size,
              people: const [],
              hooks: WidgetHooks(open: (_, [action]) => opened.add(action)),
            ),
          ),
        ),
      ),
    );
    await pump(TileSize.s, const Size(163, 163));
    for (final label in ['New', 'bKash', 'Nagad', 'Bank']) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('Favorites'), findsNothing);
    await t.tap(find.text('New'));
    await t.tap(find.text('bKash'));
    expect(opened, ['New transfer', 'bKash']);

    await pump(TileSize.l, const Size(342, 348));
    expect(find.text('Wallet'), findsOneWidget);
    expect(find.text('bKash/Nagad'), findsNothing);
    // The search bar: the first screen's wording, whole even on a narrow tile.
    expect(find.text('Name, account or wallet number'), findsOneWidget);
    opened.clear();
    await t.tap(find.text('Name, account or wallet number'));
    await t.tap(find.text('Wallet'));
    await t.tap(find.text('New')); // the dashed + cell
    expect(opened, ['Search', 'Wallet', 'New transfer']);
    await pump(TileSize.l, const Size(272, 348)); // a 320pt phone
    expect(t.takeException(), isNull);
  });

  testWidgets('a folder’s cells are always the squares of a 2×2, with the rest left empty', (t) async {
    final opened = <PNApp>[];
    var folderOpened = 0;
    Future<void> pump(List<PNApp> apps, {double side = 163}) => t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox.square(
              dimension: side,
              child: FolderTray(
                folder: FolderItem('f', name: 'Folder', apps: apps),
                onOpen: (a, [_]) => opened.add(a),
                onOpenFolder: () => folderOpened++,
              ),
            ),
          ),
        ),
      ),
    );
    Rect cell(PNApp a) => t.getRect(find.byWidgetPredicate((w) => w is GlassAppCell && w.app == a));
    Future<void> tapAll(List<PNApp> apps) async {
      opened.clear();
      for (final a in apps) {
        await t.tap(find.byWidgetPredicate((w) => w is GlassAppCell && w.app == a));
      }
      expect(opened, apps); // each cell opens its own app
    }

    void square(PNApp app, {required int col, required int row}) {
      final r = cell(app);
      expect(r.width, closeTo(67.5, .1), reason: app.label); // half the tile less its padding and the gap
      expect(r.height, closeTo(67.5, .1), reason: app.label);
      expect(r.left, closeTo(10 + col * 75.5, .1), reason: app.label);
      expect(r.top, closeTo(10 + row * 75.5, .1), reason: app.label);
      // The icon over the name, as in every other cell.
      final icon = t.getRect(find.descendant(of: find.byWidgetPredicate((w) => w is GlassAppCell && w.app == app), matching: find.byType(PNAppGlyph)));
      expect(icon.center.dy, lessThan(t.getRect(find.text(app.shortLabel)).top), reason: app.label);
    }

    // Two: the top row; the bottom row stays empty.
    const two = [PNApp.nowadvance, PNApp.wegrow];
    await pump(two);
    square(two[0], col: 0, row: 0);
    square(two[1], col: 1, row: 0);
    expect(find.byType(GlassAppCell), findsNWidgets(2));
    await tapAll(two);
    // The empty half belongs to the folder.
    await t.tapAt(const Offset(81, 120));
    expect(folderOpened, 1);
    folderOpened = 0;

    // Three: the third starts the bottom row; one cell stays empty.
    const three = [PNApp.pay, PNApp.topup, PNApp.nowadvance];
    await pump(three);
    square(three[0], col: 0, row: 0);
    square(three[1], col: 1, row: 0);
    square(three[2], col: 0, row: 1);
    expect(find.byType(GlassAppCell), findsNWidgets(3));
    await tapAll(three);

    // Four (and the first four of more): the 2×2.
    const five = [PNApp.pay, PNApp.topup, PNApp.nowadvance, PNApp.wegrow, PNApp.savings];
    await pump(five);
    for (var i = 0; i < 4; i++) {
      square(five[i], col: i % 2, row: i ~/ 2);
    }
    expect(find.text('Savings'), findsNothing);
    await tapAll(five.take(4).toList());

    // Around the cells: the folder itself.
    await t.tapAt(const Offset(4, 4));
    expect(folderOpened, 1);

    // A narrow phone (320pt: a 136pt tile).
    await pump(two, side: 136);
    expect(t.takeException(), isNull);
    expect(find.text('NOW Adv.'), findsOneWidget);
  });

  testWidgets('Upcoming payment: this month’s total and the next payment on S, M and L; a tap opens it', (t) async {
    final book = UpcomingBook(now: () => DateTime(2026, 10, 22, 9, 41));
    final opened = <(PNApp, String?)>[];
    Future<void> pump(TileSize size, Size box, {bool empty = false}) => t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox.fromSize(
              size: box,
              child: UpcomingWidget(
                size: size,
                runs: empty ? const [] : book.thisMonth,
                today: book.today,
                hooks: WidgetHooks(open: (app, [action]) => opened.add((app, action))),
              ),
            ),
          ),
        ),
      ),
    );
    for (final (size, box) in const [
      (TileSize.s, Size(163, 163)),
      (TileSize.m, Size(342, 163)),
      (TileSize.l, Size(342, 348)),
      (TileSize.s, Size(136, 163)), // a 320pt phone: narrower, the same height
    ]) {
      await pump(size, box);
      expect(t.takeException(), isNull, reason: '${size.name} $box');
      expect(find.text('To pay this month'), findsOneWidget, reason: size.name);
      expect(find.text('৳46,230'), findsOneWidget, reason: size.name);
      expect(find.text('Rina Akter'), findsOneWidget, reason: size.name);
      expect(find.text('Edit'), findsNothing, reason: size.name);
    }
    expect(find.text('Tomorrow · ৳1,500'), findsOneWidget); // Small's next payment
    await pump(TileSize.m, const Size(342, 163));
    expect(find.text('Tomorrow · pays automatically'), findsOneWidget);
    opened.clear();
    await t.tapAt(const Offset(40, 40));
    expect(opened, [(PNApp.upcoming, null)]);
    // Nothing due: Schedule a payment opens the module's "What do you want to schedule?".
    for (final (size, box, label) in const [
      (TileSize.s, Size(163, 163), 'Schedule'),
      (TileSize.m, Size(342, 163), 'Schedule a payment'),
      (TileSize.l, Size(342, 348), 'Schedule a payment'),
    ]) {
      await pump(size, box, empty: true);
      expect(t.takeException(), isNull, reason: size.name);
      expect(find.text('Nothing due'), findsOneWidget);
      opened.clear();
      await t.tap(_control(label));
      expect(opened, [(PNApp.upcoming, 'Schedule')], reason: size.name);
    }
  });

  testWidgets('My Circle S / M / L fit their tiles and open Circle with the right action', (t) async {
    // 342pt row (390 − 2×24): S 163×163, M 342×163, L 342×348.
    const row = 342.0;
    final book = CircleBook(clock: () => DateTime(2026, 10, 19));
    final inn = circleTaka(sumOf(book.comingIn));
    final out = circleTaka(sumOf(book.goingOut));
    for (final theme in [PNTheme.dark(), PNTheme.light()]) {
      for (final size in [TileSize.s, TileSize.m, TileSize.l]) {
        final opened = <String?>[];
        await t.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: HomeGrid.width(size, row),
                  height: HomeGrid.height(size, row) - HomeGrid.labelHeight,
                  child: CircleWidget(
                    size: size,
                    book: book,
                    hooks: WidgetHooks(open: (app, [a]) => opened.add(a)),
                  ),
                ),
              ),
            ),
          ),
        );
        expect(t.takeException(), isNull, reason: '$size');
        switch (size) {
          case TileSize.s:
            expect(find.text('Coming In'), findsOneWidget);
            expect(find.text(inn), findsOneWidget);
            expect(find.text(out), findsOneWidget);
          case TileSize.m:
            final top = book.solar().shown.take(4).toList();
            for (final s in top) {
              expect(find.text(s.person.firstName), findsOneWidget, reason: s.person.name);
            }
            await t.tap(find.text(top.first.person.firstName));
            expect(opened.last, 'Person:${top.first.person.id}');
          default:
            expect(find.text('New Request'), findsOneWidget);
            expect(find.text(inn), findsOneWidget);
            await t.tap(find.text('New Request'));
            expect(opened.last, 'New Request');
        }
      }
    }
  });

  testWidgets('Profile is only the photo and the sign-in: no notifications, looks or demo switches', (t) async {
    _phone(t);
    await t.pumpWidget(const PrimeNowApp(onboarding: false));
    await t.pump();
    await t.tap(_control('Profile'));
    await _settle(t);
    for (final k in ['Edit photo', 'Signed in on this iPhone', 'Log out', 'A/C . . . 9621']) {
      expect(find.text(k), findsOneWidget, reason: k);
    }
    expect(find.textContaining(RegExp(r'^Since \d{1,2}:\d\d [AP]M today$')), findsOneWidget);
    for (final gone in ['Notifications', 'Appearance', 'Skin', 'Transparent', 'Alpha build', 'Savings (demo)']) {
      expect(find.text(gone), findsNothing, reason: gone);
    }
  });

  testWidgets('widget long-press: glass menu, live resize, Remove Widget confirms', (t) async {
    await _pumpHome(t);
    await _reveal(t, find.text('Transactions').first);
    await t.longPress(find.text('Transactions').first);
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Edit Widget'), findsOneWidget);
    expect(find.text('Edit Home Screen'), findsOneWidget);
    expect(find.text('Remove Widget'), findsOneWidget);
    // Live resize: the menu stays open and the preview grows to Large.
    await t.tap(_control('Large size'));
    await _settle(t);
    expect(find.text('Out by category · Oct'), findsWidgets);
    expect(find.text('Remove Widget'), findsOneWidget);

    await t.tap(find.text('Remove Widget'));
    await _settle(t);
    expect(find.text('Remove “Transactions” Widget?'), findsOneWidget);
    await t.tap(find.text('Remove').last);
    await _settle(t);
    expect(find.text('Transactions'), findsNothing);
  });

  testWidgets('widgets offer App icon + S/M/L; generic apps App icon + S', (t) async {
    await _pumpHome(t);
    await _reveal(t, find.text('Transactions').first);
    await t.longPress(find.text('Transactions').first);
    await t.pump(const Duration(milliseconds: 400));
    for (final s in ['Small', 'Medium', 'Large']) {
      expect(_control('$s size'), findsOneWidget, reason: s);
    }
    expect(_control('App icon size'), findsOneWidget); // the smallest option, first
    await t.tapAt(const Offset(30, 20));
    await _settle(t);

    await _reveal(t, _app('Statement'));
    await t.longPress(_app('Statement'));
    await t.pump(const Duration(milliseconds: 400));
    expect(_control('App icon size'), findsOneWidget);
    expect(_control('Small size'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Medium size'), findsNothing);
  });

  testWidgets('sliding a finger across menu rows picks the row it lifts on', (t) async {
    await _pumpHome(t);
    await _reveal(t, find.text('Transactions').first);
    await t.longPress(find.text('Transactions').first);
    await t.pump(const Duration(milliseconds: 400));
    final g = await t.startGesture(t.getCenter(find.text('Edit Widget')));
    await t.pump();
    await g.moveTo(t.getCenter(find.text('Edit Home Screen')));
    await t.pump();
    await g.up();
    await _settle(t);
    expect(find.byType(MinusBadge), findsWidgets); // Edit Home Screen ran, not Edit Widget
  });

  testWidgets('toasts float 12pt above the Dock, clear of the header', (t) async {
    await _pumpHome(t);
    // Any toast on Home (NOW Buddy now opens its screen instead of one).
    showPNToast(t.element(find.byType(HomeDock)), 'Saved');
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 400)); // slide-in done
    final toast = t.getRect(find.byType(PNToast));
    final dock = t.getRect(find.byType(HomeDock));
    expect(dock.top - toast.bottom, moreOrLessEquals(12, epsilon: 1));
    expect(toast.top, greaterThan(t.getRect(_control('My Account')).bottom));
    await _settle(t);
  });

  testWidgets('the menu opens at the edge of the item, like iOS (no centred preview)', (t) async {
    await _pumpHome(t);
    await _reveal(t, find.text('Transfer Money'));
    final item = t.getRect(find.ancestor(of: find.text('Transfer Money'), matching: find.byType(HomeCell)));
    await t.longPress(find.text('Transfer Money'));
    await t.pump(const Duration(milliseconds: 400));
    final menu = t.getRect(find.byType(GlassMenu));
    expect((menu.left - item.left).abs(), lessThan(40)); // aligned with the item's left edge
    expect(menu.overlaps(item), isFalse); // against the item's edge, not on top of it
    // The pressed item stays sharp, drawn exactly where it is (not moved).
    final label = t.getRect(find.text('Transfer Money').first);
    final copy = t.getRect(find.text('Transfer Money').last);
    expect((copy.center - label.center).distance, lessThan(12));
    // Remove comes first, the size row last.
    expect(t.getRect(find.text('Remove Widget')).top, lessThan(t.getRect(find.text('Edit Home Screen')).top));
    expect(t.getRect(_control('Large size')).top, greaterThan(t.getRect(find.text('Edit Home Screen')).top));
  });

  testWidgets('tapping outside closes the long-press menu', (t) async {
    await _pumpHome(t);
    await _reveal(t, find.text('Transactions').first);
    await t.longPress(find.text('Transactions').first);
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Edit Widget'), findsOneWidget);
    await t.tapAt(const Offset(30, 20));
    await _settle(t);
    expect(find.text('Edit Widget'), findsNothing);
  });

  testWidgets('long-press on empty space: Add Widget gallery adds a widget and starts editing', (t) async {
    await _pumpHome(t);
    // Below the last icons: empty Home space.
    await _longPressEmptySpace(t);
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Customize'), findsOneWidget);
    await t.tap(find.text('Add Widget'));
    await _settle(t);
    expect(find.text('Widgets'), findsOneWidget);
    expect(
      find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Added'),
      findsNWidgets(7), // Transfer, Pay Bills, Top Up, Transactions, Upcoming, Savings, Feedback
    );
    final list = find.byType(ListView).last;
    // The last 'Savings' is the card title (the Quick actions preview has one too).
    final row = find.descendant(of: list, matching: find.text('Savings')).last;
    await t.scrollUntilVisible(
      row,
      120,
      scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    await t.tap(row);
    await _settle(t);
    expect(find.text('Small'), findsOneWidget);
    await t.drag(find.byType(PageView), const Offset(-300, 0));
    await _settle(t);
    expect(find.text('Medium'), findsOneWidget);
    await t.tap(_control('+ Add Widget'));
    await _settle(t);
    expect(find.text('Widgets'), findsNothing);
    expect(find.byType(MinusBadge), findsWidgets); // editing
    expect(find.text('My Savings'), findsOneWidget);
  });

  testWidgets('Add Widget: a widget already on Home offers + Add Widget on every size', (t) async {
    await _pumpHome(t);
    await _longPressEmptySpace(t);
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Add Widget'));
    await _settle(t);
    await t.tap(find.text('Upcoming payment').last);
    await _settle(t);
    expect(find.text('Small'), findsOneWidget);
    expect(_control('+ Add Widget'), findsOneWidget);
    await t.drag(find.byType(PageView), const Offset(-300, 0));
    await _settle(t);
    expect(find.text('Medium'), findsOneWidget);
    expect(_control('+ Add Widget'), findsOneWidget);
    await t.tap(_control('+ Add Widget'));
    await _settle(t);
    expect(find.text('Widgets'), findsNothing);
  });

  testWidgets('Edit Widget changes the Transactions period', (t) async {
    await _pumpHome(t);
    await _reveal(t, find.text('Transactions').first);
    await t.longPress(find.text('Transactions').first);
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('Edit Widget'));
    await _settle(t);
    await t.tap(_control('6 months'));
    await _settle(t);
    await t.tapAt(const Offset(195, 80)); // outside the sheet closes it
    await _settle(t);
    // The Small widget's net line follows the period (it was "Net · Oct").
    expect(find.text('Net · Oct'), findsNothing);
    expect(find.textContaining('Net · '), findsOneWidget);
  });

  testWidgets('app long-press offers Remove App; nothing goes in the Dock', (t) async {
    await _pumpHome(t);
    await _reveal(t, _app('Statement'));
    await t.longPress(_app('Statement'));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Remove App'), findsOneWidget);
    expect(find.text('Add to Dock'), findsNothing);
  });

  group('All Apps', () {
    Finder inPanel(Finder f) => find.descendant(of: find.byType(AppNowPanel), matching: f);

    Future<void> openAppNow(WidgetTester t) async {
      await _reveal(t, _app('All Apps'));
      await t.tap(_app('All Apps'));
      await _settle(t);
    }

    testWidgets('lists the apps not on Home; a tap opens one; removing an app adds it', (t) async {
      PNApp? opened;
      await _pumpHome(t, onOpen: (a) => opened = a);
      await openAppNow(t);
      expect(inPanel(find.text('Every ${Brand.app} app in one place')), findsOneWidget);
      expect(inPanel(find.text('Long press an app to add it back to Home.')), findsOneWidget);
      expect(inPanel(_app('Family')), findsOneWidget);
      expect(inPanel(_app('Statement')), findsNothing);
      await t.tap(inPanel(_app('Family')));
      await _settle(t);
      expect(find.byType(AppNowPanel), findsNothing);
      expect(opened, PNApp.family);
      // Remove Statement from Home: it waits in App NOW.
      await _reveal(t, _app('Statement'));
      await t.longPress(_app('Statement'));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('Remove App'));
      await _settle(t);
      await t.tap(find.text('Remove').last);
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('Removed: find it in All Apps'), findsOneWidget);
      await _settle(t);
      await openAppNow(t);
      expect(inPanel(_app('Statement')), findsOneWidget);
    });

    testWidgets('long press: Add to Home puts it back; Add Widget opens the gallery on it', (t) async {
      await _pumpHome(t);
      await openAppNow(t);
      await t.longPress(inPanel(_app('Family')));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Add to Home'), findsOneWidget);
      expect(find.text('Add Widget'), findsOneWidget);
      await t.tap(find.text('Add to Home'));
      await _settle(t);
      expect(find.byType(AppNowPanel), findsNothing);
      expect(_app('Family'), findsOneWidget);
      await openAppNow(t);
      expect(inPanel(_app('Family')), findsNothing);
      await t.longPress(inPanel(_app('NOW Adv.')));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.text('Add Widget'));
      await _settle(t);
      expect(find.text('+ Add Widget'), findsOneWidget);
    });

    testWidgets('every app on Home: All Apps says so', (t) async {
      final h = HomeController();
      for (final a in h.offHome) {
        h.addToHome(a);
      }
      _phone(t);
      await t.pumpWidget(
        MaterialApp(
          theme: PNTheme.dark(),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAppNow(context, controller: h, onOpen: (_, [_]) {}, onAddWidget: (_) {}),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await t.tap(find.text('open'));
      await _settle(t);
      expect(find.text('Every app is on your Home.'), findsOneWidget);
      expect(find.text('Long press an app to add it back to Home.'), findsNothing);
    });
  });

  testWidgets('holding past the menu enters edit mode; Done leaves it', (t) async {
    await _pumpHome(t);
    await _reveal(t, _app('Statement'));
    final g = await t.startGesture(t.getCenter(_app('Statement')));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Edit Home Screen'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 900));
    await g.up();
    await _settle(t);
    expect(find.byType(MinusBadge), findsWidgets);
    await t.tap(_control('Done'));
    await _settle(t);
    expect(find.byType(MinusBadge), findsNothing);
  });

  testWidgets('dragging an app onto another makes a folder', (t) async {
    await _pumpHome(t);
    await _enterEdit(t, 'Wealth');
    final from = t.getCenter(_app('Add Money'));
    final to = t.getCenter(_app('Wealth'));
    final g = await t.startGesture(from);
    await t.pump(const Duration(milliseconds: 250)); // hold to pick up
    for (var i = 1; i <= 10; i++) {
      await g.moveTo(Offset.lerp(from, to, i / 10)!);
      await t.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await _settle(t);
    expect(find.widgetWithText(TextField, 'New Folder'), findsOneWidget);
  });

  testWidgets('minus badge confirms; the gallery brings a removed app back', (t) async {
    await _pumpHome(t);
    await _enterEdit(t, 'Statement');
    await t.tap(_control('Remove Statement'));
    await _settle(t);
    await t.tap(find.text('Cancel'));
    await _settle(t);
    expect(_app('Statement'), findsOneWidget);
    await t.tap(_control('Remove Statement'));
    await _settle(t);
    await t.tap(find.text('Remove').last);
    await _settle(t);
    expect(_app('Statement'), findsNothing);
    await t.tap(_control('Add widget'));
    await _settle(t);
    final list = find.byType(ListView).last;
    final add = find.descendant(of: list, matching: find.widgetWithText(PNButton, 'Add'));
    await t.scrollUntilVisible(
      add,
      200,
      scrollable: find.descendant(of: list, matching: find.byType(Scrollable)),
    );
    expect(find.text('Removed apps'), findsOneWidget);
    // Clear of the sheet's bottom edge.
    await t.drag(find.descendant(of: list, matching: find.byType(Scrollable)), const Offset(0, -120));
    await t.pump();
    await t.tap(add);
    await _settle(t);
    expect(_app('Statement'), findsOneWidget);
  });
}
