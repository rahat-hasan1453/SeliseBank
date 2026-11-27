import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:share_plus/share_plus.dart';

import '../../design_system/design_system.dart';
import '../contacts/bennys_save.dart' show favoriteFromReceipt;
import '../contacts/contacts_data.dart' show AccountKind, ContactAccount;
import '../feedback/feedback_data.dart' show feedbackBook;
import 'bank_data.dart' show bankNamed;
import 'bank_step.dart' show BankLogo;
import '../upcoming/schedule_sheet.dart' show payeeLine, scheduleFromSuccess, scheduledTransfer;
import '../upcoming/upcoming_data.dart';
import '../upcoming/upcoming_screen.dart' show PaymentMark, openUpcomingPayments;
import '../upcoming/when_rows.dart' show WhenDraft;
import 'transfer_data.dart';
import 'transfer_flow.dart';
import '../business/business_mode.dart' show businessName, inBusiness;
import '../../brand/brand_config.dart';

/// One line of the details card. [copy] adds a copy glyph and copies [value]
/// on tap; [accent] draws the value green (a prepaid token).
typedef SuccessDetail = ({String label, String value, bool copy, bool accent});

/// One side of the From → To card: a 40pt avatar, a title and one identifying line.
typedef SuccessParty = ({Widget avatar, String title, String detail});

/// A round action under the receipt ("View advance", "Name it", "View deposit").
typedef SuccessAction = ({PNGlyph icon, String label, VoidCallback onTap});

/// How it ended: the mark at the top of the page.
enum ResultMark { success, failure, pending }

/// A text button under the main one ("Close" under "Try again").
typedef ResultButton = ({String label, VoidCallback onTap});

SuccessDetail successDetail(String label, String value, {bool copy = false, bool accent = false}) =>
    (label: label, value: value, copy: copy, accent: accent);

/// A payment went through. One layout for Transfer Money, Pay Bill, Top Up
/// and NOW Advance: the ✓, a status line over the amount and when it lands, a
/// From → To card, a details card, then Share, Add to favorites and Schedule
/// (or Share and [action], where those two don't apply), and Done.
/// The ✓ pops in and the rest rises in sequence (fade only with Reduce Motion).
///
/// The same layout reports a payment that didn't go through ([ResultMark.failure]:
/// a red ✕, [footnote], "Try again" over "Close") and one still being confirmed
/// ([ResultMark.pending]: amber dots, Done only).
class SuccessPage extends StatefulWidget {
  const SuccessPage({
    super.key,
    required this.title,
    required this.amount,
    required this.status,
    required this.toAvatar,
    required this.toTitle,
    required this.toDetail,
    required this.details,
    this.inFavorites = false,
    this.onFavorite,
    this.saveBill = false,
    this.onSchedule,
    this.scheduled = false,
    this.action,
    this.actions = const [],
    this.amountText,
    required this.onDone,
    required this.shareName,
    required this.shareText,
    this.fromName = 'Mariah Khatun',
    this.fromAccount = '290122309621',
    this.from,
    this.mark = ResultMark.success,
    this.footnote,
    this.share = true,
    this.doneLabel = 'Done',
    this.secondary,
    this.feedbackFeature,
  });

  /// A flow that just finished ("Transfer"): Feedback & Support may ask how it
  /// went (the widget's feature check).
  final String? feedbackFeature;

  /// ✓, ✕ or dots.
  final ResultMark mark;

  /// Under the details, in plain words ("If the money left your bank…").
  final String? footnote;

  /// False where there is no receipt to share (it didn't go through).
  final bool share;

  /// The docked button: "Done", or "Try again" on a failure.
  final String doneLabel;

  /// Plain text under the docked button ("Close" under "Try again").
  final ResultButton? secondary;

  /// The customer's own account as a From or To party.
  /// In business mode it's the business account (still a Prime NOW one).
  static SuccessParty account({required String name, required String number}) => (
    // Your Prime NOW account: always the NOW mark (never Prime Bank's PBL plate).
    avatar: BankLogo(bank: bankNamed(primeNow)!, size: 40),
    title: inBusiness ? '${Brand.app} Business Account' : '${Brand.app} Transaction Account',
    detail: '${inBusiness ? businessName : name} · ${group4(number.replaceAll(' ', ''))}',
  );

