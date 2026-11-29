import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../design_system/design_system.dart';
import '../../circle/circle_data.dart';
import '../../circle/circle_screen.dart' show CircleAction;
import '../../circle/circle_ui.dart';
import '../../account/account_state.dart';
import '../../feedback/feedback_data.dart' show FeedbackBook;
import '../../loan/loan_data.dart' show LoanBook;
import '../../bills/paybills_status.dart' show PayBillsBook;
import '../../contacts/benny_book.dart' show BennyBook;
import '../../savings/holding_row.dart';
import '../../topup/topup_history.dart' show TopUpHistory;
import '../../savings/savings_data.dart';
import '../../savings/savings_products.dart' show SavingsProduct;
import '../../settings/settings_data.dart' show SettingsState;
import '../../transactions/data/money_flow_history.dart';
import '../../transfer/recent_recipients.dart';
import '../../upcoming/upcoming_data.dart';
import '../../upcoming/upcoming_screen.dart' show PaymentMark;
import '../data/home_controller.dart';
import '../data/home_data_state.dart';
import '../data/quick_actions.dart';
import 'add_money_widget.dart';
import 'first_time_widgets.dart';

typedef OpenApp = void Function(PNApp app, [String? action]);

/// Money in as text (light surfaces need a deeper green) and as bars.
Color _inText(BuildContext context) => context.pn.isDark ? flowIn : context.pn.colors.moneyIn;
Color _inBar(BuildContext context) => context.pn.isDark ? flowIn : context.pn.colors.moneyInBar;

/// Callbacks a widget may need beyond opening an app.
class WidgetHooks {
  const WidgetHooks({
    required this.open,
    this.editSettings,
    this.personMenu,
    this.checklistTask,
    this.hideChecklist,
    this.locked,
    this.addMoney,
    this.savings,
    this.appSettings,
    this.account,
    this.feedback,
    this.loans,
    this.topUps,
    this.payBills,
    this.bennys,
  });

  final OpenApp open;

  /// The Settings widget: the App Settings page's state and the account.
  final SettingsState? appSettings;
  final AccountState? account;

  /// The customer's tickets (the Feedback widget); null: the app's.
  final FeedbackBook? feedback;

  /// The customer's loans (the Loan widget); null: the app's.
  final LoanBook? loans;

  /// Past top-ups (the Top Up widget); null: the app's.
  final TopUpHistory? topUps;

  /// Saved billers and their month (the Pay Bills widget); null: the app's.
  final PayBillsBook? payBills;

  /// The customer's Bennys (the Bennys widget); null: the app's.
  final BennyBook? bennys;

  /// The customer's savings (the Savings widget); null: the app's.
  final SavingsBook? savings;

  /// Opens this widget's "Edit Widget" sheet (Quick actions + Add, period chip).
  final VoidCallback? editSettings;

  /// Long-press on a recent person: Send · Request · History.
  final void Function(Recipient person)? personMenu;

  /// Add Money widget: opens Add Money with a source (and amount) filled in.
  final AddMoneyFrom? addMoney;

  /// Getting started: a row was tapped, or Hide.
  final void Function(ChecklistTask task)? checklistTask;
  final VoidCallback? hideChecklist;

  /// A locked widget was tapped (no account yet): why, and how to unlock it.
  final void Function(HomeItem item)? locked;
}

// ───────────────────────────── Transfer Money ─────────────────────────────

/// Transfer Money. S: New, bKash, Nagad and Bank in a 2×2. M: a header row
/// (the Transfer app icon, "+ New transfer"), then the four shortcuts (Favorites, bKash, Nagad, Bank), sized to fill
/// the rest of the tile. Each shortcut opens Q1 showing only those saved
/// people. L: search, Bank and Wallet chips, New + 7 people with the last
/// amount sent. Every "New" opens Q1 unfiltered with the field focused.
class TransferWidget extends StatelessWidget {
  const TransferWidget({
    super.key,
    required this.size,
    required this.people,
    required this.hooks,
    this.emptyNote = 'People you send money to will show up here.',
  });

  final TileSize size;

  /// Under the shortcuts when nobody is saved yet.
  final String emptyNote;

  /// Pinned people first, then most recent.
  final List<Recipient> people;
  final WidgetHooks hooks;

  OpenApp get _open => hooks.open;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final empty = people.isEmpty;
    Widget person(Recipient r, {bool amount = true}) => _PersonCell(
      person: r,
      showAmount: amount,
      onTap: () => _open(PNApp.transfer, 'Send to ${r.firstName}'),
      onLongPress: hooks.personMenu == null ? null : () => hooks.personMenu!(r),
    );
    final newCell = _NewCell(onTap: () => _open(PNApp.transfer, 'New transfer'));
    final hint = Text(
      'People you send to will appear here',
      textAlign: TextAlign.center,
      style: PNTypography.caption2.copyWith(color: c.textSecondary),
    );

