import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../design_system/design_system.dart';
import 'home_background.dart';

/// The Hybrid Home (Figma "Selise Banking App" › Hybrid · High fidelity), on
/// the app's light, moving background with every card in frosted glass:
///
/// 1. Greeting, search and notifications.
/// 2. Account / Loan / Deposit: glass tabs. Under them the accounts of that
///    kind, one glass card each: swipe between them (the next one peeks in),
///    or open the list from the masked number. Each account card shows the
///    available balance and this period's spending as a line, with the
///    share of income it took (expense ratio).
/// 3. Quick actions: Fund transfer large, Top up and Payments small, Add
///    money wide.
/// 4. This month, across all accounts.
/// 5. My cards: debit, credit and prepaid cards in a wallet; the front card's
///    details sit in a notched glass pocket.
/// 6. Recent transactions.
///
/// The floating glass tab bar stays at the bottom.
class HomeHybrid extends StatefulWidget {
  const HomeHybrid({super.key});

  @override
  State<HomeHybrid> createState() => _HomeHybridState();
}

/// The brand green from the Figma file.
const _green = Color(0xFF2D6751);

class _HomeHybridState extends State<HomeHybrid> {
  final _scroll = ScrollController();
  final _pages = PageController(viewportFraction: .9);
  int _product = 0, _page = 0, _period = 1, _tab = 0;
  bool _hidden = false;

  static const _products = ['Account', 'Loan', 'Deposit'];
  static const _periods = ['1W', '1M', '3M', '6M', '1Y'];

  static const _accounts = [
    _Account('1254543288435', 'Smart Savers', 970800, .32, [38, 44, 36, 51, 47, 58, 50, 66, 61, 73, 63, 69]),
    _Account('3417660219902', 'Current', 125400, .41, [52, 48, 55, 61, 58, 49, 62, 70, 66, 59, 64, 72]),
    _Account('8823104470117', 'Salary', 48250, .58, [30, 36, 42, 39, 47, 55, 52, 58, 64, 61, 69, 74]),
  ];
  static const _loans = [
    _Account('7710223098412', 'Home Loan', 2450000, .62, [80, 78, 76, 74, 71, 69, 66, 64, 61, 59, 56, 54]),
  ];
  static const _deposits = [
    _Account('5502118843007', 'FDR · 1 year', 500000, .0, [40, 42, 43, 45, 47, 48, 50, 52, 53, 55, 57, 58]),
    _Account('5502118843215', 'DPS · Monthly', 120000, .0, [20, 24, 28, 32, 36, 40, 44, 48, 52, 56, 60, 64]),
  ];

  List<_Account> get _shown => switch (_product) {
    1 => _loans,
    2 => _deposits,
    _ => _accounts,
  };

  @override
  void dispose() {
    _scroll.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _toast(String m) => showPNToast(context, m);

  void _pickProduct(int i) {
    if (i == _product) return;
    setState(() {
      _product = i;
      _page = 0;
    });
    if (_pages.hasClients) _pages.jumpToPage(0);
  }

  Future<void> _openSwitcher() async {
    final list = _shown;
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _SwitcherSheet(accounts: list, selected: _page, kind: _products[_product]),
    );
    if (picked != null && _pages.hasClients) {
      _pages.animateToPage(picked, duration: PNMotion.sheetIn, curve: PNMotion.sheet);
    }
  }

  @override
  Widget build(BuildContext context) => HomeBackdrop.theme(builder: _screen);

