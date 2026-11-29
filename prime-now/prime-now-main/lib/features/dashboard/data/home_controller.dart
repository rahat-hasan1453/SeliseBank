import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../../brand/feature_flags.dart';
import '../../../design_system/design_system.dart';
import '../../transactions/data/money_flow_history.dart';
import '../../business/business_mode.dart' show inBusiness;
import '../../settings/settings_data.dart' show AppRelease;
import 'app_catalog.dart';
import 'quick_actions.dart';

/// How an item sits on Home. [icon] is an app icon (a quarter of a row); the
/// rest are iOS widget sizes on a 2-column grid: [s] one column (square),
/// [m] both columns × one row, [l] both columns × two rows.
enum TileSize {
  icon('App icon'),
  s('Small'),
  m('Medium'),
  l('Large');

  const TileSize(this.label);
  final String label;

  bool get isWidget => this != icon;
}

sealed class HomeItem {
  const HomeItem(this.id);
  final String id;
}

class AppItem extends HomeItem {
  AppItem(this.app, [this.size = TileSize.icon]) : super(app.name);
  final PNApp app;
  final TileSize size;

  AppItem resized(TileSize s) => AppItem(app, s);
}

class FolderItem extends HomeItem {
  const FolderItem(super.id, {required this.name, required this.apps});
  final String name;
  final List<PNApp> apps;

  FolderItem copyWith({String? name, List<PNApp>? apps}) =>
      FolderItem(id, name: name ?? this.name, apps: apps ?? this.apps);
}

/// The Quick actions widget (no app of its own). Its shortcuts live in [HomeSettings].
class ShortcutsItem extends HomeItem {
  const ShortcutsItem([this.size = TileSize.s]) : super(key);
  static const key = 'shortcuts';
  final TileSize size;
}

/// Getting started (Large, first on Home while a new customer sets up).
/// Its rows live in `gettingStarted`.
class ChecklistItem extends HomeItem {
  const ChecklistItem() : super(key);
  static const key = 'checklist';
}

/// Widget settings ("Edit Widget").
@immutable
class HomeSettings {
  const HomeSettings({
    this.pinned = const [],
    this.shortcuts = QuickAction.defaults,
    this.hiddenBills = const {},
    this.flowPeriod = FlowPeriod.month,
  });

  /// Transfer: recipient ids shown first.
  final List<String> pinned;

  /// Quick actions, in order.
  final List<QuickAction> shortcuts;

  /// Upcoming: bills the user chose not to show.
  final Set<String> hiddenBills;

  /// Money Flow: the period it sums.
  final FlowPeriod flowPeriod;

  HomeSettings copyWith({
    List<String>? pinned,
    List<QuickAction>? shortcuts,
    Set<String>? hiddenBills,
    FlowPeriod? flowPeriod,
  }) => HomeSettings(
    pinned: pinned ?? this.pinned,
    shortcuts: shortcuts ?? this.shortcuts,
    hiddenBills: hiddenBills ?? this.hiddenBills,
    flowPeriod: flowPeriod ?? this.flowPeriod,
  );

  Map<String, Object?> toJson() => {
    'pinned': pinned,
    'shortcuts': [for (final a in shortcuts) a.name],
    'hiddenBills': hiddenBills.toList(),
    'flowPeriod': flowPeriod.name,
  };

  static HomeSettings fromJson(Map<String, Object?> j) => HomeSettings(
    pinned: [...?(j['pinned'] as List?)?.cast<String>()],
    shortcuts: [
      for (final n in (j['shortcuts'] as List? ?? const []).cast<String>()) ?QuickAction.values.asNameMap()[n],
    ],
    hiddenBills: {...?(j['hiddenBills'] as List?)?.cast<String>()},
    flowPeriod: FlowPeriod.values.asNameMap()[j['flowPeriod']] ?? FlowPeriod.month,
  );
}

/// Where Home is saved between launches.
abstract interface class HomeStore {
  Future<String?> read();
  Future<void> write(String json);
}

