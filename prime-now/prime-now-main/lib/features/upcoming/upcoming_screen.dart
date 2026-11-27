import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../bills/bill_data.dart' show SavedBiller, mockSavedBillers;
import '../bills/bill_pay_screen.dart';
import '../bills/otp_sheet.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton, showGlassSheet;
import '../onboarding/onboarding_ui.dart' show ChoiceList, ObDock, ObLabel;
import '../transfer/done_step.dart' show ResultBrandRow, shareReceiptImage;
import '../transfer/flow_ui.dart';
import '../transfer/pin_sheet.dart';
import '../transfer/transfer_data.dart' show Favorite, mockFavorites, mockRecent;
import '../transfer/transfer_screen.dart';
import 'upcoming_data.dart';
import 'when_rows.dart';
import '../../brand/brand_config.dart';

/// What Upcoming Payments opens on, past the list.
sealed class UpcomingIntent {
  const UpcomingIntent();
}

/// "What do you want to schedule?" (the empty Home widget's Schedule a payment).
class OpenAdd extends UpcomingIntent {
  const OpenAdd();
}

/// One payment's details (the day-before notice).
class OpenDetails extends UpcomingIntent {
  const OpenDetails(this.id, this.date);
  final String id;
  final DateTime date;
}

/// Activities, and optionally one entry in it (the failed and paid notices).
class OpenActivities extends UpcomingIntent {
  const OpenActivities([this.entry]);
  final Activity? entry;
}

