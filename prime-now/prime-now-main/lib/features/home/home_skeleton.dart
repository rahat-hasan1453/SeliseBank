import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../design_system/design_system.dart';
import 'home_background.dart';

/// The Home skeleton: the bank's home screen laid out on a slim curved rail,
/// with every box a placeholder to design later.
///
/// - A fixed top bar (avatar, greeting, search, notifications).
/// - An account block that folds from 200pt to a 60pt bar over the first
///   140pt of scrolling.
/// - The frosted rail on the right edge ([PNRailNav]): every app is an icon,
///   Analytics and QR are pinned below. Its top sits 13pt under the account
///   block, so it grows as the block folds and shows more icons. Hold and
///   slide on it to reach the apps that don't fit.
/// - Sections as placeholder boxes.
/// - The background ([FeatureFlags.homeBackground]): light, slowly moving
///   colour ([PNAmbient]) under glass cards whose blur picks the colours up,
///   or, when off, the skin's own canvas with dashed boxes.
///
/// Nothing here is wired to the old Home yet: tapping an app shows a toast.
class HomeSkeleton extends StatefulWidget {
  const HomeSkeleton({super.key});

  @override
  State<HomeSkeleton> createState() => _HomeSkeletonState();
}

class _HomeSkeletonState extends State<HomeSkeleton> {
  final _scroll = ScrollController();

  static const double _bigH = 200, _smallH = 60, _fold = 140, _railGap = 13, _gutter = 16;

  /// Every app, top to bottom. The rail shows as many as fit.
  static const _apps = [
    PNArcItem(icon: HugeIcons.strokeRoundedArrowDataTransferHorizontal, label: 'Transfer'),
    PNArcItem(icon: HugeIcons.strokeRoundedInvoice03, label: 'Pay bills'),
    PNArcItem(icon: HugeIcons.strokeRoundedSmartPhone01, label: 'Top Up'),
    PNArcItem(icon: HugeIcons.strokeRoundedWallet01, label: 'Add Money'),
    PNArcItem(icon: HugeIcons.strokeRoundedFile02, label: 'Statement'),
    PNArcItem(icon: HugeIcons.strokeRoundedUserMultiple, label: 'My Bennys'),
    PNArcItem(icon: HugeIcons.strokeRoundedClock01, label: 'History'),
    PNArcItem(icon: HugeIcons.strokeRoundedCalendar03, label: 'Upcoming'),
    PNArcItem(icon: HugeIcons.strokeRoundedPiggyBank, label: 'Savings'),
    PNArcItem(icon: HugeIcons.strokeRoundedBank, label: 'Loan'),
    PNArcItem(icon: HugeIcons.strokeRoundedFlash, label: 'NOW Advance'),
    PNArcItem(icon: HugeIcons.strokeRoundedDivideSign, label: 'Split NOW'),
    PNArcItem(icon: HugeIcons.strokeRoundedUserLove01, label: 'Family'),
    PNArcItem(icon: HugeIcons.strokeRoundedQrCode, label: 'My QR'),
    PNArcItem(icon: HugeIcons.strokeRoundedCustomerSupport, label: 'Support'),
    PNArcItem(icon: HugeIcons.strokeRoundedSettings02, label: 'Settings'),
  ];

  /// Pinned at the bottom of the rail.
  static const _pinned = [
    PNArcItem(icon: HugeIcons.strokeRoundedAnalytics01, label: 'Analytics'),
    PNArcItem(icon: HugeIcons.strokeRoundedScan, label: 'QR Code'),
  ];

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toast(String message) => showPNToast(context, message);

  double get _offset => _scroll.hasClients ? math.max(0.0, _scroll.offset) : 0.0;

  @override
  Widget build(BuildContext context) => HomeBackdrop.theme(builder: _page);