/// Home Screen state and every edit the prototype supports. Methods that the
/// user should get feedback for return the toast text.
class HomeController extends ChangeNotifier {
  HomeController({this.store, this.business = false, this.latest = false});

  final HomeStore? store;

  /// The business Home: its own default layout, saved apart from personal's,
  /// and never Family, Split NOW or Business.
  final bool business;

  /// The Demo sheet's Latest release Home: the release's layout, saved apart,
  /// and only the apps the release has.
  final bool latest;

  /// Apps the Dock holds; NOW Buddy is pinned after them and doesn't count.
  static const maxDockApps = 4;
  static const maxFolderPreview = 4;

  /// The default Home, in the order tiles take their cells (each the first
  /// free ones that fit, see `HomeGrid.pack`). Moving money first, then the
  /// widgets that can show something due, everyday icons, tracking and
  /// growing, what's used rarely, and (alpha only) feedback. Widget rows
  /// alternate with icon rows; no two Medium widgets touch:
  ///
  ///     Transfer Money (M) ...............
  ///     Pay Bills (S)    | Top Up (S)
  ///     Add Money  My Bennys  Statement  Expenditure
  ///     Transactions (S) | Upcoming (S)
  ///     My Savings (M) ...................
  ///     Loan  Split NOW  App NOW  Settings
  ///     My QR  Business
  ///     Feedback & Support (M) ........... (alpha only)
  ///
  /// As released; NOW Advance and Family wait in App NOW. No default
  /// folders: Loan holds WeGrow.
  static List<HomeItem> defaultLayout({bool? alpha}) => [
    AppItem(PNApp.transfer, TileSize.m),
    AppItem(PNApp.pay, TileSize.s),
    AppItem(PNApp.topup, TileSize.s),
    for (final a in const [PNApp.addmoney, PNApp.contacts, PNApp.statement, PNApp.expenditure]) AppItem(a),
    AppItem(PNApp.transactions, TileSize.s),
    AppItem(PNApp.upcoming, TileSize.s),
    AppItem(PNApp.savings, TileSize.m),
    for (final a in const [PNApp.loan, PNApp.circle, PNApp.appnow, PNApp.settings, PNApp.myQr, PNApp.business])
      AppItem(a),
    if (alpha ?? AppRelease.isAlpha) AppItem(PNApp.support, TileSize.m),
  ];

  /// The business Home's default: money coming in first (Collections on
  /// Merchant QR), then Transfer, what's due and the history.
  ///
  ///     Collections today (M) ............
  ///     Transfer Money (M) ...............
  ///     Due soon (S)     | Transactions (S)
  ///     Pay  Add Money  My Bennys  Statement
  ///     Top Up  Expenses  Savings  Loan
  ///     NOW Advance  App NOW  Settings  My QR (Merchant QR)
  static List<HomeItem> businessLayout() => [
    AppItem(PNApp.collections, TileSize.m),
    AppItem(PNApp.transfer, TileSize.m),
    AppItem(PNApp.upcoming, TileSize.s),
    AppItem(PNApp.transactions, TileSize.s),
    for (final a in const [PNApp.pay, PNApp.addmoney, PNApp.contacts, PNApp.statement]) AppItem(a),
    for (final a in const [PNApp.topup, PNApp.expenditure, PNApp.savings, PNApp.loan]) AppItem(a),
    for (final a in const [PNApp.nowadvance, PNApp.appnow, PNApp.settings, PNApp.myQr]) AppItem(a),
  ];

  /// Apps business mode doesn't have.
  static const notInBusiness = {PNApp.family, PNApp.circle, PNApp.business};

  /// Apps only business mode has.
  static const onlyInBusiness = {PNApp.collections};

  /// Whether [app] belongs on this Home (Add Widget offers only these).
  static bool fits(PNApp app, {required bool business, bool latest = false}) =>
      FeatureFlags.on(app) &&
      !(business ? notInBusiness : onlyInBusiness).contains(app) &&
      !(latest && notInLatest.contains(app));

