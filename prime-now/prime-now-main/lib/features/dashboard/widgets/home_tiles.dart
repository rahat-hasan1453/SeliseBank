import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import '../../business/business_mode.dart' show inBusiness;
import '../../business/business_widgets.dart';
import '../../transfer/recent_recipients.dart';
import '../../upcoming/upcoming_data.dart';
import '../data/app_catalog.dart';
import '../../card/card_state.dart';
import '../data/home_controller.dart';
import '../data/home_data_state.dart';
import '../../circle/circle_data.dart';
import 'add_money_widget.dart';
import 'first_time_widgets.dart';
import 'onboarding_header.dart' show LockBadge;
import 'home_widgets.dart';
import '../../bills/paybills_status.dart' show payBillsBook;
import '../../bills/paybills_widget.dart';
import '../../topup/topup_history.dart' show topUpHistory;
import '../../topup/topup_widget.dart';
import '../../contacts/benny_book.dart' show bennyBook;
import '../../contacts/bennys_widget.dart';
import '../../account/account_state.dart';
import '../../settings/settings_data.dart';
import '../../settings/settings_widget.dart';
import '../../feedback/feedback_data.dart' show feedbackBook;
import '../../feedback/feedback_widget.dart';
import '../../loan/loan_data.dart' show loanBook;
import '../../loan/loan_widget.dart';
import '../../wealth/wealth_widget.dart';

export 'home_widgets.dart' show OpenApp, WidgetHooks;

/// Home grid geometry, like iOS: one grid of equal cells, four to a row, and
/// every tile a whole number of them. An app icon is 1×1, a Small widget or
/// folder 2×2, a Medium 4×2, a Large 4×4. Widgets carry their name
/// underneath, like app icons, so each tile is the card plus [labelHeight].
abstract final class HomeGrid {
  static const int columns = 4;
  static const double gap = PNSpace.gridGap;
  static const double rowGap = PNSpace.gridRowGap;
  static const double iconHeight = 96;
  static const double labelGap = 7;
  static const double labelHeight = labelGap + 15;

  /// (columns, rows) a tile of size [s] covers.
  static (int, int) span(TileSize s) => switch (s) {
    TileSize.icon => (1, 1),
    TileSize.s => (2, 2),
    TileSize.m => (4, 2),
    TileSize.l => (4, 4),
  };

  static double cell(double row) => (row - gap * (columns - 1)) / columns;

  static double width(TileSize s, double row) => span(s).$1 * cell(row) + (span(s).$1 - 1) * gap;

  /// A Small tile is exactly two icon rows tall, so icons line up beside it.
  static double height(TileSize s, double row) => span(s).$2 * iconHeight + (span(s).$2 - 1) * rowGap;

  /// Where a tile at cell ([col], [gridRow]) starts.
  static Offset origin(int col, int gridRow, double row) =>
      Offset(col * (cell(row) + gap), gridRow * (iconHeight + rowGap));

  /// Places tiles of [sizes] in order, each in the first free cells that fit
  /// (reading left to right, top to bottom). So icons fill the cells beside a
  /// widget instead of leaving a hole. Returns each tile's (column, row).
  static List<(int, int)> pack(List<TileSize> sizes) {
    final taken = <List<bool>>[]; // rows of [columns] cells
    bool free(int c, int r, int w, int h) {
      if (c + w > columns) return false;
      for (var y = r; y < r + h; y++) {
        for (var x = c; x < c + w; x++) {
          if (y < taken.length && taken[y][x]) return false;
        }
      }
      return true;
    }

    final out = <(int, int)>[];
    for (final s in sizes) {
      final (w, h) = span(s);
      var placed = false;
      for (var r = 0; !placed; r++) {
        for (var c = 0; c + w <= columns && !placed; c++) {
          if (!free(c, r, w, h)) continue;
          while (taken.length < r + h) {
            taken.add(List.filled(columns, false));
          }
          for (var y = r; y < r + h; y++) {
            for (var x = c; x < c + w; x++) {
              taken[y][x] = true;
            }
          }
          out.add((c, r));
          placed = true;
        }
      }
    }
    return out;
  }

