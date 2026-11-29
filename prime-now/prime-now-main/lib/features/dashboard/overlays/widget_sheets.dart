import 'package:flutter/material.dart';

import '../../../app_scope.dart';
import '../../../design_system/design_system.dart';
import '../../transactions/data/money_flow_history.dart';
import '../../transfer/recent_recipients.dart';
import '../data/app_catalog.dart';
import '../data/home_data_state.dart' show HomeDataState;
import '../data/home_controller.dart';
import '../data/latest_release.dart' show inLatest;
import '../data/quick_actions.dart';
import '../widgets/home_tiles.dart';
import '../../business/business_mode.dart' show inBusiness;
import '../../settings/settings_screen.dart' show SettingsGroup, ThemeRow;
import '../../../brand/brand_config.dart';

/// Bottom sheet on real Liquid Glass (r34, dark scrim inside in dark mode),
/// sliding up from the bottom. [tall] sheets take most of the screen; the
/// rest wrap their content. Tapping outside closes it, like iOS. With the
/// keyboard up the sheet sits just above it, never behind. Not [dismissible]:
/// tapping outside does nothing (the sheet has its own way out).
Future<T?> showGlassSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool tall = false,
  bool dismissible = true,
  // False for a sheet stacked on another: the scrim under the first one stays
  // as it is, rather than darkening again.
  bool scrim = true,
  // How dark the screen behind gets (Family uses a darker backdrop;
  // everyone else keeps the default).
  double scrimAlpha = .38,
  // How dark the glass itself is in dark mode (Wealth's Financial Health
  // goes darker, so the ring and bars behind it don't show through).
  double shade = .25,
}) {
  return Navigator.of(context).push<T>(
    PageRouteBuilder<T>(
      opaque: false,
      barrierDismissible: dismissible,
      barrierLabel: 'Close',
      transitionDuration: PNMotion.sheetIn,
      reverseTransitionDuration: PNMotion.base,
      pageBuilder: (ctx, a, _) {
        final c = ctx.pn.colors;
        final mq = MediaQuery.of(ctx);
        final keyboard = mq.viewInsets.bottom;
        final slide = Tween(
          begin: const Offset(0, 1.1),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet, reverseCurve: Curves.easeIn));
        final body = Material(
          type: MaterialType.transparency,
          child: Padding(
            // The keyboard covers the home indicator: no safe-area gap above it.
            padding: EdgeInsets.fromLTRB(PNSpace.edge, 10, PNSpace.edge, 16 + (keyboard > 0 ? 0 : mq.padding.bottom)),
            child: Column(
              mainAxisSize: tall ? MainAxisSize.max : MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: PNSize.grabberW,
                    height: PNSize.grabberH,
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(color: c.grabber, borderRadius: BorderRadius.circular(99)),
                  ),
                ),
                if (tall) Expanded(child: builder(ctx)) else builder(ctx),
              ],
            ),
          ),
        );
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: dismissible ? () => Navigator.of(ctx).maybePop() : null,
                child: FadeTransition(
                  opacity: a,
                  child: ColoredBox(color: Colors.black.withValues(alpha: scrim ? scrimAlpha : 0)),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SlideTransition(
                position: slide,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(8, mq.padding.top + 8, 8, 8 + keyboard),
                  child: SizedBox(
                    height: tall
                        ? (mq.size.height * .9).clamp(0.0, mq.size.height - keyboard - mq.padding.top - 16)
                        : null,
                    child: PNNativeGlass(
                      radius: 34,
                      overlay: true,
                      tint: c.isDark ? null : const Color(0x8CFFFFFF),
                      child: Stack(
                        children: [
                          if (c.isDark)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: shade),
                                    borderRadius: BorderRadius.circular(34),
                                  ),
                                ),
                              ),
                            ),
                          body,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

/// Sheet title row with a glass close button.
class _SheetTitle extends StatelessWidget {
  const _SheetTitle(this.title, {this.leading});
  final String title;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          ?leading,
          Expanded(
            child: Text(title, style: PNTypography.titleL.copyWith(color: c.textPrimary)),
          ),
          GlassCircleButton(icon: PNGlyph.close, label: 'Close', onTap: () => Navigator.of(context).maybePop()),
        ],
      ),
    );
  }
}