  /// Apps the released app doesn't have (Latest release leaves them out).
  static const notInLatest = {PNApp.nowadvance, PNApp.wegrow, PNApp.family, PNApp.business, PNApp.collections};

  /// Latest release's Home, as in the release screenshots:
  ///
  ///     Transfer Money (M) ...............
  ///     Pay (S)          | Top Up (S)
  ///     Split NOW (S)    | Add Money  My Bennys
  ///                      | Expenditure  Loan
  ///     Transactions (S) | Savings (S)
  ///     App NOW  My QR  Statement  Settings
  ///     Feedback & Support (M) ...........
  static List<HomeItem> latestLayout() => [
    AppItem(PNApp.transfer, TileSize.m),
    AppItem(PNApp.pay, TileSize.s),
    AppItem(PNApp.topup, TileSize.s),
    AppItem(PNApp.circle, TileSize.s),
    for (final a in const [PNApp.addmoney, PNApp.contacts, PNApp.expenditure, PNApp.loan]) AppItem(a),
    AppItem(PNApp.transactions, TileSize.s),
    AppItem(PNApp.savings, TileSize.s),
    for (final a in const [PNApp.appnow, PNApp.myQr, PNApp.statement, PNApp.settings]) AppItem(a),
    AppItem(PNApp.support, TileSize.m),
  ];

  List<HomeItem> _defaults() => gated(
    business
        ? businessLayout()
        : latest
        ? latestLayout()
        : defaultLayout(),
  );

  /// [items] without the apps [FeatureFlags] turns off (folders keep the
  /// rest, and go when nothing is left).
  static List<HomeItem> gated(List<HomeItem> items) => [
    for (final it in items)
      switch (it) {
        AppItem(:final app) when !FeatureFlags.on(app) => null,
        FolderItem(:final apps) when !apps.every(FeatureFlags.on) =>
          apps.any(FeatureFlags.on) ? it.copyWith(apps: apps.where(FeatureFlags.on).toList()) : null,
        _ => it,
      },
  ].nonNulls.toList();

  late List<HomeItem> layout = _defaults();

  /// Edit mode's "Reset to default layout": widgets and icons only (the Dock
  /// and hidden apps stay as they are, and aren't added back to Home).
  void resetLayout() {
    // Hidden and docked apps stay where they are, so they aren't on Home twice.
    bool kept(PNApp a) => !hidden.contains(a) && !dock.contains(a);
    layout = [
      for (final it in _defaults())
        switch (it) {
          AppItem(:final app) when !kept(app) => null,
          FolderItem(:final apps) when apps.any((a) => !kept(a)) => FolderItem(
            it.id,
            name: it.name,
            apps: apps.where(kept).toList(),
          ),
          _ => it,
        },
    ].nonNulls.where((it) => it is! FolderItem || it.apps.isNotEmpty).toList();
    _save();
    notifyListeners();
  }

  /// Leaving alpha takes the Feedback widget off Home, but only where the
  /// default put it (last, Medium); moved or resized, it stays. Back in alpha
  /// (the dev switch) it returns if it isn't on Home at all.
  void applyRelease() {
    final last = layout.lastOrNull;
    final atDefault = last is AppItem && last.app == PNApp.support && last.size == TileSize.m;
    if (!AppRelease.isAlpha && atDefault) {
      layout = [...layout]..removeLast();
    } else if (AppRelease.isAlpha && !_onHome(PNApp.support)) {
      layout = [...layout, AppItem(PNApp.support, TileSize.m)];
    } else {
      return;
    }
    _save();
    notifyListeners();
  }

  /// What a removed icon or widget says: its app now waits in App NOW.
  static const removedToAppNow = 'Removed: find it in All Apps';