  /// Grid rows [sizes] fill once packed.
  static int rows(List<TileSize> sizes) {
    final at = pack(sizes);
    var n = 0;
    for (var i = 0; i < sizes.length; i++) {
      final end = at[i].$2 + span(sizes[i]).$2;
      if (end > n) n = end;
    }
    return n;
  }
}

/// A cell that animates to [width] × [height] while its child is laid out at
/// the final size from the first frame (no overflow mid-resize).
class AnimatedTile extends StatelessWidget {
  const AnimatedTile({super.key, required this.width, required this.height, required this.child});

  final double width;
  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: PNMotion.base,
    curve: PNMotion.press,
    width: width,
    height: height,
    child: OverflowBox(
      alignment: Alignment.topLeft,
      minWidth: width,
      maxWidth: width,
      minHeight: height,
      maxHeight: height,
      child: child,
    ),
  );
}

/// Recipients for the Transfer widget: pinned first, then most recent.
List<Recipient> transferPeople(HomeSettings s, {HomeDataState? data}) {
  final people = transferCandidates(data);
  return [
    for (final id in s.pinned) ...people.where((r) => r.id == id),
    ...people.where((r) => !s.pinned.contains(r.id)),
  ];
}

/// Who Home's Transfer widget can show (and pin): a new customer's people
/// paid so far, or everyone paid before.
List<Recipient> transferCandidates(HomeDataState? data) => data?.hasRecipients == false
    ? [
        for (final f in data!.paid)
          Recipient(name: f.name, account: f.account, color: f.color, lastAmount: f.lastAmount.toDouble()),
      ]
    : mockRecentRecipients;

/// Renders any Home item at [size] (defaults to its own). [interactive] false = preview.
class HomeItemView extends StatelessWidget {
  const HomeItemView({
    super.key,
    required this.item,
    required this.settings,
    required this.hooks,
    this.size,
    this.onOpenFolder,
    this.interactive = true,
  });

  final HomeItem item;
  final HomeSettings settings;
  final WidgetHooks hooks;
  final TileSize? size;
  final VoidCallback? onOpenFolder;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final it = item;
    final h = interactive ? hooks : WidgetHooks(open: (_, [_]) {});
    final s = size ?? it.size;
    // Null outside Home (previews in sheets): the returning customer.
    final data = HomeDataScope.maybeOf(context);
    final pre = data?.onboarding.locked ?? false;
    final Widget view = switch (it) {
      // Before the account is open: when loans unlock, nothing to do yet.
      FolderItem() when pre && isLoansFolder(it) => LoansLockedWidget(
        note: 'Unlocks $loanUnlockMonths months after opening',
      ),
      FolderItem() when data != null && !data.loanEligible && isLoansFolder(it) => LoansLockedWidget(
        onSeeHow: () => h.open(PNApp.nowadvance, 'See how'),
      ),
      FolderItem() => FolderTray(folder: it, onOpen: h.open, onOpenFolder: interactive ? onOpenFolder : null),
      ChecklistItem() => GettingStartedWidget(
        data: data ?? HomeDataState.day1(CardController(status: CardStatus.none)),
        onTask: h.checklistTask,
        onHide: h.hideChecklist,
      ),
      ShortcutsItem() => QuickActionsWidget(size: s, actions: settings.shortcuts, hooks: h),
      AppItem(:final app) when s == TileSize.icon => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Align(
          alignment: Alignment.topCenter,
          child: PNAppIcon(
            app,
            onTap: interactive ? () => h.open(app) : null,
            // At ৳0 just after opening, Add Money is the next thing to do.
            ring: app == PNApp.addmoney && data?.onboarding == OnboardingStage.orderCard
                ? context.pn.colors.accentWord
                : null,
          ),
        ),
      ),
      AppItem(:final app) => widgetFor(app, s, settings, h, data: data),
    };
    var labelled = s == TileSize.icon && it is AppItem ? view : _Labelled(label: it.widgetName, child: view);
    if (pre && isLockedBeforeAccount(it)) {
      labelled = _Locked(
        icon: s == TileSize.icon,
        onTap: h.locked == null ? null : () => h.locked!(it),
        child: labelled,
      );
    }
    return interactive ? labelled : IgnorePointer(child: labelled);
  }
}

