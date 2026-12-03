import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'dart:ui' as ui show Gradient;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../brand/brand_config.dart';
import '../../design_system/design_system.dart';
import 'frost_cards_tilted.dart' show FrostPillRim;
import 'frost_nav_glyphs.dart';

part 'frost_search.dart';

/// The Home's bottom navigation, built from the "nav" spec in
/// mtb-neo-home-v22.html: its layout, Tabler icons, glyphs and animations.
///
/// Closed: a pill with Home (active, blue, with its label), Scan and More.
/// Open (More): the pill grows into a panel. The service in the middle of an
/// oval arc of icons is shown on the sheet; drag the arc (or tap an icon) to
/// turn it. Search flows out of More.
class FrostNav extends StatefulWidget {
  const FrostNav({
    super.key,
    required this.onTap,
    this.controller,
    this.scanActive = false,
  });

  /// Taps on things that don't navigate yet.
  final ValueChanged<String> onTap;

  /// The Scan tab is showing, so the active pill sits on Scan, not Home. Home
  /// owns this: it can leave Scan without a tap on the bar.
  final bool scanActive;

  /// Lets the page behind open the services panel on a chosen service.
  final FrostNavController? controller;

  @override
  State<FrostNav> createState() => _FrostNavState();
}

/// Opens the [FrostNav] panel from outside (the Home cards): the card's
/// service is turned to the middle of the arc and the panel opens.
class FrostNavController {
  _FrostNavState? _state;

  /// Opens the panel on the service called [name]. "More" or any unknown name
  /// opens it on the service already in the middle.
  void openService(String name) => _state?._openOn(name);

  /// Opens the panel straight into its services search.
  void openSearch() => _state?._openSearch();
}

// ── Spec values (mtb-neo-home-v22.html) ─────────────────────────────────────

const _ok = 4; // services 0–3 are live; the rest show "coming soon"
const _rx = 170.0,
    _ry = 92.0,
    _cy = 136.0; // the oval arc (Figma ellipse 340×184)
const _step = .5; // radians per slot
const _px = _rx * _step; // drag distance per slot
const _panelMax = 402.0;

// CSS transition curves.
const _ease = Curves.ease;
const _cWidth = Cubic(.34, 1.3, .5, 1);
const _cHeight = Cubic(.34, 1.15, .5, 1);
const _cSheet = Cubic(.34, 1.4, .5, 1);
const _cSrp = Cubic(.34, 1.35, .5, 1);
const _cLabel = Cubic(.34, 1.2, .5, 1);
const _cRotate = Cubic(.34, 1.5, .5, 1);
const _cMargin = Cubic(.34, 1.45, .5, 1);
const _cScale = Cubic(.34, 1.6, .5, 1);
const _cPop = Cubic(.34, 1.8, .5, 1);
const _cFly = Cubic(.5, -.25, .3, 1.25);

const _ink = Color(0xFF0A1440);
const _offInk = Color(0xF5FFFFFF);
const _blue = Color(0xFF9DB8FF);
const _btnFill = Color(0xFF2B2D35);
const _pillFill = Color(0xFF141416);
const _panelFill = Color(0xE6101114);
const _sheetFill = Color(0xFF1F1F20);
const _keyFill = Color(0xFF28292A);
const _keyInk = Color(0xFFE8ECF8);

Color _c(String hex) => Color(int.parse('FF${hex.substring(1)}', radix: 16));

/// The duotone colour of each arc icon.
const _arcK = [
  '#14A4FF', '#FF3D8B', '#19E3A2', '#FF6418', '#C02CF5', //
  '#FB9D0B', '#FE264C', '#19E3A2', '#34D3F5', '#14A4FF',
];

// ── Services (the spec's S list) ────────────────────────────────────────────

class _Key {
  const _Key(this.icon, this.label);
  final String icon; // Tabler name
  final String label;
}

class _Chip {
  const _Chip(
    this.label,
    this.name,
    this.sub, {
    this.asset,
    this.icon,
    this.trailing,
    this.amount = false,
  });
  final String label; // shown on the chip
  final String name; // what tapping it opens
  final String sub; // subtitle in search
  final String? asset; // avatar photo
  final String? icon; // avatar icon when there's no photo
  final String? trailing;
  final bool amount; // a quick-amount chip: no avatar
}

class _Svc {
  const _Svc(
    this.name,
    this.color, {
    this.keys = const [],
    this.sched,
    this.schedIcon = 'calendar-time',
    this.count = 0,
    this.payees = false,
    this.sec = '',
    this.chips = const [],
    this.actions = const [],
  });
  final String name;
  final String color; // hex
  final List<_Key> keys;
  final String? sched;
  final String schedIcon;
  final int count;
  final bool payees; // a Beneficiaries pill next to History
  final String sec;
  final List<_Chip> chips;
  final List<String> actions; // coming-soon services: search only
}

const _avSK = 'assets/home_frost/nav/avatar_sk.jpg';
const _avMC = 'assets/home_frost/nav/avatar_mc.jpg';
const _avST = 'assets/home_frost/nav/avatar_st.jpg';
const _avEZ = 'assets/home_frost/nav/avatar_ez.jpg';
const _avRH = 'assets/home_frost/nav/avatar_rh.jpg';

final List<_Svc> _svcs = [
  const _Svc(
    'Fund Transfer',
    '#2F9BFF',
    keys: [
      _Key('arrows-left-right', 'Own Accounts'),
      _Key('building-bank', _ownBankKey),
      _Key('building-community', 'Other Banks'),
      _Key('wallet', 'MFS Wallets'),
    ],
    sched: 'Scheduled transfers',
    count: 2,
    payees: true,
    sec: 'Favourites',
    chips: [
      _Chip(
        'Sonia',
        'Sonia Khan',
        'NCC',
        asset: _avSK,
        trailing: 'building-bank',
      ),
      _Chip(
        'Minhaz',
        'Minhaz Chowdhury',
        'bKash',
        asset: _avMC,
        trailing: 'wallet',
      ),
      _Chip(
        'Sarah',
        'Sarah Thompson',
        'City Bank',
        asset: _avST,
        trailing: 'building-community',
      ),
      _Chip('Emily', 'Emily Zhang', 'Nagad', asset: _avEZ, trailing: 'wallet'),
      _Chip(
        'Savings',
        'My Savings',
        'Own account',
        icon: 'building-bank',
        trailing: 'arrows-left-right',
      ),
      _Chip(
        'Rafi',
        'Rafi Hasan',
        'NCC',
        asset: _avRH,
        trailing: 'building-bank',
      ),
    ],
  ),
  const _Svc(
    'Bill Payment',
    '#E0478F',
    keys: [
      _Key('bolt', 'Electricity'),
      _Key('flame', 'Gas'),
      _Key('droplet', 'Water'),
      _Key('device-tv', 'Internet & TV'),
      _Key('phone', 'Phone'),
      _Key('school', 'Education'),
      _Key('shield', 'Insurance'),
      _Key('credit-card', 'Credit card'),
    ],
    sched: 'Scheduled payments',
    count: 1,
    sec: 'Saved bills',
    chips: [
      _Chip('Home', 'Home electricity', 'Saved bill', icon: 'bolt'),
      _Chip('Office', 'Office electricity', 'Saved bill', icon: 'bolt'),
      _Chip('Home gas', 'Home gas', 'Saved bill', icon: 'flame'),
      _Chip('Home water', 'Home water', 'Saved bill', icon: 'droplet'),
      _Chip('Home internet', 'Home internet', 'Saved bill', icon: 'wifi'),
    ],
  ),
  _Svc(
    'Add Money',
    '#2EB84F',
    keys: const [
      _Key('building-bank', kBrandBank),
      _Key('brand-visa', 'Another bank'),
    ],
    sched: 'Saved cards',
    schedIcon: 'brand-visa',
    sec: 'Quick amounts',
    chips: [
      for (final a in ['৳500', '৳1,000', '৳2,000', '৳5,000', '৳10,000'])
        _Chip(a, 'Add $a', 'Quick amount', amount: true),
    ],
  ),
  const _Svc(
    'Recharge',
    '#F08A24',
    keys: [
      _Key('user', 'My Number'),
      _Key('dialpad', 'Enter Number'),
      _Key('address-book', 'Contacts'),
    ],
    sched: 'Scheduled recharges',
    sec: 'Recent numbers',
    chips: [
      _Chip(
        'Sonia',
        'Sonia Khan',
        'Recent number',
        asset: _avSK,
        trailing: 'device-mobile',
      ),
      _Chip(
        'Minhaz',
        'Minhaz Chowdhury',
        'Recent number',
        asset: _avMC,
        trailing: 'device-mobile',
      ),
      _Chip(
        'Sarah',
        'Sarah Thompson',
        'Recent number',
        asset: _avST,
        trailing: 'device-mobile',
      ),
      _Chip(
        'Emily',
        'Emily Zhang',
        'Recent number',
        asset: _avEZ,
        trailing: 'device-mobile',
      ),
    ],
  ),
  const _Svc(
    'Cards',
    '#4A5070',
    actions: ['Pay card bill', 'Freeze card', 'Set limits'],
  ),
  const _Svc('FDR', '#4A5070', actions: ['Open FDR', 'My FDRs', 'FDR rates']),
  const _Svc('DPS', '#4A5070', actions: ['Open DPS', 'My DPS', 'Installments']),
  const _Svc('Loan', '#4A5070', actions: ['Apply', 'My loans', 'Pay EMI']),
  const _Svc(
    'Statements',
    '#4A5070',
    actions: ['This month', 'Tax certificate'],
  ),
  const _Svc('Cheque', '#4A5070', actions: ['Request book', 'Stop cheque']),
];