  Widget _screen(BuildContext context) {
    final c = context.pn.colors;
    final mq = MediaQuery.of(context);
    final palette = HomeBackdrop.palette;
    final top = mq.padding.top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: palette == null ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: palette?.base ?? c.canvas,
        body: BackdropGroup(
          child: Stack(
            children: [
              if (palette != null) const Positioned.fill(child: HomeBackdropLayer()),
              Positioned.fill(
                child: ListView(
                  controller: _scroll,
                  physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                  padding: EdgeInsets.fromLTRB(0, top + 8, 0, mq.padding.bottom + PNNavBar.height + 40),
                  children: [
                    const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: _TopBar()),
                    const SizedBox(height: 18),
                    Center(
                      child: _ProductTabs(labels: _products, selected: _product, onSelect: _pickProduct),
                    ),
                    const SizedBox(height: 16),
                    _carousel(),
                    const SizedBox(height: 12),
                    _Dots(count: _shown.length, index: _page),
                    const SizedBox(height: 26),
                    _gutter(
                      _SectionHeader(
                        title: 'Quick actions',
                        action: 'All services',
                        onAction: () => _toast('All services'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _gutter(_QuickActions(onTap: _toast)),
                    const SizedBox(height: 26),
                    _gutter(
                      _SectionHeader(
                        title: 'This month · all accounts',
                        action: 'Details',
                        onAction: () => _toast('Details'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _gutter(const _MonthSummary()),
                    const SizedBox(height: 26),
                    _gutter(
                      _SectionHeader(title: 'My cards', action: 'Manage', onAction: () => _toast('Manage cards')),
                    ),
                    const SizedBox(height: 12),
                    _gutter(_CardWallet(onTap: _toast)),
                    const SizedBox(height: 26),
                    _gutter(
                      _SectionHeader(
                        title: 'Recent transactions',
                        action: 'See all',
                        onAction: () => _toast('Transactions'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _gutter(const _Transactions()),
                  ],
                ),
              ),
              // The status bar area frosts once the content scrolls under it.
              AnimatedBuilder(
                animation: _scroll,
                builder: (context, _) {
                  final k = (((_scroll.hasClients ? _scroll.offset : 0) - 10) / 40).clamp(0.0, 1.0);
                  return Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: top,
                    // Always a Positioned: a bare box here would size the Stack to nothing.
                    child: k == 0 || palette == null
                        ? const SizedBox.shrink()
                        : Opacity(
                            opacity: k,
                            child: ClipRect(
                              child: BackdropFilter.grouped(
                                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                                child: ColoredBox(color: palette.base.withValues(alpha: .72)),
                              ),
                            ),
                          ),
                  );
                },
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: mq.padding.bottom + 8,
                child: PNNavBar(
                  items: const [
                    PNNavItem(icon: HugeIcons.strokeRoundedHome01, label: 'Home'),
                    PNNavItem(icon: HugeIcons.strokeRoundedAnalytics01, label: 'Analytics'),
                    PNNavItem(icon: HugeIcons.strokeRoundedUserMultiple, label: 'Beneficiary'),
                    PNNavItem(icon: HugeIcons.strokeRoundedQrCode, label: 'QR Code'),
                  ],
                  selected: _tab,
                  onSelect: (i) => setState(() => _tab = i),
                  onMore: () => _toast('More'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _gutter(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: child);

  Widget _carousel() {
    final list = _shown;
    return SizedBox(
      height: 318,
      child: PageView.builder(
        key: ValueKey(_product),
        controller: _pages,
        padEnds: false,
        itemCount: list.length,
        onPageChanged: (i) => setState(() => _page = i),
        itemBuilder: (context, i) => Padding(
          padding: EdgeInsets.only(left: i == 0 ? 20 : 6, right: i == list.length - 1 ? 20 : 6),
          child: _AccountCard(
            account: list[i],
            kind: _product,
            hidden: _hidden,
            period: _period,
            periods: _periods,
            onHide: () => setState(() => _hidden = !_hidden),
            onPeriod: (p) => setState(() => _period = p),
            onSwitch: _openSwitcher,
          ),
        ),
      ),
    );
  }
}

@immutable
class _Account {
  const _Account(this.number, this.type, this.balance, this.ratio, this.trend);

  final String number;
  final String type;
  final num balance;

  /// Spending as a share of income this period (accounts only).
  final double ratio;
  final List<double> trend;

  /// First four and last three digits: 1254 •••••• 435.
  String get masked => '${number.substring(0, 4)} •••••• ${number.substring(number.length - 3)}';
}

/// Frosted glass over the moving background: a blur of what's behind, a white
/// fill brighter at the top left, and a white rim. Without the background,
/// the skin's panel.
class _Glass extends StatelessWidget {
  const _Glass({required this.radius, required this.child, this.tint, this.padding});

  final double radius;
  final Widget child;

  /// A colour over the white (Fund transfer's green).
  final Color? tint;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final r = BorderRadius.circular(radius);
    final ambient = HomeBackdrop.on;
    final deco = tint != null
        ? BoxDecoration(
            borderRadius: r,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.lerp(tint, Colors.white, .12)!.withValues(alpha: .92), tint!.withValues(alpha: .96)],
            ),
            border: Border.all(color: const Color(0x66FFFFFF)),
          )
        : ambient
        ? BoxDecoration(
            borderRadius: r,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xC7FFFFFF), Color(0x9EFFFFFF)],
            ),
            border: Border.all(color: const Color(0xD9FFFFFF)),
          )
        : BoxDecoration(
            color: c.panelFill,
            borderRadius: r,
            border: Border.all(color: c.divider),
          );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: r,
        boxShadow: const [BoxShadow(color: Color(0x142A1460), blurRadius: 24, offset: Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter.grouped(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: DecoratedBox(
            decoration: deco,
            child: padding == null ? child : Padding(padding: padding!, child: child),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    Widget round(List<List<dynamic>> icon, String label, {bool dot = false}) => Semantics(
      button: true,
      label: label,
      child: SizedBox.square(
        dimension: 44,
        child: _Glass(
          radius: 22,
          child: Stack(
            alignment: Alignment.center,
            children: [
              HugeIcon(icon: icon, size: 20, color: c.textPrimary),
              if (dot)
                Positioned(
                  top: 10,
                  right: 11,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE0483C)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: const BoxDecoration(shape: BoxShape.circle, color: _green),
          child: const Text(
            'KH',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Colors.white),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Good morning', style: TextStyle(fontSize: 12, height: 1.3, color: c.textSecondary)),
              Text(
                'Khalid Hossin',
                style: TextStyle(fontSize: 17, height: 1.3, fontWeight: FontWeight.w700, color: c.textPrimary),
              ),
            ],
          ),
        ),
        round(HugeIcons.strokeRoundedSearch01, 'Search'),
        const SizedBox(width: 8),
        round(HugeIcons.strokeRoundedNotification01, 'Notifications', dot: true),
      ],
    );
  }
}

/// Account · Loan · Deposit as a glass capsule; the selected one sits on a
/// brighter glass pill with a light top edge.
class _ProductTabs extends StatelessWidget {
  const _ProductTabs({required this.labels, required this.selected, required this.onSelect});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  static const _icons = [HugeIcons.strokeRoundedBank, HugeIcons.strokeRoundedMoneyBag02, HugeIcons.strokeRoundedSafe];

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return _Glass(
      radius: 26,
      padding: const EdgeInsets.all(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < labels.length; i++)
            Semantics(
              button: true,
              selected: i == selected,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(i),
                child: AnimatedContainer(
                  duration: PNMotion.base,
                  curve: PNMotion.press,
                  height: 40,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: i == selected
                      ? BoxDecoration(
                          borderRadius: BorderRadius.circular(21),
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFFFFFFF), Color(0xE6FFFFFF)],
                          ),
                          border: Border.all(color: Colors.white),
                          boxShadow: const [BoxShadow(color: Color(0x1F1A3A2E), blurRadius: 12, offset: Offset(0, 4))],
                        )
                      : const BoxDecoration(),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (i == selected) ...[
                        HugeIcon(icon: _icons[i], size: 17, color: _green),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        labels[i],
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: i == selected ? FontWeight.w600 : FontWeight.w500,
                          color: i == selected ? _green : c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.account,
    required this.kind,
    required this.hidden,
    required this.period,
    required this.periods,
    required this.onHide,
    required this.onPeriod,
    required this.onSwitch,
  });

  final _Account account;

  /// 0 account, 1 loan, 2 deposit.
  final int kind;
  final bool hidden;
  final int period;
  final List<String> periods;
  final VoidCallback onHide, onSwitch;
  final ValueChanged<int> onPeriod;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final (label, chartTitle, chip, change) = switch (kind) {
      1 => ('Outstanding', 'Repayment', 'Next EMI 5 Dec', '▼ 2.1% this month'),
      2 => ('Maturity value', 'Growth', '8.5% p.a.', '▲ 0.7% this month'),
      _ => ('Available balance', 'Expense ratio', '${(account.ratio * 100).round()}% of income', '▼ 4% vs last mo.'),
    };
    return _Glass(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Masked number and type: opens the list of accounts.
          Semantics(
            button: true,
            label: 'Switch account, ${account.type}',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSwitch,
              child: SizedBox(
                height: 32,
                child: Row(
                  children: [
                    Text(
                      account.masked,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.textPrimary),
                    ),
                    Container(
                      width: 1,
                      height: 14,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      color: c.textSecondary.withValues(alpha: .4),
                    ),
                    Expanded(
                      child: Text(
                        account.type,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, color: c.textPrimary),
                      ),
                    ),
                    HugeIcon(icon: HugeIcons.strokeRoundedArrowDown01, size: 18, color: c.textPrimary),
                  ],
                ),
              ),
            ),
          ),
          Divider(height: 14, thickness: 1, color: c.textSecondary.withValues(alpha: .18)),
          Text(label, style: TextStyle(fontSize: 12, color: c.textSecondary)),
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: PNAmount(account.balance, hidden: hidden, color: _green, large: false),
              ),
              Semantics(
                button: true,
                label: hidden ? 'Show balance' : 'Hide balance',
                child: GestureDetector(
                  onTap: onHide,
                  child: Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: _green.withValues(alpha: .09)),
                    child: HugeIcon(
                      icon: hidden ? HugeIcons.strokeRoundedViewOff : HugeIcons.strokeRoundedView,
                      size: 18,
                      color: c.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                chartTitle,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textPrimary),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: _green.withValues(alpha: .1), borderRadius: BorderRadius.circular(10)),
                child: Text(
                  chip,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _green),
                ),
              ),
              const Spacer(),
              Text(
                change,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _green),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _TrendChart(values: account.trend, marker: 9, hidden: hidden),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = 0; i < periods.length; i++)
                Semantics(
                  button: true,
                  selected: i == period,
                  child: GestureDetector(
                    onTap: () => onPeriod(i),
                    child: AnimatedContainer(
                      duration: PNMotion.base,
                      width: 46,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == period ? _green : Colors.white.withValues(alpha: .55),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        periods[i],
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: i == period ? FontWeight.w700 : FontWeight.w600,
                          color: i == period ? Colors.white : c.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A smooth line with a soft fill under it, faint guide lines, and one
/// marked point with its amount.
class _TrendChart extends StatelessWidget {
  const _TrendChart({required this.values, required this.marker, required this.hidden});

  final List<double> values;
  final int marker;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return CustomPaint(
      painter: _TrendPainter(values: values, marker: marker, grid: c.textSecondary.withValues(alpha: .14)),
      child: LayoutBuilder(
        builder: (context, box) {
          final p = _TrendPainter.point(values, marker, box.biggest);
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: p.dx - 76,
                top: p.dy - 12,
                child: Container(
                  width: 64,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: const Color(0xFF1B2421), borderRadius: BorderRadius.circular(12)),
                  child: Text(
                    hidden ? '৳ •••' : '৳ 14.6k',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({required this.values, required this.marker, required this.grid});

  final List<double> values;
  final int marker;
  final Color grid;

  static Offset point(List<double> v, int i, Size s) {
    final lo = v.reduce(math.min) - 4, hi = v.reduce(math.max) + 4;
    return Offset(i * s.width / (v.length - 1), 6 + (1 - (v[i] - lo) / (hi - lo)) * (s.height - 12));
  }

  @override
  void paint(Canvas canvas, Size size) {
    final g = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var k = 1; k <= 3; k++) {
      final y = size.height * k / 4;
      for (var x = 0.0; x < size.width; x += 7) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 3, size.width), y), g);
      }
    }
    final pts = [for (var i = 0; i < values.length; i++) point(values, i, size)];
    final line = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final p0 = i > 0 ? pts[i - 1] : pts[i], p1 = pts[i], p2 = pts[i + 1];
      final p3 = i + 2 < pts.length ? pts[i + 2] : p2;
      line.cubicTo(
        p1.dx + (p2.dx - p0.dx) / 6,
        p1.dy + (p2.dy - p0.dy) / 6,
        p2.dx - (p3.dx - p1.dx) / 6,
        p2.dy - (p3.dy - p1.dy) / 6,
        p2.dx,
        p2.dy,
      );
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_green.withValues(alpha: .28), _green.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = _green
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final m = pts[marker];
    final guide = Paint()
      ..color = _green.withValues(alpha: .4)
      ..strokeWidth = 1;
    for (var y = m.dy + 7; y < size.height; y += 5) {
      canvas.drawLine(Offset(m.dx, y), Offset(m.dx, math.min(y + 2, size.height)), guide);
    }
    canvas.drawCircle(m, 6, Paint()..color = Colors.white);
    canvas.drawCircle(
      m,
      6,
      Paint()
        ..color = _green
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_TrendPainter old) => old.values != values || old.marker != marker || old.grid != grid;
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index});

  final int count, index;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    if (count < 2) return const SizedBox(height: 5);
    return Semantics(
      label: 'Account ${index + 1} of $count',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: PNMotion.base,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              width: i == index ? 18 : 5,
              height: 5,
              decoration: BoxDecoration(
                color: i == index ? _green : c.textSecondary.withValues(alpha: .35),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.action, required this.onAction});

  final String title, action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: c.textPrimary),
          ),
        ),
        Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                action,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.textSecondary),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.onTap});

  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    Widget tap(String label, Widget child) => Semantics(
      button: true,
      label: label,
      child: GestureDetector(onTap: () => onTap('Opening $label'), child: child),
    );
    Widget small(List<List<dynamic>> icon, String label) => Expanded(
      child: tap(
        label,
        _Glass(
          radius: 22,
          child: SizedBox(
            height: 86,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                HugeIcon(icon: icon, size: 24, color: c.textPrimary),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.textPrimary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    Widget source(List<List<dynamic>> icon, Color color) => Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Center(
        child: HugeIcon(icon: icon, size: 15, color: Colors.white),
      ),
    );

    return SizedBox(
      height: 184,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: tap(
              'Fund transfer',
              _Glass(
                radius: 22,
                tint: _green,
                padding: const EdgeInsets.all(16),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Fund transfer',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                        Text('To bank or wallet', style: TextStyle(fontSize: 12, color: Color(0xE6FFFFFF))),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Last sent', style: TextStyle(fontSize: 12, color: Color(0xE6FFFFFF))),
                        Text(
                          'Sarah',
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                        Text('৳ 1,200.00 · 2 days ago', style: TextStyle(fontSize: 12, color: Color(0xE6FFFFFF))),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    small(HugeIcons.strokeRoundedSmartPhone01, 'Top up'),
                    const SizedBox(width: 12),
                    small(HugeIcons.strokeRoundedInvoice03, 'Payments'),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: tap(
                    'Add money',
                    _Glass(
                      radius: 22,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Add money',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textPrimary),
                            ),
                            SizedBox(
                              width: 98,
                              height: 32,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  source(HugeIcons.strokeRoundedBank, _green),
                                  Positioned(
                                    left: 22,
                                    child: source(HugeIcons.strokeRoundedWallet01, const Color(0xFFC2641B)),
                                  ),
                                  Positioned(
                                    left: 44,
                                    child: source(HugeIcons.strokeRoundedCreditCard, const Color(0xFF2A428C)),
                                  ),
                                  Positioned(
                                    left: 66,
                                    child: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: _green.withValues(alpha: .1),
                                        border: Border.all(color: Colors.white, width: 2),
                                      ),
                                      child: const Center(
                                        child: HugeIcon(icon: HugeIcons.strokeRoundedAdd01, size: 15, color: _green),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthSummary extends StatelessWidget {
  const _MonthSummary();

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    Widget tile(String amount, String label, List<List<dynamic>> icon) => Expanded(
      child: _Glass(
        radius: 22,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HugeIcon(icon: icon, size: 20, color: _green),
            const SizedBox(height: 10),
            Text(
              amount,
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: c.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: c.textSecondary),
            ),
          ],
        ),
      ),
    );
    return Row(
      children: [
        tile('৳ 12,400', 'Spent this month', HugeIcons.strokeRoundedArrowUpRight01),
        const SizedBox(width: 12),
        tile('৳ 3,200', 'Saved this month', HugeIcons.strokeRoundedPiggyBank),
      ],
    );
  }
}

/// The wallet: two cards peek out of a notched glass pocket; the pocket holds
/// the front (debit) card's details and controls.
class _CardWallet extends StatelessWidget {
  const _CardWallet({required this.onTap});

  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    Widget card(double inset, double top, List<Color> colors, String kind, String number, String amount) => Positioned(
      left: inset,
      right: inset,
      top: top,
      height: 110,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
        alignment: Alignment.topCenter,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: colors),
          border: Border.all(color: const Color(0x2EFFFFFF)),
          boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 10, offset: Offset(0, -2))],
        ),
        child: Row(
          children: [
            const Text(
              'VISA',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                fontStyle: FontStyle.italic,
                letterSpacing: .6,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$kind  •••• $number',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
            ),
            const Spacer(),
            Text(
              amount,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white),
            ),
          ],
        ),
      ),
    );

    Widget control(List<List<dynamic>> icon, String label) => Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: () => onTap(label),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: .12),
            border: Border.all(color: Colors.white.withValues(alpha: .24)),
          ),
          child: Center(
            child: HugeIcon(icon: icon, size: 19, color: Colors.white),
          ),
        ),
      ),
    );

    return SizedBox(
      height: 292,
      child: Stack(
        children: [
          card(18, 0, const [Color(0xFF3FA37C), Color(0xFF1C5B44)], 'Credit', '0654', '৳ 2,00,000'),
          card(9, 44, const [Color(0xFF8C7BF2), Color(0xFF4B3BB8)], 'Prepaid', '7781', '৳ 12,500'),
          Positioned(
            left: 0,
            right: 0,
            top: 90,
            height: 200,
            child: ClipPath(
              clipper: const _PocketClipper(),
              child: BackdropFilter.grouped(
                filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xF233443F), Color(0xF21B2724), Color(0xF5121A18)],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        left: -40,
                        bottom: -60,
                        child: Container(
                          width: 200,
                          height: 160,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: const Color(0xFF8C7BF2).withValues(alpha: .35), blurRadius: 80),
                            ],
                          ),
                        ),
                      ),
                      Positioned.fill(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 14),
                            const Text(
                              'Visa Debit · linked to Smart Savers',
                              style: TextStyle(fontSize: 12, color: Color(0xCCFFFFFF)),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              '•••• 4120',
                              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, color: Colors.white),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                control(HugeIcons.strokeRoundedView, 'Show card details'),
                                const SizedBox(width: 14),
                                control(HugeIcons.strokeRoundedSettings02, 'Card settings'),
                                const SizedBox(width: 14),
                                control(HugeIcons.strokeRoundedSquareLock02, 'Lock card'),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A rounded rectangle with a soft dip in the middle of its top edge.