/// Opens Upcoming Payments with the modules' slide up. [ring] is a payment
/// just scheduled elsewhere (a success screen's See Upcoming Payments).
/// [navigator]: push there instead of [context]'s (a notice tapped after
/// the screen that showed it has gone).
Future<void> openUpcomingPayments(
  BuildContext context, {
  UpcomingBook? book,
  UpcomingIntent? intent,
  String? ring,
  String fromAccount = '290122309621',
  VoidCallback? onAddMoney,
  List<Favorite> favorites = mockFavorites,
  List<Favorite> recent = mockRecent,
  NavigatorState? navigator,
}) => (navigator ?? Navigator.of(context)).push(
  PageRouteBuilder<void>(
    transitionDuration: PNMotion.sheetIn,
    reverseTransitionDuration: PNMotion.base,
    pageBuilder: (_, a, _) => SlideTransition(
      position: Tween(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
      child: UpcomingScreen(
        book: book ?? upcomingBook,
        intent: intent,
        ring: ring,
        fromAccount: fromAccount,
        onAddMoney: onAddMoney,
        favorites: favorites,
        recent: recent,
      ),
    ),
  ),
);

/// Upcoming Payments: what's set to pay automatically, one glass card per
/// payment under how-soon sections, with the month's total above. Tap a card
/// for its details (Edit, Cancel); the clock opens Activities (what already
/// ran). "+ Schedule a payment" runs the existing Transfer or Pay Bill
/// questions with one more: "When should it go?".
class UpcomingScreen extends StatefulWidget {
  const UpcomingScreen({
    super.key,
    required this.book,
    this.intent,
    this.ring,
    this.fromAccount = '290122309621',
    this.onAddMoney,
    this.favorites = mockFavorites,
    this.recent = mockRecent,
  });

  final UpcomingBook book;

  /// Schedule Transfer's people, as Home's Transfer has them (a new
  /// customer: only who they've paid).
  final List<Favorite> favorites;
  final List<Favorite> recent;
  final UpcomingIntent? intent;
  final String? ring;
  final String fromAccount;

  /// The failed payment's inline Add Money link.
  final VoidCallback? onAddMoney;

  @override
  State<UpcomingScreen> createState() => _UpcomingScreenState();
}

class _UpcomingScreenState extends State<UpcomingScreen> {
  UpcomingBook get book => widget.book;

  PayKind? _kind;
  UpcomingPeriod _period = UpcomingPeriod.month;
  final _freshKey = GlobalKey();

  /// Only the card just scheduled or edited is ringed (in this visit).
  String? _ring;

  @override
  void initState() {
    super.initState();
    _ring = widget.ring;
    if (_ring case final id?) _showFresh(id);
    final intent = widget.intent;
    if (intent != null) WidgetsBinding.instance.addPostFrameCallback((_) => _handle(intent));
  }

  void _handle(UpcomingIntent intent) {
    if (!mounted) return;
    switch (intent) {
      case OpenAdd():
        _add();
      case OpenDetails(:final id, :final date):
        if (book.byId(id) case final p?) _details((payment: p, date: date));
      case OpenActivities(:final entry):
        _activities(open: entry);
    }
  }

  /// Keep the period unless the new one's first date is outside it; then
  /// widen to This month or Next 6 months. Then scroll it into view.
  void _showFresh(String id) {
    final p = book.byId(id);
    if (p == null) return;
    final first = p.nextFrom(book.today) ?? p.start;
    _kind = null;
    if (first.isAfter(_period.endFrom(book.today))) {
      _period = first.isAfter(UpcomingPeriod.month.endFrom(book.today))
          ? UpcomingPeriod.sixMonths
          : UpcomingPeriod.month;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _freshKey.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: .3, duration: PNMotion.base);
    });
  }

  void _ringed(String id) => setState(() {
    _ring = id;
    _showFresh(id);
  });

  // ── Scheduling ──

  /// "What do you want to schedule?": a transfer or a bill.
  Future<void> _add() async {
    final kind = await showGlassSheet<PayKind>(context, builder: (_) => const _AddSheet());
    if (kind == null || !mounted) return;
    final id = await Navigator.of(context).push<String>(
      PageRouteBuilder(
        transitionDuration: PNMotion.sheetIn,
        reverseTransitionDuration: PNMotion.base,
        pageBuilder: (_, a, _) => SlideTransition(
          position: Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
          child: kind == PayKind.transfer
              ? TransferScreen(
                  scheduleInto: book,
                  fromAccount: widget.fromAccount,
                  favorites: widget.favorites,
                  recent: widget.recent,
                )
              : BillPayScreen(
                  scheduleInto: book,
                  fromAccount: widget.fromAccount,
                  // Day 1 (Home has no bills): no favourites or history yet.
                  saved: book.showSeed ? mockSavedBillers : const [],
                  recent: book.showSeed ? null : const [],
                ),
        ),
      ),
    );
    if (id != null && mounted) _ringed(id);
  }

  // ── Details, Cancel, Edit ──

  Future<void> _details(PaymentRun run) async {
    final r = await showGlassSheet<String>(
      context,
      builder: (_) => _DetailsSheet(book: book, run: run),
    );
    if (!mounted) return;
    switch (r) {
      case 'cancelled':
        final p = run.payment;
        book.cancel(p.id);
        HapticFeedback.mediumImpact();
        showPNToast(context, p.repeats ? 'Schedule stopped' : 'Payment cancelled');
      case 'saved':
        _ringed(run.payment.id);
        showPNToast(context, 'Changes saved');
    }
  }

  // ── Activities ──

  Future<void> _activities({Activity? open}) async {
    book.markSeen();
    final a = await showGlassSheet<Activity>(
      context,
      tall: true,
      builder: (_) => _ActivitiesSheet(book: book, open: open, onAddMoney: widget.onAddMoney),
    );
    if (a != null && mounted) _payNow(a);
  }

  /// Pay it now: the existing Transfer or Pay Bill, with who and how much
  /// filled in. Once it's paid, the entry says Paid ("you paid it").
  void _payNow(Activity a) {
    final p = a.payment;
    final Widget screen;
    if (p.kind == PayKind.transfer) {
      screen = TransferScreen(
        fromAccount: widget.fromAccount,
        to: Favorite(
          name: p.name,
          account: p.account ?? '',
          bank: p.bank ?? '${Brand.bank}',
          color: p.color ?? const Color(0xFFB9A7FF),
          lastAmount: p.amount,
        ),
        amount: p.amount,
        onSent: (_) => book.paidByYou(a),
      );
    } else {
      screen = BillPayScreen(
        fromAccount: widget.fromAccount,
        start: p.billerId == null ? null : SavedBiller(nickname: p.name, billerId: p.billerId!, values: p.billerValues),
        amount: p.amount,
        onPaid: (_, _) => book.paidByYou(a),
      );
    }
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: PNMotion.sheetIn,
        reverseTransitionDuration: PNMotion.base,
        pageBuilder: (_, an, _) => SlideTransition(
          position: Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: an, curve: PNMotion.sheet)),
          child: screen,
        ),
      ),
    );
  }

  // ── Period, demo ──

  Future<void> _pickPeriod() async {
    final p = await showGlassSheet<UpcomingPeriod>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHead('Show payments for'),
          ChoiceList<UpcomingPeriod>(
            current: _period,
            items: [for (final x in UpcomingPeriod.values) (value: x, title: x.label, line: null, tag: null)],
            onPick: (x) => popIfCurrent(ctx, x),
          ),
        ],
      ),
    );
    if (p != null && mounted) setState(() => _period = p);
  }

  Future<void> _demo() async {
    final notice = await showGlassSheet<UpcomingNotice>(context, builder: (_) => _DemoSheet(book: book));
    if (notice == null || !mounted) return;
    // A notice arrives as a push, so it shows over Home.
    final nav = Navigator.of(context);
    final overlay = Overlay.of(context, rootOverlay: true);
    final w = widget;
    popIfCurrent(context);
    showUpcomingNotice(
      overlay,
      nav,
      notice,
      book: book,
      fromAccount: w.fromAccount,
      onAddMoney: w.onAddMoney,
      favorites: w.favorites,
      recent: w.recent,
    );
  }

  // ── Build ──

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Scaffold(
      backgroundColor: c.canvas,
      body: Stack(
        children: [
          const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
          SafeArea(
            bottom: false,
            child: ListenableBuilder(
              listenable: book,
              builder: (context, _) {
                final nothing = book.schedules.isEmpty;
                return Column(
                  children: [
                    FlowHeader(
                      title: 'Upcoming',
                      accent: ' Payments',
                      onClose: () => popIfCurrent(context),
                      // Demo only: hold the title.
                      onTitleHold: _demo,
                      trailing: _ActivitiesButton(dot: book.failedUnseen, onTap: () => _activities()),
                    ),
                    Expanded(child: nothing ? const _NothingScheduled() : _list(context)),
                    ObDock(primary: nothing ? 'Schedule a payment' : '+ Schedule a payment', onPrimary: _add),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(BuildContext context) {
    final c = context.pn.colors;
    final runs = book.due(kind: _kind, period: _period);
    final total = book.totalOf(runs);
    final transfers = runs.where((r) => r.payment.kind == PayKind.transfer).toList();
    final bills = runs.where((r) => r.payment.kind == PayKind.bill).toList();
    final today = book.today;

    final sections = <Widget>[];
    String? last;
    for (final r in runs) {
      final s = sectionOf(r.date, today);
      if (s != last) {
        final same = runs.where((x) => sectionOf(x.date, today) == s).toList();
        sections.add(
          _SectionLabel(label: s, trailing: same.length > 1 ? '${same.length} · ${taka(book.totalOf(same))}' : null),
        );
        last = s;
      }
      final fresh = r.payment.id == _ring && !sections.any((w) => w.key == _freshKey);
      sections.add(
        Padding(
          key: fresh ? _freshKey : null,
          padding: const EdgeInsets.only(bottom: 10),
          child: PaymentCard(run: r, today: today, ringed: r.payment.id == _ring, onTap: () => _details(r)),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(PNSpace.edge, 10, PNSpace.edge, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('To pay ${_period.phrase}', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
          const SizedBox(height: 2),
          Text(
            taka(total),
            style: PNTypography.amountXL.copyWith(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w700),
          ),
          Text(
            '${runs.length} payment${runs.length == 1 ? '' : 's'} · from ${book.from}',
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
          if (_kind == null && total > 0) ...[
            const SizedBox(height: 12),
            _SplitBar(transfers: book.totalOf(transfers), bills: book.totalOf(bills)),
            const SizedBox(height: 8),
            Row(
              children: [
                _Legend(color: _transferColor, label: 'Transfers (${transfers.length})'),
                const SizedBox(width: 14),
                _Legend(color: _billColor, label: 'Bills (${bills.length})'),
              ],
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: PNTabTrack<PayKind?>(
                  value: _kind,
                  onChanged: (k) => setState(() => _kind = k),
                  items: const [
                    (value: null, label: 'All', count: null),
                    (value: PayKind.transfer, label: 'Transfers', count: null),
                    (value: PayKind.bill, label: 'Bills', count: null),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _PeriodPill(label: _period.label, onTap: _pickPeriod),
            ],
          ),
          const SizedBox(height: 6),
          // Only the list changes with a filter: a quick fade, nothing re-animates.
          AnimatedSwitcher(
            duration: PNMotion.fast,
            child: KeyedSubtree(
              key: ValueKey((_kind, _period)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: runs.isEmpty
                    ? [
                        Padding(
                          padding: const EdgeInsets.only(top: 30),
                          child: Text(
                            'Nothing due ${_period.phrase}.',
                            textAlign: TextAlign.center,
                            style: PNTypography.caption1.copyWith(color: c.textSecondary),
                          ),
                        ),
                      ]
                    : sections,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// The split bar sits on the violet glow: white and a clear cyan read on it
// (violet didn't), each on a dark track.
const _transferColor = Color(0xFFFFFFFF);
const _billColor = Color(0xFF5FD3F0);
const _ringColor = Color(0xA6B4EC98);
const _paidColor = Color(0xFFB4EC98);
const _failedColor = Color(0xFFFF9A9D);

// ───────────────────────────── List parts ─────────────────────────────

class _ActivitiesButton extends StatelessWidget {
  const _ActivitiesButton({required this.dot, required this.onTap});
  final bool dot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: dot ? 'Activities, a payment failed' : 'Activities',
    button: true,
    excludeSemantics: true,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        GlassCircleButton(icon: PNGlyph.history, label: 'Activities', size: 44, onTap: onTap),
        if (dot)
          Positioned(
            right: 6,
            top: 6,
            child: IgnorePointer(
              child: Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _failedColor,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _SplitBar extends StatelessWidget {
  const _SplitBar({required this.transfers, required this.bills});
  final int transfers;
  final int bills;

  @override
  Widget build(BuildContext context) {
    Widget part(int flex, Color color) => Expanded(
      flex: flex,
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
        child: const SizedBox.expand(),
      ),
    );
    return Container(
      height: 10,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        color: Colors.black.withValues(alpha: .28),
        border: Border.all(color: Colors.white.withValues(alpha: .1)),
      ),
      child: Row(
        spacing: 2,
        children: [if (transfers > 0) part(transfers, _transferColor), if (bills > 0) part(bills, _billColor)],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
      const SizedBox(width: 6),
      Text(label, style: PNTypography.caption2.copyWith(color: context.pn.colors.textSecondary)),
    ],
  );
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .96,
      semanticLabel: 'Show payments for $label',
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: Colors.white.withValues(alpha: c.isDark ? .1 : .5),
          border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .2 : .7)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
            const SizedBox(width: 4),
            PNIcon(PNGlyph.chevronDown, size: 14, color: c.textPrimary),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label, this.trailing});
  final String label;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final style = PNTypography.caption2Medium.copyWith(
      color: context.pn.colors.textSecondary,
      letterSpacing: 1.2,
      fontSize: 11,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
      child: Row(
        children: [
          Expanded(child: Text(label.toUpperCase(), style: style)),
          if (trailing != null) Text(trailing!, style: style.copyWith(letterSpacing: 0)),
        ],
      ),
    );
  }
}

/// A payment's mark: a transfer's initials on its pastel disc, a bill's glyph
/// on a glass tile; each with a small badge saying which it is.
class PaymentMark extends StatelessWidget {
  const PaymentMark(this.payment, {super.key, this.size = 38});
  final ScheduledPayment payment;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = payment;
    final transfer = p.kind == PayKind.transfer;
    final badge = size * .42;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (transfer)
            Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: p.color ?? const Color(0xFFD7C4FF),
                border: Border.all(color: Colors.white.withValues(alpha: .5), width: 1.5),
              ),
              child: Text(
                p.initials ?? p.name.characters.first.toUpperCase(),
                style: PNTypography.caption1Semi.copyWith(color: PNPalette.ink, fontSize: size * .3),
              ),
            )
          else
            PNGlassIcon(
              size: size,
              child: PNGlyphMark(svgBody: p.glyph.body, size: size * .46),
            ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: badge,
              height: badge,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF5B3FC4),
                border: Border.all(color: Colors.white.withValues(alpha: .85), width: 1.2),
              ),
              child: Center(
                child: PNIcon(transfer ? PNGlyph.exchange : PNGlyph.fileText, size: badge * .58, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One payment on one date: who and how much, where it goes, when and how often.
class PaymentCard extends StatelessWidget {
  const PaymentCard({super.key, required this.run, required this.today, required this.onTap, this.ringed = false});
  final PaymentRun run;
  final DateTime today;
  final VoidCallback onTap;

  /// Just scheduled or edited: a green ring.
  final bool ringed;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final p = run.payment;
    final d = run.date;
    final rel = relativeDay(d, today);
    final when = '$rel, ${p.time}';
    final freq = p.repeat == null ? 'Once' : '${p.repeat!.short}${p.end != null ? ' · ${p.nth(d)} of ${p.total}' : ''}';
    final spoken = [
      p.name,
      taka(p.amount),
      p.kind == PayKind.transfer ? 'transfer' : 'bill payment',
      '${weekdayLong(d)} ${d.day} ${monthNamesLong[d.month - 1]} ${p.time}',
      p.repeat == null ? 'once' : p.repeat!.short.toLowerCase(),
      if (p.end != null) 'payment ${p.nth(d)} of ${p.total}',
    ].join(', ');
    final small = PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12);
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: spoken,
      child: AnimatedContainer(
        duration: PNMotion.base,
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: ringed ? _ringColor : Colors.transparent, width: 1.6),
        ),
        child: PNGlass(
          radius: BorderRadius.circular(22),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PaymentMark(p),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              taka(p.amount),
                              style: PNTypography.bodySemi.copyWith(color: Colors.white, fontSize: 15),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text('${p.kind.label} · ${p.sub}', maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
              const SizedBox(height: 8),
              Row(
                children: [
                  PNIcon(PNGlyph.calendar, size: 13, color: c.textSecondary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(when, style: PNTypography.caption2Medium.copyWith(color: c.textPrimary, fontSize: 12)),
                  ),
                  if (p.repeat != null) ...[
                    PNIcon(PNGlyph.repeat, size: 12, color: c.textSecondary),
                    const SizedBox(width: 5),
                  ],
                  Text(freq, style: PNTypography.caption2Medium.copyWith(color: c.textPrimary, fontSize: 12)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nothing scheduled at all.
class _NothingScheduled extends StatelessWidget {
  const _NothingScheduled();

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PNGlassIcon(size: 60, child: PNGlyphMark(svgBody: PNGlyph.calendar.body, size: 26)),
            const SizedBox(height: 18),
            Text('Nothing scheduled yet', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
            const SizedBox(height: 8),
            Text(
              'Schedule a transfer or a bill once, or to repeat. It pays automatically on the day, so you don’t '
              'have to remember.',
              textAlign: TextAlign.center,
              style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── Sheets ─────────────────────────────

/// "What do you want to schedule?": a transfer or a bill.
class _AddSheet extends StatelessWidget {
  const _AddSheet();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SheetHead('What do you want to schedule?', subtitle: 'It pays automatically on the day you pick.'),
      GroupedRows(
        rows: [
          (
            id: 'transfer',
            glyph: PNGlyph.exchange,
            label: 'A transfer',
            value: '',
            onTap: () => popIfCurrent(context, PayKind.transfer),
          ),
          (
            id: 'bill',
            glyph: PNGlyph.fileText,
            label: 'A bill',
            value: '',
            onTap: () => popIfCurrent(context, PayKind.bill),
          ),
        ],
        lines: const {
          'transfer': 'To a Benny, an account or a wallet',
          'bill': 'Electricity, internet, credit card and more',
        },
      ),
    ],
  );
}

/// Label left (muted), value right.
class _Kv extends StatelessWidget {
  const _Kv(this.label, this.value, {this.detail});
  final String label;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  textAlign: TextAlign.right,
                  style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13),
                ),
                if (detail != null)
                  Text(
                    detail!,
                    textAlign: TextAlign.right,
                    style: PNTypography.caption2.copyWith(color: c.textSecondary),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KvBox extends StatelessWidget {
  const _KvBox(this.rows, {this.receipt = false});
  final List<_Kv> rows;

  /// A payment's result: the receipt header (the NOW mark) leads, as on every result.
  final bool receipt;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white.withValues(alpha: c.isDark ? .07 : .45),
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .14 : .7)),
      ),
      child: Column(
        children: [
          // The rows' own 14pt inset, so the header lines up with them.
          if (receipt) const Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: ResultBrandRow()),
          for (final (i, r) in rows.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .07)),
            r,
          ],
        ],
      ),
    );
  }
}

/// An info glyph and a line ("Nothing leaves your account today…"), with
/// an optional inline link after it.
class UpcomingNote extends StatelessWidget {
  const UpcomingNote(this.text, {super.key, this.link, this.onLink});
  final String text;
  final String? link;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final style = PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.4);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: PNIcon(PNGlyph.info, size: 14, color: c.textSecondary),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: link == null
              ? Text(text, style: style)
              : Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('$text ', style: style),
                    PNPressable(
                      onTap: onLink,
                      scale: .96,
                      semanticLabel: link,
                      child: Text(
                        link!,
                        style: style.copyWith(
                          color: c.textPrimary,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                          decorationColor: c.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// A solid red button (Cancel payment, Stop schedule).
class _RedButton extends StatelessWidget {
  const _RedButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    scale: .97,
    semanticLabel: label,
    child: Container(
      height: 52,
      alignment: Alignment.center,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(26), color: const Color(0xFFE5484D)),
      child: Text(label, style: PNTypography.bodySemi.copyWith(color: Colors.white)),
    ),
  );
}

/// The facts about one payment, then Edit or Cancel. Pops 'cancelled' or
/// 'saved' when one of those finished.
class _DetailsSheet extends StatelessWidget {
  const _DetailsSheet({required this.book, required this.run});
  final UpcomingBook book;
  final PaymentRun run;

  Future<void> _cancel(BuildContext context) async {
    final ok = await showStackedSheet<bool>(context, (_) => _CancelSheet(run: run));
    if (ok == true && context.mounted) popIfCurrent(context, 'cancelled');
  }

  Future<void> _edit(BuildContext context) async {
    final saved = await showStackedSheet<bool>(context, (_) => _EditSheet(book: book, run: run), tall: true);
    if (saved == true && context.mounted) popIfCurrent(context, 'saved');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final p = run.payment;
    final d = run.date;
    final lead = p.repeat == null
        ? 'Pays on'
        : p.end != null
        ? 'Payment ${p.nth(d)} of ${p.total}'
        : 'Next payment';
    final ends = p.repeat == null
        ? null
        : p.end == null
        ? 'When you stop it'
        : dayOf(d) == dayOf(p.end!) || p.leftFrom(d) <= 1
        ? '${dayMonthYear(p.end!)} · this is the last one'
        : '${dayMonthYear(p.end!)} · ${p.leftFrom(d)} payments left';
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            PaymentMark(p, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 17)),
                  Text(
                    '${p.kind == PayKind.transfer ? 'Transfer' : 'Bill payment'} · pays automatically',
                    style: PNTypography.caption1.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          taka(p.amount),
          style: PNTypography.amountXL.copyWith(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(lead, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: Colors.white.withValues(alpha: c.isDark ? .1 : .5),
              border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .18 : .7)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PNIcon(PNGlyph.calendar, size: 13, color: c.textPrimary),
                const SizedBox(width: 6),
                Text(
                  '${relativeDay(d, book.today)} · ${p.time}',
                  style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _KvBox([
          _Kv('From', book.from),
          _Kv('To', p.name, detail: p.sub),
          _Kv('Repeats', p.repeatsText),
          if (ends != null) _Kv('Ends', ends),
          if (p.speed != null) _Kv('Speed', p.speed!),
          _Kv('Charges', p.charge > 0 ? '${taka(p.charge)}${p.repeats ? ' each time' : ''}' : 'Free'),
          if (p.note != null && p.note!.isNotEmpty) _Kv('Note', p.note!),
        ]),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: PNButton.secondary(label: 'Edit', expand: true, onPressed: () => _edit(context)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PNButton.danger(label: 'Cancel', expand: true, onPressed: () => _cancel(context)),
            ),
          ],
        ),
      ],
    );
  }
}

/// One question: a one-off is cancelled; a repeating one stops.
class _CancelSheet extends StatelessWidget {
  const _CancelSheet({required this.run});
  final PaymentRun run;

  @override
  Widget build(BuildContext context) {
    final p = run.payment;
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          p.repeats ? 'Stop this schedule?' : 'Cancel this payment?',
          style: PNTypography.titleL.copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: 6),
        Text(
          p.repeats
              ? 'No more payments to ${p.name}. Payments already made aren’t affected.'
              : '${taka(p.amount)} to ${p.name} on ${dayMonth(run.date)} won’t be paid.',
          style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 16),
        _RedButton(label: p.repeats ? 'Stop schedule' : 'Cancel payment', onTap: () => popIfCurrent(context, true)),
        PNTextButton(label: 'Keep it', onTap: () => popIfCurrent(context, false)),
      ],
    );
  }
}

/// The same check as paying now: the mPIN, then the code when paying now
/// would ask for it ([code]: a bill at or over the threshold, or a card).
Future<bool> confirmScheduleCheck(
  BuildContext context,
  int amount, {
  bool code = false,
  String verb = 'schedule',
}) async {
  final pin = await showPinSheet(context, amount: amount, verb: verb);
  if (pin != true || !context.mounted) return false;
  if (code) {
    final otp = await showOtpSheet(context);
    if (otp != true) return false;
  }
  return true;
}

/// Edit Schedule: Amount, Note, Next payment, Time, Repeats, Ends. Who it
/// goes to can't change. Save stays off until something does; then the
/// same check as paying, and the series moves from the new next date.
class _EditSheet extends StatefulWidget {
  const _EditSheet({required this.book, required this.run});
  final UpcomingBook book;
  final PaymentRun run;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  ScheduledPayment get p => widget.run.payment;
  late final WhenDraft _was = WhenDraft.of(p, widget.run.date);
  late WhenDraft _when = _was;
  late int _amount = p.amount;
  late String _note = p.note ?? '';
  bool _busy = false;

  bool get _dirty => _when != _was || _amount != p.amount || _note != (p.note ?? '');

  Future<void> _editAmount() async {
    final v = await showStackedSheet<int>(
      context,
      (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHead('Amount'),
          AmountEntry(
            balance: 0,
            initial: _amount,
            quick: const [],
            line: (_) => (text: 'Each payment', warn: false),
            onContinue: (v) => popIfCurrent(ctx, v),
          ),
        ],
      ),
    );
    if (v != null && mounted) setState(() => _amount = v);
  }

  Future<void> _editNote() async {
    final v = await showStackedSheet<String>(context, (_) => _NoteSheet(initial: _note));
    if (v != null && mounted) setState(() => _note = v.trim());
  }

  Future<void> _save() async {
    if (_busy) return;
    if (_when.inPast(widget.book.now)) {
      showPNToast(context, 'Pick a time later than now');
      return;
    }
    _busy = true;
    final ok = await confirmScheduleCheck(context, _amount, code: billNeedsCode(p, _amount), verb: 'confirm');
    _busy = false;
    if (!ok || !mounted) return;
    widget.book.update(
      p.copyWith(
        amount: _amount,
        start: _when.date,
        hour: _when.hour,
        minute: _when.minute,
        repeat: () => _when.repeat,
        end: () => _when.end,
        note: () => _note.isEmpty ? null : _note,
      ),
    );
    popIfCurrent(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHead('Edit Schedule'),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Banner(payment: p, title: p.name, line: p.sub),
                const SizedBox(height: 12),
                WhenRows(
                  draft: _when,
                  today: widget.book.today,
                  editing: true,
                  onChanged: (w) => setState(() => _when = w),
                  before: [
                    (id: 'amount', glyph: PNGlyph.send, label: 'Amount', value: taka(_amount), onTap: _editAmount),
                    (
                      id: 'note',
                      glyph: PNGlyph.edit,
                      label: 'Note',
                      value: _note.isEmpty ? 'None' : _note,
                      onTap: _editNote,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const UpcomingNote('To pay someone else, stop this one and schedule a new one.'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        PNButton(label: 'Save changes', expand: true, onPressed: _dirty ? _save : null),
      ],
    );
  }
}

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.initial});
  final String initial;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SheetHead('Note'),
        PNNativeGlass(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: TextField(
                key: const ValueKey('edit-note'),
                controller: _text,
                autofocus: true,
                maxLength: 60,
                textInputAction: TextInputAction.done,
                style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 16),
                decoration: InputDecoration.collapsed(
                  hintText: 'Add a note',
                  hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 16),
                ).copyWith(counterText: ''),
                onSubmitted: (v) => popIfCurrent(context, v),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        PNButton(label: 'Done', expand: true, onPressed: () => popIfCurrent(context, _text.text)),
      ],
    );
  }
}

/// Who it goes to, on a plain (not glass) band: mark, a title, one line.
class _Banner extends StatelessWidget {
  const _Banner({required this.payment, required this.title, required this.line});
  final ScheduledPayment payment;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) => ScheduleBanner(mark: PaymentMark(payment), title: title, line: line);
}

/// A band at the top of a scheduling sheet: who and how much.
class ScheduleBanner extends StatelessWidget {
  const ScheduleBanner({super.key, required this.mark, required this.title, required this.line});
  final Widget mark;
  final String title;
  final String line;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.black.withValues(alpha: c.isDark ? .18 : .05),
      ),
      child: Row(
        children: [
          mark,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                Text(
                  line,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── Activities ─────────────────────────────

/// What already ran: Paid, Failed or Cancelled, by month. A tap stacks the
/// entry; Pay it now pops the failed entry (the screen opens the flow).
class _ActivitiesSheet extends StatefulWidget {
  const _ActivitiesSheet({required this.book, this.open, this.onAddMoney});
  final UpcomingBook book;
  final Activity? open;
  final VoidCallback? onAddMoney;

  @override
  State<_ActivitiesSheet> createState() => _ActivitiesSheetState();
}

class _ActivitiesSheetState extends State<_ActivitiesSheet> {
  PayKind? _kind;

  @override
  void initState() {
    super.initState();
    if (widget.open case final a?) WidgetsBinding.instance.addPostFrameCallback((_) => _entry(a));
  }

  Future<void> _entry(Activity a) async {
    if (!mounted) return;
    final pay = await showStackedSheet<bool>(
      context,
      (_) => _ActivitySheet(book: widget.book, entry: a, onAddMoney: widget.onAddMoney),
    );
    if (pay == true && mounted) popIfCurrent(context, a);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return ListenableBuilder(
      listenable: widget.book,
      builder: (context, _) {
        final all = widget.book.history(kind: _kind);
        final groups = <Widget>[];
        String? last;
        var rows = <Activity>[];
        void flush() {
          final label = last;
          if (label == null) return;
          groups
            ..add(_SectionLabel(label: label))
            ..add(_ActivityGroup(rows: rows, onTap: _entry));
        }

        for (final a in all) {
          final g = a.justNow ? 'Just now' : '${monthNamesLong[a.date.month - 1]} ${a.date.year}';
          if (g != last) {
            flush();
            last = g;
            rows = [];
          }
          rows.add(a);
        }
        flush();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHead('Activities', subtitle: 'Scheduled payments that already ran. Kept for 12 months.'),
            PNTabTrack<PayKind?>(
              value: _kind,
              onChanged: (k) => setState(() => _kind = k),
              items: const [
                (value: null, label: 'All', count: null),
                (value: PayKind.transfer, label: 'Transfers', count: null),
                (value: PayKind.bill, label: 'Bills', count: null),
              ],
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: PNMotion.fast,
                child: ListView(
                  key: ValueKey(_kind),
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  children: groups.isEmpty
                      ? [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 30),
                            child: Text(
                              'Nothing has run yet. Payments show here after their date.',
                              textAlign: TextAlign.center,
                              style: PNTypography.caption1.copyWith(color: c.textSecondary),
                            ),
                          ),
                        ]
                      : groups,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ActivityGroup extends StatelessWidget {
  const _ActivityGroup({required this.rows, required this.onTap});
  final List<Activity> rows;
  final ValueChanged<Activity> onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white.withValues(alpha: c.isDark ? .08 : .5),
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .16 : .7)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, a) in rows.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .07)),
            PNPressable(
              onTap: () => onTap(a),
              scale: .99,
              semanticLabel: [
                a.payment.name,
                a.line,
                if (a.status != RunStatus.cancelled) taka(a.payment.amount),
                a.status.label,
              ].join(', '),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    PaymentMark(a.payment, size: 34),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            a.payment.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14),
                          ),
                          Text(
                            a.line,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (a.status != RunStatus.cancelled)
                          Text(
                            taka(a.payment.amount),
                            style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13.5),
                          ),
                        const SizedBox(height: 3),
                        StatusChip(a.status),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A solid chip: Paid (green), Failed (pink), Cancelled (white 18%).
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final RunStatus status;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = switch (status) {
      RunStatus.paid => (_paidColor, PNPalette.ink),
      RunStatus.failed => (_failedColor, PNPalette.ink),
      RunStatus.cancelled => (Colors.white.withValues(alpha: .18), Colors.white),
    };
    return Semantics(
      label: status.label,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(6)),
        child: Text(status.label, style: PNTypography.caption3Semi.copyWith(color: ink, fontSize: 10.5)),
      ),
    );
  }
}

/// One entry: paid (receipt, Share receipt), failed (why, Pay it now), or
/// cancelled. Pops true for Pay it now.
class _ActivitySheet extends StatefulWidget {
  const _ActivitySheet({required this.book, required this.entry, this.onAddMoney});
  final UpcomingBook book;
  final Activity entry;
  final VoidCallback? onAddMoney;

  @override
  State<_ActivitySheet> createState() => _ActivitySheetState();
}

class _ActivitySheetState extends State<_ActivitySheet> {
  final _receipt = GlobalKey();

  Widget _disc(Color color, PNGlyph glyph) => Container(
    width: 52,
    height: 52,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    child: Center(child: PNIcon(glyph, size: 26, color: PNPalette.ink, stroke: 3)),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    // The entry as it is now (Pay it now may have changed it).
    final a = widget.book.history().where((x) => x.key == widget.entry.key).firstOrNull ?? widget.entry;
    final p = a.payment;
    final amount = Text(
      taka(p.amount),
      style: PNTypography.amountXL.copyWith(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700),
    );
    final to = Text(
      'to ${p.name} · ${dayMonth(a.date)}',
      style: PNTypography.caption1.copyWith(color: c.textSecondary),
    );
    Widget hero(Widget disc, String title, {bool showAmount = true}) => Column(
      children: [
        disc,
        const SizedBox(height: 10),
        Text(title, style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        if (showAmount) amount,
        to,
      ],
    );

    if (a.status == RunStatus.failed && !a.byYou) {
      final next = p.repeats ? p.nextFrom(widget.book.today) : null;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          hero(_disc(_failedColor, PNGlyph.close), 'Didn’t go through'),
          const SizedBox(height: 14),
          _KvBox([
            _Kv('Why', a.why ?? ''),
            _Kv('Tried', '${p.time} and 6:00 PM'),
            const _Kv('Taken', 'Nothing'),
          ], receipt: true),
          const SizedBox(height: 12),
          UpcomingNote(
            next != null ? 'The schedule is still on. Next: ${dayMonth(next)}.' : 'Nothing else is scheduled.',
            // Out of the way on purpose: a link, not a button.
            link: a.balanceProblem ? 'Add Money' : null,
            onLink: () {
              popIfCurrent(context);
              (widget.onAddMoney ?? () => showPNToast(context, 'Opens Add Money'))();
            },
          ),
          const SizedBox(height: 16),
          PNButton(label: 'Pay it now', expand: true, onPressed: () => popIfCurrent(context, true)),
        ],
      );
    }
    final paid = a.status == RunStatus.paid;
    final from = widget.book.from;
    final details = [
      _Kv('From', from),
      _Kv('To', p.sub),
      _Kv('Schedule', p.repeat?.short ?? 'Once'),
      if (paid) _Kv('Transaction ID', 'TX${(a.date.day * 7919 + p.amount).toRadixString(36).toUpperCase()}'),
      if (paid) _Kv('Date & time', '${dayMonthYear(a.date)}, ${p.time}'),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RepaintBoundary(
          key: _receipt,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              hero(
                paid ? _disc(_paidColor, PNGlyph.check) : _disc(Colors.white.withValues(alpha: .3), PNGlyph.close),
                paid
                    ? (a.byYou ? 'You paid this one' : 'Paid automatically')
                    : p.repeats
                    ? 'Schedule stopped'
                    : 'Payment cancelled',
                showAmount: paid,
              ),
              const SizedBox(height: 14),
              _KvBox(details, receipt: true),
            ],
          ),
        ),
        if (paid) ...[
          const SizedBox(height: 16),
          PNButton.secondary(
            label: 'Share receipt',
            expand: true,
            onPressed: () => shareReceiptImage(
              context,
              _receipt,
              name: '${Brand.app} scheduled payment',
              text: '${Brand.app} · Paid ${taka(p.amount)} to ${p.name}',
            ),
          ),
        ],
      ],
    );
  }
}

// ───────────────────────────── Demo, notices ─────────────────────────────

class _DemoSheet extends StatelessWidget {
  const _DemoSheet({required this.book});
  final UpcomingBook book;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return ListenableBuilder(
      listenable: book,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text('Demo', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0x80F5A524)),
                ),
                child: Text(
                  'Demo only',
                  style: PNTypography.caption3Semi.copyWith(color: const Color(0xFFF5C26B), fontSize: 10),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Every case already shows in the list and in Activities. This sheet only adds what can’t.',
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: Colors.white.withValues(alpha: c.isDark ? .11 : .55),
              border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
            ),
            child: MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nothing scheduled',
                            style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                          ),
                          Text(
                            'The first-time screen',
                            style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                          ),
                        ],
                      ),
                    ),
                    CupertinoSwitch(
                      value: book.demoEmpty,
                      activeTrackColor: c.accentWord,
                      onChanged: (v) => book.demoEmpty = v,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const ObLabel('Show a notification'),
          ChoiceList<UpcomingNotice>(
            items: const [
              (
                value: UpcomingNotice.dayBefore,
                title: 'The day before',
                line: 'Only when the balance is lower than the payment',
                tag: null,
              ),
              (value: UpcomingNotice.failed, title: 'It didn’t go through', line: 'After both tries', tag: null),
              (value: UpcomingNotice.paid, title: 'Paid', line: null, tag: null),
            ],
            onPick: (n) => popIfCurrent(context, n),
          ),
          PNTextButton(
            label: 'Start over',
            onTap: () {
              book.startOver();
              popIfCurrent(context);
            },
          ),
        ],
      ),
    );
  }
}