    switch (size) {
      case TileSize.s || TileSize.icon:
        // Same glass cells as a folder (Payments): label inside the tile.
        return PNCard(
          padding: const EdgeInsets.all(10),
          child: CellGrid(
            columns: 2,
            rows: 2,
            gap: 8,
            children: [
              GlassAppCell(label: 'New', glyph: PNGlyph.plus, onTap: () => _open(PNApp.transfer, 'New transfer')),
              for (final k in _Shortcut.values)
                if (k != _Shortcut.favorites)
                  GlassAppCell(
                    label: k.label,
                    asset: k.asset,
                    liquid: k.liquid,
                    onTap: () => _open(PNApp.transfer, k.label),
                  ),
            ],
          ),
        );
      case TileSize.m:
        return PNCard(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          child: Column(
            children: [
              _TransferHeader(onNew: () => _open(PNApp.transfer, 'New transfer')),
              const SizedBox(height: 6),
              // The four shortcuts fill the rest of the tile: as big as the
              // height (less the name) and a quarter of the width allow.
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final size = (box.maxHeight - (empty ? 40 : 22)).clamp(40.0, box.maxWidth / 4 - 16);
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (final k in _Shortcut.values)
                          Expanded(
                            child: _ShortcutCell(kind: k, size: size, onTap: () => _open(PNApp.transfer, k.label)),
                          ),
                      ],
                    );
                  },
                ),
              ),
              // A new customer: nobody to show yet.
              if (empty) ...[
                const SizedBox(height: 4),
                Text(
                  emptyNote,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.caption2.copyWith(color: c.textSecondary),
                ),
              ],
            ],
          ),
        );
      case TileSize.l:
        const channels = [(label: 'Bank', icon: PNGlyph.bank), (label: 'Wallet', icon: PNGlyph.phone)];
        return PNCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SearchField(
                hint: 'Name, account or wallet number',
                onTap: () => _open(PNApp.transfer, 'Search'),
                onScan: () => _open(PNApp.transfer, 'Scan QR'),
              ),
              const SizedBox(height: 10),
              // Two equal chips, edge to edge under the search field.
              Row(
                children: [
                  for (var i = 0; i < channels.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _GlassChip(
                        label: channels[i].label,
                        icon: channels[i].icon,
                        centered: true,
                        onTap: () => _open(PNApp.transfer, channels[i].label),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Text('Recent', style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
              const SizedBox(height: 4),
              Expanded(
                child: empty
                    ? Row(
                        children: [
                          Expanded(child: newCell),
                          Expanded(flex: 3, child: hint),
                        ],
                      )
                    : CellGrid(columns: 4, rows: 2, children: [newCell, ...people.take(7).map(person)]),
              ),
            ],
          ),
        );
    }
  }
}

class _PersonCell extends StatelessWidget {
  const _PersonCell({required this.person, required this.onTap, this.onLongPress, this.showAmount = true});

  final Recipient person;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool showAmount;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      onLongPress: onLongPress,
      scale: .92,
      semanticLabel: '${person.firstName}, last sent ${pnTaka(person.lastAmount, decimals: false)}',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: person.color,
              border: Border.all(color: Colors.white.withValues(alpha: .5), width: 2),
            ),
            alignment: Alignment.center,
            child: Text(person.initials, style: PNTypography.bodySemi.copyWith(color: PNPalette.ink)),
          ),
          const SizedBox(height: 4),
          Text(
            person.firstName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PNTypography.label.copyWith(color: c.textPrimary, letterSpacing: 0),
          ),
          if (showAmount)
            Text(
              pnTaka(person.lastAmount, decimals: false).replaceFirst(' ', ''),
              maxLines: 1,
              style: PNTypography.caption3.copyWith(color: c.textSecondary),
            ),
        ],
      ),
    );
  }
}

class _NewCell extends StatelessWidget {
  const _NewCell({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final col = c.isDark ? Colors.white.withValues(alpha: .55) : c.link.withValues(alpha: .6);
    return PNPressable(
      onTap: onTap,
      scale: .92,
      semanticLabel: 'New transfer',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomPaint(
            painter: _DashedCircle(col),
            child: SizedBox.square(
              dimension: 50,
              child: Center(child: PNIcon(PNGlyph.plus, size: 20, color: col)),
            ),
          ),
          const SizedBox(height: 4),
          Text('New', style: PNTypography.label.copyWith(color: c.textPrimary, letterSpacing: 0)),
        ],
      ),
    );
  }
}

/// Transfer widget shortcuts: each opens Q1 showing only those saved people.
enum _Shortcut {
  favorites('Favorites'),
  bkash('bKash'),
  nagad('Nagad'),
  bank('Bank');

  const _Shortcut(this.label);

  /// Also the action passed to Transfer (matches `ContactFilter.label`).
  final String label;

  String get asset => 'assets/transfer/$name.svg';

  /// Colorful liquid tile colour.
  PNLiquidColor get liquid => switch (this) {
    favorites => PNLiquidColor.gold,
    bkash => PNLiquidColor.pink,
    nagad => PNLiquidColor.orange,
    bank => PNLiquidColor.blue,
  };
}

/// A shortcut as an app-icon glass squircle with its white glyph, name below.
class _ShortcutCell extends StatelessWidget {
  const _ShortcutCell({required this.kind, required this.size, required this.onTap});
  final _Shortcut kind;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PNPressable(
      onTap: onTap,
      scale: .92,
      semanticLabel: kind == _Shortcut.favorites ? 'Favorites' : '${kind.label} contacts',
      child: _AvatarCell(
        size: size,
        nameLines: 1,
        name: kind.label,
        avatar: PNGlassIcon(
          size: size,
          liquid: kind.liquid,
          child: SvgPicture.asset(kind.asset, width: size * .58, height: size * .58),
        ),
      ),
    );
  }
}

/// A Medium widget's header: the app icon (white glyph on a glass squircle)
/// and, on the right, "See all ›" (Circle) or "+ New transfer" (Transfer).
class _TransferHeader extends StatelessWidget {
  const _TransferHeader({this.onSeeAll, this.onNew, this.app = PNApp.transfer})
    : assert((onSeeAll == null) != (onNew == null));