/// A widget card with its name underneath, like an app icon's label.
class _Labelled extends StatelessWidget {
  const _Labelled({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    // Stretch: every card fills its cell, however narrow its content (the
    // Upcoming "Nothing due" state would otherwise shrink to its text).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: child),
        const SizedBox(height: HomeGrid.labelGap),
        SizedBox(
          height: HomeGrid.labelHeight - HomeGrid.labelGap,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: PNTypography.appLabel.copyWith(color: c.isDark ? Colors.white : const Color(0xFF333333)),
          ),
        ),
      ],
    );
  }
}

/// Needs an account: dimmed with a lock until it's open. Upcoming and the
/// Loans folder say when they'll start instead; Support and App NOW stay open.
bool isLockedBeforeAccount(HomeItem it) =>
    it is AppItem &&
    const {
      PNApp.transfer,
      PNApp.pay,
      PNApp.topup,
      PNApp.addmoney,
      PNApp.expenditure,
      PNApp.transactions,
      PNApp.statement,
      PNApp.savings,
      PNApp.circle,
      PNApp.family,
      PNApp.business,
      PNApp.contacts,
      PNApp.loan,
      PNApp.nowadvance,
    }.contains(it.app);

/// A locked widget or icon: dimmed to half, a lock at the top right, and
/// one tap target that says how to unlock it. Dimmed, not blurred: blur on
/// top of the glass costs too much.
class _Locked extends StatelessWidget {
  const _Locked({required this.child, required this.icon, required this.onTap});
  final Widget child;
  final bool icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: onTap != null,
    label: 'Locked',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: IgnorePointer(child: Opacity(opacity: .5, child: child)),
          ),
          Positioned(top: icon ? 0 : -6, right: icon ? 4 : -6, child: const LockBadge()),
        ],
      ),
    ),
  );
}

/// The Loans folder (NOW Advance, WeGrow), which waits for [loanUnlockMonths].
bool isLoansFolder(FolderItem f) => f.apps.any((a) => a == PNApp.nowadvance || a == PNApp.wegrow);

/// Home's clock (Upcoming's due dates, the card order). Tests fix it.
DateTime Function() homeNow = DateTime.now;