/// The words of each push. Push itself is out of scope: the demo shows a banner.
/// TODO(upcoming): send these as push notifications once the API schedules them.
({String title, String body}) noticeText(UpcomingNotice n) => switch (n) {
  UpcomingNotice.dayBefore => (
    title: 'Tomorrow: ৳1,500 to Rina Akter',
    body: 'Your balance is lower than this. Add money before 8:00 AM so it goes through.',
  ),
  UpcomingNotice.failed => (
    title: 'Payment didn’t go through',
    body: '৳5,000 to Arshad: not enough balance. Tap to pay it now.',
  ),
  UpcomingNotice.paid => (title: 'Paid: ৳4,400 to Sophia Rahman', body: 'Your scheduled transfer went through.'),
};

/// A push-style banner at the top for a few seconds. A tap opens what it's
/// about: the day before → that payment; failed → Activities and the entry;
/// paid → Activities.
void showUpcomingNotice(
  OverlayState overlay,
  NavigatorState nav,
  UpcomingNotice notice, {
  required UpcomingBook book,
  String fromAccount = '290122309621',
  VoidCallback? onAddMoney,
  List<Favorite> favorites = mockFavorites,
  List<Favorite> recent = mockRecent,
}) {
  late final OverlayEntry entry;
  Timer? timer;
  void remove() {
    timer?.cancel();
    if (entry.mounted) entry.remove();
  }

  void open() {
    remove();
    final today = book.today;
    final intent = switch (notice) {
      UpcomingNotice.dayBefore => OpenDetails('rina', book.byId('rina')?.nextFrom(today) ?? today),
      UpcomingNotice.failed => OpenActivities(
        book.history().where((a) => a.payment.id == 'arshad' && a.status == RunStatus.failed).firstOrNull,
      ),
      UpcomingNotice.paid => const OpenActivities(),
    };
    openUpcomingPayments(
      nav.context,
      navigator: nav,
      book: book,
      intent: intent,
      fromAccount: fromAccount,
      onAddMoney: onAddMoney,
      favorites: favorites,
      recent: recent,
    );
  }

  final t = noticeText(notice);
  entry = OverlayEntry(
    builder: (context) => _NoticeBanner(title: t.title, body: t.body, onTap: open),
  );
  overlay.insert(entry);
  timer = Timer(const Duration(seconds: 5), remove);
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({required this.title, required this.body, required this.onTap});
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Positioned(
      left: 8,
      right: 8,
      top: top + 4,
      child: SpringIn(
        child: Material(
          type: MaterialType.transparency,
          child: PNPressable(
            onTap: onTap,
            scale: .98,
            semanticLabel: '$title. $body',
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                color: const Color(0xF21E1636),
                border: Border.all(color: Colors.white.withValues(alpha: .16)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(9), color: const Color(0xFF5B3FC4)),
                    child: Text('N', style: PNTypography.bodySemi.copyWith(color: Colors.white)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PRIME NOW · now',
                          style: PNTypography.caption3.copyWith(color: Colors.white.withValues(alpha: .6)),
                        ),
                        Text(title, style: PNTypography.caption1Semi.copyWith(color: Colors.white)),
                        Text(body, style: PNTypography.caption2.copyWith(color: Colors.white.withValues(alpha: .85))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