  final VoidCallback? onSeeAll;
  final VoidCallback? onNew;
  final PNApp app;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final ink = c.isDark ? Colors.white.withValues(alpha: .85) : c.action;
    const icon = 36.0;
    return SizedBox(
      height: icon,
      child: Row(
        children: [
          PNGlassIcon(
            size: icon,
            child: PNAppGlyph(app, size: icon),
          ),
          const Spacer(),
          PNPressable(
            onTap: onNew ?? onSeeAll,
            scale: .95,
            semanticLabel: onNew != null ? 'New transfer' : 'See all',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: Row(
                children: [
                  if (onNew != null) ...[PNIcon(PNGlyph.plus, size: 13, color: ink), const SizedBox(width: 3)],
                  Text(
                    onNew != null ? 'New transfer' : 'See all',
                    style: PNTypography.caption1Semi.copyWith(color: ink, fontSize: 13),
                  ),
                  if (onNew == null) PNIcon(PNGlyph.chevronRight, size: 15, color: ink),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Avatar over a centred first name ([nameLines] lines, WhatsApp-style).
class _AvatarCell extends StatelessWidget {
  const _AvatarCell({required this.avatar, required this.name, required this.size, required this.nameLines});

  final Widget avatar;
  final String name;
  final double size;
  final int nameLines;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final style = PNTypography.label.copyWith(
      color: c.textPrimary,
      letterSpacing: 0,
      fontSize: nameLines > 1 ? 12.5 : 11.5,
      height: 1.2,
    );
    // Scales down rather than overflow when a tile is tight.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: SizedBox(
        width: size + 14,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(dimension: size, child: avatar),
            const SizedBox(height: 4),
            Text(name, maxLines: nameLines, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: style),
          ],
        ),
      ),
    );
  }
}

class _DashedCircle extends CustomPainter {
  _DashedCircle(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;
    final r = Rect.fromCircle(center: size.center(Offset.zero), radius: size.width / 2 - 1);
    const n = 20;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(r, i * 2 * 3.14159 / n, 3.14159 / n, false, p);
    }
  }

  @override
  bool shouldRepaint(_DashedCircle old) => old.color != color;
}

// ───────────────────────────── Quick actions ─────────────────────────────

/// Quick actions (no title): every cell is a glass button holding the
/// shortcut's glyph and label. S 2×2, M 4×2, L 4×3 + "Edit shortcuts".
/// The last cell is always the dashed "+ Add".
class QuickActionsWidget extends StatelessWidget {
  const QuickActionsWidget({super.key, required this.size, required this.actions, required this.hooks});

  final TileSize size;
  final List<QuickAction> actions;
  final WidgetHooks hooks;

  @override
  Widget build(BuildContext context) {
    final (cols, rows) = switch (size) {
      TileSize.m => (4, 2),
      TileSize.l => (4, 3),
      _ => (2, 2),
    };
    final shown = actions.take(cols * rows - 1).toList();
    final grid = CellGrid(
      columns: cols,
      rows: rows,
      gap: 8,
      children: [
        for (final a in shown)
          GlassAppCell(
            label: a.cellLabel,
            app: a.app,
            glyph: a.glyph,
            onTap: () => a.target == null ? hooks.open(PNApp.appnow, a.label) : hooks.open(a.target!, a.label),
          ),
        DashedAddCell(onTap: hooks.editSettings),
      ],
    );
    return PNCard(
      padding: const EdgeInsets.all(10),
      child: size == TileSize.l
          ? Column(
              children: [
                Expanded(child: grid),
                const SizedBox(height: 8),
                PNPressable(
                  onTap: hooks.editSettings,
                  semanticLabel: 'Edit shortcuts',
                  child: SizedBox(
                    height: 30,
                    child: Center(
                      child: Text(
                        'Edit shortcuts',
                        style: PNTypography.caption1Semi.copyWith(color: context.pn.colors.accentWord),
                      ),
                    ),
                  ),
                ),
              ],
            )
          : grid,
    );
  }
}

/// A glass button cell holding an app's white glyph and its label: the
/// cells of folders and Quick actions. [glyph] is used when there's no app.
class GlassAppCell extends StatelessWidget {
  const GlassAppCell({
    super.key,
    required this.label,
    required this.onTap,
    this.app,
    this.glyph,
    this.asset,
    this.liquid,
  }) : assert(app != null || glyph != null || asset != null);

  /// Colorful: the liquid tile's colour (default: the app's, else purple).
  final PNLiquidColor? liquid;

  final String label;
  final VoidCallback? onTap;
  final PNApp? app;
  final PNGlyph? glyph;