  /// The apps App NOW lists: every app of this Home that isn't on it as an
  /// icon or a widget (in a folder counts as on Home). App NOW itself always
  /// stays; Bangla QR is the Dock's scanner; WeGrow lives inside Loan.
  List<PNApp> get offHome => [
    for (final a in PNApp.values)
      if (fits(a, business: business, latest: latest) &&
          !const {PNApp.appnow, PNApp.scan, PNApp.wegrow}.contains(a) &&
          !_onHome(a))
        a,
  ];

  /// App NOW's "Add to Home": the icon takes the first free spot on Home.
  void addToHome(PNApp app) => _set(() {
    hidden = hidden.where((a) => a != app).toList();
    if (!_onHome(app)) layout = [...layout, AppItem(app)];
  });

  bool _onHome(PNApp a) =>
      layout.any((it) => (it is AppItem && it.app == a) || (it is FolderItem && it.apps.contains(a)));

  /// Apps in the Dock. As released the Dock is fixed (Bangla QR and NOW
  /// Buddy), so this stays empty; a saved Home's docked apps move to Home.
  List<PNApp> dock = [];
  List<PNApp> hidden = [];
  HomeSettings settings = const HomeSettings();
  bool editing = false;

  HomeItem? find(String id) {
    for (final it in layout) {
      if (it.id == id) return it;
    }
    final docked = dock.where((a) => a.name == id);
    return docked.isEmpty ? null : AppItem(docked.first);
  }

  bool isDocked(String id) => dock.any((a) => a.name == id);

  /// Whether [id] is on Home as a widget (not an icon).
  bool hasWidget(String id) => switch (find(id)) {
    ShortcutsItem() => true,
    AppItem(:final size) => size.isWidget && !isDocked(id),
    _ => false,
  };

  void _set(VoidCallback f) {
    f();
    notifyListeners();
    _save();
  }

  void setEditing(bool v) {
    editing = v;
    notifyListeners();
  }

  void setSize(String id, TileSize size) => _set(() {
    layout = [
      for (final it in layout)
        if (it.id == id && it is AppItem)
          it.resized(size)
        else if (it.id == id && it is ShortcutsItem && size.isWidget)
          ShortcutsItem(size)
        else
          it,
    ];
  });

  void updateSettings(HomeSettings Function(HomeSettings s) f) => _set(() => settings = f(settings));

  /// Places a widget at the top of Home, like iOS. [id] is an app name or
  /// [ShortcutsItem.key]. An app already on Home as an icon becomes the widget.
  void addWidget(String id, TileSize size) => _set(() {
    if (id == ShortcutsItem.key) {
      layout = [ShortcutsItem(size), ...layout.where((x) => x.id != id)];
      return;
    }
    final app = PNApp.values.byName(id);
    dock = dock.where((a) => a != app).toList();
    hidden = hidden.where((a) => a != app).toList();
    layout = [
      AppItem(app, size),
      for (final x in layout)
        if (x.id == id)
          ...[]
        else if (x is FolderItem && x.apps.contains(app))
          x.copyWith(apps: x.apps.where((a) => a != app).toList())
        else
          x,
    ];
  });

  String remove(String id) {
    if (isDocked(id)) return toggleDock(id);
    final it = find(id);
    if (it == null) return '';
    switch (it) {
      case FolderItem():
        _set(() {
          final i = layout.indexOf(it);
          layout = [...layout]..replaceRange(i, i + 1, it.apps.map(AppItem.new));
        });
        return 'Folder removed — its apps are back on Home';
      case ShortcutsItem():
        _set(() => layout = layout.where((x) => x.id != id).toList());
        return 'Widget removed — add it again from Add Widget';
      case ChecklistItem():
        return hideChecklist();
      case AppItem(:final app):
        if (app == PNApp.appnow) return 'All Apps always stays on Home';
        _set(() {
          layout = layout.where((x) => x.id != id).toList();
          hidden = [...hidden, app];
        });
        return removedToAppNow;
    }
  }

  // ── Getting started ──

  bool get hasChecklist => layout.any((x) => x is ChecklistItem);

