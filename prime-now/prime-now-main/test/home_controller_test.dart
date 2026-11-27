import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/features/settings/settings_data.dart' show AppRelease;
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/dashboard/data/app_catalog.dart';
import 'package:prime_now/features/dashboard/data/home_controller.dart';
import 'package:prime_now/features/dashboard/data/quick_actions.dart';
import 'package:prime_now/features/dashboard/widgets/home_tiles.dart' show HomeGrid;
import 'package:prime_now/features/transactions/data/money_flow_history.dart';

class _MemoryStore implements HomeStore {
  String? saved;
  @override
  Future<String?> read() async => saved;
  @override
  Future<void> write(String json) async => saved = json;
}

void main() {
  late HomeController h;
  setUp(() => h = HomeController());

  test('remove sends app to hidden, add brings it back at the end', () {
    expect(h.remove('statement'), 'Removed: find it in All Apps');
    expect(h.find('statement'), isNull);
    expect(h.hidden, [PNApp.statement]);
    h.addFromHidden(PNApp.statement);
    expect(h.layout.last.id, 'statement');
    expect(h.hidden, isEmpty);
  });

  test('removing a widget says so; Quick actions can be added back', () {
    expect(h.remove('transactions'), 'Removed: find it in All Apps');
    expect(h.hasWidget('shortcuts'), isFalse); // not on Home by default
    h.addWidget('shortcuts', TileSize.s);
    expect(h.remove('shortcuts'), 'Widget removed — add it again from Add Widget');
    expect(h.hasWidget('shortcuts'), isFalse);
    h.addWidget('shortcuts', TileSize.m);
    expect(h.layout.first, isA<ShortcutsItem>().having((x) => x.size, 'size', TileSize.m));
  });

  test('All Apps cannot be removed', () {
    h.remove('appnow');
    expect(h.find('appnow'), isNotNull);
  });

  test('addWidget turns an icon into a widget at the top', () {
    h.addWidget('savings', TileSize.l);
    expect(h.layout.first, isA<AppItem>().having((x) => x.size, 'size', TileSize.l));
    expect(h.layout.where((x) => x.id == 'savings').length, 1);
    expect(h.hasWidget('savings'), isTrue);
  });

  test('All Apps lists the apps not on Home; Add to Home puts one back; widgets count as on Home', () {
    // As released, NOW Advance and Family wait in App NOW.
    expect(h.offHome, containsAll([PNApp.nowadvance, PNApp.family]));
    expect(h.offHome, isNot(contains(PNApp.appnow)));
    expect(h.offHome, isNot(contains(PNApp.transfer))); // a widget is on Home
    h.remove('statement');
    expect(h.offHome, contains(PNApp.statement));
    h.addToHome(PNApp.statement);
    expect(h.offHome, isNot(contains(PNApp.statement)));
    expect(h.layout.last.id, 'statement');
    h.addWidget('nowadvance', TileSize.s);
    expect(h.offHome, isNot(contains(PNApp.nowadvance)));
    // Every app on Home: App NOW is empty.
    for (final a in h.offHome) {
      h.addToHome(a);
    }
    expect(h.offHome, isEmpty);
  });

  test('default Home (v2): money first, then smart widgets, icons, tracking, rarely used, feedback (alpha)', () {
    expect(h.layout.whereType<FolderItem>(), isEmpty); // Loan and NOW Advance are icons
    final sizes = [for (final i in h.layout) i.size];
    final cells = HomeGrid.pack(sizes);
    final at = {for (var i = 0; i < h.layout.length; i++) h.layout[i].id: (cells[i], sizes[i])};
    // (column, row) of each tile's top-left cell, with its size.
    expect(at, {
      'transfer': ((0, 0), TileSize.m), // rows 1–2
      'pay': ((0, 2), TileSize.s), // rows 3–4
      'topup': ((2, 2), TileSize.s),
      'addmoney': ((0, 4), TileSize.icon), // row 5
      'contacts': ((1, 4), TileSize.icon),
      'statement': ((2, 4), TileSize.icon),
      'expenditure': ((3, 4), TileSize.icon),
      'transactions': ((0, 5), TileSize.s), // rows 6–7
      'upcoming': ((2, 5), TileSize.s),
      'savings': ((0, 7), TileSize.m), // rows 8–9
      'loan': ((0, 9), TileSize.icon), // row 10
      'circle': ((1, 9), TileSize.icon),
      'appnow': ((2, 9), TileSize.icon),
      'settings': ((3, 9), TileSize.icon),
      'myQr': ((0, 10), TileSize.icon), // row 11
      'business': ((1, 10), TileSize.icon),
      if (AppRelease.isAlpha) 'support': ((0, 11), TileSize.m), // alpha only
    });
    // No two Medium widgets touch.
    for (var k = 1; k < sizes.length; k++) {
      expect(sizes[k] == TileSize.m && sizes[k - 1] == TileSize.m, isFalse);
    }
    expect(h.dock, isEmpty); // the Dock is Bangla QR and Assistant
  });

  test('not alpha: no Feedback widget; leaving alpha takes it off only where the default put it', () {
    expect(HomeController.defaultLayout(alpha: false).any((i) => i.id == 'support'), isFalse);
    expect(HomeController.defaultLayout(alpha: true).last, isA<AppItem>().having((i) => i.size, 'size', TileSize.m));
    addTearDown(() => AppRelease.override = null);
    AppRelease.override = true;
    final saved = HomeController().toJson();
    AppRelease.override = false;
    expect((HomeController()..restore(saved)).layout.any((i) => i.id == 'support'), isFalse);
    // Moved (no longer last), it stays.
    AppRelease.override = true;
    final moved = HomeController()..move('support', 'transfer', after: true);
    final json = moved.toJson();
    AppRelease.override = false;
    expect((HomeController()..restore(json)).layout.any((i) => i.id == 'support'), isTrue);
  });

  test('Reset puts widgets and icons back; the Dock and hidden apps stay', () {
    h
      ..remove('statement')
      ..setSize('pay', TileSize.icon);
    h.resetLayout();
    expect(
      [for (final x in h.layout) (x.id, x.size)],
      [
        for (final x in HomeController.defaultLayout())
          if (x.id != 'statement') (x.id, x.size),
      ],
    );
    expect(h.hidden, [PNApp.statement]); // still hidden, not back on Home
  });

  test('the cell grid: icons take the free cells beside a Small tile; a tile that doesn’t fit starts a new row', () {
    const i = TileSize.icon, s = TileSize.s, m = TileSize.m, l = TileSize.l;
    // A Small, then four icons: they fill the 2×2 beside it instead of wrapping below.
    expect(HomeGrid.pack([s, i, i, i, i]), [(0, 0), (2, 0), (3, 0), (2, 1), (3, 1)]);
    // One icon, then a Small: the Small sits beside it and later icons fill under the first.
    expect(HomeGrid.pack([i, s, i, i]), [(0, 0), (1, 0), (3, 0), (0, 1)]);
    // A Medium needs a whole row: it goes below, and a later icon backfills the gap above.
    expect(HomeGrid.pack([i, m, i]), [(0, 0), (0, 1), (1, 0)]);
    // Sizes in cells: a Small is two icon rows tall, a Large four.
    expect(HomeGrid.height(s, 342), 2 * HomeGrid.iconHeight + HomeGrid.rowGap);
    expect(HomeGrid.height(m, 342), HomeGrid.height(s, 342));
    expect(HomeGrid.height(l, 342), 4 * HomeGrid.iconHeight + 3 * HomeGrid.rowGap);
    expect(HomeGrid.width(s, 342), 2 * HomeGrid.width(i, 342) + HomeGrid.gap);
    expect(HomeGrid.width(m, 342), 342);
  });

  test('Home edits still work on the grid: move, resize, merge into a folder, dissolve, add a widget', () {
    h.move('statement', 'pay', after: false);
    expect(h.layout[1].id, 'statement');
    h.setSize('upcoming', TileSize.m);
    expect((h.find('upcoming') as AppItem).size, TileSize.m);
    final r = h.merge('appnow', 'circle');
    final f = h.find(r.openFolder!) as FolderItem;
    expect(f.apps, [PNApp.circle, PNApp.appnow]);
    // Still packs without overlap: every cell is used at most once.
    final sizes = [for (final x in h.layout) x.size];
    final cells = HomeGrid.pack(sizes);
    final used = <(int, int)>{};
    for (var k = 0; k < sizes.length; k++) {
      final (w, hh) = HomeGrid.span(sizes[k]);
      for (var y = 0; y < hh; y++) {
        for (var x = 0; x < w; x++) {
          expect(used.add((cells[k].$1 + x, cells[k].$2 + y)), isTrue, reason: h.layout[k].id);
        }
      }
    }
    // Saved and restored as it is.
    final saved = h.toJson();
    final again = HomeController()..restore(saved);
    expect([for (final x in again.layout) (x.id, x.size)], [for (final x in h.layout) (x.id, x.size)]);
  });

  test('the catalogue: Loan (Hishabee), NOW Advance and WeGrow by those names', () {
    expect(PNApp.loan.label, 'Loan');
    expect(PNApp.loan.content.title, 'Loan');
    expect(PNApp.nowadvance.label, 'NOW Advance');
    expect(PNApp.wegrow.label, 'WeGrow');
    expect(PNApp.nowadvance.content.title, 'NOW Advance');
    expect(PNApp.wegrow.content.title, 'WeGrow');
  });

  test('Quick actions default: NOW Advance and WeGrow where Loan was', () {
    final names = [for (final a in QuickAction.defaults) a.label];
    expect(names, isNot(contains('Loan')));
    expect(names.sublist(0, 4), ['Pay', 'Top Up', 'NOW Advance', 'WeGrow']);
    expect(QuickAction.nowadvance.cellLabel, 'NOW Adv.'); // icon-sized in the widget
    expect(QuickAction.wegrow.cellLabel, 'WeGrow');
    expect(QuickAction.nowadvance.target, PNApp.nowadvance);
    expect(QuickAction.wegrow.target, PNApp.wegrow);
  });

  test('a saved Home that names an app that no longer exists falls back to the default', () {
    final before = h.toJson();
    h.restore(before.replaceFirst('"loan"', '"gone"'));
    expect(h.toJson(), before);
  });

  test('merging two icons makes a folder; dropping onto a folder adds to it', () {
    final r = h.merge('appnow', 'circle');
    expect(r.openFolder, isNotNull);
    final f = h.find(r.openFolder!) as FolderItem;
    expect(f.apps, [PNApp.circle, PNApp.appnow]);
    h.renameFolder(f.id, 'Money');
    expect(h.merge('contacts', f.id).toast, 'Added to Money');
    expect((h.find(f.id) as FolderItem).apps.last, PNApp.contacts);
    expect(h.merge('upcoming', 'statement').openFolder, isNull, reason: 'widgets do not fold');
  });

  test('a folder left with one app dissolves; removing a folder puts its apps back', () {
    final fid = h.merge('appnow', 'circle').openFolder!;
    expect(h.removeFromFolder(fid, PNApp.circle), isTrue);
    expect(h.find(fid), isNull);
    expect(h.find('appnow'), isA<AppItem>());
    final fid2 = h.merge('contacts', 'expenditure').openFolder!;
    final i = h.layout.indexWhere((x) => x.id == fid2);
    h.remove(fid2);
    expect(h.layout.sublist(i, i + 2).map((x) => x.id), ['expenditure', 'contacts']);
  });

  test('move reorders before/after a target', () {
    h.move('statement', 'addmoney', after: false);
    final ids = h.layout.map((x) => x.id).toList();
    expect(ids.indexOf('statement'), ids.indexOf('addmoney') - 1);
  });

  test('resize widgets and Quick actions', () {
    h.setSize('savings', TileSize.m);
    expect((h.find('savings') as AppItem).size, TileSize.m);
    h.addWidget('shortcuts', TileSize.s);
    h.setSize('shortcuts', TileSize.l);
    expect(h.find('shortcuts')!.size, TileSize.l);
  });

  test('an older saved Home that docks Settings gets Settings and My QR on Home; the Dock empties', () {
    final old = jsonDecode(
      (HomeController()
            ..layout = [AppItem(PNApp.pay)]
            ..dock = [PNApp.scan, PNApp.settings])
          .toJson(),
    ) as Map<String, Object?>;
    old['v'] = 2;
    final b = HomeController()..restore(jsonEncode(old));
    expect(b.dock, isEmpty);
    // Family and Business joined older saves once.
    expect(b.layout.map((i) => (i.id, i.size)), [
      ('pay', TileSize.icon),
      ('settings', TileSize.m),
      ('family', TileSize.icon),
      ('business', TileSize.icon),
      ('myQr', TileSize.icon),
    ]);
  });

  test('Family joins a saved Home once, after Circle; one that hid it keeps it hidden', () {
    String v2(HomeController h) => h.toJson().replaceFirst('"v":3', '"v":2');
    final old = HomeController()..layout = [AppItem(PNApp.pay), AppItem(PNApp.circle), AppItem(PNApp.settings)];
    final b = HomeController()..restore(v2(old));
    expect(b.layout.map((i) => i.id), ['pay', 'circle', 'family', 'business', 'settings', 'myQr']);
    // Restored again, it isn't added twice.
    final c = HomeController()..restore(b.toJson());
    expect(c.layout.where((i) => i.id == 'family'), hasLength(1));

    final hid = HomeController()
      ..layout = [AppItem(PNApp.circle)]
      ..hidden = [PNApp.family];
    final d = HomeController()..restore(v2(hid));
    expect(d.layout.map((i) => i.id), ['circle', 'business', 'myQr']);
    // Saved since the release layout (v3): nothing is added back.
    final e = HomeController()..restore(hid.toJson());
    expect(e.layout.map((i) => i.id), ['circle', 'myQr']);
  });

  test('layout and widget settings survive a restart', () async {
    final store = _MemoryStore();
    final a = HomeController(store: store);
    a.setSize('upcoming', TileSize.l);
    a.merge('savings', 'contacts');
    a.updateSettings(
      (s) => s.copyWith(
        flowPeriod: FlowPeriod.six,
        pinned: ['01911-000333'],
        shortcuts: [QuickAction.donate, QuickAction.pay],
        hiddenBills: {'desco'},
      ),
    );
    final b = HomeController(store: store);
    await b.load();
    expect(b.toJson(), a.toJson());
    expect(b.find('upcoming')!.size, TileSize.l);
    expect(b.settings.flowPeriod, FlowPeriod.six);
    expect(b.settings.shortcuts, [QuickAction.donate, QuickAction.pay]);
  });

  test('corrupt saved data keeps the default Home', () {
    final before = h.toJson();
    h.restore('{"v":1,"layout":[{"t":"app","app":"nope"}]}');
    expect(h.toJson(), before);
  });
}