  /// SVG artwork drawn edge to edge in the glyph box (e.g. the bKash mark).
  final String? asset;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .94,
      semanticLabel: label,
      child: c.liquidIcons ? _liquid(context) : _glass(context),
    );
  }

  /// Colorful: like a Home icon. The liquid glass tile is the icon, the
  /// title sits under it, no cell behind.
  Widget _liquid(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const labelH = 16.0, gap = 5.0;
      final t = (box.maxHeight - labelH - gap).clamp(24.0, box.maxWidth);
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          PNGlassIcon(
            size: t,
            liquid: liquid ?? app?.liquid,
            child: asset != null
                ? SvgPicture.asset(asset!, width: t * .58, height: t * .58)
                : app != null
                ? PNAppGlyph(app!, size: t)
                : PNGlyphMark(svgBody: glyph!.body, size: t * .47, stroke: 2),
          ),
          const SizedBox(height: gap),
          SizedBox(
            height: labelH,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: PNTypography.appLabel.copyWith(color: context.pn.colors.labelOnCanvas),
            ),
          ),
        ],
      );
    },
  );

  /// Transparent: a glass cell holding the glyph and its label.
  Widget _glass(BuildContext context) {
    final c = context.pn.colors;
    return PNGlass(
      radius: BorderRadius.circular(18),
      color: Colors.white.withValues(alpha: .1),
      child: LayoutBuilder(
        builder: (context, box) {
          final g = (box.maxHeight * .52).clamp(24.0, 44.0);
          final icon = SizedBox.square(
            dimension: g,
            child: asset != null
                ? SvgPicture.asset(asset!, width: g, height: g)
                : app != null
                // The Figma glyph sits inside a 60pt tile frame; scale it up to fill.
                ? OverflowBox(
                    maxWidth: g * 1.5,
                    maxHeight: g * 1.5,
                    child: PNAppGlyph(app!, size: g * 1.5),
                  )
                : Center(
                    child: PNGlyphMark(svgBody: glyph!.body, size: g * .8, stroke: 2),
                  ),
          );
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PNTypography.caption3Semi.copyWith(color: c.textPrimary),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The dashed "+ Add" cell.
class DashedAddCell extends StatelessWidget {
  const DashedAddCell({super.key, this.onTap, this.label = 'Add a shortcut'});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final col = c.isDark ? Colors.white.withValues(alpha: .45) : c.link.withValues(alpha: .5);
    return PNPressable(
      onTap: onTap,
      semanticLabel: label,
      child: CustomPaint(
        painter: _DashedRRect(col, 18),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PNIcon(PNGlyph.plus, size: 20, color: col),
              const SizedBox(height: 2),
              Text('Add', style: PNTypography.caption3Semi.copyWith(color: col)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedRRect extends CustomPainter {
  _DashedRRect(this.color, this.radius);
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(1), Radius.circular(radius)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) => old.color != color;
}

// ───────────────────────────── Upcoming payment ─────────────────────────────

/// Upcoming Payment: what's scheduled to pay automatically this month, every
/// type (whatever the module's filters are). S: the month's total and the
/// next payment. M: the total, then the next payment. L: the total and the
/// next four. Nothing due: "Schedule a payment" opens the module's "What do
/// you want to schedule?". A tap anywhere else opens Upcoming Payments.
class UpcomingWidget extends StatelessWidget {
  const UpcomingWidget({
    super.key,
    required this.size,
    required this.runs,
    required this.today,
    required this.hooks,
    this.emptyNote = 'Transfers and bills that pay themselves',
    this.canAdd = true,
  });

  /// With nothing due: the line under "Nothing due", and whether Schedule shows.
  final String emptyNote;
  final bool canAdd;

  final TileSize size;

  /// This month's payments, by date.
  final List<PaymentRun> runs;
  final DateTime today;
  final WidgetHooks hooks;

  void _schedule() => hooks.open(PNApp.upcoming, 'Schedule');
  void _open() => hooks.open(PNApp.upcoming);

  int get _total => runs.fold(0, (a, r) => a + r.payment.amount);

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final next = runs.firstOrNull;
    final totalStyle = PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24, height: 1.1);
    final label = PNTypography.caption2.copyWith(color: c.textSecondary);
    if (next == null) {
      return PNCard(
        padding: EdgeInsets.all(size == TileSize.l ? 18 : 14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PNIcon(PNGlyph.calendar, size: size == TileSize.l ? 40 : 32, color: c.accentWord),
            const SizedBox(height: 8),
            Text('Nothing due', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
            const SizedBox(height: 2),
            Text(
              emptyNote,
              textAlign: TextAlign.center,
              style: PNTypography.caption2.copyWith(color: c.textSecondary),
            ),
            if (canAdd) ...[
              const SizedBox(height: 12),
              // Small has room for one word.
              _GlassPill(
                label: size == TileSize.s || size == TileSize.icon ? 'Schedule' : 'Schedule a payment',
                icon: PNGlyph.plus,
                onTap: _schedule,
              ),
            ],
          ],
        ),
      );
    }
    switch (size) {
      case TileSize.s || TileSize.icon:
        return PNCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          onTap: _open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('To pay this month', style: label),
              Text(taka(_total), style: totalStyle),
              const Spacer(),
              PaymentMark(next.payment, size: 32),
              const SizedBox(height: 6),
              Text(
                next.payment.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
              ),
              Text(
                '${relativeDay(next.date, today)} · ${taka(next.payment.amount)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: label,
              ),
            ],
          ),
        );
      case TileSize.m:
        return PNCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          onTap: _open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _Header(t1: 'Upcoming', t2: ' Payment'),
              Text('To pay this month', style: label),
              Text(taka(_total), style: totalStyle),
              const Spacer(),
              Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
              const SizedBox(height: 8),
              _PaymentRow(run: next, today: today),
            ],
          ),
        );
      case TileSize.l:
        return PNCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          onTap: _open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(
                t1: 'Upcoming',
                t2: ' Payment',
                trailing: _SeeAll(onTap: _open, label: 'View all'),
              ),
              Text('To pay this month', style: label),
              Text(taka(_total), style: totalStyle),
              const SizedBox(height: 4),
              for (final r in runs.take(4))
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: _PaymentRow(run: r, today: today, time: true),
                ),
              const Spacer(),
            ],
          ),
        );
    }
  }
}

/// A payment on the widget: mark, name, when ("Tomorrow · pays automatically",
/// or with [time] "Tomorrow, 8:00 AM"), amount.
class _PaymentRow extends StatelessWidget {
  const _PaymentRow({required this.run, required this.today, this.time = false});
  final PaymentRun run;
  final DateTime today;
  final bool time;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final p = run.payment;
    final when = relativeDay(run.date, today);
    return Row(
      children: [
        PaymentMark(p, size: 34),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
              ),
              Text(
                time ? '$when, ${p.time}' : '$when · pays automatically',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PNTypography.caption2.copyWith(color: c.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(taka(p.amount), style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
      ],
    );
  }
}

// ───────────────────────────── Transactions ─────────────────────────────

/// Transactions (no title: the label under it names it). S: the period's net with In/Out bars. M: period chip, bars,
/// net chip and an insight. L: six months of In/Out (tap a month), totals,
/// and Out by category with change against last month.
class MoneyFlowHomeWidget extends StatefulWidget {
  const MoneyFlowHomeWidget({
    super.key,
    required this.size,
    required this.period,
    required this.hooks,
    this.flow = FlowDataState.normal,
    this.firstDeposit = 0,
    this.canAdd = true,
  });

  /// Empty: whether "+ Add money" shows.
  final bool canAdd;

  final TileSize size;
  final FlowPeriod period;
  final WidgetHooks hooks;

  /// A new customer: nothing yet, or only the first deposit.
  final FlowDataState flow;
  final double firstDeposit;

  @override
  State<MoneyFlowHomeWidget> createState() => _MoneyFlowHomeWidgetState();
}

class _MoneyFlowHomeWidgetState extends State<MoneyFlowHomeWidget> {
  int _month = mockFlowMonths.length - 1;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final t = flowTotals(widget.period);
    void open() => widget.hooks.open(PNApp.transactions);
    String signed(double v) => '${v >= 0 ? '+' : ''}${pnTakaShort(v)}';
    final netColor = t.net >= 0 ? _inText(context) : c.danger;
    if (widget.flow != FlowDataState.normal) {
      return MoneyFlowEarly(
        firstDeposit: widget.flow == FlowDataState.firstDeposit ? widget.firstDeposit : null,
        onAddMoney: widget.canAdd ? () => widget.hooks.open(PNApp.addmoney) : null,
        wide: widget.size == TileSize.m,
      );
    }