/// Home cards open the panel on these services.
const _homeCards = {
  'Fund Transfer': 0,
  'Payments': 1,
  'Add money': 2,
  'Top up': 3,
  'Card payment': 4,
};

/// Keys that start a flow after their press animation (160 ms).
/// The canvas's "NCC Bank Accounts": the brand's own name, never a written one.
const _ownBankKey = '$kBrandBankShort Accounts';

const _flowKeys = {
  'Own Accounts',
  'Other Banks',
  'MFS Wallets',
  'My Number',
  'Enter Number',
  'Contacts',
  kBrandBank,
  'Another bank',
  'Saved cards',
  ..._billKeys,
  _ownBankKey,
};

/// Bill keys open the biller list on their own category.
const _billKeys = {
  'Electricity',
  'Gas',
  'Water',
  'Internet & TV',
  'Phone',
  'Education',
  'Insurance',
  'Credit card',
};

/// The name Home's `onTap` expects for a key: some keys open a flow under another name.
String _mapAct(String name) => switch (name) {
  _ownBankKey => 'My bank accounts',
  kBrandBank => 'Add from own bank',
  'Another bank' => 'Add from another bank',
  _ when _billKeys.contains(name) => 'Bill pay:$name',
  _ => name,
};

/// Search words that point at a service.
const _alias = {
  'send money': 0, 'transfer': 0, 'bkash': 0, 'nagad': 0, //
  'top up': 3,
  'mobile': 3,
  'pay bill': 1,
  'payments': 1,
  'card': 2,
  'mastercard': 2,
};

/// What a search hit is, for the full-page search's filter chips.
enum _Kind { service, person, bill }

class _Hit {
  const _Hit(
    this.si,
    this.act,
    this.label,
    this.sub, {
    this.kind = _Kind.service,
    this.asset,
  });
  final int si;
  final String? act;
  final String label;
  final String sub;
  final _Kind kind;
  final String? asset; // a person's photo
}

final List<_Hit> _index = () {
  final out = <_Hit>[];
  for (var si = 0; si < _svcs.length; si++) {
    final s = _svcs[si];
    out.add(_Hit(si, null, s.name, 'Service'));
    if (si < _ok) {
      for (final k in s.keys) {
        out.add(
          _Hit(
            si,
            k.label,
            k.label,
            'in ${s.name}',
            kind: si == 1 ? _Kind.bill : _Kind.service,
          ),
        );
      }
      for (final c in s.chips) {
        final kind = c.asset != null
            ? _Kind.person
            : (si == 1 ? _Kind.bill : _Kind.service);
        out.add(
          _Hit(
            si,
            c.name,
            c.name,
            '${c.sub} · ${s.name}',
            kind: kind,
            asset: c.asset,
          ),
        );
      }
    } else {
      for (final a in s.actions) {
        out.add(_Hit(si, a, a, 'in ${s.name}'));
      }
    }
  }
  return out;
}();

List<_Hit> _find(String t, {int limit = 7}) {
  final r = _index
      .where(
        (x) =>
            x.label.toLowerCase().contains(t) ||
            (x.sub.toLowerCase().contains(t) && x.act != null),
      )
      .toList();
  for (final e in _alias.entries) {
    if (e.key.contains(t) && !r.any((x) => x.si == e.value && x.act == null)) {
      r.add(
        _Hit(
          e.value,
          null,
          _svcs[e.value].name,
          'Service · matches “${e.key}”',
        ),
      );
    }
  }
  int rank(_Hit x) =>
      (x.si >= _ok ? 2 : 0) + (x.label.toLowerCase().startsWith(t) ? 0 : 1);
  final order = List.generate(r.length, (i) => i)
    ..sort((a, b) {
      final d = rank(r[a]) - rank(r[b]);
      return d != 0 ? d : a - b; // stable, like the spec's sort
    });
  return [for (final i in order.take(limit)) r[i]];
}

// ── Icons ───────────────────────────────────────────────────────────────────

/// A Tabler outline icon, tinted to [color] (the spec's `<i class="ti ti-…">`).
class _Ti extends StatelessWidget {
  const _Ti(this.name, {this.size = 24, this.color = Colors.white});

  final String name;
  final double size;
  final Color color;

  /// The services' sub-menu icons come from Iconsax (outline), to match the
  /// Home header; every other name stays Tabler.
  static const _iconsax = {
    'arrows-left-right': 'arrow-swap',
    'building-bank': 'bank',
    'building-community': 'buildings',
    'wallet': 'wallet-2',
    'bolt': 'flash',
    'flame': 'fire2',
    'droplet': 'drop',
    'device-tv': 'monitor',
    'phone': 'call',
    'school': 'teacher',
    'shield': 'shield-tick',
    'credit-card': 'card',
    'brand-visa': 'card',
    'brand-mastercard': 'card',
    'user': 'profile',
    'dialpad': 'keyboard',
    'address-book': 'profile-2user',
    'world': 'global',
    'history': 'clock',
    'calendar-time': 'calendar-tick',
    'device-mobile': 'mobile',
    'wifi': 'wifi',
    'plus': 'add',
    'arrow-left': 'arrow-left',
  };

  @override
  Widget build(BuildContext context) {
    final ix = _iconsax[name];
    if (ix != null) {
      return SvgPicture.asset(
        'assets/home_frost/iconsax/$ix.svg',
        width: size,
        height: size,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      );
    }
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#fff" '
      'stroke-width="2" stroke-linecap="round" stroke-linejoin="round">${tablerIcons[name]}</svg>',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}

/// A duotone arc icon: fill 20% on the base shape, outline on the rest.
String _arcSvg(int i, String k) {
  String attr(Match m) => switch (m[1]) {
    'b' => 'fill="$k" fill-opacity="0.2" stroke="$k"',
    'd' => 'fill="$k" stroke="none"',
    _ => 'fill="none" stroke="$k"',
  };
  final g = frostArcGlyphs[i];
  return _svg(
    'stroke-linecap="butt" stroke-linejoin="round" stroke-width="1.8"',
    [g[0], g[2], g[1]],
    attr,
  );
}

/// A "glow" glyph in the service colour (search rows and the fly).
String _glyphSvg(int i, String c) {
  String attr(Match m) => switch (m[1]) {
    'b' => 'fill="$c" stroke="$c" stroke-width="1.5"',
    'l' => 'fill="none" stroke="$c" stroke-width="2.2"',
    _ => 'fill="none" stroke="#060810" stroke-opacity="0.78" stroke-width="2"',
  };
  final g = frostGlyphs[i];
  return _svg('stroke-linecap="round" stroke-linejoin="round"', [
    g[0],
    g[2],
    g[1],
  ], attr);
}

String _svg(String group, List<String> parts, String Function(Match) attr) {
  final body = parts.join().replaceAllMapped(RegExp(r'class="(\w)"'), attr);
  return '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><g $group>$body</g></svg>';
}

/// The glow glyph with its drop shadow (`.glow .go svg`).
Widget _glow(int si, double size) {
  final c = _svcs[si].color;
  final svg = _glyphSvg(si, c);
  return Stack(
    alignment: Alignment.center,
    children: [
      ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: Opacity(
          opacity: .7,
          child: SvgPicture.string(svg, width: size, height: size),
        ),
      ),
      SvgPicture.string(svg, width: size, height: size),
    ],
  );
}

/// The nav's stroke icons (`svg.sw`): white, tinted at draw time.
String _swSvg(String paths, {required bool filled}) =>
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
    '<g fill="${filled ? '#fff' : 'none'}" stroke="#fff" stroke-width="1.8" stroke-linejoin="round">$paths</g></svg>';

final _housePaths = '<path d="$frostHouseD"/>';
final _petalPaths = frostPetalsD.map((d) => '<path d="$d"/>').join();

/// `saturate(0) brightness(.7)` at t = 0, no filter at t = 1.
List<double> _dimMatrix(double t) {
  const r = .2126 * .7, g = .7152 * .7, b = .0722 * .7;
  double l(double from, double to) => from + (to - from) * t;
  return [
    l(r, 1), l(g, 0), l(b, 0), 0, 0, //
    l(r, 0), l(g, 1), l(b, 0), 0, 0,
    l(r, 0), l(g, 0), l(b, 1), 0, 0,
    0, 0, 0, 1, 0,
  ];
}

TextStyle _labelStyle(Color c) =>
    PNFrost.style(15, FontWeight.w600, color: c, tracking: -.1);

double _textW(String s, TextStyle style) => (TextPainter(
  text: TextSpan(text: s, style: style),
  textDirection: TextDirection.ltr,
)..layout()).width;

// ── Widget ──────────────────────────────────────────────────────────────────

class _FrostNavState extends State<FrostNav> with TickerProviderStateMixin {
  bool _open = false;
  bool _sheetOn = false; // laid out until the close fade ends
  /// How far the panel is expanded, 0 (compact) to 1 (full). Drags move it
  /// with the finger; on release it springs to the nearer end.
  late final AnimationController _ext = AnimationController(vsync: this)
    ..addListener(() => setState(() {}));
  bool get _full => _ext.value > .5;
  static const _grow = 830.0 - 568.0; // full minus compact panel height

