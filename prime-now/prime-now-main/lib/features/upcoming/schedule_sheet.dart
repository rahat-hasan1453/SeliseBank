import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../bills/bill_data.dart' show BillType, FieldKind;
import '../bills/bill_flow.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../transfer/flow_ui.dart' show popIfCurrent;
import '../transfer/transfer_data.dart' show isWallet, ownBank;
import '../transfer/transfer_flow.dart';
import 'upcoming_data.dart';
import 'upcoming_screen.dart';
import 'when_rows.dart';

/// The pastel a transfer's initials sit on when the person has none saved.
const _pastels = [Color(0xFFB9A7FF), Color(0xFFFFB3C7), Color(0xFF9EE6C4), Color(0xFFFFD59E), Color(0xFF9ED8FF)];

String _initials(String name) {
  final words = name.split(' ').where((w) => w.isNotEmpty && !w.endsWith('.')).toList();
  return (words.isEmpty ? [name] : words).take(2).map((w) => w[0]).join().toUpperCase();
}

/// "bKash · 018•• •••502", "City Bank · A/C ••5678".
String payeeLine(Payee p) {
  final bank = p.bank ?? ownBank;
  final a = p.account;
  if (isWallet(bank) && a.length >= 6) return '$bank · ${a.substring(0, 3)}•• •••${a.substring(a.length - 3)}';
  return '$bank · A/C ••${p.last4}';
}

/// A transfer, as a schedule.
ScheduledPayment scheduledTransfer({
  required String id,
  required Payee payee,
  required int amount,
  required WhenDraft when,
  TransferSpeed? speed,
  String? note,
}) {
  final name = payee.name ?? payee.account;
  return ScheduledPayment(
    id: id,
    kind: PayKind.transfer,
    name: name,
    sub: payeeLine(payee),
    initials: _initials(name),
    color: payee.color != null ? Color(payee.color!) : _pastels[name.hashCode.abs() % _pastels.length],
    amount: amount,
    start: when.date,
    hour: when.hour,
    minute: when.minute,
    repeat: when.repeat,
    end: when.end,
    note: note == null || note.isEmpty ? null : note,
    speed: speed == null ? null : '${speed.label} · ${speed.rail}',
    charge: speed?.fee ?? 0,
    account: payee.account,
    bank: payee.bank,
  );
}

/// "DESCO Prepaid", "City Bank Credit Card", a saved biller's nickname.
String billName(BillFlow f) {
  final b = f.biller!;
  if (f.saved != null) return f.saved!.nickname;
  if (b.isCard) return '${f.card?.bank ?? f.values['bank'] ?? ''} Credit Card'.trim();
  return b.type == BillType.prepaid ? '${b.name} Prepaid' : b.name;
}

/// "Meter 31231222", "Card ••0251".
String billLine(BillFlow f) {
  final b = f.biller!;
  if (b.isCard) return 'Card ••${f.cardLast4 ?? ''}';
  final field = b.fields.where((x) => x.kind == FieldKind.number).firstOrNull;
  final v = field == null ? null : f.values[field.key];
  return v == null ? b.category.label : '${field!.lineLabel} $v';
}

/// A bill payment, as a schedule. Credit card bills go by BEFTN.
ScheduledPayment scheduledBill({required String id, required BillFlow flow, required WhenDraft when}) {
  final b = flow.biller!;
  return ScheduledPayment(
    id: id,
    kind: PayKind.bill,
    name: billName(flow),
    sub: billLine(flow),
    glyph: b.category.glyph,
    amount: flow.total,
    start: when.date,
    hour: when.hour,
    minute: when.minute,
    repeat: when.repeat,
    end: when.end,
    note: (flow.note ?? '').isEmpty ? null : flow.note,
    speed: b.isCard ? 'Next working day · BEFTN' : null,
    billerId: b.id,
    billerValues: Map.of(flow.values),
  );
}