  Widget _page(BuildContext context) {
    final ambient = HomeBackdrop.style;
    final c = context.pn.colors;
    final mq = MediaQuery.of(context);
    final headerTop = mq.padding.top + 8;
    const headerH = 48.0;
    final acctTop = headerTop + headerH + 12;

    final palette = HomeBackdrop.palette;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: ambient == null ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: palette?.base ?? c.canvas,
        // The glass cards share one read of the background (cheaper than one
        // per card).
        body: BackdropGroup(
          child: Stack(
            children: [
              if (ambient != null) const Positioned.fill(child: HomeBackdropLayer()),
              // The sections scroll under the account block.
              Positioned.fill(
                child: SingleChildScrollView(
                  controller: _scroll,
                  physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                  padding: EdgeInsets.fromLTRB(
                    _gutter,
                    acctTop + _bigH + 16,
                    PNRailNav.width + _gutter,
                    mq.padding.bottom + 32,
                  ),
                  child: const _Sections(),
                ),
              ),
              // Sections slide under the top bar, so it gets a backdrop: solid,
              // or frosted over the moving background.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: acctTop,
                child: palette == null
                    ? ColoredBox(color: c.canvas)
                    : ClipRect(
                        child: BackdropFilter.grouped(
                          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                          child: ColoredBox(color: palette.base.withValues(alpha: .72)),
                        ),
                      ),
              ),
              Positioned(top: headerTop, left: _gutter, right: _gutter, height: headerH, child: const _TopBar()),
              AnimatedBuilder(
                animation: _scroll,
                builder: (context, _) {
                  final k = (_offset / _fold).clamp(0.0, 1.0);
                  return Positioned(
                    top: acctTop,
                    left: _gutter,
                    right: _gutter,
                    height: lerpDouble(_bigH, _smallH, k)!,
                    child: _AccountBlock(fold: k),
                  );
                },
              ),
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _scroll,
                  builder: (context, _) {
                    final k = (_offset / _fold).clamp(0.0, 1.0);
                    final accountBottom = acctTop + lerpDouble(_bigH, _smallH, k)!;
                    return PNRailNav(
                      items: _apps,
                      pinned: _pinned,
                      top: accountBottom + _railGap,
                      showUp: k >= 1,
                      onSelect: (i) => _toast('Opening ${_apps[i].label}'),
                      onPinned: (i) => _toast('Opening ${_pinned[i].label}'),
                      onEdit: () => _toast('Edit'),
                      onUp: () => _scroll.animateTo(0, duration: PNMotion.sheetIn, curve: PNMotion.sheet),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A frosted glass card for the light, moving background: a blur of what's
/// behind (so the colours show through and move), a white fill brighter at
/// the top left, and a white rim. Without the moving background it is the
/// skin's frosted panel.
class _Glass extends StatelessWidget {
  const _Glass({required this.radius, required this.child});

  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final r = BorderRadius.circular(radius);
    final ambient = HomeBackdrop.on;
    return ClipRRect(
      borderRadius: r,
      child: BackdropFilter.grouped(
        filter: ImageFilter.blur(sigmaX: ambient ? 22 : 18, sigmaY: ambient ? 22 : 18),
        child: DecoratedBox(
          decoration: ambient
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
                ),
          child: child,
        ),
      ),
    );
  }
}

/// Avatar, greeting, search and notifications.
class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    Widget round(List<List<dynamic>> icon, {bool dot = false}) => Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: c.divider),
      ),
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
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFF0685C)),
              ),
            ),
        ],
      ),
    );

    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: c.panelFill),
          child: Text(
            'UN',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: c.textPrimary),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Good morning', style: TextStyle(fontSize: 11, height: 1.3, color: c.textSecondary)),
              Text(
                'User name',
                style: TextStyle(fontSize: 15, height: 1.3, fontWeight: FontWeight.w600, color: c.textPrimary),
              ),
            ],
          ),
        ),
        round(HugeIcons.strokeRoundedSearch01),
        const SizedBox(width: 8),
        round(HugeIcons.strokeRoundedNotification01, dot: true),
      ],
    );
  }
}

/// The account block: big while Home is at the top, a 60pt bar once folded.
/// [fold] runs 0 (big) → 1 (bar); the two layouts cross-fade.
class _AccountBlock extends StatelessWidget {
  const _AccountBlock({required this.fold});

  final double fold;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    Widget action(List<List<dynamic>> icon, String label, {double size = 44}) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Dashed(
          radius: size / 2,
          width: size,
          height: size,
          child: HugeIcon(icon: icon, size: size * .45, color: c.textSecondary),
        ),
        if (label.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 11, color: c.textSecondary)),
        ],
      ],
    );
    final actions = [
      (HugeIcons.strokeRoundedArrowUpRight01, 'Send'),
      (HugeIcons.strokeRoundedArrowDownLeft01, 'Request'),
      (HugeIcons.strokeRoundedAdd01, 'Top up'),
      (HugeIcons.strokeRoundedMoreHorizontal, 'More'),
    ];

    final big = Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Expanded(
            child: _Dashed(
              radius: 16,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  HugeIcon(icon: HugeIcons.strokeRoundedBank, size: 22, color: c.textSecondary),
                  const SizedBox(height: 8),
                  Text('Account information (to design)', style: TextStyle(fontSize: 12, color: c.textSecondary)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [for (final a in actions) action(a.$1, a.$2)],
          ),
        ],
      ),
    );

    final small = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Account', style: TextStyle(fontSize: 11, color: c.textSecondary)),
                Text(
                  '•••• 4821',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.textPrimary),
                ),
              ],
            ),
          ),
          for (final a in actions) ...[const SizedBox(width: 6), action(a.$1, '', size: 32)],
        ],
      ),
    );

    // Each layout keeps its own size and is clipped to the block as it folds.
    Widget fixed(double height, Widget child, double opacity) => Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: ClipRect(
        child: OverflowBox(alignment: Alignment.topCenter, minHeight: height, maxHeight: height, child: child),
      ),
    );

    return _Glass(
      radius: 24,
      child: Stack(
        children: [
          Positioned.fill(child: fixed(_HomeSkeletonState._bigH, big, 1 - fold * 2)),
          Positioned.fill(child: fixed(_HomeSkeletonState._smallH, small, fold * 2 - 1)),
        ],
      ),
    );
  }
}