  void _dragExt(DragUpdateDetails d) {
    _ext.stop();
    _ext.value = (_ext.value - d.delta.dy / _grow).clamp(0.0, 1.0);
  }

  void _settleExt(double vy) {
    final target = vy.abs() > 300 ? (vy < 0 ? 1.0 : 0.0) : (_full ? 1.0 : 0.0);
    _springExt(target, -vy / _grow);
  }

  void _springExt(double target, [double velocity = 0]) => _ext.animateWith(
    SpringSimulation(
      SpringDescription.withDampingRatio(mass: 1, stiffness: 320, ratio: 1),
      _ext.value,
      target,
      velocity,
    ),
  );
  bool _searching = false;
  String _page = 'home'; // the tab under More: 'home' or 'scan'

  int _cur = 0; // the service in the middle of the arc
  int _shown = 0; // the service painted on the sheet (lags _cur by the swap)
  bool _swap = false;
  Timer? _swapT, _sheetT, _dnT;
  int? _pendSi;
  String? _pendAct;

  // The arc's spring (the spec's pos / vel / target).
  double _pos = 0, _vel = 0, _target = 0, _k = .12;
  double _p0 = 0, _dragDx = 0;
  late final Ticker _ticker = createTicker(_tick);

  String? _dn; // the key showing its press (`.key.dn`)
  String? _hit; // the key or chip showing the found ring (`.hit`)
  late final AnimationController _hitCtl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  final _itemKeys = <String, GlobalKey>{};

  int? _fxI; // the arc tile popping or shaking
  bool _fxShake = false;
  late final AnimationController _fxCtl = AnimationController(vsync: this);