    switch (widget.size) {
      case TileSize.s || TileSize.icon:
        return PNCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          onTap: open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // As released: the current month reads "This month".
              Text(
                'Net · ${widget.period == FlowPeriod.month ? FlowPeriod.month.label : t.label}',
                style: PNTypography.caption2.copyWith(color: c.textSecondary),
              ),
              Text(signed(t.net), style: PNTypography.amountL.copyWith(color: netColor, fontSize: 26)),
              const Spacer(),
              _FlowBar(label: 'In', value: t.inflow, max: t.inflow, color: _inBar(context), thin: true),
              const SizedBox(height: 8),
              _FlowBar(label: 'Out', value: t.outflow, max: t.inflow, color: flowOut, thin: true),
            ],
          ),
        );
      case TileSize.m:
        final change = spendChangeVsLastMonth();
        final insight = widget.period == FlowPeriod.month
            ? 'Spent ${change.abs()}% ${change <= 0 ? 'less' : 'more'} than ${mockFlowMonths[mockFlowMonths.length - 2].label}'
            : 'About ${pnTakaShort(t.outflow / widget.period.months)} out a month';
        final max = t.inflow > t.outflow ? t.inflow : t.outflow;
        return PNCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          onTap: open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(
                trailing: _GlassChip(label: widget.period.label, chevron: true, onTap: widget.hooks.editSettings),
              ),
              const Spacer(),
              _FlowBar(label: 'In', value: t.inflow, max: max, color: _inBar(context)),
              const SizedBox(height: 10),
              _FlowBar(label: 'Out', value: t.outflow, max: max, color: flowOut),
              const Spacer(),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: netColor.withValues(alpha: .16),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text('${signed(t.net)} net', style: PNTypography.caption1Semi.copyWith(color: netColor)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      insight,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PNTypography.caption2.copyWith(color: c.textSecondary),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      case TileSize.l:
        final m = mockFlowMonths[_month];
        final net = m.inflow - m.outflow;
        final outTotal = mockOutSlices.fold<double>(0, (s, x) => s + x.amount);
        return PNCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(trailing: _SeeAll(onTap: open)),
              const SizedBox(height: 8),
              Expanded(
                child: _MonthBars(selected: _month, onSelect: (i) => setState(() => _month = i)),
              ),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'In ${pnTakaShort(m.inflow)}',
                      style: TextStyle(color: _inText(context)),
                    ),
                    const TextSpan(text: '  ·  '),
                    TextSpan(
                      text: 'Out ${pnTakaShort(m.outflow)}',
                      style: const TextStyle(color: flowOut),
                    ),
                    const TextSpan(text: '  ·  '),
                    TextSpan(
                      text: signed(net),
                      style: TextStyle(color: c.textPrimary),
                    ),
                  ],
                ),
                style: PNTypography.caption1Semi.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: 10),
              Text(
                'Out by category · ${mockFlowMonths.last.label}',
                style: PNTypography.caption2Medium.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: 6),
              PNBreakdownBar(
                height: 8,
                parts: [for (final s in mockOutSlices) s.amount / outTotal],
                colors: [for (final s in mockOutSlices) s.color],
              ),
              const SizedBox(height: 4),
              for (final s in mockOutSlices.take(4))
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: s.color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(s.label, style: PNTypography.caption1.copyWith(color: c.textPrimary)),
                      ),
                      Text(pnTakaShort(s.amount), style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
                      SizedBox(
                        width: 48,
                        child: s.change == 0
                            ? Text(
                                '–',
                                textAlign: TextAlign.right,
                                style: PNTypography.caption2Medium.copyWith(color: c.textSecondary),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  PNIcon(
                                    s.change < 0 ? PNGlyph.request : PNGlyph.arrowUp,
                                    size: 11,
                                    stroke: 2.6,
                                    color: s.change < 0 ? _inText(context) : context.pn.colors.amberText,
                                  ),
                                  Text(
                                    '${s.change.abs()}%',
                                    style: PNTypography.caption2Medium.copyWith(
                                      color: s.change < 0 ? _inText(context) : context.pn.colors.amberText,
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
        );
    }
  }
}

class _FlowBar extends StatelessWidget {
  const _FlowBar({required this.label, required this.value, required this.max, required this.color, this.thin = false});

  final String label;
  final double value;
  final double max;
  final Color color;
  final bool thin;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: thin ? 5 : 9,
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: c.isDark ? Colors.white.withValues(alpha: .1) : c.track)),
            FractionallySizedBox(
              widthFactor: max <= 0 ? 0 : (value / max).clamp(0, 1),
              heightFactor: 1,
              child: ColoredBox(color: color),
            ),
          ],
        ),
      ),
    );
    final amount = Text(pnTakaShort(value), style: PNTypography.caption1Semi.copyWith(color: c.textPrimary));
    final name = Text(label, style: PNTypography.caption2Medium.copyWith(color: c.textSecondary));
    if (thin) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [name, const Spacer(), amount]),
          const SizedBox(height: 3),
          bar,
        ],
      );
    }
    return Row(
      children: [
        SizedBox(width: 30, child: name),
        Expanded(child: bar),
        const SizedBox(width: 10),
        SizedBox(
          width: 58,
          child: Align(alignment: Alignment.centerRight, child: amount),
        ),
      ],
    );
  }
}