  /// Puts Getting started first on Home (a new customer, or brought back).
  void showChecklist() => _set(() {
    if (!hasChecklist) layout = [const ChecklistItem(), ...layout];
  });

  static const checklistHidden = 'Checklist hidden · bring it back from Customize';

  String hideChecklist() {
    if (!hasChecklist) return '';
    _set(() => layout = layout.where((x) => x is! ChecklistItem).toList());
    return checklistHidden;
  }

  /// The Dock is fixed (Bangla QR and NOW Buddy): nothing is added to it.
  bool canDock(String id) => false;

  String toggleDock(String id) {
    final it = find(id);
    if (it is! AppItem) return it is ShortcutsItem ? 'Widgets can’t go in the Dock' : 'Folders can’t go in the Dock';
    if (isDocked(id)) {
      _set(() {
        dock = dock.where((a) => a != it.app).toList();
        layout = [...layout, AppItem(it.app)];
      });
      return 'Moved back to Home';
    }
    if (dock.length >= maxDockApps) return dockFull;
    _set(() {
      layout = layout.where((x) => x.id != id).toList();
      dock = [...dock, it.app];
    });
    return 'Added to Dock';
  }

  void addFromHidden(PNApp app) => _set(() {
    hidden = hidden.where((a) => a != app).toList();
    layout = [...layout, AppItem(app)];
  });

  /// Reorders [id] next to [targetId]; [after] puts it to the right.
  void move(String id, String targetId, {required bool after}) {
    if (id == targetId) return;
    if (isDocked(id)) {
      final app = dock.firstWhere((a) => a.name == id);
      _set(() {
        dock = dock.where((a) => a != app).toList();
        final at = layout.indexWhere((x) => x.id == targetId);
        layout = [...layout]..insert(at < 0 ? layout.length : at + (after ? 1 : 0), AppItem(app));
      });
      return;
    }
    final item = find(id);
    if (item == null) return;
    _set(() {
      final rest = layout.where((x) => x.id != id).toList();
      var at = rest.indexWhere((x) => x.id == targetId);
      if (at < 0) at = rest.length - 1;
      rest.insert(at + (after ? 1 : 0), item);
      layout = rest;
    });
  }

  /// Dropping an app icon onto another icon or a folder. Returns the folder
  /// id to open (new folder) and/or a toast.
  ({String? openFolder, String? toast}) merge(String id, String targetId) {
    final src = find(id);
    final dst = find(targetId);
    if (src is! AppItem || src.size != TileSize.icon || isDocked(id)) return (openFolder: null, toast: null);
    if (dst is FolderItem) {
      _set(() {
        layout = [
          for (final x in layout)
            if (x.id == id) ...[] else if (x.id == targetId) dst.copyWith(apps: [...dst.apps, src.app]) else x,
        ];
      });
      return (openFolder: null, toast: 'Added to ${dst.name}');
    }
    if (dst is AppItem && dst.size == TileSize.icon) {
      final fid = 'f${DateTime.now().microsecondsSinceEpoch}';
      _set(() {
        layout = [
          for (final x in layout)
            if (x.id == id)
              ...[]
            else if (x.id == targetId)
              FolderItem(fid, name: 'New Folder', apps: [dst.app, src.app])
            else
              x,
        ];
      });
      return (openFolder: fid, toast: null);
    }
    return (openFolder: null, toast: null);
  }

  static const dockFull = 'The dock holds 4 apps plus Assistant';

  /// Drops [id] on the Dock at [at] (0 = first; never after NOW Buddy). A
  /// docked app moves; a Home app (or a widget, as its icon) joins if there's
  /// room. Returns a toast, or '' when nothing needs saying.
  String dropOnDock(String id, {int? at}) {
    if (isDocked(id)) {
      final app = dock.firstWhere((a) => a.name == id);
      _set(() {
        final rest = dock.where((a) => a != app).toList();
        rest.insert((at ?? rest.length).clamp(0, rest.length), app);
        dock = rest;
      });
      return '';
    }
    final it = find(id);
    if (it is! AppItem) return it is ShortcutsItem ? 'Widgets can’t go in the Dock' : 'Folders can’t go in the Dock';
    if (dock.length >= maxDockApps) return dockFull;
    _set(() {
      layout = layout.where((x) => x.id != id).toList();
      dock = [...dock]..insert((at ?? dock.length).clamp(0, dock.length), it.app);
    });
    return '';
  }