  int? _flySi; // the search result icon flying to the arc
  Rect _flyFrom = Rect.zero, _flyTo = Rect.zero;
  int? _hideTile;
  late final AnimationController _flyCtl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );

  final _navKey = GlobalKey();
  final _rowKeys = List.generate(7, (_) => GlobalKey());

  final _q = TextEditingController();
  final _qFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _page = widget.scanActive ? 'scan' : 'home';
  }

  @override
  void didUpdateWidget(covariant FrostNav old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._state = null;
      widget.controller?._state = this;
    }
    if (old.scanActive != widget.scanActive) {
      _page = widget.scanActive ? 'scan' : 'home';
    }
  }

  @override
  void dispose() {
    widget.controller?._state = null;
    for (final t in [_swapT, _sheetT, _dnT]) {
      t?.cancel();
    }
    _ticker.dispose();
    _hitCtl.dispose();
    _fxCtl.dispose();
    _flyCtl.dispose();
    _ext.dispose();
    _q.dispose();
    _qFocus.dispose();
    super.dispose();
  }

  void _later(int ms, VoidCallback f) => Timer(Duration(milliseconds: ms), () {
    if (mounted) f();
  });

  // ── Arc spring ────────────────────────────────────────────────────────────

  double _clamp(double v) => v.clamp(0.0, _ok - 1.0);

  double _rubber(double p) =>
      p < 0 ? p * .3 : (p > _ok - 1 ? _ok - 1 + (p - _ok + 1) * .3 : p);

  void _settle([double k = .12]) {
    _target = _clamp(_target.roundToDouble());
    _k = k;
    if (!_ticker.isActive) _ticker.start();
  }

  void _tick(Duration _) {
    _vel += (_target - _pos) * _k;
    _vel *= .7;
    _pos += _vel;
    if ((_target - _pos).abs() < .002 && _vel.abs() < .002) {
      _pos = _target;
      _vel = 0;
      _ticker.stop();
    }
    _sync();
  }

  /// Redraws the arc and picks the service in the middle (the spec's drawArc).
  void _sync() {
    setState(() {});
    _select(_clamp(_pos).round());
  }

  /// The spec's select(): the sheet fades out, swaps after 130 ms, fades in.
  void _select(int si) {
    if (si == _cur) return;
    _cur = si;
    setState(() => _swap = true);
    _swapT?.cancel();
    _swapT = Timer(const Duration(milliseconds: 130), () {
      if (!mounted) return;
      setState(() {
        _shown = _cur;
        _swap = false;
      });
      if (_pendSi == _shown) {
        final act = _pendAct!;
        _pendSi = _pendAct = null;
        _later(180, () => _doHit(act));
      }
    });
  }

  // ── Open, search, tabs ────────────────────────────────────────────────────

  void _openSearch() {
    _setOpen(true);
    _later(350, () {
      if (_open) _setSearch(true); // once the panel has risen
    });
  }

  void _openOn(String name) {
    if (name == 'More') return _setOpen(true);
    final si = _homeCards[name] ?? _svcs.indexWhere((s) => s.name == name);
    _setOpen(true, si: si < 0 ? null : si);
  }

  void _setOpen(bool v, {int? si}) {
    setState(() {
      _open = v;
      if (v) _sheetOn = true;
    });
    if (!v) _springExt(0);
    if (!v && _searching) _setSearch(false);
    _sheetT?.cancel();
    if (!v) {
      _sheetT = Timer(const Duration(milliseconds: 300), () {
        if (mounted && !_open) setState(() => _sheetOn = false);
      });
    }
    if (v && si != null) {
      _target = si.toDouble();
      _vel = 0;
      _later(250, () {
        if (_open) _settle(.09);
      });
    }
  }

  void _setSearch(bool on) {
    setState(() => _searching = on);
    if (on) {
      _later(120, () {
        if (_searching) _qFocus.requestFocus();
      });
    } else {
      _qFocus.unfocus();
      _later(300, () {
        if (_searching) return;
        _q.clear();
        setState(() {});
      });
    }
  }

  /// The spec's press(): keys dip for 160 ms; flow keys open after the dip.
  void _press(String name, {bool isKey = false}) {
    final mapped = _mapAct(name);
    if (isKey) {
      setState(() => _dn = name);
      _dnT?.cancel();
      _dnT = Timer(const Duration(milliseconds: 160), () {
        if (!mounted) return;
        setState(() => _dn = null);
        if (_flowKeys.contains(name)) widget.onTap(mapped);
      });
      if (_flowKeys.contains(name)) return;
    }
    widget.onTap(mapped);
  }

  /// The spec's hit(): scroll the item to the middle, then ring it.
  void _doHit(String act) {
    final ctx = _itemKeys[act]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: .5,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
    );
    _later(250, () {
      setState(() => _hit = act);
      _hitCtl.forward(from: 0);
    });
  }

  void _fx(int i, {required bool shake}) {
    setState(() {
      _fxI = i;
      _fxShake = shake;
    });
    _fxCtl
      ..duration = Duration(milliseconds: shake ? 400 : 500)
      ..forward(from: 0);
  }

  /// The spec's go(): a search result's icon flies to the middle of the arc,
  /// the arc turns to its service and the tile pops.
  void _go(_Hit r, GlobalKey iconKey) {
    if (r.si >= _ok) {
      showPNToast(context, '${_svcs[r.si].name} is coming soon');
      return;
    }
    final nav = _navKey.currentContext?.findRenderObject() as RenderBox?;
    final icon = iconKey.currentContext?.findRenderObject() as RenderBox?;
    if (nav != null && icon != null) {
      final from =
          nav.globalToLocal(icon.localToGlobal(Offset.zero)) & icon.size;
      final arcTop = 350.0 + _grow * _ext.value;
      setState(() {
        _flySi = r.si;
        _flyFrom = from;
        _flyTo = Rect.fromCenter(
          center: Offset(nav.size.width / 2, arcTop + _cy - _ry),
          width: 56,
          height: 56,
        );
        _hideTile = r.si;
      });
      _flyCtl.forward(from: 0);
      _later(640, () {
        setState(() {
          _flySi = null;
          _hideTile = null;
        });
        _fx(r.si, shake: false);
      });
    }
    _setSearch(false);
    final act = r.act;
    if (act != null) {
      if (_cur == r.si) {
        _later(620, () => _doHit(act));
      } else {
        _pendSi = r.si;
        _pendAct = act;
      }
    }
    _target = r.si.toDouble();
    _vel = 0;
    _settle(.07);
  }

  void _submit() {
    final q = _q.text.trim().toLowerCase();
    if (q.isEmpty) return;
    final rs = _find(q);
    for (var i = 0; i < rs.length; i++) {
      if (rs[i].si < _ok) return _go(rs[i], _rowKeys[i]);
    }
  }

  void _tapTile(int i) {
    if (i >= _ok) {
      _fx(i, shake: true);
      showPNToast(context, '${_svcs[i].name} is coming soon');
      _target = _pos;
      _settle();
      return;
    }
    _target = i.toDouble();
    _vel = 0;
    _settle();
  }

  GlobalKey _keyFor(String name) => _itemKeys.putIfAbsent(name, GlobalKey.new);

  // ── Build ─────────────────────────────────────────────────────────────────

  /// The spec's fit(): 16 + 96 + 28 + 30 + 22 + 6 + the active label.
  double _pillWidth() =>
      16 +
      96 +
      28 +
      30 +
      22 +
      6 +
      _textW(_page == 'scan' ? 'Scan' : 'Home', _labelStyle(_ink));

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final panelW = math.min(_panelMax, w);
    final navW = _open ? panelW : _pillWidth();
    final navH = _open ? 568.0 : 60.0;
    // #nav: width .45s, height .6s, bottom .5s, each on its own curve.
    return Stack(
      children: [
        Positioned.fill(child: _scrim()),
        Positioned.fill(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: _open ? 0 : 22),
              duration: const Duration(milliseconds: 500),
              curve: _ease,
              child: _panel(panelW),
              builder: (_, b, child) => Padding(
                padding: EdgeInsets.only(bottom: b),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: navW),
                  duration: const Duration(milliseconds: 450),
                  curve: _cWidth,
                  child: child,
                  builder: (_, nw, child) => TweenAnimationBuilder<double>(
                    tween: Tween(end: navH),
                    duration: const Duration(milliseconds: 600),
                    curve: _cHeight,
                    child: child,
                    builder: (_, nh, child) => SizedBox(
                      width: math.max(0, nw),
                      height: math.max(0, nh + _grow * _ext.value),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _scrim() => IgnorePointer(
    ignoring: !_open,
    child: AnimatedOpacity(
      duration: const Duration(milliseconds: 350),
      curve: _ease,
      opacity: _open ? 1 : 0,
      child: GestureDetector(
        onTap: () => _setOpen(false),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
          child: const ColoredBox(
            color: Color(0x8C02040E),
            child: SizedBox.expand(),
          ),
        ),
      ),
    ),
  );

  Widget _panel(double panelW) {
    final t = _open ? _ext.value : 0.0;
    final radius = BorderRadius.vertical(
      top: Radius.circular(_open ? 38 : 30),
      bottom: Radius.circular(!_open ? 30 : 38 + 4 * t),
    );
    final sheetH = 469.0 + _grow * t;
    return TweenAnimationBuilder<BorderRadius?>(
      tween: BorderRadiusTween(end: radius),
      duration: const Duration(milliseconds: 500),
      curve: _ease,
      builder: (_, r, child) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: _open ? _panelFill : _pillFill),
        duration: const Duration(milliseconds: 400),
        curve: _ease,
        child: child,
        builder: (_, bg, child) => DecoratedBox(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: r,
            boxShadow: [
              BoxShadow(
                color: _open
                    ? const Color(0x8C000000)
                    : const Color(0x00000000),
                blurRadius: 34,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: ClipRRect(borderRadius: r ?? BorderRadius.zero, child: child),
        ),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: _open ? 44 : 0,
          sigmaY: _open ? 44 : 0,
        ),
        child: Stack(
          key: _navKey,
          clipBehavior: Clip.none,
          children: [
            // #sheet: centred, so it stays put while the panel resizes.
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: sheetH,
              child: Offstage(
                offstage: !_sheetOn,
                child: IgnorePointer(
                  ignoring: !_open,
                  child: OverflowBox(
                    minWidth: panelW,
                    maxWidth: panelW,
                    alignment: Alignment.topCenter,
                    child: _sheetMotion(child: _sheet(panelW, t)),
                  ),
                ),
              ),
            ),
            // #nav::after, the divider between the arc and the bar.
            Positioned(
              left: 24,
              right: 24,
              bottom: 100,
              height: 1,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 300),
                opacity: _open && !_searching ? 1 : 0,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.transparent,
                        Color(0x2EFFFFFF),
                        Color(0x2EFFFFFF),
                        Colors.transparent,
                      ],
                      stops: [0, .3, .7, 1],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: _open ? 31 : 0,
              height: 60,
              child: _bar(),
            ),
            if (_flySi != null) _fly(),
          ],
        ),
      ),
    );
  }

  /// #sheet: opacity .3s after .16s and a springy rise after .12s when
  /// opening; opacity .18s and transform .3s when closing.
  Widget _sheetMotion({required Widget child}) => _Tr(
    on: _open,
    ms: 300,
    delay: 160,
    outMs: 180,
    builder: (_, o, child) => Opacity(opacity: o.clamp(0.0, 1.0), child: child),
    child: _Tr(
      on: _open,
      ms: 500,
      delay: 120,
      curve: _cSheet,
      outMs: 300,
      outCurve: _ease,
      builder: (_, t, child) => Transform.translate(
        offset: Offset(0, 16 * (1 - t)),
        child: Transform.scale(scale: .97 + .03 * t, child: child),
      ),
      child: child,
    ),
  );

  // ── The sheet: services, search, veil and arc ─────────────────────────────

  Widget _sheet(double w, double t) {
    final s = _svcs[_shown];
    final hd = 46.0 + 10 * t;
    // The veil and arc ride down with the growing panel, so they never move
    // on screen while it expands.
    final down = _grow * t;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // #det: lifts away while searching.
        Positioned.fill(
          child: IgnorePointer(
            ignoring: _searching,
            child: _Tr(
              on: _searching,
              ms: 200,
              builder: (_, o, child) =>
                  Opacity(opacity: (1 - o).clamp(0.0, 1.0), child: child),
              child: _Tr(
                on: _searching,
                ms: 300,
                curve: _cWidth,
                builder: (_, t, child) => Transform.translate(
                  offset: Offset(0, -10 * t),
                  child: Transform.scale(scale: 1 - .02 * t, child: child),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: hd,
                      child: _header(s),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: hd,
                      bottom: 0,
                      child: _body(s),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // #srp: the search panel.
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 284,
          child: IgnorePointer(
            ignoring: !_searching,
            child: _Tr(
              on: _searching,
              ms: 250,
              delay: 80,
              outMs: 180,
              builder: (_, o, child) =>
                  Opacity(opacity: o.clamp(0.0, 1.0), child: child),
              child: _Tr(
                on: _searching,
                ms: 450,
                delay: 50,
                curve: _cSrp,
                outMs: 300,
                outCurve: _ease,
                builder: (_, t, child) => Transform.translate(
                  offset: Offset(0, 14 * (1 - t)),
                  child: child,
                ),
                child: _search(),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 260 + down,
          bottom: -75,
          child: IgnorePointer(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 300),
              curve: _ease,
              opacity: _searching ? 0 : 1,
              child: _veil(),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 350 + down,
          height: 120,
          child: IgnorePointer(
            ignoring: _searching,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 300),
              curve: _ease,
              opacity: _searching ? .25 : 1,
              child: ClipRect(child: _arc(w)), // #arcbox overflow: hidden
            ),
          ),
        ),
      ],
    );
  }

  /// The title under a grabber: tap it, or drag up / down, to expand or
  /// shrink the panel (it replaced the old View menu).
  Widget _header(_Svc s) => Semantics(
    button: true,
    label: _full ? 'Collapse services' : 'Expand services',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _springExt(_full ? 0 : 1),
      onVerticalDragUpdate: _dragExt,
      onVerticalDragEnd: (d) => _settleExt(d.primaryVelocity ?? 0),
      child: Stack(
        children: [
          Align(
            alignment: Alignment.topCenter,
            child: Container(
              margin: const EdgeInsets.only(top: 8),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0x40FFFFFF),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Text(s.name, style: PNFrost.style(16, FontWeight.w600)),
          ),
        ],
      ),
    ),
  );

  /// #body: fades and drops 6px while the service swaps (.15s / .2s).
  /// Like a sheet: until the panel is full, dragging the content moves the
  /// panel with the finger; once full it scrolls, and pulling down past the
  /// top folds the panel back.
  Widget _body(_Svc s) {
    final full = _ext.value >= 1;
    return GestureDetector(
      onVerticalDragUpdate: full ? null : _dragExt,
      onVerticalDragEnd: full
          ? null
          : (d) => _settleExt(d.primaryVelocity ?? 0),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) {
          if (n.dragDetails != null && full && n.metrics.pixels < -40) {
            _springExt(0);
          }
          return false;
        },
        child: _bodyScroll(s, full),
      ),
    );
  }

  Widget _bodyScroll(_Svc s, bool full) => SingleChildScrollView(
    key: ValueKey(_shown), // the spec resets scrollTop on paint
    physics: full
        ? const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics())
        : const NeverScrollableScrollPhysics(),
    padding: const EdgeInsets.only(bottom: 130),
    child: _Tr(
      on: !_swap,
      ms: 150,
      builder: (_, o, child) =>
          Opacity(opacity: o.clamp(0.0, 1.0), child: child),
      child: _Tr(
        on: !_swap,
        ms: 200,
        builder: (_, t, child) =>
            Transform.translate(offset: Offset(0, 6 * (1 - t)), child: child),
        child: _servicePanel(s),
      ),
    ),
  );

  Widget _servicePanel(_Svc s) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        margin: const EdgeInsets.fromLTRB(12, 14, 12, 0),
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: _sheetFill,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          children: [
            // Three keys sit in one row, more than four in rows of four;
            // otherwise rows of two.
            if (s.keys.length > 4)
              for (var r = 0; r < s.keys.length; r += 4) ...[
                if (r > 0) const SizedBox(height: 6),
                Row(
                  children: [
                    for (var k = r; k < r + 4; k++) ...[
                      if (k > r) const SizedBox(width: 6),
                      Expanded(
                        child: k < s.keys.length
                            ? _keyTile(s.keys[k], compact: true)
                            : const SizedBox(),
                      ),
                    ],
                  ],
                ),
              ]
            else if (s.keys.length == 3)
              Row(
                children: [
                  for (var k = 0; k < 3; k++) ...[
                    if (k > 0) const SizedBox(width: 8),
                    Expanded(child: _keyTile(s.keys[k])),
                  ],
                ],
              )
            else
              for (var r = 0; r < s.keys.length; r += 2) ...[
                if (r > 0) const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: _keyTile(s.keys[r])),
                    const SizedBox(width: 8),
                    Expanded(
                      child: r + 1 < s.keys.length
                          ? _keyTile(s.keys[r + 1])
                          : const SizedBox(),
                    ),
                  ],
                ),
              ],
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
        child: s.payees
            // three pills are a little wider than the sheet: shrink the row to fit, full labels kept
            ? FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    _pillBtn('history', 'History', () => _press('${s.name} history')),
                    const SizedBox(width: 8),
                    _pillBtn('address-book', 'Beneficiaries', () => _press('Beneficiaries')),
                    if (s.sched != null) ...[
                      const SizedBox(width: 8),
                      _pillBtn(s.schedIcon, s.sched!, () => _press(s.sched!), count: s.count),
                    ],
                  ],
                ),
              )
            : Row(
                children: [
                  _pillBtn('history', 'History', () => _press('${s.name} history')),
                  if (s.sched != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: _pillBtn(
                        s.schedIcon,
                        s.sched!,
                        () => _press(s.sched!),
                        count: s.count,
                      ),
                    ),
                  ],
                ],
              ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              s.sec,
              style: PNFrost.style(
                12,
                FontWeight.w400,
                color: const Color(0x80FFFFFF),
              ),
            ),
            GestureDetector(
              onTap: () => _press('All ${s.sec.toLowerCase()}'),
              child: Text(
                'See all',
                style: PNFrost.style(12, FontWeight.w600, color: _blue),
              ),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in s.chips) _chip(c),
            _addChip('Add to ${s.sec.toLowerCase()}'),
          ],
        ),
      ),
    ],
  );

  /// `.hit`: a white ring and a 4% bump, 1.1s ease-out.
  Widget _hitRing(String name, double radius, Widget child) => KeyedSubtree(
    key: _keyFor(name),
    child: AnimatedBuilder(
      animation: _hitCtl,
      child: child,
      builder: (_, child) {
        var ring = 0.0, scale = 1.0;
        if (_hit == name && _hitCtl.isAnimating) {
          final t = _hitCtl.value;
          double e(double x) => Curves.easeOut.transform(x.clamp(0.0, 1.0));
          if (t < .15) {
            ring = 2 * e(t / .15);
            scale = 1 + .04 * e(t / .15);
          } else if (t < .45) {
            ring = 2 - .5 * e((t - .15) / .3);
            scale = 1.04 - .04 * e((t - .15) / .3);
          } else {
            ring = 1.5 * (1 - e((t - .45) / .55));
          }
        }
        return Transform.scale(
          scale: scale,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              boxShadow: [
                BoxShadow(
                  color: ring > 0 ? Colors.white : Colors.transparent,
                  spreadRadius: ring,
                ),
              ],
            ),
            child: child,
          ),
        );
      },
    ),
  );

  /// .key: dips 2.5px while pressed (.07s); the icon turns blue and glows.
  /// [compact]: the four-across tile (80pt, a two-line 12pt label).
  Widget _keyTile(_Key k, {bool compact = false}) {
    final dn = _dn == k.label;
    return _hitRing(
      k.label,
      15,
      _Press(
        onTap: () => _press(k.label, isKey: true),
        builder: (pressed) => AnimatedContainer(
          duration: const Duration(milliseconds: 70),
          transform: Matrix4.translationValues(0, pressed || dn ? 2.5 : 0, 0),
          height: compact ? 80 : 88,
          padding: compact ? const EdgeInsets.symmetric(horizontal: 4) : null,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _keyFill,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(end: dn ? 1 : 0),
                duration: const Duration(milliseconds: 200),
                builder: (_, t, _) => Stack(
                  alignment: Alignment.center,
                  children: [
                    if (t > 0)
                      ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                        child: Opacity(
                          opacity: .8 * t,
                          child: _Ti(k.icon, size: 22, color: _blue),
                        ),
                      ),
                    _Ti(
                      k.icon,
                      size: 22,
                      color: Color.lerp(_keyInk, _blue, t)!,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                k.label,
                maxLines: compact ? 2 : 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: PNFrost.style(
                  compact ? 12 : 13.5,
                  FontWeight.w500,
                  color: _keyInk,
                  height: compact ? 1.15 : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pillBtn(
    String icon,
    String label,
    VoidCallback onTap, {
    int count = 0,
  }) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0x0FFFFFFF),
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0x1AFFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Ti(icon, size: 16, color: const Color(0xE0FFFFFF)),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNFrost.style(
                12.5,
                FontWeight.w500,
                color: const Color(0xE0FFFFFF),
              ),
            ),
          ),
          if (count > 0) ...[
            const SizedBox(width: 2),
            Container(
              constraints: const BoxConstraints(minWidth: 18),
              height: 18,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _blue,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                '$count',
                style: PNFrost.style(10.5, FontWeight.w700, color: _ink),
              ),
            ),
          ],
        ],
      ),
    ),
  );

  /// .chip: shrinks to 96% while pressed (.1s).
  Widget _chip(_Chip c) => _hitRing(
    c.name,
    22,
    _Press(
      onTap: () => _press(c.name),
      builder: (pressed) => AnimatedScale(
        scale: pressed ? .96 : 1,
        duration: const Duration(milliseconds: 100),
        child: Container(
          height: 44,
          constraints: const BoxConstraints(minWidth: 44),
          padding: EdgeInsets.only(
            left: c.amount ? 16 : 6,
            right: c.amount ? 16 : 14,
          ),
          decoration: BoxDecoration(
            color: const Color(0x0FFFFFFF),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0x1AFFFFFF)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!c.amount) ...[_avatar(c), const SizedBox(width: 8)],
              Text(
                c.label,
                style: PNFrost.style(
                  14,
                  FontWeight.w600,
                  color: const Color(0xE6FFFFFF),
                ),
              ),
              if (c.trailing != null) ...[
                const SizedBox(width: 6),
                _Ti(c.trailing!, size: 15, color: const Color(0x73FFFFFF)),
              ],
            ],
          ),
        ),
      ),
    ),
  );

  Widget _avatar(_Chip c) => Container(
    width: 32,
    height: 32,
    clipBehavior: Clip.antiAlias,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: Color(0xFF2A3360),
      shape: BoxShape.circle,
    ),
    child: c.asset != null
        ? Image.asset(c.asset!, fit: BoxFit.cover, width: 32, height: 32)
        : _Ti(c.icon!, size: 16, color: const Color(0xFFDCE6FF)),
  );

  Widget _addChip(String name) => _Press(
    onTap: () => _press(name),
    builder: (pressed) => AnimatedScale(
      scale: pressed ? .96 : 1,
      duration: const Duration(milliseconds: 100),
      child: CustomPaint(
        painter: const _DashedPill(),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _Ti('plus', size: 15, color: Color(0xA6FFFFFF)),
              const SizedBox(width: 6),
              Text(
                'Add',
                style: PNFrost.style(
                  14,
                  FontWeight.w500,
                  color: const Color(0xA6FFFFFF),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  // #veil: a dark 290×250 radial oval, then five stacked half-ellipses that
  // blur what's behind them more and more towards the bottom (4 → 56px), each
  // feathered by a radial mask (solid to 62%, clear at its rim).
  // Flutter can't mask a backdrop blur (a ShaderMask gives it an empty
  // backdrop), so each layer's feather is 3 nested hard ovals: the mask is
  // a = 1/3, 2/3 and 1 opaque at f = .873, .747, .62 of its radii, and the
  // band blurs add up (σ² sums) to a² of the layer's σ inside each one (a
  // faint mix of a strong blur reads as nearly sharp, as in the HTML).
  Widget _veil() => LayoutBuilder(
    builder: (_, box) {
      final cx = box.maxWidth / 2, by = box.maxHeight;
      return ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(child: CustomPaint(painter: _VeilPainter())),
            for (final (w, h, blur) in const [
              (580.0, 270.0, 4.0),
              (520.0, 240.0, 8.0),
              (460.0, 210.0, 16.0),
              (400.0, 180.0, 32.0),
              (340.0, 150.0, 56.0),
            ])
              for (final (f, k) in const [
                (.873, .111), // σ share a²: (1/3)²
                (.747, .430), // √((2/3)⁴ − (1/3)⁴)
                (.62, .896), // √(1 − (2/3)⁴)
              ])
                Positioned(
                  left: cx - f * w / 2,
                  top: by - f * h,
                  width: f * w,
                  height: 2 * f * h,
                  child: ClipOval(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(
                        sigmaX: blur * k,
                        sigmaY: blur * k,
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
          ],
        ),
      );
    },
  );

  // The oval of icons (the spec's drawArc). Each icon sits on the ellipse;
  // its distance from the middle sets its size, opacity and tilt.
  Widget _arc(double w) {
    final cx = w / 2;
    final tiles = <Widget>[];
    for (var i = 0; i < _svcs.length; i++) {
      final k = i - _pos;
      final th = k * _step;
      final a = k.abs();
      if (th.abs() > 1.3 || i == _hideTile) continue;
      final sc = a <= 1 ? 1.0 : math.max(.76, 1 - .24 * (a - 1));
      final op = math.max(0.0, 1 - a * .2) * (i >= _ok ? .6 : 1);
      tiles.add(
        Positioned(
          left: cx + _rx * math.sin(th) - 30,
          top: _cy - _ry * math.cos(th) - 30,
          width: 60,
          height: 60,
          child: Transform.rotate(
            angle: th,
            child: Transform.scale(
              scale: sc,
              child: _tile(i, a < .5 && i < _ok, sc, op),
            ),
          ),
        ),
      );
    }
    return Semantics(
      label: 'Services wheel',
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) {
          _ticker.stop();
          _p0 = _pos;
          _dragDx = 0;
          _vel = 0;
        },
        onHorizontalDragUpdate: (d) {
          _dragDx += d.delta.dx;
          _pos = _rubber(_p0 - _dragDx / _px);
          _sync();
        },
        onHorizontalDragEnd: (d) {
          final v = -(d.primaryVelocity ?? 0) * .016 / _px; // slots per 16 ms
          _target = _pos + v * 6;
          _vel = v;
          _settle();
        },
        child: CustomPaint(
          painter: _ArcPainter(pos: _pos),
          child: Stack(clipBehavior: Clip.none, children: tiles),
        ),
      ),
    );
  }

  Widget _tile(int i, bool on, double sc, double op) {
    final s = _svcs[i];
    final locked = i >= _ok;
    final k = locked ? '#6A7090' : _arcK[i];
    // .ch (all .25s): a frosted circle (backdrop blur 10). Its glow
    // (box-shadow 0 0 26px -6px --c) shows only outside the circle, as CSS
    // shadows do; inside, only the faint ::before pool of --k at the bottom.
    // In glow mode .ch clips its children, the lock badge included.
    Widget ch = TweenAnimationBuilder<double>(
      tween: Tween(end: on ? 1 : 0),
      duration: const Duration(milliseconds: 250),
      curve: _ease,
      builder: (_, t, _) {
        final size = 55 + 5 * t;
        return SizedBox.square(
          dimension: size,
          child: CustomPaint(
            painter: _TileGlow(
              _c(s.color).withValues(alpha: t.clamp(0.0, 1.0) * op),
            ),
            child: ClipOval(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: Opacity(
                  opacity: op,
                  child: CustomPaint(
                    painter: _TileFace(on: on, t: t.clamp(0.0, 1.0)),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: size * .1,
                          right: size * .1,
                          bottom: -size * .4,
                          height: size * .7,
                          child: Opacity(
                            opacity: locked ? 0 : .1 + .25 * t.clamp(0.0, 1.0),
                            child: ImageFiltered(
                              imageFilter: ImageFilter.blur(
                                sigmaX: 12,
                                sigmaY: 12,
                              ),
                              child: DecoratedBox(
                                decoration: ShapeDecoration(
                                  color: _c(k),
                                  shape: const OvalBorder(),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (locked)
                          Positioned(
                            right: -5,
                            top: -5,
                            child: Container(
                              width: 16,
                              height: 16,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0xFF2A3050),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0x33FFFFFF),
                                ),
                              ),
                              child: const _Ti(
                                'lock',
                                size: 9,
                                color: Color(0xB3FFFFFF),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
    // .ai.pop / .ai.shake animate the circle only, not the glyph.
    if (_fxI == i) {
      ch = AnimatedBuilder(
        animation: _fxCtl,
        child: ch,
        builder: (_, child) {
          final t = _fxCtl.value;
          if (!_fxCtl.isAnimating) return child!;
          if (_fxShake) {
            const xs = [0.0, -4.0, 4.0, -4.0, 4.0, 0.0];
            final p = t * 5, j = p.floor().clamp(0, 4);
            return Transform.translate(
              offset: Offset(lerpDouble(xs[j], xs[j + 1], p - j)!, 0),
              child: child,
            );
          }
          return Transform.scale(
            scale: .7 + .3 * _cPop.transform(t),
            child: child,
          );
        },
      );
    }
    return Semantics(
      button: true,
      label: locked ? '${s.name} (coming soon)' : s.name,
      child: GestureDetector(
        onTap: () => _tapTile(i),
        child: SizedBox(
          width: 60,
          height: 60,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              ch,
              // .ai:not(.on) .go: greyed and dimmed (.3s); the glyph stays 28px.
              _Tr(
                on: on,
                ms: 300,
                builder: (_, t, child) => Opacity(
                  opacity: (.85 + .15 * t).clamp(0.0, 1.0) * op,
                  child: ColorFiltered(
                    colorFilter: ColorFilter.matrix(
                      _dimMatrix(t.clamp(0.0, 1.0)),
                    ),
                    child: child,
                  ),
                ),
                child: Transform.scale(
                  scale: 1 / sc,
                  child: SvgPicture.string(
                    _arcSvg(i, k),
                    width: 28,
                    height: 28,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// #fly: the result's icon, moved on cubic-bezier(.5,-.25,.3,1.25) and
  /// grown with ease, .62s.
  Widget _fly() => AnimatedBuilder(
    animation: _flyCtl,
    builder: (_, _) {
      final v = _flyCtl.value;
      final m = _cFly.transform(v), e = _ease.transform(v);
      final tl = Offset.lerp(_flyFrom.topLeft, _flyTo.topLeft, m)!;
      final side = lerpDouble(36, 56, e)!;
      return Positioned(
        left: tl.dx,
        top: tl.dy,
        width: side,
        height: side,
        child: IgnorePointer(
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xF2283055),
              borderRadius: BorderRadius.circular(lerpDouble(12, 19, e)!),
              border: Border.all(color: const Color(0x33FFFFFF)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x80000000),
                  blurRadius: 24,
                  offset: Offset(0, 10),
                ),
              ],
            ),
            child: _glow(_flySi!, 28),
          ),
        ),
      );
    },
  );

  // ── The bar ───────────────────────────────────────────────────────────────

  Widget _bar() {
    final act = _open ? 'more' : _page;
    // Home ⇄ Scan: the labels' overshooting curves can outrun the pill by a few
    // points mid-way, so the row keeps its own width, centred.
    return OverflowBox(
      minWidth: 0,
      minHeight: 0,
      maxWidth: double.infinity,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _navBtn(
            active: act == 'home',
            label: 'Home',
            semantics: 'Home',
            icon: (c, fill) => _swIcon(_housePaths, c, fill),
            onTap: () {
              _page = 'home';
              widget.onTap('Home');
              _open ? _setOpen(false) : setState(() {});
            },
          ),
          const SizedBox(width: 14),
          _navBtn(
            active: act == 'scan',
            label: 'Scan',
            semantics: 'Scan and pay',
            icon: (c, _) => _Ti('scan', size: 22, color: c),
            onTap: () {
              _page = 'scan';
              _open ? _setOpen(false) : setState(() {});
              _press('Scan & Pay');
            },
          ),
          const SizedBox(width: 14),
          _gw(
            _navBtn(
              active: act == 'more',
              label: 'Hub',
              semantics: 'Hub services',
              icon: (c, fill) => AnimatedRotation(
                turns: _open ? .25 : 0,
                duration: const Duration(milliseconds: 500),
                curve: _cRotate,
                child: _swIcon(_petalPaths, c, fill),
              ),
              onTap: () => _open ? null : _setOpen(true),
            ),
          ),
        ],
      ),
    );
  }

  /// svg.sw: outline, filling in .25s when active.
  Widget _swIcon(String paths, Color c, double fill) {
    final tint = ColorFilter.mode(c, BlendMode.srcIn);
    return Stack(
      children: [
        SvgPicture.string(
          _swSvg(paths, filled: false),
          width: 22,
          height: 22,
          colorFilter: tint,
        ),
        Opacity(
          opacity: fill.clamp(0.0, 1.0),
          child: SvgPicture.string(
            _swSvg(paths, filled: true),
            width: 22,
            height: 22,
            colorFilter: tint,
          ),
        ),
      ],
    );
  }

  /// .nb: padding .45s spring, background and colour .3s, scale .95 on press;
  /// its label opens with max-width .45s, margin .45s and opacity .25s
  /// after .12s, and closes with .4s / .4s / .2s.
  Widget _navBtn({
    required bool active,
    required String label,
    required String semantics,
    required Widget Function(Color c, double fill) icon,
    required VoidCallback onTap,
  }) {
    final lw = _textW(label, _labelStyle(_ink));
    return Semantics(
      button: true,
      label: semantics,
      child: _Press(
        onTap: onTap,
        builder: (pressed) => AnimatedScale(
          scale: pressed ? .95 : 1,
          duration: const Duration(milliseconds: 150),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: active ? 15 : 13),
            duration: const Duration(milliseconds: 450),
            curve: _cWidth,
            builder: (_, pad, _) => TweenAnimationBuilder<double>(
              tween: Tween(end: active ? 1 : 0),
              duration: const Duration(milliseconds: 300),
              curve: _ease,
              builder: (_, c, _) => Container(
                height: 52,
                padding: EdgeInsets.symmetric(horizontal: math.max(0, pad)),
                decoration: BoxDecoration(
                  color: Color.lerp(_btnFill, _blue, c),
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 22,
                      height: 22,
                      child: _Tr(
                        on: active,
                        ms: 250,
                        builder: (_, f, _) =>
                            icon(Color.lerp(_offInk, _ink, c)!, f),
                      ),
                    ),
                    _Tr(
                      on: active,
                      ms: 450,
                      outMs: 400,
                      curve: _cLabel,
                      builder: (_, mw, _) => _Tr(
                        on: active,
                        ms: 450,
                        outMs: 400,
                        builder: (_, mg, _) => _Tr(
                          on: active,
                          ms: 250,
                          delay: 120,
                          outMs: 200,
                          builder: (_, o, _) => Padding(
                            padding: EdgeInsets.only(left: math.max(0, 6 * mg)),
                            child: SizedBox(
                              width: math.min(lw, math.max(0, 60 * mw)),
                              child: ClipRect(
                                child: OverflowBox(
                                  alignment: Alignment.centerLeft,
                                  maxWidth: double.infinity,
                                  child: Opacity(
                                    opacity: o.clamp(0.0, 1.0),
                                    child: Text(
                                      label,
                                      maxLines: 1,
                                      softWrap: false,
                                      style: _labelStyle(
                                        Color.lerp(_offInk, _ink, c)!,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// .gw: More and the search bubble. Opening, the bubble slides out from
  /// under More (margin .55s, scale .5s, opacity .2s, all after .1s) and the
  /// two merge with the spec's goo filter.
  Widget _gw(Widget more) => _Tr(
    on: _open,
    ms: 550,
    delay: 100,
    curve: _cMargin,
    outDelay: 0,
    builder: (_, m, _) => _Tr(
      on: _open,
      ms: 500,
      delay: 100,
      curve: _cScale,
      builder: (_, s, _) => _Tr(
        on: _open,
        ms: 200,
        delay: 100,
        builder: (_, o, _) {
          final margin = -52 * (1 - m);
          final spacer = math.max(0.0, 52 + margin);
          final right = math.max(0.0, -(52 + margin));
          final scale = .5 + .5 * s;
          final op = o.clamp(0.0, 1.0);
          // Inactive, the bubble is shaded like Home and Scan; searching, blue.
          return TweenAnimationBuilder<double>(
            tween: Tween(end: _searching ? 1 : 0),
            duration: const Duration(milliseconds: 250),
            builder: (_, on, _) {
              final bubble = Color.lerp(_btnFill, _blue, on)!;
              final ink = Color.lerp(_offInk, _ink, on)!;
              return CustomPaint(
                // A subtle rim around More and the bubble as one shape.
                foregroundPainter: _open && op > 0
                    ? _GooPainter(
                        spacer: spacer,
                        right: right,
                        r2: 26 * scale,
                        color: Colors.white.withValues(alpha: .18 * op),
                        rim: true,
                      )
                    : null,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (_open && op > 0)
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _GooPainter(
                            spacer: spacer,
                            right: right,
                            r2: 26 * scale,
                            color: bubble.withValues(alpha: op),
                          ),
                        ),
                      ),
                    Positioned(
                      right: right,
                      top: 0,
                      child: IgnorePointer(
                        ignoring: !_open,
                        child: Opacity(
                          opacity: op,
                          child: Transform.scale(
                            scale: scale,
                            child: Semantics(
                              button: true,
                              label: 'Search services',
                              child: GestureDetector(
                                onTap: () => _setSearch(!_searching),
                                child: Container(
                                  width: 52,
                                  height: 52,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: bubble,
                                  ),
                                  child: _Ti('search', size: 21, color: ink),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        more,
                        SizedBox(width: spacer, height: 52),
                      ],
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    ),
  );

  // ── Search ────────────────────────────────────────────────────────────────

  Widget _search() {
    final q = _q.text.trim().toLowerCase();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Semantics(
                button: true,
                label: 'Back to services',
                child: GestureDetector(
                  onTap: () => _setSearch(false),
                  child: Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0x14FFFFFF),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0x24FFFFFF)),
                    ),
                    child: const _Ti('arrow-left', size: 20),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: _searchField()),
            ],
          ),
          Expanded(child: q.isEmpty ? _help() : _results(q)),
        ],
      ),
    );
  }

  Widget _searchField() => Container(
    height: 44,
    padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
    decoration: BoxDecoration(
      color: const Color(0x14FFFFFF),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0x24FFFFFF)),
    ),
    child: Row(
      children: [
        const _Ti('search', size: 18, color: Color(0x80FFFFFF)),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: _q,
            focusNode: _qFocus,
            cursorColor: _blue,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
            style: PNFrost.style(14, FontWeight.w400),
            decoration: InputDecoration.collapsed(
              hintText: 'Search services, people, bills',
              hintStyle: PNFrost.style(
                14,
                FontWeight.w400,
                color: const Color(0x66FFFFFF),
              ),
            ),
          ),
        ),
        if (_q.text.isNotEmpty) ...[
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () {
              _q.clear();
              setState(() {});
              _qFocus.requestFocus();
            },
            child: Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Color(0x1FFFFFFF),
                shape: BoxShape.circle,
              ),
              child: const _Ti('x', size: 14),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _help() => Padding(
    padding: const EdgeInsets.fromLTRB(4, 18, 4, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'What do you want to do?',
          style: PNFrost.style(15, FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          'Search a service, a person or a bill, such as “Sonia”, “electricity” or “VISA”.',
          style: PNFrost.style(
            12.5,
            FontWeight.w400,
            color: const Color(0x8CFFFFFF),
            height: 1.45,
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in [
              'Sonia',
              'Electricity',
              'VISA',
              'Data packs',
              'bKash',
            ])
              GestureDetector(
                onTap: () {
                  _q.text = s;
                  setState(() {});
                  _qFocus.requestFocus();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0x12FFFFFF),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0x1AFFFFFF)),
                  ),
                  child: Text(
                    s,
                    style: PNFrost.style(
                      12.5,
                      FontWeight.w400,
                      color: const Color(0xE0FFFFFF),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );

  Widget _results(String q) {
    final rs = _find(q);
    if (rs.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 0),
        child: Text(
          'No match for “${_q.text}”. Try another word.',
          style: PNFrost.style(
            12.5,
            FontWeight.w400,
            color: const Color(0x80FFFFFF),
          ),
        ),
      );
    }
    // .sg: each row rises in (.3s), 35 ms after the one above.
    return ListView(
      padding: const EdgeInsets.only(top: 10, bottom: 8),
      children: [
        for (var i = 0; i < rs.length; i++)
          _Tr(
            key: ValueKey('$q/$i'),
            on: true,
            appear: true,
            ms: 300,
            delay: i * 35,
            builder: (_, t, child) => Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, 6 * (1 - t)),
                child: child,
              ),
            ),
            child: _row(rs[i], q, _rowKeys[i]),
          ),
      ],
    );
  }

  Widget _row(_Hit r, String q, GlobalKey iconKey) {
    final dis = r.si >= _ok;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _go(r, iconKey),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            Container(
              key: iconKey,
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0x12FFFFFF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x14FFFFFF)),
              ),
              child: _glow(r.si, 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    _highlight(r.label, q, dis),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    dis ? 'Coming soon' : r.sub,
                    style: PNFrost.style(
                      11.5,
                      FontWeight.w400,
                      color: const Color(0x73FFFFFF),
                    ),
                  ),
                ],
              ),
            ),
            _Ti(
              dis ? 'lock' : 'arrow-up-right',
              size: 16,
              color: const Color(0x66FFFFFF),
            ),
          ],
        ),
      ),
    );
  }

  TextSpan _highlight(String label, String q, bool dis) {
    final base = PNFrost.style(
      13.5,
      FontWeight.w400,
      color: dis ? const Color(0x66FFFFFF) : const Color(0xCCFFFFFF),
    );
    final i = label.toLowerCase().indexOf(q);
    if (q.isEmpty || i < 0) return TextSpan(text: label, style: base);
    return TextSpan(
      children: [
        TextSpan(text: label.substring(0, i), style: base),
        TextSpan(
          text: label.substring(i, i + q.length),
          style: base.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        TextSpan(text: label.substring(i + q.length), style: base),
      ],
    );
  }
}

// ── Motion helpers ──────────────────────────────────────────────────────────

/// A CSS transition between two states: 0 → 1 when [on] turns true, back to
/// 0 when false, each direction with its own duration, delay and curve (the
/// value holds during the delay). Overshooting curves overshoot.
class _Tr extends StatefulWidget {
  const _Tr({
    super.key,
    required this.on,
    required this.builder,
    this.ms = 300,
    this.curve = _ease,
    this.delay = 0,
    this.outMs,
    this.outCurve,
    this.outDelay = 0,
    this.appear = false,
    this.child,
  });

  final bool on;
  final int ms;
  final Curve curve;
  final int delay;
  final int? outMs;
  final Curve? outCurve;
  final int outDelay;

  /// Start from 0 and run the "on" transition when first built (an animation
  /// rather than a transition, like `.sg`).
  final bool appear;
  final ValueWidgetBuilder<double> builder;
  final Widget? child;

  @override
  State<_Tr> createState() => _TrState();
}

class _TrState extends State<_Tr> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController.unbounded(
    vsync: this,
    value: widget.appear ? 0 : (widget.on ? 1 : 0),
  );
  Timer? _t;

  @override
  void initState() {
    super.initState();
    if (widget.appear && widget.on) _run();
  }

  @override
  void didUpdateWidget(_Tr old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on) _run();
  }

  void _run() {
    _t?.cancel();
    final on = widget.on;
    void go() => _c.animateTo(
      on ? 1 : 0,
      duration: Duration(
        milliseconds: on ? widget.ms : (widget.outMs ?? widget.ms),
      ),
      curve: on ? widget.curve : (widget.outCurve ?? widget.curve),
    );
    final delay = on ? widget.delay : widget.outDelay;
    if (delay > 0) {
      _c.stop();
      _t = Timer(Duration(milliseconds: delay), go);
    } else {
      go();
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (ctx, child) => widget.builder(ctx, _c.value, child),
  );
}

/// Reports whether a finger is down, for `:active` styles.
class _Press extends StatefulWidget {
  const _Press({required this.onTap, required this.builder});

  final VoidCallback onTap;
  final Widget Function(bool pressed) builder;

  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => _set(true),
    onTapUp: (_) => _set(false),
    onTapCancel: () => _set(false),
    onTap: widget.onTap,
    child: widget.builder(_down),
  );
}

// ── Painters ────────────────────────────────────────────────────────────────

/// A CSS elliptical radial-gradient: centre [c], radii [rx] × [ry].
Shader _oval(
  Offset c,
  double rx,
  double ry,
  List<Color> colors,
  List<double> stops,
) {
  final m = Matrix4.translationValues(c.dx, c.dy, 0)
    ..multiply(Matrix4.diagonal3Values(rx / ry, 1, 1))
    ..multiply(Matrix4.translationValues(-c.dx, -c.dy, 0));
  return ui.Gradient.radial(c, ry, colors, stops, TileMode.clamp, m.storage);
}

/// #veil's background: radial-gradient(290px 250px at 50% 100%,
/// rgba(13,13,13,.86) 55%, transparent 100%).
class _VeilPainter extends CustomPainter {
  @override
  bool shouldRepaint(_VeilPainter old) => false;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = _oval(
          Offset(size.width / 2, size.height),
          290,
          250,
          const [Color(0xDB0D0D0D), Color(0xDB0D0D0D), Color(0x000D0D0D)],
          const [0, .55, 1],
        ),
    );
  }
}

/// `.ai.on .ch` box-shadow 0 0 26px -6px --c: drawn outside the circle only
/// (CSS never paints an outer shadow under its box). CSS blur 26px = sigma 13.
class _TileGlow extends CustomPainter {
  _TileGlow(this.color);

  final Color color;

  @override
  bool shouldRepaint(_TileGlow old) => old.color != color;

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a == 0) return;
    final c = size.center(Offset.zero), r = size.width / 2;
    canvas.save();
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Rect.fromCircle(center: c, radius: r + 60))
        ..addOval(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r - 6,
      Paint()
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 13),
    );
    canvas.restore();
  }
}

/// `.ai .ch` face: white .06 off; on, linear-gradient(160deg, white .17,
/// white .05) with an inset 0 1px 0 white .18 top light. 1px border, white
/// .08 → .22. (CSS can't tween the gradient, so it switches at once.)
class _TileFace extends CustomPainter {
  _TileFace({required this.on, required this.t});

  final bool on;
  final double t;

  @override
  bool shouldRepaint(_TileFace old) => old.on != on || old.t != t;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final c = rect.center, r = size.width / 2;
    final fill = Paint();
    if (on) {
      fill.shader = const LinearGradient(
        begin: Alignment(-.438, -1.205), // 160deg over a square box
        end: Alignment(.438, 1.205),
        colors: [Color(0x2BFFFFFF), Color(0x0DFFFFFF)],
      ).createShader(rect);
    } else {
      fill.color = const Color(0x0FFFFFFF);
    }
    canvas.drawCircle(c, r, fill);
    if (t > 0) {
      final circle = Path()..addOval(rect);
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          circle,
          circle.shift(const Offset(0, 1)),
        ),
        Paint()..color = Colors.white.withValues(alpha: .18 * t),
      );
    }
    canvas.drawCircle(
      c,
      r - .5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: .08 + .14 * t),
    );
  }
}

/// The dotted oval behind the icons, cut open under each visible tile.
class _ArcPainter extends CustomPainter {
  _ArcPainter({required this.pos});

  final double pos;

  @override
  bool shouldRepaint(_ArcPainter old) => old.pos != pos;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final rect = Rect.fromCenter(
      center: Offset(cx, _cy),
      width: 2 * _rx,
      height: 2 * _ry,
    );
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x52FFFFFF), Color(0x00999999)],
        stops: [0, .6],
      ).createShader(rect);
    canvas.saveLayer(Offset.zero & size, Paint());
    for (final m in (Path()..addOval(rect)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 8) {
        canvas.drawPath(
          m.extractPath(d, math.min(d + 3, m.length)),
          stroke,
        ); // dasharray 3 5
      }
    }
    final cut = Paint()..blendMode = BlendMode.dstOut;
    for (var i = 0; i < _svcs.length; i++) {
      final k = i - pos;
      final th = k * _step;
      final a = k.abs();
      if (th.abs() > 1.3) continue;
      final sc = a <= 1 ? 1.0 : math.max(.76, 1 - .24 * (a - 1));
      final r = (a < .5 && i < _ok ? 30.0 : 27.5) * sc + 1;
      canvas.drawCircle(
        Offset(cx + _rx * math.sin(th), _cy - _ry * math.cos(th)),
        r,
        cut,
      );
    }
    canvas.restore();
  }
}