/// The placeholder sections, in the order Home will read.
class _Sections extends StatelessWidget {
  const _Sections();

  @override
  Widget build(BuildContext context) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Section(
          icon: HugeIcons.strokeRoundedSparkles,
          title: 'AI insights',
          boxes: [
            _Box(height: 100, label: 'Monthly wealth summary'),
            _Box(height: 52, label: 'Spend or save tip', icon: HugeIcons.strokeRoundedIdea01),
            _Box(height: 100, label: 'Financial health meter'),
          ],
        ),
        _Section(
          icon: HugeIcons.strokeRoundedCreditCard,
          title: 'Cards',
          boxes: [_Box(height: 120, label: 'Card')],
        ),
        _Section(
          icon: HugeIcons.strokeRoundedBriefcase01,
          title: 'Products',
          boxes: [_Box(height: 100, label: 'FDR  ·  DPS  ·  Loan')],
        ),
        _Section(
          icon: HugeIcons.strokeRoundedCalendar03,
          title: 'Scheduled transfers',
          boxes: [
            _Box(height: 52, label: 'Recipient, amount, next date'),
            _Box(height: 52, label: 'Recipient, amount, next date'),
            _Box(height: 52, label: 'Recipient, amount, next date'),
          ],
        ),
        _Section(
          icon: HugeIcons.strokeRoundedArrowDataTransferHorizontal,
          title: 'Income vs expense',
          boxes: [_Box(height: 140, label: 'Bar or line comparison')],
        ),
        _Section(
          icon: HugeIcons.strokeRoundedFlag01,
          title: 'Goals',
          boxes: [
            _Box(height: 52, label: 'Goal name, progress bar'),
            _Box(height: 52, label: 'Goal name, progress bar'),
          ],
        ),
        _Section(
          icon: HugeIcons.strokeRoundedInvoice03,
          title: 'Bills',
          boxes: [
            _Box(height: 52, label: 'Biller, amount, due date'),
            _Box(height: 52, label: 'Biller, amount, due date'),
            _Box(height: 52, label: 'Biller, amount, due date'),
          ],
        ),
        _Section(
          icon: HugeIcons.strokeRoundedGift,
          title: 'Rewards',
          boxes: [_Box(height: 120, label: 'Points and offers')],
        ),
        _Section(
          icon: HugeIcons.strokeRoundedTradeUp,
          title: 'Investments',
          boxes: [_Box(height: 120, label: 'Portfolio value, holdings')],
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title, required this.boxes});

  final List<List<dynamic>> icon;
  final String title;
  final List<_Box> boxes;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HugeIcon(icon: icon, size: 14, color: c.textSecondary),
              const SizedBox(width: 6),
              Text(title, style: TextStyle(fontSize: 12, color: c.textSecondary)),
            ],
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < boxes.length; i++) ...[if (i > 0) const SizedBox(height: 8), boxes[i]],
        ],
      ),
    );
  }
}

/// A dashed placeholder: what will go here, in one line.
class _Box extends StatelessWidget {
  const _Box({required this.height, required this.label, this.icon});

  final double height;
  final String label;
  final List<List<dynamic>>? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final content = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[HugeIcon(icon: icon!, size: 16, color: c.textSecondary), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: c.textSecondary),
          ),
        ),
      ],
    );
    // Over the moving background each box is a glass card; otherwise a
    // dashed outline.
    if (HomeBackdrop.on) {
      return SizedBox(
        height: height,
        child: _Glass(radius: 16, child: Center(child: content)),
      );
    }
    return _Dashed(radius: 16, height: height, child: content);
  }
}

/// A rounded box with a dashed outline. [child] is centred.
class _Dashed extends StatelessWidget {
  const _Dashed({required this.radius, this.width, this.height, required this.child});

  final double radius;
  final double? width, height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return CustomPaint(
      painter: _DashedPainter(color: c.divider, radius: radius),
      child: SizedBox(
        width: width,
        height: height,
        child: Center(child: child),
      ),
    );
  }
}

class _DashedPainter extends CustomPainter {
  const _DashedPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = color;
    const dash = 5.0, gap = 4.0;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash + gap) {
        canvas.drawPath(metric.extractPath(d, math.min(d + dash, metric.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPainter old) => old.color != color || old.radius != radius;
}
