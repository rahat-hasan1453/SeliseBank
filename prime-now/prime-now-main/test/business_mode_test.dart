import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/business/business_mode.dart';
import 'package:prime_now/features/business/business_shell.dart';
import 'package:prime_now/features/business/business_ui.dart';
import 'package:prime_now/features/contacts/benny_book.dart';
import 'package:prime_now/features/dashboard/dashboard_screen.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/data/home_store.dart';
import 'package:prime_now/features/dashboard/overlays/widget_sheets.dart';
import 'package:prime_now/features/settings/settings_data.dart';
import 'package:prime_now/features/settings/settings_screen.dart';
import 'package:prime_now/features/sme/sme_data.dart';
import 'package:prime_now/features/transactions/data/transactions.dart';
import 'package:prime_now/features/transfer/transfer_screen.dart';
import 'package:prime_now/features/upcoming/upcoming_data.dart';

class _MemoryStore implements HomeStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String json) async {}
}

Future<void> _settle(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void _phone(WidgetTester t) {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
}

void _business() {
  appMode.value = AppMode.business;
  addTearDown(() => appMode.value = AppMode.personal);
}

List<PNApp> _apps(HomeController c) => [
  for (final it in c.layout)
    if (it is AppItem) it.app else if (it is FolderItem) ...it.apps,
];

/// Business mode: one business, its own mode. Data never shared with
/// personal, its own Home, the SME mPIN gate (see sme_test), "You" in
/// Transfer, no skins, and personal again after.
void main() {
  tearDown(() {
    appMode.value = AppMode.personal;
    setBusinessDemo(SmeDemo.active);
  });

  test('mode isolation: Bennys, history and schedules are never shared', () {
    final now = DateTime(2026, 11, 14, 10);
    final personal = bennyBook;
    final personalNames = {for (final c in personal.contacts) c.name};
    final personalTxns = {for (final x in mockTransactions(now)) x.name};

    appMode.value = AppMode.business;
    expect(identical(bennyBook, personal), isFalse);
    final names = {for (final c in bennyBook.contacts) c.name};
    expect(names, containsAll(['Meghna Rice Mills', 'Karim Wholesale', 'Haque Properties', 'Sohel Ahmed']));
    expect(names.intersection(personalNames), isEmpty);
    // Every business Benny has its role.
    expect(bennyBook.contacts.every((c) => c.role != null), isTrue);
    final bizTxns = {for (final x in mockTransactions(now)) x.name};
    expect(bizTxns.intersection(personalTxns), isEmpty);
    expect(identical(upcomingBook, personalUpcomingBook), isFalse);
    expect([for (final p in upcomingBook.schedules) p.name], contains('Shop rent'));

    appMode.value = AppMode.personal;
    expect(identical(bennyBook, personal), isTrue);
    expect(identical(upcomingBook, personalUpcomingBook), isTrue);
  });

  test('a business that has just opened has nothing yet', () {
    setBusinessDemo(SmeDemo.justOpened);
    appMode.value = AppMode.business;
    expect(bennyBook.contacts, isEmpty);
    expect(mockTransactions(), isEmpty);
    expect(upcomingBook.schedules, isEmpty);
    expect(businessData.collections.amount, 0);
  });

  test('Home layout per mode: business has its own, never Family, Split NOW or Business', () {
    final personal = HomeController();
    final business = HomeController(business: true);
    // Personal has them (Family waits in App NOW, as released).
    expect([..._apps(personal), ...personal.offHome], containsAll(HomeController.notInBusiness));
    expect(business.layout.take(4).map((it) => (it as AppItem).app), [
      PNApp.collections,
      PNApp.transfer,
      PNApp.upcoming,
      PNApp.transactions,
    ]);
    expect(business.layout.first.size, TileSize.m);
    expect(_apps(business).where(HomeController.notInBusiness.contains), isEmpty);
    // A saved Home that has them (personal's) never brings them into business.
    business.restore(personal.toJson());
    expect(_apps(business).where(HomeController.notInBusiness.contains), isEmpty);
    expect(PrefsHomeStore.business, isNot(PrefsHomeStore.personal));
  });

  testWidgets('business Home: welcome, seal, Collections today, Due soon, Merchant; no upgrade capsule', (t) async {
    _phone(t);
    _business();
    var personal = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: businessTheme(colorful: false),
        home: DashboardScreen(onPersonal: () => personal++, homeStore: _MemoryStore(), devPreview: false),
      ),
    );
    await _settle(t);
    expect(find.text('WELCOME TO BUSINESS'), findsOneWidget);
    expect(find.text('Rahman Traders'), findsOneWidget);
    expect(find.byType(BusinessSeal), findsOneWidget);
    expect(find.text('Collections today'), findsOneWidget);
    expect(find.text('Due soon'), findsOneWidget);
    expect(find.text('Merchant'), findsOneWidget); // the Dock's My QR
    expect(find.text('Raise your limits'), findsNothing);
    expect(find.text('My QR'), findsNothing);
    // Not "My Account": that's the personal one.
    expect(find.text('Business Account'), findsOneWidget);
    expect(find.text('My Account'), findsNothing);
    await t.tap(find.text('Personal'));
    await _settle(t, 3);
    expect(personal, 1);
  });

  testWidgets('"You" always shows in Transfer, even with no favourites; personal offers both own accounts', (t) async {
    _phone(t);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: const TransferScreen(favorites: [], recent: []),
      ),
    );
    await _settle(t);
    expect(find.text('You'), findsOneWidget);
    await t.tap(find.text('You'));
    await _settle(t);
    expect(find.text('Send to your own account'), findsOneWidget);
    expect(find.text('Rahman Traders · Business'), findsOneWidget);
    await t.tap(find.text('Rahman Traders · Business'));
    await _settle(t);
    expect(find.textContaining('How much'), findsWidgets);
  });

  testWidgets('business "You" sends straight to the personal account', (t) async {
    _phone(t);
    _business();
    await t.pumpWidget(
      MaterialApp(
        theme: businessTheme(colorful: false),
        home: TransferScreen(favorites: businessData.favorites, recent: businessData.recent),
      ),
    );
    await _settle(t);
    expect(find.text('Rahman Traders · Business'), findsOneWidget); // the module chip
    await t.tap(find.text('You'));
    await _settle(t);
    expect(find.text('Send to your own account'), findsNothing);
    expect(find.textContaining('How much'), findsWidgets);
    expect(find.textContaining('Mariah Khatun · Personal'), findsWidgets);
  });

  testWidgets('no skins in business: Preferences has no Skin, and the look is business’s own', (t) async {
    _phone(t);
    final settings = SettingsState(const SettingsProfile());
    addTearDown(settings.dispose);
    Future<void> prefs(ThemeData theme) async {
      await t.pumpWidget(MaterialApp(theme: theme, home: Scaffold(body: PreferencesPage(settings: settings))));
      await _settle(t, 3);
    }

    await prefs(PNTheme.dark());
    expect(find.text('SKIN'), findsOneWidget);
    _business();
    await prefs(businessTheme(colorful: false));
    expect(find.text('SKIN'), findsNothing);
    final c = businessTheme(colorful: false).extension<PNTheme>()!.colors;
    expect(c.skinColors, same(businessLook));
  });

  testWidgets('leaving business (or closing it) puts the app back in personal mode', (t) async {
    expect(appMode.value, AppMode.personal);
    await t.pumpWidget(
      MaterialApp(
        theme: PNTheme.dark(),
        home: BusinessShell(home: (_) => const SizedBox()),
      ),
    );
    expect(appMode.value, AppMode.business);
    await t.pumpWidget(const SizedBox());
    expect(appMode.value, AppMode.personal);
  });

  testWidgets('a selected tab reads on a white (business) thumb: dark ink, never white on white', (t) async {
    _phone(t);
    final theme = businessTheme(colorful: false);
    await t.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: PNTabTrack<int>(
            value: 0,
            onChanged: (_) {},
            items: const [(value: 0, label: 'All', count: null), (value: 1, label: 'Bills', count: null)],
          ),
        ),
      ),
    );
    final ink = theme.extension<PNTheme>()!.colors.primaryInk;
    final all = t.widget<Text>(find.byWidgetPredicate((w) => w is Text && w.textSpan?.toPlainText() == 'All'));
    expect(all.style?.color, ink);
    expect(ink, isNot(Colors.white));
  });

  testWidgets('business Home: the open card pushes the widgets below it, no overlap', (t) async {
    _phone(t);
    _business();
    await t.pumpWidget(
      MaterialApp(
        theme: businessTheme(colorful: false),
        home: DashboardScreen(onPersonal: () {}, homeStore: _MemoryStore(), devPreview: false),
      ),
    );
    await _settle(t);
    await t.tap(find.text('Active'));
    await _settle(t, 10);
    final details = t.getRect(find.text('Date of issue')).bottom;
    final widgetTop = t.getRect(find.text('Collections today')).top;
    expect(widgetTop, greaterThan(details));
  });

  testWidgets('Collections today: the card shows what came in; only Show QR opens the QR', (t) async {
    _phone(t);
    _business();
    await t.pumpWidget(
      MaterialApp(
        theme: businessTheme(colorful: false),
        home: DashboardScreen(onPersonal: () {}, homeStore: _MemoryStore(), devPreview: false),
      ),
    );
    await _settle(t);
    expect(find.text('৳18,450'), findsOneWidget);
    expect(find.text('23 payments · last 4 min ago'), findsOneWidget);
    await t.tap(find.text('৳18,450'));
    await _settle(t, 20);
    // The Transactions sheet's own rows: today's Merchant QR payments only.
    expect(find.text('Collections today'), findsNWidgets(2));
    expect(find.text('Search by name, account or channel'), findsNothing);
    expect(find.text('HAQUE PROPERTIES'), findsNothing);
    expect(find.text('Merchant QR'), findsWidgets);
    expect(find.text('Customers scan this to pay Rahman Traders.'), findsNothing);
    await t.tap(find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == 'Show QR').last);
    await _settle(t, 20);
    expect(find.text('Customers scan this to pay Rahman Traders.'), findsOneWidget);
  });

  test('Add Widget offers each mode only its own: no Split NOW, Family or Business in business', () {
    List<String> ids() => [for (final e in [...featuredWidgets(), ...shortcutWidgets()]) e.id];
    expect(ids(), isNot(contains(PNApp.collections.name)));
    expect(ids(), containsAll([PNApp.circle.name, PNApp.family.name, PNApp.business.name]));
    appMode.value = AppMode.business;
    expect(ids(), contains(PNApp.collections.name));
    for (final a in HomeController.notInBusiness) {
      expect(ids(), isNot(contains(a.name)));
    }
    appMode.value = AppMode.personal;
  });

  test('Merchant QR is a Home app (the Dock is fixed); Collections today is its own widget', () {
    final h = HomeController(business: true);
    expect(h.dock, isEmpty);
    expect(h.layout.whereType<AppItem>().map((i) => (i.app, i.size)), contains((PNApp.myQr, TileSize.icon)));
    expect(h.hasWidget(PNApp.collections.name), isTrue);
    // An earlier business Home with Collections on My QR comes back fixed.
    final old = HomeController(business: true)
      ..layout = [AppItem(PNApp.myQr, TileSize.m), ...HomeController.businessLayout().skip(1)];
    h.restore(old.toJson());
    expect(h.layout.first, isA<AppItem>().having((i) => i.app, 'app', PNApp.collections));
  });
}