/// The spec's goo filter between More and the search bubble: a metaball neck
/// joining More's round end to the bubble.
class _GooPainter extends CustomPainter {
  _GooPainter({
    required this.spacer,
    required this.right,
    required this.r2,
    required this.color,
    this.rim = false,
  });

  final double spacer, right, r2;
  final Color color;

  /// Strokes the outline of More + bridge + bubble instead of filling the bridge.
  final bool rim;

  @override
  bool shouldRepaint(_GooPainter old) =>
      old.spacer != spacer ||
      old.right != right ||
      old.r2 != r2 ||
      old.color != color ||
      old.rim != rim;

  @override
  void paint(Canvas canvas, Size size) {
    const r1 = 26.0;
    if (rim) {
      final more = Path()
        ..addRRect(
          RRect.fromLTRBR(
            0,
            0,
            size.width - spacer,
            size.height,
            const Radius.circular(r1),
          ),
        );
      final bubble = Path()
        ..addOval(
          Rect.fromCircle(
            center: Offset(size.width - right - 26, size.height / 2),
            radius: r2,
          ),
        );
      var shape = Path.combine(PathOperation.union, more, bubble);
      final neck = _bridge(size, r1);
      if (neck != null) {
        shape = Path.combine(PathOperation.union, shape, neck);
      }
      canvas.drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = color,
      );
      return;
    }
    final neck = _bridge(size, r1);
    if (neck != null) canvas.drawPath(neck, Paint()..color = color);
  }

  /// The goo neck between More's round end and the bubble, or null when
  /// they are too far apart (or one sits inside the other).
  Path? _bridge(Size size, double r1) {
    final c1 = Offset(
      size.width - spacer - r1,
      size.height / 2,
    ); // More's round end
    final c2 = Offset(size.width - right - 26, size.height / 2); // the bubble
    final d = (c2 - c1).distance;
    if (r2 <= 0 || d <= (r1 - r2).abs() || d > r1 + r2 + 14) {
      return null; // 14 ≈ the blur's reach
    }
    const v = .5, handle = 2.4;
    final u1 = d < r1 + r2
        ? math.acos(
            ((r1 * r1 + d * d - r2 * r2) / (2 * r1 * d)).clamp(-1.0, 1.0),
          )
        : 0.0;
    final u2 = d < r1 + r2
        ? math.acos(
            ((r2 * r2 + d * d - r1 * r1) / (2 * r2 * d)).clamp(-1.0, 1.0),
          )
        : 0.0;
    final between = math.atan2(c2.dy - c1.dy, c2.dx - c1.dx);
    final spread = math.acos(((r1 - r2) / d).clamp(-1.0, 1.0));
    final a1 = between + u1 + (spread - u1) * v;
    final a2 = between - u1 - (spread - u1) * v;
    final a3 = between + math.pi - u2 - (math.pi - u2 - spread) * v;
    final a4 = between - math.pi + u2 + (math.pi - u2 - spread) * v;
    Offset at(Offset c, double a, double r) =>
        c + Offset(math.cos(a), math.sin(a)) * r;
    final p1 = at(c1, a1, r1),
        p2 = at(c1, a2, r1),
        p3 = at(c2, a3, r2),
        p4 = at(c2, a4, r2);
    final k =
        math.min(v * handle, (p1 - p3).distance / (r1 + r2)) *
        math.min(1.0, d * 2 / (r1 + r2));
    final h1 = at(p1, a1 - math.pi / 2, r1 * k),
        h2 = at(p2, a2 + math.pi / 2, r1 * k);
    final h3 = at(p3, a3 + math.pi / 2, r2 * k),
        h4 = at(p4, a4 - math.pi / 2, r2 * k);
    return Path()
      ..moveTo(p1.dx, p1.dy)
      ..cubicTo(h1.dx, h1.dy, h3.dx, h3.dy, p3.dx, p3.dy)
      ..lineTo(p4.dx, p4.dy)
      ..cubicTo(h4.dx, h4.dy, h2.dx, h2.dy, p2.dx, p2.dy)
      ..close();
  }
}

/// `.chip.add`: a dashed 1px outline.
class _DashedPill extends CustomPainter {
  const _DashedPill();

  @override
  bool shouldRepaint(_DashedPill old) => false;

  @override
  void paint(Canvas canvas, Size size) {
    final rr = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(.5),
      Radius.circular(size.height / 2),
    );
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x1AFFFFFF);
    for (final m in (Path()..addRRect(rr)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 6) {
        canvas.drawPath(m.extractPath(d, math.min(d + 3, m.length)), p);
      }
    }
  }
}