  void renameFolder(String fid, String name) => _set(() {
    layout = [for (final x in layout) x is FolderItem && x.id == fid ? x.copyWith(name: name) : x];
  });

  /// Removes [app] from a folder (to hidden). A folder left with one app dissolves.
  /// Returns true when the folder no longer exists.
  bool removeFromFolder(String fid, PNApp app) {
    var dissolved = false;
    _set(() {
      layout = [
        for (final x in layout)
          if (x is FolderItem && x.id == fid)
            () {
              final apps = x.apps.where((a) => a != app).toList();
              if (apps.length == 1) {
                dissolved = true;
                return AppItem(apps.first);
              }
              return x.copyWith(apps: apps);
            }()
          else
            x,
      ];
      hidden = [...hidden, app];
    });
    return dissolved;
  }

  // ── Persistence ──

  String toJson() => jsonEncode({
    'v': 3,
    'layout': [
      for (final it in layout)
        switch (it) {
          AppItem(:final app, :final size) => {'t': 'app', 'app': app.name, 'size': size.name},
          FolderItem(:final id, :final name, :final apps) => {
            't': 'folder',
            'id': id,
            'name': name,
            'apps': [for (final a in apps) a.name],
          },
          ShortcutsItem(:final size) => {'t': 'shortcuts', 'size': size.name},
          ChecklistItem() => {'t': 'checklist'},
        },
    ],
    'dock': [for (final a in dock) a.name],
    'hidden': [for (final a in hidden) a.name],
    'settings': settings.toJson(),
  });