class _MonthBars extends StatelessWidget {
  const _MonthBars({required this.selected, required this.onSelect});
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final max = mockFlowMonths.fold<double>(0, (s, m) => [s, m.inflow, m.outflow].reduce((a, b) => a > b ? a : b));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < mockFlowMonths.length; i++)
          Expanded(
            child: PNPressable(
              onTap: () => onSelect(i),
              scale: .96,
              semanticLabel:
                  '${mockFlowMonths[i].label}: in ${pnTakaShort(mockFlowMonths[i].inflow)}, '
                  'out ${pnTakaShort(mockFlowMonths[i].outflow)}',
              child: AnimatedContainer(
                duration: PNMotion.fast,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
                decoration: BoxDecoration(
                  color: i == selected ? Colors.white.withValues(alpha: c.isDark ? .1 : .5) : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _Bar(fraction: mockFlowMonths[i].inflow / max, color: _inBar(context), dim: i != selected),
                          const SizedBox(width: 3),
                          _Bar(fraction: mockFlowMonths[i].outflow / max, color: flowOut, dim: i != selected),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      mockFlowMonths[i].label,
                      style: PNTypography.caption3.copyWith(
                        color: i == selected ? c.textPrimary : c.textSecondary,
                        fontWeight: i == selected ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.fraction, required this.color, required this.dim});
  final double fraction;
  final Color color;
  final bool dim;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    heightFactor: fraction.clamp(.04, 1),
    child: Container(
      width: 8,
      decoration: BoxDecoration(
        color: dim ? color.withValues(alpha: .45) : color,
        borderRadius: BorderRadius.circular(3),
      ),
    ),
  );
}

// ───────────────────────────── Savings ─────────────────────────────

/// Savings, from the customer's own savings (FD, Fixed DPS, Flexi DPS).
/// S: the total (hidden until the eye), the interest so far and how many
/// payments are due. M: "My Savings", the most urgent savings and the one
/// action it needs (Pay now, otherwise View). L: the total, the top
/// three savings and Start a Deposit. With none: Start saving (the hub).
/// The body opens My Savings; a savings opens its detail.
class SavingsWidget extends StatefulWidget {
  const SavingsWidget({super.key, required this.size, required this.hooks, this.book});

  final TileSize size;
  final WidgetHooks hooks;

  /// Defaults to the app's [savingsBook].
  final SavingsBook? book;

  @override
  State<SavingsWidget> createState() => _SavingsWidgetState();
}

class _SavingsWidgetState extends State<SavingsWidget> {
  bool _shown = false;

  SavingsBook get _book => widget.book ?? savingsBook;

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _book, builder: (context, _) => _book.hasActive ? _full(context) : _empty(context));

  void _open([String? action]) => widget.hooks.open(PNApp.savings, action);

  Widget _empty(BuildContext context) {
    final c = context.pn.colors;
    void start() => _open('Start saving');
    final best = 'Up to ${savingsRate(SavingsProduct.fd.highRate)} a year';
    if (widget.size == TileSize.s || widget.size == TileSize.icon) {
      return PNCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 14),
        onTap: start,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PNAppTile(PNApp.savings, size: 44),
            const Spacer(),
            Text('Savings', style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
            const SizedBox(height: 2),
            Text('Start saving', style: PNTypography.title.copyWith(color: c.textPrimary)),
            const SizedBox(height: 4),
            Text(best, style: PNTypography.caption2Medium.copyWith(color: c.accentWord)),
          ],
        ),
      );
    }
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      onTap: start,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _Header(t1: 'My', t2: ' Savings'),
          const Spacer(),
          Text('Start saving', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
          const SizedBox(height: 4),
          Text(
            'Put money away once, or save every month. $best.',
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
          const Spacer(),
          if (widget.size == TileSize.l)
            PNButton(label: 'Start saving', icon: PNGlyph.plus, expand: true, onPressed: start)
          else
            Align(
              alignment: Alignment.centerRight,
              child: _GlassPill(label: 'Start saving', icon: PNGlyph.plus, onTap: start),
            ),
        ],
      ),
    );
  }

  Widget _full(BuildContext context) {
    final c = context.pn.colors;
    final b = _book;
    final interest = Text(
      '+${savingsTaka(b.interestSoFar)} interest',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: PNTypography.caption2Medium.copyWith(color: c.accentWord),
    );
    Widget row(SavingsHolding h) =>
        HoldingRow(holding: h, today: b.today, compact: true, onTap: () => _open('Savings:${h.id}'));
    switch (widget.size) {
      case TileSize.s || TileSize.icon:
        final due = b.dueCount;
        return PNCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 14),
          onTap: _open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const PNAppTile(PNApp.savings, size: 44),
                  const Spacer(),
                  _Eye(shown: _shown, onTap: () => setState(() => _shown = !_shown)),
                ],
              ),
              const Spacer(),
              Text('Savings', style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
              const SizedBox(height: 2),
              Text(
                _shown ? savingsTaka(b.totalSaved) : '৳ ••••',
                style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 22),
              ),
              const SizedBox(height: 2),
              interest,
              if (due > 0)
                Text(
                  '$due payment${due == 1 ? '' : 's'} due',
                  style: PNTypography.caption2Medium.copyWith(color: context.pn.colors.amberText),
                ),
            ],
          ),
        );
      case TileSize.m:
        final h = b.active.first;
        final s = b.status(h);
        final (label, action) = switch (s) {
          // A Fixed DPS debits itself: its detail offers no pay step.
          HoldingStatus.due || HoldingStatus.overdue when h.isFlexi => ('Pay now', 'Pay now'),
          _ => ('View', 'Savings'),
        };
        return PNCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          onTap: _open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(
                t1: 'My',
                t2: ' Savings',
                trailing: Text(
                  '${b.running.length} running',
                  style: PNTypography.caption1Semi.copyWith(color: c.textSecondary),
                ),
              ),
              const Spacer(),
              row(h),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: interest),
                  _GlassPill(label: label, onTap: () => _open('$action:${h.id}')),
                ],
              ),
            ],
          ),
        );
      case TileSize.l:
        return PNCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          onTap: _open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Header(
                t1: 'My',
                t2: ' Savings',
                trailing: _SeeAll(onTap: _open),
              ),
              const SizedBox(height: 6),
              SavingsTotal(
                total: b.totalSaved,
                interest: b.interestSoFar,
                shown: _shown,
                onToggle: () => setState(() => _shown = !_shown),
                large: false,
              ),
              const Spacer(),
              for (final h in b.active.take(3)) Padding(padding: const EdgeInsets.only(bottom: 12), child: row(h)),
              const Spacer(),
              PNButton(
                label: 'Start a Deposit',
                icon: PNGlyph.plus,
                expand: true,
                onPressed: () => _open('Start a Deposit'),
              ),
            ],
          ),
        );
    }
  }
}

