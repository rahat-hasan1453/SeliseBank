import 'package:flutter/material.dart';

import '../design_system/design_system.dart';
import '../brand/brand_config.dart';

/// Living style guide for the Prime NOW design system.
class GalleryApp extends StatefulWidget {
  const GalleryApp({super.key});

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  ThemeMode _mode = ThemeMode.light;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '${Brand.app} · Design System',
      debugShowCheckedModeBanner: false,
      theme: PNTheme.light(),
      darkTheme: PNTheme.dark(),
      themeMode: _mode,
      home: _GalleryHome(
        dark: _mode == ThemeMode.dark,
        onToggle: () => setState(() => _mode = _mode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark),
      ),
    );
  }
}

class _GalleryHome extends StatefulWidget {
  const _GalleryHome({required this.dark, required this.onToggle});

  final bool dark;
  final VoidCallback onToggle;

  @override
  State<_GalleryHome> createState() => _GalleryHomeState();
}

class _GalleryHomeState extends State<_GalleryHome> {
  int _tab = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [const _ComponentsPage(), const _FoundationsPage()];
    return Scaffold(
      body: Stack(
        children: [
          pages[_tab],
          Positioned(
            left: 0,
            right: 0,
            bottom: 24,
            child: SafeArea(
              top: false,
              child: Center(
                child: PNGlass(
                  radius: BorderRadius.circular(PNRadius.full),
                  color: context.pn.colors.menuFill,
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _TabPill('Components', _tab == 0, () => setState(() => _tab = 0)),
                      _TabPill('Foundations', _tab == 1, () => setState(() => _tab = 1)),
                      const SizedBox(width: 4),
                      PNIconButton(
                        icon: widget.dark ? PNGlyph.eye : PNGlyph.eyeOff,
                        onPressed: widget.onToggle,
                        semanticLabel: 'Toggle theme',
                        size: 40,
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

class _TabPill extends StatelessWidget {
  const _TabPill(this.label, this.on, this.onTap);

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: PNMotion.fast,
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: on ? c.primaryGradient : null,
          borderRadius: BorderRadius.circular(PNRadius.full),
        ),
        child: Text(label, style: PNTypography.buttonSm.copyWith(color: on ? Colors.white : c.textPrimary)),
      ),
    );
  }
}

// ───────────────────────── Components (on the real Home background) ─────────────────────────

class _ComponentsPage extends StatelessWidget {
  const _ComponentsPage();

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: c.canvas)),
        SingleChildScrollView(
          child: Stack(
            children: [
              const PNHeroBackground(),
              Column(
                children: [
                  _Header(),
                  PNBodySheet(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(PNSpace.gutter, 30, PNSpace.gutter, 160),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _transferWidget(context),
                          const SizedBox(height: PNSpace.gridRowGap),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _paymentsFolder(context)),
                              const SizedBox(width: PNSpace.gridGap),
                              Expanded(child: _upcomingWidget(context)),
                            ],
                          ),
                          const SizedBox(height: PNSpace.gridRowGap),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            runSpacing: PNSpace.x3,
                            children: [
                              for (final a in [PNApp.addmoney, PNApp.expenditure, PNApp.transactions, PNApp.statement])
                                SizedBox(
                                  width: (MediaQuery.sizeOf(context).width - 24) / 4,
                                  child: Center(
                                    child: PNAppIcon(a, onTap: () => showPNToast(context, '${a.label} tapped')),
                                  ),
                                ),
                            ],
                          ),
                          _section(context, 'Dock'),
                          Center(
                            child: PNDock(
                              onScan: () => showPNToast(context, 'Scan QR'),
                              onAssistant: () => showPNToast(context, '${Brand.app} AI'),
                            ),
                          ),
                          _section(context, 'Buttons'),
                          PNButton(label: 'Send Money', onPressed: () {}, expand: true),
                          const SizedBox(height: PNSpace.x2_5),
                          Row(
                            children: [
                              Expanded(
                                child: PNButton.secondary(label: 'Quick Transfer', onPressed: () {}, expand: true),
                              ),
                              const SizedBox(width: PNSpace.x2_5),
                              Expanded(
                                child: PNButton.danger(label: 'Log out', onPressed: () {}, expand: true),
                              ),
                            ],
                          ),
                          const SizedBox(height: PNSpace.x2_5),
                          Row(
                            children: [
                              PNButton(label: 'Share QR', icon: PNGlyph.share, onPressed: () {}),
                              const SizedBox(width: PNSpace.x2_5),
                              const PNButton(label: 'Disabled', onPressed: null),
                              const SizedBox(width: PNSpace.x2_5),
                              PNButton.ghost(label: 'Upgrade', onPressed: () {}),
                            ],
                          ),
                          _section(context, 'Chips'),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              const PNChip('Transfer'),
                              const PNChip('Simplified', kind: PNChipKind.badge),
                              const PNChip('Regular', kind: PNChipKind.badge, color: PNPalette.successA),
                              PNChip('Rafi', kind: PNChipKind.pill, leading: _mini('R')),
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF40226B),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const PNChip('Active', kind: PNChipKind.status),
                              ),
                            ],
                          ),
                          _section(context, 'Inputs'),
                          const PNTextField(label: 'Account number', hint: 'Enter 13-digit A/C number'),
                          const SizedBox(height: PNSpace.x3),
                          const PNTextField(
                            label: 'Amount',
                            hint: '0.00',
                            prefix: Text('৳'),
                            errorText: 'Exceeds your daily limit of ৳ 50,000',
                          ),
                          const SizedBox(height: PNSpace.x3),
                          _SegmentedDemo(),
                          _section(context, 'Lists'),
                          PNListGroup(
                            children: [
                              PNListRow(
                                label: 'Account holder',
                                value: 'Mariah',
                                trailing: PNIconButton(
                                  icon: PNGlyph.copy,
                                  onPressed: () {},
                                  semanticLabel: 'Copy',
                                  size: 40,
                                ),
                              ),
                              const PNListRow(label: 'Account number', value: '2901 2208 04387'),
                              PNListRow(
                                label: 'Account type',
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const PNChip('Simplified', kind: PNChipKind.badge),
                                    PNButton.ghost(label: 'Upgrade', onPressed: () {}),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: PNSpace.x3),
                          PNListGroup(
                            title: 'Recent recipients',
                            children: [
                              PNListRow(
                                leading: const PNAvatar(initials: 'CB', size: 40),
                                title: 'City Bank . . . 0512',
                                subtitle: 'Payment via A/C ▪▪ 0528 · 24 May, 03:30',
                                trailing: const Padding(
                                  padding: EdgeInsets.only(right: 8),
                                  child: PNIcon(PNGlyph.chevronRight, size: 18),
                                ),
                                onTap: () {},
                              ),
                            ],
                          ),
                          _section(context, 'Overlays'),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              PNButton.secondary(
                                label: 'Sheet',
                                size: PNButtonSize.sm,
                                onPressed: () => _sheet(context),
                              ),
                              PNButton.secondary(
                                label: 'Alert',
                                size: PNButtonSize.sm,
                                onPressed: () => showPNAlert(
                                  context,
                                  title: 'Log out of ${Brand.app}?',
                                  message: "You'll need your PIN to sign back in.",
                                  confirmLabel: 'Log out',
                                  destructive: true,
                                ),
                              ),
                              PNButton.secondary(
                                label: 'Toast',
                                size: PNButtonSize.sm,
                                onPressed: () => showPNToast(context, 'Account number copied'),
                              ),
                            ],
                          ),
                          const SizedBox(height: PNSpace.x3),
                          Center(
                            child: PNMenu(
                              children: [
                                PNMenuRow(label: 'Edit Home Screen', icon: PNGlyph.edit, onTap: () {}),
                                PNMenuRow(
                                  label: 'Remove from Home',
                                  icon: PNGlyph.trash,
                                  destructive: true,
                                  onTap: () {},
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Positioned(left: 0, right: 0, bottom: 0, child: PNBottomFade()),
      ],
    );
  }

  Widget _mini(String t) => Container(
    width: 22,
    height: 22,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(colors: [PNPalette.lilac, PNPalette.primeMainA]),
    ),
    child: Text(t, style: PNTypography.caption3Semi.copyWith(color: Colors.white)),
  );

  Widget _section(BuildContext context, String t) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 28, 0, 12),
    child: Text(
      t.toUpperCase(),
      style: PNTypography.caption1Semi.copyWith(color: context.pn.colors.textSecondary, letterSpacing: 1.2),
    ),
  );

  Widget _transferWidget(BuildContext context) => PNCard(
    onTap: () {},
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const PNAppTile(PNApp.transfer, size: 48),
            const SizedBox(width: PNSpace.x3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const PNAccentTitle('Transfer', ' Money', large: true),
                  Text(
                    'Send to any bank, card or wallet instantly',
                    maxLines: 2,
                    style: PNTypography.caption1.copyWith(color: context.pn.colors.textSecondary, height: 1.4),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: PNSpace.x4),
        Row(
          children: [
            Expanded(
              child: PNButton(label: 'Send Money', onPressed: () {}, expand: true),
            ),
            const SizedBox(width: PNSpace.x2_5),
            Expanded(
              child: PNButton.secondary(label: 'Quick Transfer', onPressed: () {}, expand: true),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _paymentsFolder(BuildContext context) => PNCard(
    height: 184,
    padding: const EdgeInsets.fromLTRB(6, 8, 6, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 2),
          child: Row(
            children: [
              Text('Payments', style: PNTypography.caption2Medium.copyWith(color: context.pn.colors.textSecondary)),
              const SizedBox(width: 4),
              PNIcon(PNGlyph.chevronRight, size: 12, color: context.pn.colors.textSecondary, stroke: 2.6),
            ],
          ),
        ),
        Expanded(
          child: GridView.count(
            crossAxisCount: 2,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            childAspectRatio: 1.05,
            children: [
              for (final a in [PNApp.pay, PNApp.topup, PNApp.nowadvance])
                Center(
                  child: PNAppIcon(a, size: PNSize.appIconFolder, onTap: () {}),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _upcomingWidget(BuildContext context) => PNCard(
    height: 184,
    padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
    onTap: () {},
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PNAccentTitle('Upcoming', ' Payment', compact: true),
        const SizedBox(height: PNSpace.x3),
        const PNKeyValue(label: 'To Pay this month', value: '৳ 10,690.00', tone: PNTone.income),
        const Spacer(),
        const PNBreakdownBar(parts: [31, 46, 6, 17]),
        const SizedBox(height: 4),
        Text('Payment Breakdown', style: PNTypography.caption3.copyWith(color: context.pn.colors.textSecondary)),
      ],
    ),
  );

  void _sheet(BuildContext context) => showPNSheet(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const PNSheetHeader(title: 'My Account'),
        Text('Available balance', style: PNTypography.label.copyWith(color: ctx.pn.colors.textSecondary)),
        const SizedBox(height: 6),
        const PNAmount(3791),
        const SizedBox(height: 20),
        const PNListGroup(
          children: [
            PNListRow(label: 'Account holder', value: 'Mariah'),
            PNListRow(label: 'Account number', value: '2901 2208 04387'),
          ],
        ),
        const SizedBox(height: 16),
        PNButton(label: 'Share QR', icon: PNGlyph.share, expand: true, size: PNButtonSize.lg, onPressed: () {}),
      ],
    ),
  );
}

class _Header extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // Coordinates from the LG2 prototype (390 frame, status bar included).
    return SizedBox(
      height: PNSize.heroHeight,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 16,
            top: 54,
            child: PNIconButton(
              icon: PNGlyph.logout,
              glass: true,
              size: PNSize.headerButton,
              semanticLabel: 'Log out',
              onPressed: () {},
            ),
          ),
          const Positioned(
            left: 0,
            right: 0,
            top: 32,
            child: Center(child: PNAvatar(initials: 'AB')),
          ),
          Positioned(right: 15, top: 55, child: PNTakaButton(onPressed: () {})),
          const Positioned(left: 24, right: 24, top: 150, child: PNGreeting('Hi! Mariah!')),
          // Debit card peeking under the body edge; the body's frosted strip blurs its bottom.
          const Positioned(
            left: 0,
            right: 0,
            top: 208,
            height: 71,
            child: ClipRect(
              child: OverflowBox(
                alignment: Alignment.topCenter,
                maxHeight: 220,
                child: Padding(padding: EdgeInsets.only(top: 12), child: PNDebitCard()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentedDemo extends StatefulWidget {
  @override
  State<_SegmentedDemo> createState() => _SegmentedDemoState();
}

class _SegmentedDemoState extends State<_SegmentedDemo> {
  String _v = 'm';

  @override
  Widget build(BuildContext context) => PNSegmented<String>(
    value: _v,
    onChanged: (v) => setState(() => _v = v),
    items: const [
      (value: 's', label: 'Small', icon: PNGlyph.sizeSmall),
      (value: 'm', label: 'Medium', icon: PNGlyph.sizeMedium),
      (value: 'l', label: 'Large', icon: PNGlyph.sizeLarge),
    ],
  );
}

// ───────────────────────── Foundations ─────────────────────────

class _FoundationsPage extends StatelessWidget {
  const _FoundationsPage();

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    TextStyle h(String _) => PNTypography.title.copyWith(color: c.textPrimary);
    return ColoredBox(
      color: c.isDark ? const Color(0xFF120E18) : PNPalette.surfaceGrey,
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 16, 16, 140),
        children: [
          Text('${Brand.app}', style: PNTypography.greeting.copyWith(color: c.textPrimary)),
          Text(
            'Design System · Liquid Glass 2 · ${c.isDark ? 'Dark' : 'Light'}',
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 24),
          Text('Brand', style: h('')),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: const [
              _Swatch('Violet', PNPalette.violet),
              _Swatch('Violet deep', PNPalette.violetDeep),
              _Swatch('Violet soft', PNPalette.violetSoft),
              _Swatch('Prime A', PNPalette.primeMainA),
              _Swatch('Prime B', PNPalette.primeMainB),
              _Swatch('Lilac', PNPalette.lilac),
              _Swatch('Neon', PNPalette.neon),
              _Swatch('Pink', PNPalette.accentPink),
              _Swatch('Success A', PNPalette.successA),
              _Swatch('Success B', PNPalette.successB),
              _Swatch('Danger', PNPalette.dangerLight),
              _Swatch('Text', PNPalette.textPrimary),
            ],
          ),
          const SizedBox(height: 20),
          Text('Semantic (${c.isDark ? 'dark' : 'light'})', style: h('')),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _Swatch('textPrimary', c.textPrimary),
              _Swatch('textSecondary', c.textSecondary),
              _Swatch('accentWord', c.accentWord),
              _Swatch('link', c.link),
              _Swatch('danger', c.danger),
              _Swatch('success', c.success),
              _Swatch('kvExpense', c.kvExpense),
              _Swatch('kvIncome', c.kvIncome),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _GradSwatch('Primary CTA', c.primaryGradient)),
              const SizedBox(width: 10),
              Expanded(child: _GradSwatch('Hero', c.heroGradient)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final a in PNAccent.values) ...[
                Expanded(
                  child: Container(
                    height: 36,
                    decoration: BoxDecoration(gradient: a.gradient, borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                if (a != PNAccent.values.last) const SizedBox(width: 6),
              ],
            ],
          ),
          const SizedBox(height: 24),
          Text('Type · Poppins', style: h('')),
          const SizedBox(height: 10),
          for (final (name, style) in [
            ('amountXL 38/600', PNTypography.amountXL),
            ('greeting 28/700', PNTypography.greeting),
            ('titleL 18/600', PNTypography.titleL),
            ('title 16/600', PNTypography.title),
            ('bodySemi 14/600', PNTypography.bodySemi),
            ('body 14/400', PNTypography.body),
            ('label 12/500', PNTypography.label),
            ('caption1Semi 12/600', PNTypography.caption1Semi),
            ('caption2 11/400', PNTypography.caption2),
            ('appLabel 11/600', PNTypography.appLabel),
            ('caption3 10/400', PNTypography.caption3),
            ('chip 11/600 italic', PNTypography.chip),
            ('button 14/600', PNTypography.button),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  SizedBox(
                    width: 130,
                    child: Text(name, style: PNTypography.caption3.copyWith(color: c.textSecondary)),
                  ),
                  Expanded(
                    child: Text(
                      '৳ 86,000 টাকা Prime',
                      style: style.copyWith(color: c.textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Text('Radius', style: h('')),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final (n, r) in [
                ('xs 4', PNRadius.xs),
                ('sm 12', PNRadius.sm),
                ('md 16', PNRadius.md),
                ('lg 20', PNRadius.lg),
                ('xl 24', PNRadius.xl),
                ('card 30', PNRadius.card),
              ])
                Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: c.link.withValues(alpha: .12),
                        border: Border.all(color: c.link),
                        borderRadius: BorderRadius.circular(r),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(n, style: PNTypography.caption3.copyWith(color: c.textSecondary)),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 24),
          Text('App icons', style: h('')),
          const SizedBox(height: 10),
          Wrap(spacing: 4, runSpacing: 12, children: [for (final a in PNApp.values) PNAppIcon(a)]),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.name, this.color);

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final hex = '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
    return SizedBox(
      width: 80,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 48,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.divider),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            name,
            style: PNTypography.caption3Semi.copyWith(color: c.textPrimary),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(hex, style: PNTypography.caption3.copyWith(color: c.textSecondary)),
        ],
      ),
    );
  }
}

class _GradSwatch extends StatelessWidget {
  const _GradSwatch(this.name, this.gradient);

  final String name;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) => Container(
    height: 56,
    alignment: Alignment.bottomLeft,
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(gradient: gradient, borderRadius: BorderRadius.circular(14)),
    child: Text(name, style: PNTypography.caption3Semi.copyWith(color: Colors.white)),
  );
}