  /// Restores a saved Home. Unknown or malformed data keeps the default.
  ///
  /// TODO before release to customers: a saved Home that names an app that no
  /// longer exists fails here and falls back to the default. That's accepted
  /// while only the team has the app; real users need a migration instead of
  /// losing their layout (as the Loans folder has, see [_migrateLoans]).
  void restore(String json) {
    try {
      final j = jsonDecode(json) as Map<String, Object?>;
      final v = j['v'];
      if (v != 1 && v != 2 && v != 3) return;
      final apps = PNApp.values.asNameMap();
      final sizes = TileSize.values.asNameMap();
      PNApp app(Object? n) => apps[n]!;
      final l = [
        for (final m in (j['layout'] as List).cast<Map<String, Object?>>())
          switch (m['t']) {
            'app' => AppItem(app(m['app']), sizes[m['size']] ?? TileSize.icon),
            'folder' => FolderItem(
              m['id'] as String,
              name: m['name'] as String,
              apps: [for (final a in m['apps'] as List) app(a)],
            ),
            'checklist' => const ChecklistItem(),
            _ => ShortcutsItem(sizes[m['size']] ?? TileSize.s),
          },
      ];
      var d = [for (final a in j['dock'] as List) app(a)];
      // v1 had Scan fixed beside the Dock: it becomes the first Dock app.
      if (v == 1) d = [PNApp.scan, ...d.where((a) => a != PNApp.scan)].take(maxDockApps).toList();
      final hid = [for (final a in j['hidden'] as List) app(a)];
      // Settings left the Dock for My QR: a saved Home that docks it gets My
      // QR in its place, and Settings as a Medium widget if it isn't on Home.
      if (d.contains(PNApp.settings)) {
        d = [for (final a in d) a == PNApp.settings ? PNApp.myQr : a];
        if (d.where((a) => a == PNApp.myQr).length > 1) d = {...d}.toList();
        final onHome = l.any(
          (it) => (it is AppItem && it.app == PNApp.settings) || (it is FolderItem && it.apps.contains(PNApp.settings)),
        );
        if (!onHome) l.add(AppItem(PNApp.settings, TileSize.m));
        hid.remove(PNApp.settings);
      }
      _migrateLoans(l, d, hid);
      if (business) {
        // An earlier business Home had Collections on My QR: its own widget now.
        for (var i = 0; i < l.length; i++) {
          if (l[i] case AppItem(app: PNApp.myQr, :final size) when size.isWidget) {
            l[i] = AppItem(PNApp.collections, TileSize.m);
          }
        }
        // Never Family, Split NOW or Business here.
        l.removeWhere((it) => it is AppItem && notInBusiness.contains(it.app));
        for (var i = 0; i < l.length; i++) {
          if (l[i] case FolderItem(:final id, :final name, :final apps) when apps.any(notInBusiness.contains)) {
            l[i] = FolderItem(id, name: name, apps: apps.where((a) => !notInBusiness.contains(a)).toList());
          }
        }
        l.removeWhere((it) => it is FolderItem && it.apps.isEmpty);
        d.removeWhere(notInBusiness.contains);
      } else {
        l.removeWhere((it) => it is AppItem && onlyInBusiness.contains(it.app));
        // Saves from before the release layout (v3) get Family and Business
        // once; since then, apps off Home simply wait in App NOW.
        if (v != 3) {
          _addFamily(l, d, hid);
          _addBusiness(l, d, hid);
        }
      }
      // Out of alpha: the Feedback widget goes if it's still where the default put it.
      if (l.lastOrNull case AppItem(app: PNApp.support, size: TileSize.m) when !AppRelease.isAlpha) {
        l.removeLast();
      }
      // The Dock became fixed: its apps go onto Home as icons (Scan is the
      // Dock's Bangla QR now), and My QR is a Home app.
      for (final a in [...d, PNApp.myQr]) {
        final there =
            l.any((it) => (it is AppItem && it.app == a) || (it is FolderItem && it.apps.contains(a))) ||
            hid.contains(a);
        if (a != PNApp.scan && !there) l.add(AppItem(a));
      }
      final st = HomeSettings.fromJson((j['settings'] as Map).cast<String, Object?>());
      // Apply only once everything parsed.
      layout = gated(l);
      dock = const [];
      hidden = hid.where(FeatureFlags.on).toList();
      settings = st;
      notifyListeners();
    } catch (_) {
      // Keep the default Home.
    }
  }

  /// The Loans folder (NOW Advance, WeGrow) became two icons: Loan, which
  /// holds WeGrow now, and NOW Advance, in the folder's place. WeGrow
  /// anywhere else (an icon, another folder, the Dock, hidden) becomes Loan,
  /// once.
  static void _migrateLoans(List<HomeItem> l, List<PNApp> dock, List<PNApp> hid) {
    const loans = {PNApp.nowadvance, PNApp.wegrow};
    bool has(PNApp a) =>
        dock.contains(a) ||
        hid.contains(a) ||
        l.any((it) => (it is AppItem && it.app == a) || (it is FolderItem && it.apps.contains(a)));
    for (var i = 0; i < l.length; i++) {
      final it = l[i];
      if (it is! FolderItem || !it.apps.contains(PNApp.wegrow)) continue;
      if (it.apps.every(loans.contains)) {
        final loanThere = has(PNApp.loan);
        l.replaceRange(i, i + 1, [
          if (!loanThere) AppItem(PNApp.loan),
          if (it.apps.contains(PNApp.nowadvance)) AppItem(PNApp.nowadvance),
        ]);
      } else {
        final apps = has(PNApp.loan)
            ? it.apps.where((a) => a != PNApp.wegrow).toList()
            : [for (final a in it.apps) a == PNApp.wegrow ? PNApp.loan : a];
        l[i] = FolderItem(it.id, name: it.name, apps: apps);
      }
    }
    for (final list in [dock, hid]) {
      final at = list.indexOf(PNApp.wegrow);
      if (at < 0) continue;
      if (has(PNApp.loan)) {
        list.removeAt(at);
      } else {
        list[at] = PNApp.loan;
      }
    }
    for (var i = 0; i < l.length; i++) {
      if (l[i] case AppItem(app: PNApp.wegrow, :final size)) {
        if (has(PNApp.loan)) {
          l.removeAt(i--);
        } else {
          l[i] = AppItem(PNApp.loan, size);
        }
      }
    }
  }