class _Eye extends StatelessWidget {
  const _Eye({required this.shown, required this.onTap});
  final bool shown;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    scale: .9,
    semanticLabel: shown ? 'Hide balance' : 'Show balance',
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: PNIcon(shown ? PNGlyph.eyeOff : PNGlyph.eye, size: 18, color: context.pn.colors.textSecondary),
    ),
  );
}

// ───────────────────────────── Split NOW ─────────────────────────────

/// Split NOW, from the module's own ledger so Home and Split NOW always
/// match. S: the Split NOW icon, "Split NOW" and what's coming in and going out.
/// M: the four people with the largest net, like Transfer M. L: the totals,
/// your circle as the module's solar system ("+N" bottom right), then New
/// Request and Connect. A person opens their profile; the rest Split NOW.
class CircleWidget extends StatelessWidget {
  const CircleWidget({super.key, required this.size, required this.book, required this.hooks});

  final TileSize size;
  final CircleBook book;
  final WidgetHooks hooks;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: book, builder: (context, _) => _build(context));

  Widget _build(BuildContext context) {
    final c = context.pn.colors;
    void open([String? action]) => hooks.open(PNApp.circle, action);
    void person(CirclePerson p) => open('${CircleAction.person}${p.id}');
    final comingIn = sumOf(book.comingIn);
    final goingOut = sumOf(book.goingOut);
    final name = hooks.appSettings?.profile.name ?? book.owner.name;
    final me = name.isEmpty ? 'M' : name[0].toUpperCase();
    Widget empty() => Expanded(
      child: Center(
        child: Text(
          'Connect with people you share money with.',
          textAlign: TextAlign.center,
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
      ),
    );

    switch (size) {
      case TileSize.s || TileSize.icon:
        Widget figure(String label, num v, Color tint) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Dot(tint),
                Flexible(
                  child: Text(label, maxLines: 1, style: PNTypography.caption2Medium.copyWith(color: c.textSecondary)),
                ),
              ],
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(circleTaka(v), style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
            ),
          ],
        );
        return PNCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 14),
          onTap: open,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const PNAppTile(PNApp.circle, size: 44),
                  const Spacer(),
                  _RoundGlassButton(icon: PNGlyph.arrowUpRight, label: 'Open Split NOW', onTap: open),
                ],
              ),
              const Spacer(),
              const PNAccentTitle('Split', ' NOW', compact: true),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(child: figure('Coming In', comingIn, c.kvPositive)),
                  const SizedBox(width: 8),
                  Expanded(child: figure('Going Out', goingOut, c.kvExpense)),
                ],
              ),
            ],
          ),
        );
      case TileSize.m:
        final shown = book.solar().shown.take(4).toList();
        return PNCard(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          child: Column(
            children: [
              _TransferHeader(app: PNApp.circle, onSeeAll: () => open('See all')),
              const SizedBox(height: 6),
              if (shown.isEmpty)
                empty()
              else
                // Four people fill the rest of the tile, like Transfer M.
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final size = (box.maxHeight - 36).clamp(40.0, box.maxWidth / 4 - 16);
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final s in shown)
                            Expanded(
                              child: _CircleMemberCell(person: s, size: size, onTap: () => person(s.person)),
                            ),
                          for (var i = shown.length; i < 4; i++) const Expanded(child: SizedBox()),
                        ],
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      case TileSize.l:
        return PNCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _CircleTotal(label: 'Coming In', amount: comingIn, tint: c.kvPositive),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _CircleTotal(label: 'Going Out', amount: goingOut, tint: c.kvExpense),
                  ),
                ],
              ),
              if (book.isEmpty)
                empty()
              else
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: CircleSolar(
                      book: book,
                      me: me,
                      avatar: 32,
                      you: 44,
                      small: true,
                      onPerson: person,
                      onAll: open,
                    ),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: _GlassChip(
                      label: 'New Request',
                      icon: PNGlyph.plus,
                      centered: true,
                      onTap: () => open(CircleAction.newRequest),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _GlassChip(
                      label: 'Connect',
                      icon: PNGlyph.scan,
                      centered: true,
                      onTap: () => open(CircleAction.connect),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
    }
  }
}

/// "+৳1.8k" (coming in), "−৳900" (going out) or "New", in its tone.
(String, Color) _circleNet(BuildContext context, num net) {
  final c = context.pn.colors;
  if (net > 0) return ('+${pnTakaShort(net)}', c.kvPositive);
  if (net < 0) return ('−${pnTakaShort(-net)}', c.kvExpense);
  return ('New', c.textSecondary);
}

/// Avatar, first name and their net (Circle M).
class _CircleMemberCell extends StatelessWidget {
  const _CircleMemberCell({required this.person, required this.size, required this.onTap});
  final SolarPerson person;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final (net, tint) = _circleNet(context, person.net);
    final p = person.person;
    return PNPressable(
      onTap: onTap,
      scale: .92,
      semanticLabel: '${p.firstName}, $net',
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: size + 14,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleFace(p, size: size),
              const SizedBox(height: 4),
              Text(
                p.firstName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: PNTypography.label.copyWith(color: c.textPrimary, letterSpacing: 0, fontSize: 11.5, height: 1.2),
              ),
              Text(net, maxLines: 1, style: PNTypography.caption3Semi.copyWith(color: tint)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tinted total: "Coming In ৳5,200" / "Going Out ৳1,400" (Circle L).
class _CircleTotal extends StatelessWidget {
  const _CircleTotal({required this.label, required this.amount, required this.tint});
  final String label;
  final num amount;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: c.isDark
            ? Color.alphaBlend(tint.withValues(alpha: .16), const Color(0x661A1033))
            : tint.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tint.withValues(alpha: .45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Dot(tint),
              Text(label, style: PNTypography.caption2Medium.copyWith(color: c.textPrimary)),
            ],
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(circleTaka(amount), style: PNTypography.title.copyWith(color: c.textPrimary)),
          ),
        ],
      ),
    );
  }
}

