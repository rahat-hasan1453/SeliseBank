import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../design_system/design_system.dart';
import 'frost_cards_tilted.dart';
import 'frost_decor.dart';
import '../onboarding/opening_pending.dart' show LockedSection;

/// Home's hero + quick-action design. v1: the account chip and the glass
/// quick-action grid (Figma Homepage). v2: a centred account title and
/// amount, and one row of pill actions (Dec 2026 reference).
enum FrostHomeVersion { v1, v2 }

/// The sections on the dark Home's sheet, top to bottom, as in Figma
/// (Homepage 270:28718): quick actions, the card wallet, Grow Your Money,
/// Offers & Vouchers and Income vs Expense.
class FrostSections extends StatelessWidget {
  const FrostSections({
    super.key,
    required this.balance,
    required this.hidden,
    required this.onToggleHidden,
    required this.onTap,
    this.version = FrostHomeVersion.v2,
    this.locked = false,
  });

  /// The account isn't open yet: each section is faded, with a lock, and doesn't respond.
  final bool locked;

  final double balance;
  final bool hidden;
  final VoidCallback onToggleHidden;
  final ValueChanged<String> onTap;
  final FrostHomeVersion version;

  @override
  Widget build(BuildContext context) {
    Widget side(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: child);
    Widget lock(Widget child) => locked ? LockedSection(child: child) : child;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        side(lock(switch (version) {
          FrostHomeVersion.v1 => _QuickActions(onTap: onTap),
          FrostHomeVersion.v2 => _QuickActionPills(onTap: onTap),
        })),
        const SizedBox(height: 28),
        side(const FrostStitch()),
        const SizedBox(height: 28),
        lock(locked ? const _NoCardYet() : _MyCards(balance: balance, hidden: hidden, onToggleHidden: onToggleHidden, onTap: onTap)),
        const SizedBox(height: 28 + 22),
        side(_SectionHeader(title: 'Grow Your Money', onViewAll: () => onTap('Grow Your Money'))),
        const SizedBox(height: 12),
        side(lock(_GrowMoney(onTap: onTap))),
        const SizedBox(height: 28 + 22),
        side(_SectionHeader(title: 'Offers & Vouchers', onViewAll: () => onTap('Offers & Vouchers'))),
        const SizedBox(height: 28),
        lock(_Offers(onTap: onTap)),
        const SizedBox(height: 28),
        side(lock(_IncomeExpense(
          income: locked ? 0 : 100000,
          expense: locked ? 0 : 50000,
          onOpen: () => onTap('Income vs Expense'),
        ))),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.onViewAll});

  final String title;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(title, style: PNFrost.style(18, FontWeight.w600))),
      PNPressable(
        onTap: onViewAll,
        semanticLabel: 'View all $title',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text('View all', style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textMuted)),
        ),
      ),
    ],
  );
}

/// A round button on the sheet: white 3% → 1% (or [strong]: 12% → 2%).
class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.size = 40,
    this.strong = false,
  });

  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;
  final double size;
  final bool strong;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: strong ? const [Color(0x1FFFFFFF), Color(0x05FFFFFF)] : const [Color(0x08FFFFFF), Color(0x03FFFFFF)],
        ),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: Center(
        child: HugeIcon(icon: icon, size: 20, color: PNFrost.text),
      ),
    ),
  );
}

/// A 3D glass icon exported from Figma at 3×. [bleed] is where its glow
/// reaches past the 48pt frame (Figma render bounds).
class _GlassIcon extends StatelessWidget {
  const _GlassIcon(this.asset, {this.bleed = const Rect.fromLTWH(0, 0, 48, 48)});

  final String asset;
  final Rect bleed;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 48,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        // The glass icons exported as PNG carry Figma's 48pt plate (a circle, #F6F6F6 at 2%); a vector
        // icon has to draw its own.
        if (asset.endsWith('.svg'))
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, color: Color(0x05F6F6F6)),
            ),
          ),
        Positioned.fromRect(
          rect: bleed,
          child: asset.endsWith('.svg')
              ? SvgPicture.asset('assets/home_frost/$asset', fit: BoxFit.fill)
              : Image.asset('assets/home_frost/$asset', fit: BoxFit.fill, filterQuality: FilterQuality.medium),
        ),
      ],
    ),
  );
}