  /// "Transfer successful", "Payment successful", "Top-up successful".
  final String title;

  /// What left the account.
  final num amount;

  /// When it lands: "Arrived just now", "Reaches the card next working day · BEFTN".
  final String status;

  /// Who was paid: a 40pt avatar, a title and one identifying line.
  final Widget toAvatar;
  final String toTitle;
  final String toDetail;

  final List<SuccessDetail> details;

  /// Saved already, or just now: the filled "In favorites" state.
  final bool inFavorites;
  final VoidCallback? onFavorite;

  /// A bill (not a card): "Save this bill" for Saved bills, not a favourite Benny.
  final bool saveBill;
  final VoidCallback? onSchedule;

  /// Scheduled from here already: Schedule is a solid green "✓ Scheduled"
  /// (its tap opens Upcoming Payments), so it can't be set up twice.
  final bool scheduled;

  /// Beside Share, in place of Add to favorites and Schedule ("View advance").
  final SuccessAction? action;

  /// Round actions after Share when favorites and schedule don't apply
  /// (opening a savings plan: "Name it", "View deposit").
  final List<SuccessAction> actions;

  /// Shown instead of [amount] when it needs more ("৳2,000/month").
  final String? amountText;

  /// Null: no docked button (a receipt opened from history, left with Back).
  final VoidCallback? onDone;

  /// The shared image's file name and caption.
  final String shareName;
  final String shareText;

  /// The account the money left: holder and number.
  final String fromName;
  final String fromAccount;

  /// Where the money came from when it wasn't the customer's account.
  final SuccessParty? from;

  @override
  State<SuccessPage> createState() => _SuccessPageState();
}