/// The widget an app shows at [size] (S/M/L). [data] picks a new customer's
/// empty states; null is the returning customer.
Widget widgetFor(PNApp app, TileSize size, HomeSettings settings, WidgetHooks hooks, {HomeDataState? data}) {
  if (inBusiness) {
    // Business only: Collections today (Merchant QR), Due soon, Transactions.
    switch (app) {
      case PNApp.collections when size != TileSize.icon:
        return CollectionsWidget(open: hooks.open);
      case PNApp.upcoming when size == TileSize.s:
        return DueSoonWidget(open: hooks.open);
      case PNApp.transactions:
        return BusinessFlowWidget(open: hooks.open);
      default:
    }
  }
  return switch (app) {
    PNApp.transfer => TransferWidget(
      size: size,
      // A new customer: only the people they've paid since.
      people: transferPeople(settings, data: data),
      hooks: hooks,
      emptyNote: switch (data?.onboarding) {
        OnboardingStage.openAccount => 'Opens with your account',
        OnboardingStage.resume => '${data?.resumeLeft ?? stepsLeft} steps away',
        _ => 'People you send money to will show up here.',
      },
    ),
    // This month, every type; rebuilds as payments are scheduled or cancelled.
    PNApp.upcoming => ListenableBuilder(
      listenable: upcomingBook,
      builder: (_, _) => UpcomingWidget(
        size: size,
        runs: upcomingBook.thisMonth,
        today: upcomingBook.today,
        hooks: hooks,
        emptyNote: (data?.onboarding.locked ?? false)
            ? 'Transfers and bills, once you’re set up'
            : 'Transfers and bills that pay themselves',
        canAdd: !(data?.onboarding.locked ?? false),
      ),
    ),
    PNApp.transactions => MoneyFlowHomeWidget(
      size: size,
      period: settings.flowPeriod,
      hooks: hooks,
      flow: data?.flow ?? FlowDataState.normal,
      firstDeposit: data?.firstDeposit ?? 0,
      canAdd: !(data?.onboarding.locked ?? false),
    ),
    PNApp.savings => SavingsWidget(size: size, hooks: hooks, book: hooks.savings),
    // Wealth Management (Business Overview): empty until money moves.
    PNApp.expenditure => WealthWidget(size: size, open: hooks.open, data: data),
    PNApp.addmoney when size == TileSize.m || size == TileSize.l => AddMoneyWidget(
      size: size,
      add: hooks.addMoney ?? ({from, amount, newSource = false}) => hooks.open(PNApp.addmoney),
    ),
    PNApp.circle => CircleWidget(size: size, book: circleBook, hooks: hooks),
    PNApp.settings => SettingsWidget(
      size: size,
      settings: hooks.appSettings ?? SettingsState(const SettingsProfile()),
      account: hooks.account ?? AccountState(),
      open: ([action]) => hooks.open(PNApp.settings, action),
    ),
    PNApp.contacts => BennysWidget(
      size: size,
      book: hooks.bennys ?? bennyBook,
      open: ([action]) => hooks.open(PNApp.contacts, action),
    ),
    PNApp.pay => PayBillsWidget(
      size: size,
      book: hooks.payBills ?? payBillsBook,
      open: ([action]) => hooks.open(PNApp.pay, action),
    ),
    PNApp.topup => TopUpWidget(
      size: size,
      history: hooks.topUps ?? topUpHistory,
      open: ([action]) => hooks.open(PNApp.topup, action),
    ),
    PNApp.loan => LoanWidget(
      size: size,
      book: hooks.loans ?? loanBook,
      open: ([action]) => hooks.open(PNApp.loan, action),
    ),
    PNApp.support => FeedbackWidget(
      size: size,
      book: hooks.feedback ?? feedbackBook,
      open: ([action]) => hooks.open(PNApp.support, action),
    ),
    _ => () {
      final a = app.content;
      return AppWidget(
        app: app,
        size: size,
        open: hooks.open,
        content: (
          t1: a.t1,
          t2: a.t2,
          sub: a.sub,
          actions: a.actions,
          figures: [
            for (var i = 0; i < a.kv.length; i++) ...[
              if (i > 0) const SizedBox(width: PNSpace.x4),
              Flexible(
                child: PNKeyValue(label: a.kv[i].label, value: a.kv[i].value, tone: a.kv[i].tone),
              ),
            ],
          ],
        ),
      );
    }(),
  };
}

/// A folder on Home (made by dropping one app icon on another, like iOS): a
/// Small, square tile of glass app cells, each with its white glyph and label.
/// The cells are always the squares of a 2×2, as in an iOS folder: with two
/// or three apps the rest stay empty, and more than four show the first four.
/// A cell is icon-sized, so it takes the short name. Tapping a cell opens that
/// app; tapping around them opens the folder.
class FolderTray extends StatelessWidget {
  const FolderTray({super.key, required this.folder, required this.onOpen, this.onOpenFolder});

  final FolderItem folder;
  final OpenApp onOpen;
  final VoidCallback? onOpenFolder;

  @override
  Widget build(BuildContext context) {
    final apps = folder.apps.take(HomeController.maxFolderPreview).toList();
    return Semantics(
      label: '${folder.name} folder, ${folder.apps.length} apps',
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: onOpenFolder,
        child: PNCard(
          padding: const EdgeInsets.all(10),
          child: CellGrid(
            columns: 2,
            rows: 2,
            gap: 8,
            children: [for (final a in apps) GlassAppCell(label: a.shortLabel, app: a, onTap: () => onOpen(a))],
          ),
        ),
      ),
    );
  }
}

/// iOS Home-screen folder icon (62px glass tile with up to 9 mini icons) —
/// used as the long-press preview of a folder.
class MiniFolder extends StatelessWidget {
  const MiniFolder({super.key, required this.apps});
  final List<PNApp> apps;

  @override
  Widget build(BuildContext context) {
    final pn = context.pn;
    return PNGlass(
      width: 62,
      height: 62,
      radius: BorderRadius.circular(18),
      color: pn.isDark ? Colors.white.withValues(alpha: .12) : Colors.white.withValues(alpha: .7),
      padding: const EdgeInsets.all(6),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [for (final a in apps.take(9)) PNGlassIcon(size: 14, child: PNAppGlyph(a, size: 14))],
      ),
    );
  }
}