/// Fund Transfer large on the left; Top up / Payments and Beneficiary / Add money
/// in two rows on the right (Figma 126×168, rows of 78).
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.onTap});

  final ValueChanged<String> onTap;

  // The art of the two small card widths (Figma).
  static final _narrowArt = [
    FrostPiece.darkBolt(left: -20.31, top: -28.64, boxW: 154.45, boxH: 170.98, w: 107.36, h: 139.58),
    FrostPiece.blueStreak(left: -43, top: -21),
  ];
  static final _wideArt = [
    FrostPiece.blueStreak(left: -48.01, top: -23.37),
    FrostPiece.darkBolt(left: 31, top: -100, boxW: 235.55, boxH: 250.9, w: 169.6, h: 199.53),
  ];

  @override
  Widget build(BuildContext context) {
    Widget small(String label, _GlassIcon icon, {required bool wide}) => Expanded(
      flex: wide ? 130 : 90,
      child: PNPressable(
        onTap: () => onTap(label),
        semanticLabel: label,
        child: FrostCard(
          radius: PNFrost.radiusMd,
          height: 78,
          art: wide ? _wideArt : _narrowArt,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                icon,
                Text(label, maxLines: 1, style: PNFrost.style(14, FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );

    return SizedBox(
      height: 168,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          SizedBox(
            width: 126,
            child: PNPressable(
              onTap: () => onTap('Fund Transfer'),
              semanticLabel: 'Fund Transfer',
              child: FrostCard(
                radius: PNFrost.radiusLg,
                height: 168,
                art: [
                  FrostPiece.darkBolt(left: -10, top: -20, boxW: 225.38, boxH: 232.09, w: 167.03, h: 180.11),
                  FrostPiece.redStreak,
                  FrostPiece.blueStreak(left: -50, top: 16, sigma: 11.65),
                ],
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _GlassIcon('ic_transfer.png'),
                      const SizedBox(height: 8),
                      Text(
                        'Fund\nTransfer',
                        textAlign: TextAlign.center,
                        style: PNFrost.style(14, FontWeight.w600, height: 1.2),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: 96,
                        child: Text(
                          'Any bank · NPSB, BEFTN, RTGS',
                          textAlign: TextAlign.center,
                          style: PNFrost.style(10, FontWeight.w500, color: PNFrost.textGrey),
                        ),
                      ),
                    ],
                  ),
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
                    small(
                      'Top up',
                      const _GlassIcon('ic_topup.png', bleed: Rect.fromLTWH(-10.95, -6.5, 66.14, 62.61)),
                      wide: false,
                    ),
                    const SizedBox(width: 12),
                    small(
                      'Payments',
                      const _GlassIcon('ic_payments.png', bleed: Rect.fromLTWH(-5.15, -6.44, 54.45, 55.57)),
                      wide: true,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    small(
                      'Beneficiary',
                      const _GlassIcon('ic_beneficiary.svg', bleed: Rect.fromLTWH(10, 12.1, 28, 23.855)),
                      wide: true,
                    ),
                    const SizedBox(width: 12),
                    small(
                      'Add money',
                      // Figma 416:1111 (a vector, so it stays sharp): the glass icon's stack sits at (10, 12.1)
                      // in the 48pt frame.
                      const _GlassIcon('ic_add_money.svg', bleed: Rect.fromLTWH(10, 12.1, 28, 23.855)),
                      wide: false,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// v2: Transfer, Top up and Payments as glass pills with tinted Iconsax
/// twotone icons, and a ⋮ button that opens the Hub (reference, Dec 2026).
class _QuickActionPills extends StatelessWidget {
  const _QuickActionPills({required this.onTap});

  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    Widget pill(String label, String name, String icon, Color tint, int flex) => Expanded(
      flex: flex,
      child: PNPressable(
        onTap: () => onTap(name),
        semanticLabel: label,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x1AFFFFFF), Color(0x0AFFFFFF)],
            ),
            border: Border.all(color: const Color(0x4DFFFFFF)),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.asset(
                  'assets/home_frost/iconsax/$icon-twotone.svg',
                  width: 22,
                  height: 22,
                  colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
                ),
                const SizedBox(width: 8),
                Text(label, maxLines: 1, style: PNFrost.style(15, FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );

    return Row(
      children: [
        pill('Transfer', 'Fund Transfer', 'arrow-swap', const Color(0xFFF5D27A), 105),
        const SizedBox(width: 8),
        pill('Top up', 'Top up', 'mobile', const Color(0xFF9BE07A), 95),
        const SizedBox(width: 8),
        pill('Payments', 'Payments', 'receipt-2', const Color(0xFF7FB2FF), 115),
        const SizedBox(width: 8),
        PNPressable(
          onTap: () => onTap('More'),
          semanticLabel: 'More services',
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: const Color(0x0FFFFFFF), borderRadius: BorderRadius.circular(14)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(height: 4),
                  const SizedBox.square(
                    dimension: 5,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: PNFrost.text, shape: BoxShape.circle),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── My Cards ────────────────────────────────────────────────────────────────

/// One bank card's look: its fill and the six tones of its bolts, light to
/// dark (Figma).
class _CardLook {
  const _CardLook({required this.kind, required this.fill, required this.tones, required this.sheenFirst});

  final String kind;
  final Gradient fill;
  final List<Color> tones;

  /// Debit draws its sheen over the bolts; the others under them.
  final bool sheenFirst;

  static const _boltLefts = [0.0, 29.25, 57.08, 96.99, 134.66, 144.73];
  static const _boltTops = [-35.0, -31.97, -30.67, -29.51, -28.25, -23.82];

  /// The bolts start [shift] pt from the card's left.
  List<FrostPiece> art(double shift) {
    final bolts = [
      for (var i = 0; i < 6; i++)
        FrostPiece.inBox(
          shape: FrostShape.bolt,
          left: shift + _boltLefts[i],
          top: _boltTops[i],
          boxW: 271.52,
          boxH: 289.22,
          w: 195.5,
          h: 230,
          angle: 23.73,
          color: tones[i],
          sigma: 22,
        ),
    ];
    return sheenFirst ? [FrostPiece.sheen, ...bolts] : [...bolts, FrostPiece.sheen];
  }
}

const _debit = _CardLook(
  kind: 'Debit',
  fill: LinearGradient(colors: [Color(0xFF832E43), Color(0xFF651529)]),
  tones: [
    Color(0xFFFFD8E2),
    Color(0xFFE49AAD),
    Color(0xFFC46E84),
    Color(0xFF880022),
    Color(0xFF561324),
    Color(0xFF27030C),
  ],
  sheenFirst: false,
);
const _credit = _CardLook(
  kind: 'Credit',
  fill: LinearGradient(colors: [Color(0xFFB68549), Color(0xFFB68549)]),
  tones: [
    Color(0xFFFFEED8),
    Color(0xFFE4C39A),
    Color(0xFFC49D6E),
    Color(0xFF886133),
    Color(0xFF563813),
    Color(0xFF271703),
  ],
  sheenFirst: true,
);
const _corporate = _CardLook(
  kind: 'Credit',
  fill: LinearGradient(colors: [Color(0xFF5B54C2), Color(0xFF4B47A6)]),
  tones: [
    Color(0xFFDAD8FF),
    Color(0xFF9E9AE4),
    Color(0xFF726EC4),
    Color(0xFF373388),
    Color(0xFF161356),
    Color(0xFF040327),
  ],
  sheenFirst: true,
);

class _BankCard extends StatelessWidget {
  const _BankCard({required this.look, required this.width, required this.boltShift});

  final _CardLook look;
  final double width;
  final double boltShift;

  @override
  Widget build(BuildContext context) {
    final br = BorderRadius.circular(24);
    return Container(
      width: width,
      height: 200,
      foregroundDecoration: BoxDecoration(
        borderRadius: br,
        border: Border.all(color: const Color(0x2EFFFFFF)),
      ),
      decoration: BoxDecoration(gradient: look.fill, borderRadius: br),
      child: ClipRRect(
        borderRadius: br,
        child: Stack(
          children: [
            Positioned.fill(child: FrostArt(pieces: look.art(boltShift))),
            Positioned(
              left: 15,
              right: 15,
              top: 7,
              child: Row(
                children: [
                  Expanded(child: Text(look.kind, style: PNFrost.style(11, FontWeight.w600))),
                  SvgPicture.asset('assets/home_frost/visa.svg', width: 24.04, height: 7.77),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// My Cards, in the style picked from its Edit button (saved on the device).
class _MyCards extends StatefulWidget {
  const _MyCards({required this.balance, required this.hidden, required this.onToggleHidden, required this.onTap});

  final double balance;
  final bool hidden;
  final VoidCallback onToggleHidden;
  final ValueChanged<String> onTap;

  @override
  State<_MyCards> createState() => _MyCardsState();
}

class _MyCardsState extends State<_MyCards> {
  static const _key = 'home.cardStyle';
  FrostCardStyle _style = FrostCardStyle.wallet;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      final saved = FrostCardStyle.values.asNameMap()[p.getString(_key)];
      if (saved != null && mounted) setState(() => _style = saved);
    });
  }

  Future<void> _edit() async {
    final picked = await showFrostCardStyleSheet(context, _style, _preview);
    if (picked == null || picked == _style || !mounted) return;
    setState(() => _style = picked);
    (await SharedPreferences.getInstance()).setString(_key, picked.name);
  }

  /// A still copy of [s] for the Edit sheet's thumbnails.
  Widget _preview(FrostCardStyle s) {
    void none() {}
    return switch (s) {
      FrostCardStyle.wallet => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Center(
          child: _CardWallet(
            balance: widget.balance,
            hidden: widget.hidden,
            onToggleHidden: none,
            onOpen: none,
            onInsights: none,
            onEdit: none,
          ),
        ),
      ),
      FrostCardStyle.tilted => FrostTiltedCards(
        balance: widget.balance,
        hidden: widget.hidden,
        onToggleHidden: none,
        onOpen: (_) {},
        onInsights: (_) {},
        onEdit: none,
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    // "Card details:1" opens on Home's second card.
    void open([int card = 0]) => widget.onTap('Card details:$card');
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 280),
      child: switch (_style) {
        FrostCardStyle.wallet => Padding(
          key: const ValueKey(FrostCardStyle.wallet),
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
          child: _CardWallet(
            balance: widget.balance,
            hidden: widget.hidden,
            onToggleHidden: widget.onToggleHidden,
            onOpen: open,
            onInsights: () => widget.onTap('Card insights:0'),
            onEdit: _edit,
          ),
        ),
        FrostCardStyle.tilted => FrostTiltedCards(
          key: const ValueKey(FrostCardStyle.tilted),
          balance: widget.balance,
          hidden: widget.hidden,
          onToggleHidden: widget.onToggleHidden,
          onOpen: open,
          // "Card insights:1" opens on Home's second card.
          onInsights: (i) => widget.onTap('Card insights:$i'),
          onEdit: _edit,
        ),
      },
    );
  }
}

/// The wallet: three cards fanned behind a notched, frosted pocket that holds
/// the front account's balance.
class _CardWallet extends StatelessWidget {
  const _CardWallet({
    required this.balance,
    required this.hidden,
    required this.onToggleHidden,
    required this.onOpen,
    required this.onInsights,
    required this.onEdit,
  });

  final double balance;
  final bool hidden;
  final VoidCallback onToggleHidden;
  final VoidCallback onOpen;
  final VoidCallback onInsights;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        // Figma lays the wallet out on 370pt; centre it on other widths.
        final x = (box.maxWidth - 370) / 2;
        return SizedBox(
          height: 274,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 34,
                height: 240,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x1AFFFFFF), Color(0x0AFFFFFF)],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: x + 48,
                top: 0,
                child: const _BankCard(look: _debit, width: 274, boltShift: 35),
              ),
              Positioned(
                left: x + 36,
                top: 28,
                child: const _BankCard(look: _credit, width: 298, boltShift: 39),
              ),
              Positioned(
                left: x + 24,
                top: 56,
                child: const _BankCard(look: _corporate, width: 322, boltShift: 79),
              ),
              Positioned(left: x + 10, top: 84, width: 350, height: 180, child: const _Pocket()),
              Positioned(left: x + 24, top: 100, child: const FrostStitch(vertical: true, length: 146)),
              Positioned(left: x + 346, top: 100, child: const FrostStitch(vertical: true, length: 146)),
              Positioned(
                left: x + 10,
                width: 350,
                top: 108, // Figma 116, raised for the 48pt actions
                child: Column(
                  children: [
                    Text(
                      'Available Balance',
                      style: PNFrost.style(10, FontWeight.w500, color: const Color(0x66FFFFFF)),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hidden ? '৳ ••••••' : pnTaka(balance),
                      style: PNFrost.style(28, FontWeight.w600, tracking: -.28),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hidden ? '2002 **** **** ****' : '2002 **** **** 5678',
                      style: PNFrost.style(12, FontWeight.w600, color: const Color(0xA3FFFFFF)),
                    ),
                    const SizedBox(height: 12), // Figma 22
                    FrostCardActions(
                      hidden: hidden,
                      onToggleHidden: onToggleHidden,
                      onOpen: onOpen,
                      onInsights: onInsights,
                      onEdit: onEdit,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The notched pocket (Figma "Pocket"), 350×180: #010616 at 60% over a real
/// backdrop blur (sigma 20) of the cards behind it, a faint inner rim and a
/// soft shadow.
class _Pocket extends StatelessWidget {
  const _Pocket();

  static Path shape(Size s) {
    final sx = s.width / 350, sy = s.height / 180;
    return Path()
      ..moveTo(0, 23.4 * sy)
      ..cubicTo(0, 10.44 * sy, 11.6 * sx, 0, 26 * sx, 0)
      ..lineTo(118 * sx, 0)
      ..cubicTo(136 * sx, 0, 140 * sx, 16.2 * sy, 158 * sx, 16.2 * sy)
      ..lineTo(192 * sx, 16.2 * sy)
      ..cubicTo(210 * sx, 16.2 * sy, 214 * sx, 0, 232 * sx, 0)
      ..lineTo(324 * sx, 0)
      ..cubicTo(338.4 * sx, 0, 350 * sx, 10.44 * sy, 350 * sx, 23.4 * sy)
      ..lineTo(350 * sx, 156.6 * sy)
      ..cubicTo(350 * sx, 169.56 * sy, 338.4 * sx, 180 * sy, 324 * sx, 180 * sy)
      ..lineTo(26 * sx, 180 * sy)
      ..cubicTo(11.6 * sx, 180 * sy, 0, 169.56 * sy, 0, 156.6 * sy)
      ..close();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _PocketShadow(),
    child: ClipPath(
      clipper: const _PocketClip(),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: const CustomPaint(painter: _PocketFace(), size: Size.infinite),
      ),
    ),
  );
}

class _PocketClip extends CustomClipper<Path> {
  const _PocketClip();

  @override
  Path getClip(Size size) => _Pocket.shape(size);

  @override
  bool shouldReclip(_PocketClip old) => false;
}

class _PocketShadow extends CustomPainter {
  const _PocketShadow();

  @override
  void paint(Canvas canvas, Size size) {
    // dy 12, blur 14, spread −6: the shape shrunk 6pt on each side.
    final shrink = Matrix4.identity()
      ..translateByDouble(6, 6 + 12, 0, 1)
      ..scaleByDouble((size.width - 12) / size.width, (size.height - 12) / size.height, 1, 1);
    canvas.drawPath(
      _Pocket.shape(size).transform(shrink.storage),
      Paint()
        ..color = const Color(0x4D050D0A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
  }

  @override
  bool shouldRepaint(_PocketShadow old) => false;
}

class _PocketFace extends CustomPainter {
  const _PocketFace();

  @override
  void paint(Canvas canvas, Size size) {
    final path = _Pocket.shape(size);
    canvas.drawPath(path, Paint()..color = const Color(0x99010616));
    // An inner rim: a 2pt stroke, half of it outside the clip.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x1FFFFFFF), Color(0x07FFFFFF)],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_PocketFace old) => false;
}

/// My Cards before the account is open: a dashed card where the debit card
/// will be.
class _NoCardYet extends StatelessWidget {
  const _NoCardYet();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
    child: Center(
      child: CustomPaint(
        painter: const _DashedCard(),
        child: SizedBox(
          width: 322,
          height: 200,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: const BoxDecoration(color: Color(0x14FFFFFF), shape: BoxShape.circle),
                child: const Center(
                  child: HugeIcon(icon: HugeIcons.strokeRoundedCreditCard, size: 24, color: PNFrost.textSoft),
                ),
              ),
              const SizedBox(height: 14),
              Text('No card yet', style: PNFrost.style(16, FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                'Your debit card arrives once your account is open.',
                textAlign: TextAlign.center,
                style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textGrey),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DashedCard extends CustomPainter {
  const _DashedCard();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(24)));
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(24)),
      Paint()..color = const Color(0x0AFFFFFF),
    );
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x40FFFFFF);
    const dash = 6.0, gap = 5.0;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += dash + gap) {
        canvas.drawPath(m.extractPath(d, d + dash < m.length ? d + dash : m.length), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedCard old) => false;
}

// ── Grow Your Money ─────────────────────────────────────────────────────────

/// Figma "Grow your money – compact" (369:1189): the featured FDR card over
/// DPS and Loan, each a frosted card with its 3D graphic, a coloured glow
/// and a round arrow in the corner. The whole card is the tap target.
class _GrowMoney extends StatelessWidget {
  const _GrowMoney({required this.onTap});

  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    TextStyle tag(Color c) => PNFrost.style(10, FontWeight.w700, color: c, tracking: .8);
    final note12 = PNFrost.style(12, FontWeight.w400, color: PNFrost.textGrey);
    final note11 = PNFrost.style(11, FontWeight.w400, color: PNFrost.textGrey);
    final amount = PNFrost.style(18, FontWeight.w700, height: 22 / 18);

    Widget small({
      required String label,
      required String semantics,
      required Color tagColor,
      required Color glow,
      required String image,
      required Rect imageAt,
      required Widget body,
    }) => Expanded(
      child: PNPressable(
        onTap: () => onTap(label),
        semanticLabel: semantics,
        child: FrostCard(
          radius: PNFrost.radiusGrow,
          height: 124,
          art: [FrostPiece.glow(rect: const Rect.fromLTWH(80, 20, 130, 150), color: glow)],
          child: Stack(
            children: [
              Positioned(
                right: imageAt.left,
                top: imageAt.top,
                width: imageAt.width,
                height: imageAt.height,
                child: Image.asset('assets/home_frost/$image', fit: BoxFit.contain),
              ),
              Positioned(left: 16, top: 16, child: Text(label, style: tag(tagColor))),
              Positioned(left: 16, top: 40, width: 94, child: body),
              const Positioned(right: 12, top: 76, child: _GrowArrow()),
            ],
          ),
        ),
      ),
    );

    return Column(
      children: [
        PNPressable(
          onTap: () => onTap('Fixed Deposit'),
          semanticLabel: 'Fixed deposit, 10.50% a year, lock in for 3 to 36 months',
          child: FrostCard(
            radius: PNFrost.radiusGrow,
            height: 112,
            art: [FrostPiece.glow(rect: const Rect.fromLTWH(190, 10, 260, 150), color: const Color(0x383E7DFF))],
            child: Stack(
              children: [
                Positioned(
                  right: 15,
                  top: -3,
                  width: 118,
                  height: 118,
                  child: Image.asset('assets/home_frost/grow_fdr.png', fit: BoxFit.contain),
                ),
                Positioned(left: 16, top: 16, child: Text('FIXED DEPOSIT', style: tag(const Color(0xFF8CB2FF)))),
                Positioned(
                  left: 16,
                  top: 40,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text('10.50%', style: PNFrost.style(26, FontWeight.w700, height: 30 / 26)),
                          const SizedBox(width: 4),
                          Text('p.a.', style: note12),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text('Lock in for 3–36 months', style: note12),
                    ],
                  ),
                ),
                const Positioned(right: 12, top: 64, child: _GrowArrow()),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            small(
              label: 'DPS',
              semantics: 'DPS, from ৳500, monthly savings plan',
              tagColor: const Color(0xFF73E5CC),
              glow: const Color(0x381FC7A8),
              image: 'grow_dps.png',
              imageAt: const Rect.fromLTWH(-12, 23, 101, 101),
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('From ৳ 500', style: amount),
                  const SizedBox(height: 2),
                  SizedBox(width: 86, child: Text('Monthly savings plan', style: note11)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            small(
              label: 'LOAN',
              semantics: 'Loan, ৳5,00,000 pre-approved for you',
              tagColor: const Color(0xFFFFBF80),
              glow: const Color(0x38FF9438),
              image: 'grow_loan.png',
              imageAt: const Rect.fromLTWH(-4, 33, 99, 99),
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('৳ 5,00,000', style: amount),
                  const SizedBox(height: 2),
                  Text('Pre-approved\nfor you', style: note11),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Figma "View Full List": a 36pt dark round button with the up-right arrow
/// (HugeIcons arrow-up-right-01), in the corner of each Grow Your Money card.
class _GrowArrow extends StatelessWidget {
  const _GrowArrow();

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x801A1A1A), Color(0x6E1B1B1B)],
      ),
    ),
    child: const Center(
      child: HugeIcon(icon: HugeIcons.strokeRoundedArrowUpRight01, size: 20, color: Colors.white),
    ),
  );
}

// ── Offers & Vouchers ───────────────────────────────────────────────────────

class _Offers extends StatelessWidget {
  const _Offers({required this.onTap});

  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 160,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        _Offer(
          image: 'offer_bite.jpg',
          // Figma: full width, 130% tall, 19% above the top.
          imageTop: -.1899,
          imageHeight: 1.3023,
          title: 'Meet Your New Favorite Bite!',
          body: "Every bite brings craving you can't resist",
          textWidth: 168,
          dark: false,
          points: 50,
          glow: const Color(0x66FFFFFF),
          onTap: () => onTap('Offer: Favorite Bite'),
        ),
        const SizedBox(width: 16),
        _Offer(
          image: 'offer_electricity.jpg',
          title: 'On Electricity Bill Save 20%',
          body: 'Pay your electricity bill right from your mobile app',
          textWidth: 156,
          dark: true,
          points: 12,
          glow: const Color(0xFF421F1F),
          onTap: () => onTap('Offer: Electricity Bill'),
        ),
      ],
    ),
  );
}

class _Offer extends StatelessWidget {
  const _Offer({
    required this.image,
    required this.title,
    required this.body,
    required this.textWidth,
    required this.dark,
    required this.points,
    required this.glow,
    required this.onTap,
    this.imageTop,
    this.imageHeight,
  });

  final String image;
  final String title;
  final String body;
  final double textWidth;

  /// Dark text and a dark button (on a light banner).
  final bool dark;
  final int points;

  /// The inner glow around the edge (Figma inset shadow, 20pt).
  final Color glow;
  final VoidCallback onTap;

  /// When set, the image is placed by fractions of the banner's height.
  final double? imageTop;
  final double? imageHeight;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF0C111D);
    final br = BorderRadius.circular(16);
    final textColor = dark ? ink : PNFrost.text;
    return PNPressable(
      onTap: onTap,
      semanticLabel: '$title. $body. $points points',
      child: SizedBox(
        width: 339,
        height: 160,
        child: ClipRRect(
          borderRadius: br,
          child: Stack(
            children: [
              if (imageTop != null)
                Positioned(
                  left: 0,
                  right: 0,
                  top: imageTop! * 160,
                  height: imageHeight! * 160,
                  child: Image.asset('assets/home_frost/$image', fit: BoxFit.fill),
                )
              else
                Positioned.fill(child: Image.asset('assets/home_frost/$image', fit: BoxFit.cover)),
              Positioned.fill(
                child: IgnorePointer(child: CustomPaint(painter: _InnerGlow(glow, 16))),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    SizedBox(
                      width: textWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: PNFrost.style(16, FontWeight.w700, color: textColor, height: 1.2)),
                          const SizedBox(height: 6),
                          Text(body, style: PNFrost.style(12, FontWeight.w400, color: textColor, height: 1.28)),
                        ],
                      ),
                    ),
                    Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: dark ? ink : PNFrost.text,
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          HugeIcon(
                            icon: HugeIcons.strokeRoundedChampion,
                            size: 14,
                            color: dark ? PNFrost.text : const Color(0xFF034EA2),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '$points Pts',
                            style: PNFrost.style(
                              12,
                              FontWeight.w700,
                              color: dark ? PNFrost.text : const Color(0xFF034EA2),
                              height: 1.24,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An inset glow of [color] around the edge of a rounded box.
class _InnerGlow extends CustomPainter {
  const _InnerGlow(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius));
    canvas.save();
    canvas.clipRRect(rrect);
    // A thick ring outside the box, blurred inwards (inset shadow, blur 20).
    canvas.drawDRRect(
      rrect.inflate(40),
      rrect,
      Paint()
        ..color = color
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_InnerGlow old) => old.color != color;
}

// ── Income vs Expense ───────────────────────────────────────────────────────

class _IncomeExpense extends StatelessWidget {
  const _IncomeExpense({required this.income, required this.expense, required this.onOpen});

  final double income;
  final double expense;
  final VoidCallback onOpen;

  static const _incomeColor = Color(0xFF22C55E);
  static const _expenseColor = Color(0xFFF2475A);

  /// This month's top 3 expenses (demo data until the PFM API).
  static const _top = [
    ('Groceries', 18000.0, HugeIcons.strokeRoundedShoppingBasket01, Color(0xFFF59E0B)),
    ('Dining', 12500.0, HugeIcons.strokeRoundedRestaurant01, Color(0xFF8B5CF6)),
    ('Shopping', 9500.0, HugeIcons.strokeRoundedShoppingCart01, Color(0xFF3B82F6)),
  ];

  @override
  Widget build(BuildContext context) {
    final share = income <= 0 ? 0 : (expense / income * 100).round();
    final spent = income <= 0 ? 0.0 : (expense / income).clamp(0.0, 1.0);
    final empty = income <= 0 && expense <= 0;
    return FrostCard(
      radius: PNFrost.radiusSm,
      padding: const EdgeInsets.all(16),
      art: [FrostPiece.darkBolt(left: 33, top: -53, boxW: 440.51, boxH: 453.63, w: 326.46, h: 352.03, sigma: 42)],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Income vs Expense', style: PNFrost.style(18, FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('This month', style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textGrey)),
                  ],
                ),
              ),
              _RoundButton(
                icon: HugeIcons.strokeRoundedArrowUpRight01,
                label: 'Open Income vs Expense',
                onTap: onOpen,
                size: 36,
                strong: true,
              ),
            ],
          ),
          const SizedBox(height: 18),
          // The two figures, as the reference's "$650 / $1,200".
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: pnTaka(expense), style: PNFrost.style(30, FontWeight.w700, height: 1.1)),
                TextSpan(
                  text: '  /  ${pnTaka(income)}',
                  style: PNFrost.style(15, FontWeight.w500, color: PNFrost.textGrey),
                ),
              ],
            ),
            semanticsLabel: 'Expense ${pnTaka(expense)} of income ${pnTaka(income)}',
          ),
          const SizedBox(height: 4),
          Text(
            empty ? 'No income or spending yet this month' : "Your Expense is $share% of your current month's Income",
            style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textGrey),
          ),
          const SizedBox(height: 14),
          _SplitBar(spent: spent.toDouble(), spentColor: _expenseColor, leftColor: empty ? Colors.transparent : _incomeColor),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _IeChip(dot: _incomeColor, title: 'Income', value: income)),
              const SizedBox(width: 8),
              Expanded(child: _IeChip(dot: _expenseColor, title: 'Expense', value: expense)),
            ],
          ),
          const SizedBox(height: 18),
          Text('Top expenses', style: PNFrost.style(13, FontWeight.w600, color: PNFrost.textGrey)),
          const SizedBox(height: 10),
          if (empty)
            Text(
              'Your top expenses show up here once you start spending.',
              style: PNFrost.style(13, FontWeight.w500, color: PNFrost.textMuted),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (name, value, icon, color) in _top)
                  _IeChip(icon: icon, iconColor: color, title: name, value: value),
              ],
            ),
        ],
      ),
    );
  }
}

/// The track with the spent part (red) and what is left (green): flat
/// segments as in the reference.
class _SplitBar extends StatelessWidget {
  const _SplitBar({required this.spent, required this.spentColor, required this.leftColor});

  final double spent;
  final Color spentColor, leftColor;

  @override
  Widget build(BuildContext context) => Container(
    height: 22,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: const Color(0xFF0C101F), borderRadius: BorderRadius.circular(11)),
    child: Row(
      children: [
        for (final (f, c) in [(spent, spentColor), (1 - spent, leftColor)])
          if (f > 0.01)
            Expanded(
              flex: (f * 1000).round(),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(8)),
              ),
            ),
      ],
    ),
  );
}

/// "৳18k", "৳12.5k", "৳100k": the short amount on the chips.
String _shortTaka(double v) {
  if (v.abs() < 1000) return '৳${v.round()}';
  final k = (v / 1000 * 10).round() / 10;
  return '৳${k == k.roundToDouble() ? k.round() : k}k';
}

/// The reference's chip, flat: a round icon (or a dot), the name and the short
/// amount, in a fully rounded pill.
class _IeChip extends StatelessWidget {
  const _IeChip({required this.title, required this.value, this.icon, this.iconColor, this.dot});

  final String title;
  final double value;
  final List<List<dynamic>>? icon;
  final Color? iconColor;
  final Color? dot;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$title ${pnTaka(value)}',
    excludeSemantics: true,
    child: Container(
      height: 44,
      padding: EdgeInsets.fromLTRB(icon != null ? 6 : 14, 0, 14, 0),
      decoration: BoxDecoration(color: const Color(0xFF1C2131), borderRadius: BorderRadius.circular(22)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null)
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: iconColor, shape: BoxShape.circle),
              child: Center(child: HugeIcon(icon: icon!, size: 16, color: Colors.white)),
            )
          else
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
          SizedBox(width: icon != null ? 8 : 8),
          Text(title, style: PNFrost.style(13.5, FontWeight.w500, color: PNFrost.textGrey)),
          if (dot != null) const Spacer() else const SizedBox(width: 10),
          Text(_shortTaka(value), style: PNFrost.style(14, FontWeight.w700)),
        ],
      ),
    ),
  );
}