class _SuccessPageState extends State<SuccessPage> with SingleTickerProviderStateMixin {
  late final _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();
  final _receiptKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    HapticFeedback.heavyImpact(); // it ended
    if (widget.feedbackFeature case final f? when widget.mark == ResultMark.success) {
      // After this frame: the Feedback widget behind listens, and it can't
      // be rebuilt while this page is being built.
      WidgetsBinding.instance.addPostFrameCallback((_) => feedbackBook.noteCompleted(f));
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  void _copy(SuccessDetail d) {
    Clipboard.setData(ClipboardData(text: d.value.replaceAll(' ', '')));
    HapticFeedback.lightImpact();
    showPNToast(context, '${d.label} copied');
  }

  Widget _rise(double delay, Widget child) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final t = CurvedAnimation(
      parent: _intro,
      curve: Interval(delay / 1.1, ((delay + .45) / 1.1).clamp(0, 1), curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: t,
      builder: (_, child) => Opacity(
        opacity: t.value,
        child: Transform.translate(offset: Offset(0, still ? 0 : 24 * (1 - t.value)), child: child),
      ),
      child: child,
    );
  }

  Widget _detail(BuildContext context, SuccessDetail d) {
    final c = context.pn.colors;
    final style = d.accent
        ? _DetailLine.value(context).copyWith(color: c.accentWord, letterSpacing: .5)
        : _DetailLine.value(context);
    final value = Text(d.value, textAlign: TextAlign.right, style: style);
    return _DetailLine(
      label: d.label,
      child: !d.copy
          ? value
          : PNPressable(
              onTap: () => _copy(d),
              scale: .95,
              // "Copy transaction ID FT…", "Copy token 1234 …".
              semanticLabel: 'Copy ${d.label[0].toLowerCase()}${d.label.substring(1)} ${d.value}',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: value),
                  const SizedBox(width: 6),
                  PNIcon(PNGlyph.copy, size: 14, color: c.textSecondary),
                ],
              ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final pop = CurvedAnimation(
      parent: _intro,
      curve: const Interval(0, .5, curve: Cubic(.34, 1.56, .64, 1)),
    );

    final receipt = RepaintBoundary(
      key: _receiptKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: AnimatedBuilder(
              animation: pop,
              builder: (_, child) => Opacity(
                opacity: pop.value.clamp(0, 1),
                child: Transform.scale(scale: still ? 1 : .3 + .7 * pop.value, child: child),
              ),
              // A touch smaller than before, so the receipt header fits without crowding the actions.
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: switch (widget.mark) {
                    ResultMark.success => const Color(0xFFB9E894),
                    ResultMark.failure => const Color(0xFFFF8A8D),
                    ResultMark.pending => const Color(0xFFF5C063),
                  },
                ),
                child: Center(
                  child: switch (widget.mark) {
                    ResultMark.success => const PNIcon(PNGlyph.check, size: 28, color: PNPalette.ink, stroke: 3),
                    ResultMark.failure => const PNIcon(PNGlyph.close, size: 26, color: PNPalette.ink, stroke: 3),
                    ResultMark.pending => const PNIcon(PNGlyph.more, size: 28, color: PNPalette.ink, stroke: 3),
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _rise(
            .15,
            Column(
              children: [
                Text(
                  widget.title,
                  style: PNTypography.body.copyWith(color: c.textPrimary.withValues(alpha: .8), fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.amountText ?? pnTaka(widget.amount, decimals: false).replaceFirst(' ', ''),
                  style: PNTypography.amountXL.copyWith(
                    color: c.textPrimary,
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.status,
                  textAlign: TextAlign.center,
                  style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _rise(
            .3,
            _GlassCard(
              child: Column(
                children: [
                  () {
                    final from = widget.from ?? SuccessPage.account(name: widget.fromName, number: widget.fromAccount);
                    return _Party(label: 'From', avatar: from.avatar, title: from.title, detail: from.detail);
                  }(),
                  const _Connector(),
                  _Party(label: 'To', avatar: widget.toAvatar, title: widget.toTitle, detail: widget.toDetail),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          // The receipt's header first, then the details: it rises with the card, and Share captures it.
          _rise(
            .36,
            _GlassCard(
              child: Column(children: [const ResultBrandRow(), for (final d in widget.details) _detail(context, d)]),
            ),
          ),
          if (widget.footnote != null)
            _rise(
              .4,
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 12, 6, 0),
                child: Text(
                  widget.footnote!,
                  textAlign: TextAlign.center,
                  style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.45),
                ),
              ),
            ),
        ],
      ),
    );

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                receipt,
                const SizedBox(height: 22),
                _rise(
                  .42,
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 22,
                    children: [
                      if (widget.share)
                        _RoundAction(
                          icon: PNGlyph.share,
                          label: 'Share',
                          onTap: () =>
                              shareReceiptImage(context, _receiptKey, name: widget.shareName, text: widget.shareText),
                        ),
                      if (widget.action case final a?)
                        _RoundAction(icon: a.icon, label: a.label, onTap: a.onTap)
                      else ...[
                        // Each on its own: Add Money keeps favorites but can't be scheduled.
                        if (widget.onFavorite != null)
                          _RoundAction(
                            // A star, as favourites are everywhere; a bill is saved, not starred.
                            icon: widget.saveBill ? PNGlyph.fileText : PNGlyph.star,
                            label: widget.saveBill
                                ? (widget.inFavorites ? 'Saved' : 'Save\nthis bill')
                                : (widget.inFavorites ? 'In favorites' : 'Add to\nfavorites'),
                            filledGlyph: widget.inFavorites
                                ? (widget.saveBill ? PNGlyph.fileText : PNGlyph.star)
                                : null,
                            filledColor: const Color(0xFFFFD36B),
                            onTap: widget.onFavorite!,
                          ),
                        if (widget.onSchedule != null)
                          widget.scheduled
                              ? _RoundAction(
                                  icon: PNGlyph.check,
                                  label: 'Scheduled',
                                  solid: const Color(0xFFB4EC98),
                                  onTap: widget.onSchedule!,
                                )
                              : _RoundAction(icon: PNGlyph.calendar, label: 'Schedule', onTap: widget.onSchedule!),
                      ],
                      for (final a in widget.actions) _RoundAction(icon: a.icon, label: a.label, onTap: a.onTap),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (widget.onDone != null || widget.secondary != null)
          _rise(
            .5,
            Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Done (or Try again): the primary button, as everywhere.
                  if (widget.onDone != null)
                    PNButton(
                      label: widget.doneLabel,
                      onPressed: widget.onDone,
                      size: PNButtonSize.lg,
                      expand: true,
                    ),
                  if (widget.secondary case final b?)
                    PNTextButton(label: b.label, onTap: b.onTap, gap: widget.onDone == null ? 0 : 8),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The transfer went through (Transfer Money's success page): the amount, a
/// From → To card (names and full account numbers), the transaction ID, note
/// and time, then Share, Add to favorites and Schedule, and Done.
class DoneStep extends StatefulWidget {
  const DoneStep({
    super.key,
    required this.flow,
    required this.canSave,
    required this.onSave,
    required this.onDone,
    this.fromName = 'Mariah Khatun',
    this.fromAccount = '290122309621',
  });

  final TransferFlow flow;

  /// False when the recipient is already a favourite.
  final bool canSave;

  /// Add (true) or remove (false) the recipient as a favourite.
  final ValueChanged<bool> onSave;
  final VoidCallback onDone;

  /// The account the money left: holder and number.
  final String fromName;
  final String fromAccount;

  @override
  State<DoneStep> createState() => _DoneStepState();
}

class _DoneStepState extends State<DoneStep> {
  /// Already a favourite when the screen opened: shown as "In favorites", no toggle.
  late final bool _already = !widget.canSave;
  bool _added = false;

  TransferFlow get f => widget.flow;
  Payee get p => f.payee!;

  /// Same bank and wallets land now; other banks say how (NPSB now, BEFTN next working day).
  String get _status => !f.needsSpeed
      ? 'Arrived just now'
      : f.speed == TransferSpeed.nextDay
      ? 'Arrives next working day · BEFTN'
      : 'Arrived just now · NPSB';

  /// Scheduled from this screen (Schedule → Scheduled).
  String? _scheduledId;

  /// Schedule this transfer: who and how much are set; only when is asked.
  /// Once scheduled, the action opens Upcoming Payments with it ringed.
  Future<void> _schedule() async {
    if (_scheduledId case final id?) {
      openUpcomingPayments(context, ring: id, fromAccount: widget.fromAccount);
      return;
    }
    final amount = f.amount ?? 0;
    final note = f.note ?? '';
    final name = p.name ?? accountDisplay(p.account, p.bank);
    final id = await scheduleFromSuccess(
      context,
      book: upcomingBook,
      kind: PayKind.transfer,
      mark: PaymentMark(
        scheduledTransfer(id: '', payee: p, amount: amount, when: WhenDraft.defaults(upcomingBook.today)),
      ),
      headline: '${pnTaka(amount, decimals: false).replaceFirst(' ', '')} to $name',
      line: '${payeeLine(p)}${note.isEmpty ? '' : ' · $note'}',
      checkAmount: f.total,
      fromAccount: widget.fromAccount,
      build: (id, w) => scheduledTransfer(id: id, payee: p, amount: amount, when: w, speed: f.speed, note: note),
    );
    if (id != null && mounted) setState(() => _scheduledId = id);
  }

  /// What was paid, as a Benny's account: a wallet, Prime Bank or another bank.
  ContactAccount get _bennyAccount {
    final bank = p.bank;
    return switch (bank) {
      final w? when wallets.contains(w) => ContactAccount(kind: AccountKind.wallet, title: w, number: p.account),
      null || ownBank || primeNow => ContactAccount(kind: AccountKind.prime, title: bank ?? ownBank, number: p.account),
      _ => ContactAccount(kind: AccountKind.bank, title: bank, number: p.account, branch: p.branch),
    };
  }

  Future<void> _favorite() async {
    if (_already) {
      showPNToast(context, 'Already in favorites');
      return;
    }
    // Whose is it? A new one asks (the answer is the confirmation); one a
    // Benny has already says so, with Undo. Either way it's a favourite.
    if (!_added) {
      final who = await favoriteFromReceipt(
        context,
        (account: _bennyAccount, name: p.name),
        paid: f.amount,
        onUndo: () {
          if (!mounted) return;
          setState(() => _added = false);
          widget.onSave(false);
        },
      );
      if (who == null || !mounted) return;
      setState(() => _added = true);
      widget.onSave(true);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _added = !_added);
    widget.onSave(_added);
  }

  @override
  Widget build(BuildContext context) {
    final note = f.note ?? '';
    return SuccessPage(
      feedbackFeature: 'Transfer',
      title: 'Transfer successful',
      amount: f.amount ?? 0,
      status: _status,
      fromName: widget.fromName,
      fromAccount: widget.fromAccount,
      toAvatar: _PayeeAvatar(payee: p),
      toTitle: p.name ?? accountDisplay(p.account, p.bank),
      toDetail: '${p.bank ?? ownBank} · ${accountDisplay(p.account, p.bank)}',
      details: [
        successDetail('Transaction ID', f.reference ?? '', copy: true),
        if (note.isNotEmpty) successDetail('Notes', note),
        successDetail('Date & time', receiptDateTime(f.sentAt ?? DateTime.now())),
      ],
      inFavorites: _already || _added,
      onFavorite: _favorite,
      onSchedule: _schedule,
      scheduled: _scheduledId != null,
      onDone: widget.onDone,
      shareName: '${Brand.app} transfer ${f.reference}',
      shareText: '${Brand.app} transfer · Transaction ID ${f.reference}',
    );
  }
}

/// The receipt card's own header: the NOW mark, "Prime NOW", and "Receipt".
/// The first child of every transaction result's details card, in every
/// module and every case (success, failure, pending, scheduled).
class ResultBrandRow extends StatelessWidget {
  const ResultBrandRow({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              const PNLogoMark(width: 28),
              const SizedBox(width: 10),
              Text('${Brand.app}', style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
              const Spacer(),
              Text('Receipt', style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
            ],
          ),
        ),
        Divider(height: 1, color: c.textPrimary.withValues(alpha: .12)),
      ],
    );
  }
}

/// Clear glass (r24) with a brighter top edge.
class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white.withValues(alpha: dark ? .2 : .6)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, .12, 1],
          colors: dark
              ? [
                  Colors.white.withValues(alpha: .16),
                  Colors.white.withValues(alpha: .09),
                  Colors.white.withValues(alpha: .09),
                ]
              : [
                  Colors.white.withValues(alpha: .75),
                  Colors.white.withValues(alpha: .55),
                  Colors.white.withValues(alpha: .55),
                ],
        ),
      ),
      child: child,
    );
  }
}

/// From / To: 40pt avatar, small label, name, holder or bank · full account.
class _Party extends StatelessWidget {
  const _Party({required this.label, required this.avatar, required this.title, required this.detail});
  final String label;
  final Widget avatar;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Semantics(
      label: '$label: $title, $detail',
      excludeSemantics: true,
      child: Row(
        children: [
          SizedBox.square(dimension: 40, child: avatar),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11)),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.bodyMedium.copyWith(color: c.textPrimary, fontSize: 14),
                ),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A 2pt dotted line with a small arrowhead, under the From avatar.
class _Connector extends StatelessWidget {
  const _Connector();

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: SizedBox(
      width: 40,
      height: 26,
      child: CustomPaint(painter: _ConnectorPainter(context.pn.colors.textSecondary.withValues(alpha: .7))),
    ),
  );
}

class _ConnectorPainter extends CustomPainter {
  _ConnectorPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final dot = Paint()..color = color;
    for (double y = 3; y < size.height - 8; y += 5) {
      canvas.drawCircle(Offset(x, y), 1, dot);
    }
    final head = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final tip = Offset(x, size.height - 2);
    canvas
      ..drawLine(tip, tip.translate(-4, -5), head)
      ..drawLine(tip, tip.translate(4, -5), head);
  }

  @override
  bool shouldRepaint(_ConnectorPainter old) => old.color != color;
}

/// The recipient's pastel initials (a glyph plate when there's no name yet).
class _PayeeAvatar extends StatelessWidget {
  const _PayeeAvatar({required this.payee});
  final Payee payee;

  static const _pastels = [
    Color(0xFFB9A7FF),
    Color(0xFFFFB3C7),
    Color(0xFF9EE6C4),
    Color(0xFFFFD59E),
    Color(0xFF9ED8FF),
  ];

  @override
  Widget build(BuildContext context) {
    final name = payee.name;
    if (name == null) return PNGlassIcon(size: 40, child: PNGlyphMark(svgBody: PNGlyph.bank.body, size: 18));
    final words = name.split(' ').where((w) => w.isNotEmpty && !w.endsWith('.')).toList();
    final initials = (words.isEmpty ? [name] : words).take(2).map((w) => w[0]).join().toUpperCase();
    final color = payee.color != null ? Color(payee.color!) : _pastels[name.hashCode.abs() % _pastels.length];
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(color: Colors.white.withValues(alpha: .5), width: 1.5),
      ),
      child: Text(initials, style: PNTypography.caption1Semi.copyWith(color: PNPalette.ink, fontSize: 13)),
    );
  }
}

/// Label left (muted), value right.
class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.child});
  final String label;
  final Widget child;