/// Small round glass button: Circle S's "↗".
class _RoundGlassButton extends StatelessWidget {
  const _RoundGlassButton({required this.icon, required this.label, required this.onTap});
  final PNGlyph icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .9,
      semanticLabel: label,
      child: PNNativeGlass(
        width: 30,
        height: 30,
        interactive: true,
        child: Center(child: PNIcon(icon, size: 14, color: c.textPrimary)),
      ),
    );
  }
}

// ───────────────────────────── Shared pieces ─────────────────────────────

/// Two-tone widget title with an optional trailing control. Without a title
/// (the label under the widget names it) the control sits on the right.
class _Header extends StatelessWidget {
  const _Header({this.t1, this.t2 = '', this.trailing});
  final String? t1;
  final String t2;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 30,
    child: Row(
      children: [
        Expanded(child: t1 == null ? const SizedBox() : PNAccentTitle(t1!, t2)),
        ?trailing,
      ],
    ),
  );
}

class _SeeAll extends StatelessWidget {
  const _SeeAll({required this.onTap, this.label = 'See all'});
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .95,
      semanticLabel: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Row(
          children: [
            Text(label, style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
            PNIcon(PNGlyph.chevronRight, size: 14, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// Fixed grid that fills its box: [columns] × [rows] equal cells.
class CellGrid extends StatelessWidget {
  const CellGrid({super.key, required this.columns, required this.rows, required this.children, this.gap = 0});
  final int columns;
  final int rows;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var r = 0; r < rows; r++) ...[
        if (r > 0) SizedBox(height: gap),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var col = 0; col < columns; col++) ...[
                if (col > 0) SizedBox(width: gap),
                Expanded(
                  child: r * columns + col < children.length
                      ? (gap > 0 ? children[r * columns + col] : Center(child: children[r * columns + col]))
                      : const SizedBox(),
                ),
              ],
            ],
          ),
        ),
      ],
    ],
  );
}

/// Liquid Glass pill (native on iOS): "+ Schedule a payment".
class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.label, required this.onTap, this.icon});
  final String label;
  final VoidCallback onTap;
  final PNGlyph? icon;

  @override
  Widget build(BuildContext context) {
    final fg = context.pn.isDark ? Colors.white : context.pn.colors.textPrimary;
    return PNPressable(
      onTap: onTap,
      scale: .94,
      semanticLabel: label,
      child: PNNativeGlass(
        height: 32,
        interactive: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[PNIcon(icon!, size: 14, color: fg, stroke: 2.4), const SizedBox(width: 4)],
              Text(label, style: PNTypography.buttonSm.copyWith(color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Small Liquid Glass chip: channels, billers, the period picker.
class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.label, this.onTap, this.chevron = false, this.icon, this.centered = false});
  final String label;
  final PNGlyph? icon;
  final VoidCallback? onTap;
  final bool chevron;

  /// Fills its width (e.g. in an Expanded) with the icon and label centred.
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .94,
      semanticLabel: label,
      child: PNNativeGlass(
        height: 28,
        interactive: true,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: icon == null ? 10 : 8),
          child: Row(
            mainAxisSize: centered ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: centered ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              if (icon != null) ...[
                PNIcon(icon!, size: 14, color: c.textPrimary.withValues(alpha: .85)),
                const SizedBox(width: 4),
              ],
              Text(label, style: PNTypography.caption2Medium.copyWith(color: c.textPrimary)),
              if (chevron) ...[const SizedBox(width: 2), PNIcon(PNGlyph.chevronDown, size: 12, color: c.textPrimary)],
            ],
          ),
        ),
      ),
    );
  }
}

/// Glass search field with a scan button inside on the right.
class _SearchField extends StatelessWidget {
  const _SearchField({required this.hint, required this.onTap, required this.onScan});
  final String hint;
  final VoidCallback onTap;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: 'Search: $hint',
      child: PNNativeGlass(
        height: 40,
        child: Row(
          children: [
            const SizedBox(width: 12),
            PNIcon(PNGlyph.search, size: 16, color: c.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              // Shrinks on a narrow tile rather than cut the hint short.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(hint, maxLines: 1, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
              ),
            ),
            PNPressable(
              onTap: onScan,
              scale: .9,
              semanticLabel: 'Scan QR',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: PNIcon(PNGlyph.scan, size: 18, color: c.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A generic app widget (apps without a dedicated design): S is the icon,
/// title and figures; M and L add the subtitle and the app's two actions.
class AppWidget extends StatelessWidget {
  const AppWidget({super.key, required this.app, required this.size, required this.open, required this.content});

  final PNApp app;
  final TileSize size;
  final OpenApp open;
  final ({String t1, String t2, String sub, List<String> actions, List<Widget> figures}) content;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final a = content;
    final small = size == TileSize.s || size == TileSize.icon;
    return PNCard(
      padding: const EdgeInsets.all(15),
      onTap: () => open(app),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PNAppTile(app, size: small ? 44 : 48),
              if (!small) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PNAccentTitle(a.t1, a.t2, large: true),
                      Text(
                        a.sub,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.35),
                      ),
                    ],
                  ),
                ),
              ] else
                const Spacer(),
              const PNGoArrow(),
            ],
          ),
          const Spacer(),
          if (small) PNAccentTitle(a.t1, a.t2),
          if (a.figures.isNotEmpty) ...[const SizedBox(height: 6), Row(children: a.figures)],
          if (small && a.figures.isEmpty)
            Text(
              a.sub,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption2.copyWith(color: c.textSecondary, fontWeight: FontWeight.w500),
            ),
          if (size == TileSize.l) ...[
            const Spacer(),
            Row(
              children: [
                for (var i = 0; i < a.actions.length && i < 2; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: i == 0
                        ? PNButton(label: a.actions[i], onPressed: () => open(app, a.actions[i]), expand: true)
                        : PNButton.secondary(
                            label: a.actions[i],
                            onPressed: () => open(app, a.actions[i]),
                            expand: true,
                          ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