/// Round Liquid Glass control (close, back, Done ✓, +).
class GlassCircleButton extends StatelessWidget {
  const GlassCircleButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.size = 36,
    this.tint,
  });

  final PNGlyph icon;
  final String label;
  final VoidCallback? onTap;
  final double size;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final fg = tint != null ? Colors.white : context.pn.colors.textPrimary;
    return PNPressable(
      onTap: onTap,
      scale: .9,
      semanticLabel: label,
      child: PNNativeGlass(
        width: size,
        height: size,
        tint: tint,
        interactive: true,
        overlay: true,
        child: Center(
          child: PNIcon(icon, size: size * .46, color: fg, stroke: 2.4),
        ),
      ),
    );
  }
}

// ───────────────────────────── Add Widget gallery ─────────────────────────────

/// A widget the gallery offers.
typedef GalleryEntry = ({String id, String title, String blurb});

/// Prime NOW widgets: the ones with a designed S / M / L, those that belong
/// on this Home (business has Collections today and no Split NOW).
List<GalleryEntry> featuredWidgets() => [
  for (final e in _featured)
    if (e.id == ShortcutsItem.key ||
        HomeController.fits(PNApp.values.byName(e.id), business: inBusiness, latest: inLatest))
      e,
];

List<GalleryEntry> get _featured => [
  if (inBusiness) (id: PNApp.collections.name, title: 'Collections today', blurb: 'What came in by Merchant QR today.'),
  (id: PNApp.transfer.name, title: 'Transfer Money', blurb: 'Send to recent people in a tap.'),
  (id: ShortcutsItem.key, title: 'Quick actions', blurb: 'Your shortcuts: Pay, Top Up, NOW Advance and more.'),
  (id: PNApp.upcoming.name, title: 'Upcoming payment', blurb: 'Scheduled transfers and bills this month.'),
  (id: PNApp.transactions.name, title: 'Transactions', blurb: 'What came in and went out.'),
  if (inBusiness)
    (id: PNApp.expenditure.name, title: 'Business Overview', blurb: 'What came in, what went out.')
  // Latest release has the release's Expenditure, an icon only (no Wealth).
  else if (!inLatest)
    (id: PNApp.expenditure.name, title: 'Wealth Management', blurb: 'Where your money went, and how you’re doing.'),
  (id: PNApp.savings.name, title: 'Savings', blurb: 'Your goals, balance and interest.'),
  (id: PNApp.circle.name, title: 'Split NOW', blurb: 'Request, split and settle with your people.'),
  (id: PNApp.settings.name, title: 'App Settings', blurb: 'You, your account and what needs doing.'),
  (id: PNApp.support.name, title: 'Feedback & Support', blurb: 'Share an idea or raise a complaint.'),
  (id: PNApp.topup.name, title: 'Top Up', blurb: 'Your number and your people, one tap to top up.'),
  (id: PNApp.pay.name, title: 'Pay Bills', blurb: 'Your billers, two taps from paid.'),
  (id: PNApp.loan.name, title: 'Hishabee Loan', blurb: 'Your limit, what’s due and invoices to finance.'),
  (id: PNApp.contacts.name, title: 'My Bennys', blurb: 'Your people and every way to pay them.'),
];

/// App shortcuts: a Small widget (icon, name, one line) for every other app.
List<GalleryEntry> shortcutWidgets() => [
  for (final a in PNApp.values)
    if (HomeController.fits(a, business: inBusiness, latest: inLatest) &&
        !const [
          PNApp.collections,
          PNApp.transfer,
          PNApp.upcoming,
          PNApp.transactions,
          PNApp.expenditure,
          PNApp.savings,
          PNApp.circle,
          PNApp.settings,
          PNApp.support,
          PNApp.topup,
          PNApp.pay,
          PNApp.loan,
          PNApp.wegrow, // inside Loan
          PNApp.contacts,
          PNApp.appnow,
          PNApp.scan,
        ].contains(a))
      (id: a.name, title: a.label, blurb: a.content.sub),
];