  static TextStyle value(BuildContext context) =>
      PNTypography.caption1Semi.copyWith(color: context.pn.colors.textPrimary, fontSize: 13, letterSpacing: 0);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: PNTypography.caption1.copyWith(color: context.pn.colors.textSecondary, fontSize: 13)),
        const SizedBox(width: 16),
        Expanded(
          child: Align(alignment: Alignment.centerRight, child: child),
        ),
      ],
    ),
  );
}

/// Shares what's under [key] (hero and cards) as a PNG on the screen's background.
Future<void> shareReceiptImage(
  BuildContext context,
  GlobalKey key, {
  required String name,
  required String text,
}) async {
  final box = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
  if (box == null) return;
  final ratio = MediaQuery.devicePixelRatioOf(context);
  final bg = context.pn.colors.canvas;
  final shot = await box.toImage(pixelRatio: ratio);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final pad = 24 * ratio;
  final size = Size(shot.width + pad * 2, shot.height + pad * 2);
  canvas.drawRect(Offset.zero & size, Paint()..color = bg);
  canvas.drawImage(shot, Offset(pad, pad), Paint());
  final image = await recorder.endRecording().toImage(size.width.round(), size.height.round());
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  if (png == null) return;
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(png.buffer.asUint8List(), mimeType: 'image/png', name: '$name.png')],
      fileNameOverrides: ['$name.png'],
      text: text,
    ),
  );
}