  /// Family is new: a saved Home that has never had it (nowhere on Home, in
  /// a folder, the Dock or hidden) gets it right after Circle, once. Removing
  /// it later hides it, so it isn't added back.
  static void _addFamily(List<HomeItem> l, List<PNApp> dock, List<PNApp> hid) {
    const f = PNApp.family;
    final has =
        dock.contains(f) ||
        hid.contains(f) ||
        l.any((it) => (it is AppItem && it.app == f) || (it is FolderItem && it.apps.contains(f)));
    if (has) return;
    final circle = l.indexWhere((it) => it is AppItem && it.app == PNApp.circle);
    l.insert(circle < 0 ? l.length : circle + 1, AppItem(f));
  }

  /// Business (SME) is new: added once after Family, like Family was.
  static void _addBusiness(List<HomeItem> l, List<PNApp> dock, List<PNApp> hid) {
    const b = PNApp.business;
    final has =
        dock.contains(b) ||
        hid.contains(b) ||
        l.any((it) => (it is AppItem && it.app == b) || (it is FolderItem && it.apps.contains(b)));
    if (has) return;
    final family = l.indexWhere((it) => it is AppItem && it.app == PNApp.family);
    l.insert(family < 0 ? l.length : family + 1, AppItem(b));
  }

  Future<void> load() async {
    final saved = await store?.read();
    if (saved != null) restore(saved);
  }

  void _save() => store?.write(toJson());
}

extension HomeItemLabel on HomeItem {
  String get label => switch (this) {
    FolderItem(:final name) => name,
    AppItem(:final app) => app.label,
    ShortcutsItem() => 'Quick actions',
    ChecklistItem() => 'Get started',
  };

  String get title => switch (this) {
    FolderItem(:final name) => name,
    AppItem(:final app) => app.content.title,
    ShortcutsItem() => 'Quick actions',
    ChecklistItem() => 'Get started',
  };

  /// The widget's own name ("Transactions" for History), used by its menus and sheets.
  String get widgetName => switch (this) {
    AppItem(app: PNApp.collections) => 'Merchant QR',
    AppItem(app: PNApp.upcoming) when inBusiness => 'Upcoming',
    AppItem(app: PNApp.expenditure) when inBusiness => 'Business Overview',
    AppItem(app: PNApp.transfer) => 'Transfer Money',
    AppItem(app: PNApp.upcoming) => 'Upcoming payment',
    AppItem(app: PNApp.transactions) => 'Transactions',
    _ => title,
  };

  TileSize get size => switch (this) {
    AppItem(:final size) => size,
    ShortcutsItem(:final size) => size,
    FolderItem() => TileSize.s,
    ChecklistItem() => TileSize.l,
  };
}

/// Widget sizes [app] offers. Apps with a widget design get S / M / L; the
/// rest only S (icon, name, one line), since there's nothing to fill M or L.
List<TileSize> widgetSizesFor(PNApp app) => switch (app) {
  // Business: Collections today.
  PNApp.collections => const [TileSize.m],
  PNApp.transfer ||
  PNApp.addmoney ||
  PNApp.upcoming ||
  PNApp.transactions ||
  PNApp.savings ||
  PNApp.settings ||
  PNApp.circle ||
  PNApp.expenditure => const [TileSize.s, TileSize.m, TileSize.l],
  PNApp.support ||
  PNApp.topup ||
  PNApp.pay ||
  PNApp.loan ||
  PNApp.contacts => const [TileSize.s, TileSize.m, TileSize.l],
  _ => const [TileSize.s],
};