class _PocketClipper extends CustomClipper<Path> {
  const _PocketClipper();

  @override
  Path getClip(Size s) {
    const r = 26.0, dip = 18.0;
    final m = s.width / 2;
    return Path()
      ..moveTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(m - 57, 0)
      ..cubicTo(m - 39, 0, m - 35, dip, m - 17, dip)
      ..lineTo(m + 17, dip)
      ..cubicTo(m + 35, dip, m + 39, 0, m + 57, 0)
      ..lineTo(s.width - r, 0)
      ..quadraticBezierTo(s.width, 0, s.width, r)
      ..lineTo(s.width, s.height - r)
      ..quadraticBezierTo(s.width, s.height, s.width - r, s.height)
      ..lineTo(r, s.height)
      ..quadraticBezierTo(0, s.height, 0, s.height - r)
      ..close();
  }

  @override
  bool shouldReclip(_PocketClipper old) => false;
}

class _Transactions extends StatelessWidget {
  const _Transactions();

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    const rows = [
      (
        HugeIcons.strokeRoundedFlash,
        Color(0xFFC2641B),
        'Electricity bill · DESCO',
        'Today · Smart Savers',
        '−৳ 2,450.00',
      ),
      (HugeIcons.strokeRoundedBriefcase01, _green, 'Salary · SELISE', 'Yesterday · Current', '+৳ 85,000.00'),
      (
        HugeIcons.strokeRoundedSmartPhone01,
        Color(0xFFB81D55),
        'bKash top-up',
        '2 days ago · Smart Savers',
        '−৳ 500.00',
      ),
    ];
    return _Glass(
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: c.textSecondary.withValues(alpha: .14)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: rows[i].$2.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: HugeIcon(icon: rows[i].$1, size: 20, color: rows[i].$2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          rows[i].$3,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.textPrimary),
                        ),
                        Text(rows[i].$4, style: TextStyle(fontSize: 12, color: c.textSecondary)),
                      ],
                    ),
                  ),
                  Text(
                    rows[i].$5,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.textPrimary),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The list of accounts of one kind, opened from the masked number.