/// 54pt round native glass button, white glyph, label below (card pocket style).
class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filledGlyph,
    this.filledColor,
    this.solid,
  });
  final PNGlyph icon;

  /// A solid disc with a dark glyph instead of glass ("✓ Scheduled").
  final Color? solid;
  final String label;
  final VoidCallback onTap;

  /// A filled glyph instead of [icon] (a gold heart: "In favorites").
  final PNGlyph? filledGlyph;
  final Color? filledColor;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final ink = c.isDark ? Colors.white : c.textPrimary;
    return PNPressable(
      onTap: onTap,
      scale: .92,
      // A line break in [label] is for layout only ("Add to\nfavorites").
      semanticLabel: label.replaceAll('\n', ' '),
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (solid != null)
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(shape: BoxShape.circle, color: solid),
                child: Center(child: PNIcon(icon, size: 23, color: PNPalette.ink, stroke: 2.6)),
              )
            else
              PNNativeGlass(
                width: 54,
                height: 54,
                interactive: true,
                child: Center(
                  child: filledGlyph != null
                      ? SvgPicture.string(
                          '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg"><g fill="#000" stroke="#000" '
                          'stroke-width="2" stroke-linejoin="round">${filledGlyph!.body}</g></svg>',
                          width: 23,
                          height: 23,
                          colorFilter: ColorFilter.mode(filledColor ?? ink, BlendMode.srcIn),
                        )
                      : PNIcon(icon, size: 23, color: ink),
                ),
              ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: PNTypography.caption2Medium.copyWith(color: ink, fontSize: 11.5, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }
}