/// Add Widget gallery (iOS 26): search, live previews of the Prime NOW
/// widgets, then app shortcuts. A card opens the size preview (swipe the
/// sizes it has) and "+ Add Widget", which places it at the top of Home in
/// that size (moving it there when it is already on Home).
Future<void> showWidgetGallery(
  BuildContext context, {
  required HomeController controller,
  required VoidCallback onAdded,
  PNApp? app,
}) {
  return showGlassSheet(
    context,
    tall: true,
    // Previews draw Flutter glass, not native views: a native view inside the
    // scaled preview hides whatever Flutter paints after it on iOS (the size
    // name, dots and "+ Add Widget").
    builder: (_) => PNNativeGlassCover(
      child: _Gallery(controller: controller, onAdded: onAdded, app: app),
    ),
  );
}

class _Gallery extends StatefulWidget {
  const _Gallery({required this.controller, required this.onAdded, this.app});
  final HomeController controller;
  final VoidCallback onAdded;

  /// Opens straight on this app's sizes (App NOW's "Add Widget").
  final PNApp? app;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  late GalleryEntry? _open = [
    ...featuredWidgets(),
    ...shortcutWidgets(),
  ].where((e) => e.id == widget.app?.name).firstOrNull;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) =>
          AnimatedSwitcher(duration: PNMotion.base, child: _open == null ? _list(context) : _detail(context, _open!)),
    );
  }

  bool _match(GalleryEntry e) => _query.isEmpty || e.title.toLowerCase().contains(_query.toLowerCase());

  Widget _list(BuildContext context) {
    final c = context.pn.colors;
    final h = widget.controller;
    final featured = featuredWidgets().where(_match).toList();
    final shortcuts = shortcutWidgets().where(_match).toList();
    Widget section(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 0, 10),
      child: Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
    );
    return Column(
      key: const ValueKey('list'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SheetTitle('Widgets'),
        _SearchWidgets(onChanged: (q) => setState(() => _query = q)),
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              if (featured.isNotEmpty) ...[
                section('${Brand.app} widgets'),
                LayoutBuilder(
                  builder: (context, box) {
                    final w = (box.maxWidth - 12) / 2;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 16,
                      children: [
                        for (final e in featured)
                          SizedBox(
                            width: w,
                            child: _PreviewCard(
                              entry: e,
                              settings: h.settings,
                              added: h.hasWidget(e.id),
                              onTap: () => setState(() => _open = e),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
              if (shortcuts.isNotEmpty) ...[
                section('Shortcuts'),
                LayoutBuilder(
                  builder: (context, box) {
                    final w = box.maxWidth / 4;
                    return Wrap(
                      runSpacing: 14,
                      children: [
                        for (final e in shortcuts)
                          SizedBox(
                            width: w,
                            child: _ShortcutCell(
                              entry: e,
                              added: h.hasWidget(e.id),
                              onTap: () => setState(() => _open = e),
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
              if (featured.isEmpty && shortcuts.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: Text(
                    'No widgets match “$_query”',
                    textAlign: TextAlign.center,
                    style: PNTypography.caption1.copyWith(color: c.textSecondary),
                  ),
                ),
              if (h.hidden.isNotEmpty && _query.isEmpty) ...[
                section('Removed apps'),
                for (final app in h.hidden)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        PNAppTile(app, size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(app.label, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                        ),
                        PNButton.secondary(label: 'Add', size: PNButtonSize.sm, onPressed: () => h.addFromHidden(app)),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 12),
            ],
          ),
        ),
      ],
    );
  }

  Widget _detail(BuildContext context, GalleryEntry e) {
    final h = widget.controller;
    return _GalleryDetail(
      key: ValueKey(e.id),
      entry: e,
      settings: h.settings,
      added: h.hasWidget(e.id),
      onBack: () => setState(() => _open = null),
      onAdd: (size) {
        h.addWidget(e.id, size);
        Navigator.of(context).maybePop();
        widget.onAdded();
      },
    );
  }
}

/// Glass "Search widgets" field.
class _SearchWidgets extends StatelessWidget {
  const _SearchWidgets({required this.onChanged});
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNNativeGlass(
      height: 40,
      overlay: true,
      child: Row(
        children: [
          const SizedBox(width: 12),
          PNIcon(PNGlyph.search, size: 16, color: c.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              onChanged: onChanged,
              style: PNTypography.body.copyWith(color: c.textPrimary),
              cursorColor: c.accentWord,
              decoration: InputDecoration.collapsed(
                hintText: 'Search widgets',
                hintStyle: PNTypography.body.copyWith(color: c.textSecondary),
              ),
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }
}

/// A live preview of the widget's Medium size, scaled to the card, with its
/// name under it and a green check when it's already on Home.
class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.entry, required this.settings, required this.added, required this.onTap});
  final GalleryEntry entry;
  final HomeSettings settings;
  final bool added;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final row = MediaQuery.sizeOf(context).width - PNSpace.gutter * 2;
    final item = entry.id == ShortcutsItem.key ? const ShortcutsItem() : AppItem(PNApp.values.byName(entry.id));
    return PNPressable(
      onTap: onTap,
      scale: .97,
      semanticLabel: entry.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              FittedBox(
                child: SizedBox(
                  width: HomeGrid.width(TileSize.m, row),
                  height: HomeGrid.height(TileSize.m, row),
                  child: HomeItemView(
                    item: item,
                    size: TileSize.m,
                    settings: settings,
                    hooks: WidgetHooks(open: (_, [_]) {}),
                    interactive: false,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // The check sits beside the name, never over the preview's content.
          Row(
            children: [
              Flexible(
                child: Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
                ),
              ),
              if (added) ...[const SizedBox(width: 6), const _AddedBadge(size: 16)],
            ],
          ),
        ],
      ),
    );
  }
}

/// App shortcut: its glass icon and name; a check when it's on Home as a widget.
class _ShortcutCell extends StatelessWidget {
  const _ShortcutCell({required this.entry, required this.added, required this.onTap});
  final GalleryEntry entry;
  final bool added;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .94,
      semanticLabel: entry.title,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              PNAppTile(PNApp.values.byName(entry.id), size: 56),
              if (added) const Positioned(top: -5, right: -5, child: _AddedBadge(size: 18)),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            entry.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PNTypography.appLabel.copyWith(color: c.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _AddedBadge extends StatelessWidget {
  const _AddedBadge({this.size = 22});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Added',
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: context.pn.colors.accentWord,
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: Center(
        child: PNIcon(PNGlyph.check, size: size * .6, color: PNPalette.ink, stroke: 3),
      ),
    ),
  );
}

class _GalleryDetail extends StatefulWidget {
  const _GalleryDetail({
    super.key,
    required this.entry,
    required this.settings,
    required this.added,
    required this.onBack,
    required this.onAdd,
  });

  final GalleryEntry entry;
  final HomeSettings settings;
  final bool added;
  final VoidCallback onBack;
  final ValueChanged<TileSize> onAdd;

  @override
  State<_GalleryDetail> createState() => _GalleryDetailState();
}

class _GalleryDetailState extends State<_GalleryDetail> {
  late final List<TileSize> _sizes = widget.entry.id == ShortcutsItem.key
      ? const [TileSize.s, TileSize.m, TileSize.l]
      : widgetSizesFor(PNApp.values.byName(widget.entry.id));
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final e = widget.entry;
    final row = MediaQuery.sizeOf(context).width - PNSpace.gutter * 2;
    final item = e.id == ShortcutsItem.key ? const ShortcutsItem() : AppItem(PNApp.values.byName(e.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetTitle(
          e.title,
          leading: Padding(
            padding: const EdgeInsets.only(right: 10),
            child: GlassCircleButton(icon: PNGlyph.chevronLeft, label: 'Back', onTap: widget.onBack),
          ),
        ),
        Text(
          e.blurb,
          textAlign: TextAlign.center,
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: PageView(
            controller: _pages,
            onPageChanged: (i) => setState(() => _page = i),
            children: [
              for (final s in _sizes)
                Center(
                  child: FittedBox(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: SizedBox(
                        width: HomeGrid.width(s, row),
                        height: HomeGrid.height(s, row),
                        child: HomeItemView(
                          item: item,
                          size: s,
                          settings: widget.settings,
                          hooks: WidgetHooks(open: (_, [_]) {}),
                          interactive: false,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _sizes[_page].label,
          textAlign: TextAlign.center,
          style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: 8),
        // One size: nothing to swipe, so no dots.
        if (_sizes.length > 1)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _sizes.length; i++)
                AnimatedContainer(
                  duration: PNMotion.fast,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i == _page ? c.textPrimary : c.textSecondary.withValues(alpha: .4),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 16),
        // Every size can be added. One already on Home moves to the top in
        // the chosen size.
        PNButton(label: '+ Add Widget', expand: true, onPressed: () => widget.onAdd(_sizes[_page])),
      ],
    );
  }
}

// ───────────────────────────── Edit Widget ─────────────────────────────

/// "Edit Widget": a small glass sheet with the widget's settings.
Future<void> showEditWidget(
  BuildContext context, {
  required HomeController controller,
  required String id,
  HomeDataState? data,
}) {
  return showGlassSheet(
    context,
    builder: (_) => ListenableBuilder(
      listenable: controller,
      builder: (ctx, _) {
        final item = controller.find(id);
        final s = controller.settings;
        void update(HomeSettings Function(HomeSettings) f) => controller.updateSettings(f);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SheetTitle(item?.widgetName ?? 'Widget'),
            ...switch (item) {
              ShortcutsItem() => _shortcuts(ctx, s, update),
              AppItem(app: PNApp.transfer) => _pinned(ctx, s, update, data),
              // Business's Due soon and Transactions have no settings of their own.
              AppItem(app: PNApp.upcoming) when !inBusiness => _bills(ctx, s, update),
              AppItem(app: PNApp.transactions) when !inBusiness => _period(ctx, s, update),
              _ => [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'This widget has no settings yet.',
                    textAlign: TextAlign.center,
                    style: PNTypography.caption1.copyWith(color: ctx.pn.colors.textSecondary),
                  ),
                ),
              ],
            },
          ],
        );
      },
    ),
  );
}

typedef _Update = void Function(HomeSettings Function(HomeSettings));

Widget _hint(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: Text(text, style: PNTypography.caption1.copyWith(color: context.pn.colors.textSecondary)),
);

List<Widget> _pinned(BuildContext context, HomeSettings s, _Update update, HomeDataState? data) => [
  // The widget's own people: a new customer pins only who they've paid.
  if (transferCandidates(data).isEmpty)
    _hint(context, 'People you pay will show up here, ready to pin.')
  else
    _hint(context, 'Pinned people come first on the widget.'),
  for (final Recipient r in transferCandidates(data).take(8))
    _CheckRow(
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(shape: BoxShape.circle, color: r.color),
        alignment: Alignment.center,
        child: Text(r.initials, style: PNTypography.caption1Semi.copyWith(color: PNPalette.ink)),
      ),
      title: r.name,
      subtitle: 'Last sent ${pnTaka(r.lastAmount, decimals: false)}',
      checked: s.pinned.contains(r.id),
      onTap: () => update(
        (x) => x.copyWith(
          pinned: x.pinned.contains(r.id) ? x.pinned.where((p) => p != r.id).toList() : [...x.pinned, r.id],
        ),
      ),
    ),
];

List<Widget> _shortcuts(BuildContext context, HomeSettings s, _Update update) => [
  _hint(context, 'Small shows 3, Medium 7, Large 11. Order follows the order you pick them in.'),
  SizedBox(
    height: 360,
    child: ListView(
      padding: EdgeInsets.zero,
      children: [
        for (final a in QuickAction.values)
          _CheckRow(
            leading: SizedBox.square(
              dimension: 34,
              child: a.app != null
                  ? OverflowBox(maxWidth: 50, maxHeight: 50, child: PNAppGlyph(a.app!, size: 50))
                  : Center(child: PNGlyphMark(svgBody: a.glyph!.body, size: 24)),
            ),
            title: a.label,
            subtitle: s.shortcuts.contains(a) ? 'Position ${s.shortcuts.indexOf(a) + 1}' : null,
            checked: s.shortcuts.contains(a),
            onTap: () => update(
              (x) => x.copyWith(
                shortcuts: x.shortcuts.contains(a) ? x.shortcuts.where((y) => y != a).toList() : [...x.shortcuts, a],
              ),
            ),
          ),
      ],
    ),
  ),
];

// Nothing to pick: it shows this month's scheduled payments, every type.
List<Widget> _bills(BuildContext context, HomeSettings s, _Update update) => [
  _hint(context, 'Shows this month’s scheduled transfers and bills. Change them in Upcoming Payments.'),
];

List<Widget> _period(BuildContext context, HomeSettings s, _Update update) => [
  _hint(context, 'The period Small and Medium add up.'),
  PNSegmented<FlowPeriod>(
    value: s.flowPeriod,
    onChanged: (p) => update((x) => x.copyWith(flowPeriod: p)),
    items: [for (final p in FlowPeriod.values) (value: p, label: p.label, icon: null)],
  ),
  const SizedBox(height: 8),
];

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.leading,
    required this.title,
    required this.checked,
    required this.onTap,
    this.subtitle,
  });

  final Widget leading;
  final String title;
  final String? subtitle;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '$title, ${checked ? 'on' : 'off'}',
      child: Container(
        constraints: const BoxConstraints(minHeight: 54),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: c.divider)),
        ),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: PNTypography.bodyMedium.copyWith(color: c.textPrimary)),
                  if (subtitle != null) Text(subtitle!, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            AnimatedContainer(
              duration: PNMotion.fast,
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: checked ? c.accentWord : Colors.transparent,
                border: Border.all(color: checked ? c.accentWord : c.textSecondary, width: 1.6),
              ),
              child: checked
                  ? const Center(child: PNIcon(PNGlyph.check, size: 14, color: PNPalette.ink, stroke: 3))
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Customize ─────────────────────────────

/// Customize (empty-space menu): appearance now, app tint later.
/// [onShowChecklist] offers to bring back a hidden Getting started.
Future<void> showCustomizeSheet(BuildContext context, {VoidCallback? onShowChecklist}) {
  final settings = AppScope.maybeOf(context);
  return showGlassSheet(
    context,
    builder: (ctx) {
      final c = ctx.pn.colors;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _SheetTitle('Customize'),
          if (onShowChecklist != null) ...[
            PNListGroup(
              children: [
                PNListRow(
                  title: 'Get started checklist',
                  subtitle: 'Hidden from Home',
                  trailing: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text('Show', style: PNTypography.bodySemi.copyWith(color: c.accentWord)),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    onShowChecklist();
                  },
                ),
              ],
            ),
            const SizedBox(height: 18),
          ],
          // The same Theme row and sheet as Settings → Preferences.
          if (settings != null) const SettingsGroup(rows: [ThemeRow()]),
          const SizedBox(height: 18),
          Text('App tint', style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final col in [
                context.pn.colors.accent,
                const Color(0xFF42B97F),
                const Color(0xFF2C6080),
                const Color(0xFFC4166D),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: col,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .6),
                        width: col == context.pn.colors.accent ? 2 : 0,
                      ),
                    ),
                  ),
                ),
              const SizedBox(width: 4),
              Text('Coming soon', style: PNTypography.caption2.copyWith(color: c.textSecondary)),
            ],
          ),
          const SizedBox(height: 8),
        ],
      );
    },
  );
}