class _SwitcherSheet extends StatelessWidget {
  const _SwitcherSheet({required this.accounts, required this.selected, required this.kind});

  final List<_Account> accounts;
  final int selected;
  final String kind;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF222222), muted = Color(0xFF474747);
    return Container(
      padding: EdgeInsets.fromLTRB(20, 10, 20, MediaQuery.of(context).padding.bottom + 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: const Color(0xFFD4D4D8), borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Switch ${kind.toLowerCase()}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink),
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < accounts.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Semantics(
                button: true,
                selected: i == selected,
                child: GestureDetector(
                  onTap: () => Navigator.pop(context, i),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: i == selected ? const Color(0xFFEEF4F1) : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: i == selected ? _green : const Color(0xFFE4E4E7),
                        width: i == selected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF4F4F5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Center(
                            child: HugeIcon(icon: HugeIcons.strokeRoundedBank, size: 20, color: ink),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                accounts[i].type,
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ink),
                              ),
                              Text(accounts[i].masked, style: const TextStyle(fontSize: 12, color: muted)),
                            ],
                          ),
                        ),
                        Text(
                          pnTaka(accounts[i].balance),
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ink),
                        ),
                        const SizedBox(width: 10),
                        Icon(
                          i == selected ? Icons.check_circle : Icons.radio_button_unchecked,
                          color: i == selected ? _green : const Color(0xFFA1A1AA),
                          size: 22,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