/// The success screen's Schedule: a sheet with who and how much, the same
/// four rows (Just once, tomorrow, 10:00 AM), and Schedule. After the check
/// the same sheet says Scheduled, with Done and See Upcoming Payments.
/// Returns the new schedule's id (null when it was left).
Future<String?> scheduleFromSuccess(
  BuildContext context, {
  required UpcomingBook book,
  required PayKind kind,
  required Widget mark,
  required String headline,
  required String line,
  required int checkAmount,
  required ScheduledPayment Function(String id, WhenDraft when) build,
  String fromAccount = '290122309621',
  bool code = false,
}) async {
  String? made;
  final see = await showGlassSheet<bool>(
    context,
    builder: (_) => _ScheduleThisSheet(
      book: book,
      kind: kind,
      mark: mark,
      headline: headline,
      line: line,
      checkAmount: checkAmount,
      code: code,
      build: build,
      onMade: (id) => made = id,
    ),
  );
  if (see == true && made != null && context.mounted) {
    openUpcomingPayments(context, book: book, ring: made, fromAccount: fromAccount);
  }
  return made;
}

class _ScheduleThisSheet extends StatefulWidget {
  const _ScheduleThisSheet({
    required this.book,
    required this.kind,
    required this.mark,
    required this.headline,
    required this.line,
    required this.checkAmount,
    required this.build,
    required this.onMade,
    this.code = false,
  });
  final UpcomingBook book;
  final PayKind kind;
  final Widget mark;
  final String headline;
  final String line;
  final int checkAmount;
  final ScheduledPayment Function(String id, WhenDraft when) build;
  final ValueChanged<String> onMade;

  /// Paying now would ask for the code, so scheduling does too.
  final bool code;

  @override
  State<_ScheduleThisSheet> createState() => _ScheduleThisSheetState();
}

class _ScheduleThisSheetState extends State<_ScheduleThisSheet> {
  late WhenDraft _when = WhenDraft.defaults(widget.book.today);
  bool _busy = false;
  bool _done = false;

  Future<void> _schedule() async {
    if (_busy) return;
    if (_when.inPast(widget.book.now)) {
      showPNToast(context, 'Pick a time later than now');
      return;
    }
    _busy = true;
    final ok = await confirmScheduleCheck(context, widget.checkAmount, code: widget.code);
    _busy = false;
    if (!ok || !mounted) return;
    final p = widget.build(widget.book.newId(), _when);
    widget.book.add(p);
    widget.onMade(p.id);
    HapticFeedback.heavyImpact();
    setState(() => _done = true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return AnimatedSize(
      duration: PNMotion.base,
      curve: PNMotion.press,
      alignment: Alignment.bottomCenter,
      child: _done ? _scheduled(context, c) : _ask(context),
    );
  }

  Widget _ask(BuildContext context) => Column(
    key: const ValueKey('ask'),
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SheetHead(widget.kind == PayKind.transfer ? 'Schedule this transfer' : 'Schedule this bill payment'),
      ScheduleBanner(mark: widget.mark, title: widget.headline, line: widget.line),
      const SizedBox(height: 12),
      WhenRows(draft: _when, today: widget.book.today, onChanged: (w) => setState(() => _when = w)),
      const SizedBox(height: 16),
      PNButton(label: 'Schedule', expand: true, onPressed: _schedule),
    ],
  );

  Widget _scheduled(BuildContext context, PNColors c) {
    final w = _when;
    final how = w.repeat == null ? 'just once' : w.repeatText.toLowerCase();
    return Column(
      key: const ValueKey('done'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFB9E894)),
            child: const Center(child: PNIcon(PNGlyph.check, size: 26, color: PNPalette.ink, stroke: 3)),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Scheduled',
          textAlign: TextAlign.center,
          style: PNTypography.titleL.copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: 4),
        Text(
          '${widget.headline} · $how, ${w.repeat == null ? 'on' : 'from'} ${weekdayShort(w.date)} ${dayMonth(w.date)}, '
          '${w.time}.',
          textAlign: TextAlign.center,
          style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 16),
        PNButton(label: 'Done', expand: true, onPressed: () => popIfCurrent(context, false)),
        PNTextButton(label: 'See Upcoming Payments', onTap: () => popIfCurrent(context, true)),
      ],
    );
  }
}
