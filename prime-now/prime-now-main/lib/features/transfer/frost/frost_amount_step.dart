import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import 'frost_form.dart';
import 'frost_send_from_sheet.dart';
import 'frost_transfer_money.dart';

/// Step 2 · "How much?" (Figma 09, 10, 11, 12, 13): the amount, quick
/// amounts, which account it leaves from and the optional note / schedule.
/// The keypad slides up when the amount is tapped.
class FrostAmountStep extends StatefulWidget {
  const FrostAmountStep({
    super.key,
    required this.amount,
    required this.from,
    required this.note,
    required this.onAmount,
    required this.onFrom,
    required this.onNote,
    this.fee = transferFee,
    this.exclude,
    this.schedule,
    this.onSchedule,
    this.sendBy,
  });

  /// Other banks: the "Send by" list (NPSB / BEFTN / RTGS), under Send from.
  final Widget? sendBy;

  /// Can't be sent from (Own Accounts: the account the money goes to).
  final FrostAccount? exclude;

  /// A repeating transfer, if one is set; [onSchedule] gets null when it is removed.
  final FrostSchedule? schedule;
  final ValueChanged<FrostSchedule?>? onSchedule;

  /// The fee for an amount (differs for other banks and wallets).
  final int Function(int) fee;

  final int amount;
  final FrostAccount? from;
  final String note;
  final ValueChanged<int> onAmount;
  final ValueChanged<FrostAccount> onFrom;
  final ValueChanged<String> onNote;

  @override
  State<FrostAmountStep> createState() => _FrostAmountStepState();
}

class _FrostAmountStepState extends State<FrostAmountStep> {
  bool _pad = false;

  int get _need => widget.amount + widget.fee(widget.amount);
  bool get _over => widget.from != null && widget.amount > 0 && _need > widget.from!.balance;

  void _key(String k) {
    final s = widget.amount == 0 ? '' : widget.amount.toString();
    if (k == 'del') {
      widget.onAmount(int.tryParse(s.isEmpty ? '0' : s.substring(0, s.length - 1)) ?? 0);
    } else if ((s + k).length <= 9) {
      widget.onAmount(int.parse(s + k));
    }
  }

  Future<void> _pickFrom() async {
    setState(() => _pad = false);
    final a = await showSendFromSheet(
      context,
      need: widget.amount > 0 ? _need : 0,
      current: widget.from,
      disabled: widget.exclude,
    );
    if (a != null) widget.onFrom(a);
  }

  Future<void> _editNote() async {
    setState(() => _pad = false);
    final n = await showFrostNoteSheet(context, initial: widget.note);
    if (n != null) widget.onNote(n);
  }

  Future<void> _editSchedule() async {
    setState(() => _pad = false);
    final onSchedule = widget.onSchedule;
    if (onSchedule == null) return showPNToast(context, 'Scheduling opens here');
    final s = await showModalBottomSheet<(FrostSchedule?,)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ScheduleSheet(initial: widget.schedule),
    );
    if (s != null) onSchedule(s.$1);
  }

  @override
  Widget build(BuildContext context) {
    final words = takaInWords(widget.amount);
    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _pad = false),
            child: ListView(
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              children: [
                const SizedBox(height: 44),
                PNPressable(
                  onTap: () => setState(() => _pad = true),
                  semanticLabel: 'Enter amount',
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 14, right: 4),
                            child: Text('৳', style: PNFrost.style(26, FontWeight.w600)),
                          ),
                          Text(fmtTaka(widget.amount), style: PNFrost.style(58, FontWeight.w700, height: 1.1)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _over
                            ? 'More than your balance'
                            : words.isNotEmpty
                            ? words
                            : _pad
                            ? 'Enter an amount'
                            : 'Tap to enter an amount',
                        style: PNFrost.style(
                          12.5,
                          FontWeight.w400,
                          color: _over ? const Color(0xFFFF8A8A) : PNFrost.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    for (final v in const [1000, 10000, 20000, 50000]) ...[
                      if (v != 1000) const SizedBox(width: 8),
                      Expanded(child: _QuickChip(value: v, onTap: () => widget.onAmount(v))),
                    ],
                  ],
                ),
                const SizedBox(height: 22),
                const _Label('Send from'),
                const SizedBox(height: 8),
                _FromField(account: widget.from, onTap: _pickFrom),
                if (widget.sendBy != null) ...[
                  const SizedBox(height: 22),
                  const _Label('Send by'),
                  const SizedBox(height: 8),
                  widget.sendBy!,
                ],
                const SizedBox(height: 22),
                const _Label('Optional'),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FrostDashedChip(
                        icon: HugeIcons.strokeRoundedStickyNote01,
                        label: widget.note.isEmpty ? 'Add note' : widget.note,
                        filled: widget.note.isNotEmpty,
                        onTap: _editNote,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FrostDashedChip(
                        icon: HugeIcons.strokeRoundedCalendar03,
                        label: widget.schedule?.summary ?? 'Schedule transfer',
                        filled: widget.schedule != null,
                        onTap: _editSchedule,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _pad ? _Keypad(onKey: _key) : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: PNFrost.style(11, FontWeight.w500, color: PNFrost.textMuted, tracking: 0.6));
}

class _QuickChip extends StatelessWidget {
  const _QuickChip({required this.value, required this.onTap});

  final int value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PNPressable(
      onTap: onTap,
      semanticLabel: 'Add ${fmtTaka(value)} taka',
      child: Container(
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0x1FFFFFFF)),
        ),
        child: Text(fmtTaka(value), style: PNFrost.style(12.5, FontWeight.w500)),
      ),
    );
  }
}

class _FromField extends StatelessWidget {
  const _FromField({required this.account, required this.onTap});

  final FrostAccount? account;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = account;
    return PNPressable(
      onTap: onTap,
      semanticLabel: 'Choose the account to send from',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: const Color(0x14FFFFFF),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0x26FFFFFF)),
            ),
            child: Row(
              children: [
                HugeIcon(
                  icon: a?.icon ?? HugeIcons.strokeRoundedBank,
                  size: 16,
                  color: a == null ? PNFrost.textMuted : PNFrost.text,
                ),
                const SizedBox(width: 10),
                Text(
                  a?.label ?? 'Select account',
                  style: PNFrost.style(13.5, FontWeight.w500, color: a == null ? PNFrost.textSoft : PNFrost.text),
                ),
                const Spacer(),
                if (a != null) ...[
                  Text('৳${fmtTaka(a.balance)}', style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
                  const SizedBox(width: 8),
                ],
                const HugeIcon(icon: HugeIcons.strokeRoundedArrowDown01, size: 16, color: PNFrost.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Add a note": pops the note ('' removes it), or null when dismissed.
/// Used by How much? and by To whom? (a new NCC account).
Future<String?> showFrostNoteSheet(BuildContext context, {String initial = ''}) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => _NoteSheet(initial: initial),
);

/// The OPTIONAL row's dashed pill ("Add note", "Schedule transfer"); solid
/// once [filled], showing what was set.
class FrostDashedChip extends StatelessWidget {
  const FrostDashedChip({super.key, required this.icon, required this.label, required this.onTap, this.filled = false});

  final List<List<dynamic>> icon;
  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final child = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          HugeIcon(icon: icon, size: 14, color: filled ? PNFrost.text : PNFrost.textSoft),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNFrost.style(12.5, FontWeight.w500, color: filled ? PNFrost.text : PNFrost.textSoft),
            ),
          ),
        ],
      ),
    );
    return PNPressable(
      onTap: onTap,
      semanticLabel: label,
      child: SizedBox(
        height: 40,
        child: filled
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0x14FFFFFF),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0x66FFFFFF)),
                ),
                child: child,
              )
            : CustomPaint(painter: _Dashes(const Color(0x59FFFFFF)), child: child),
      ),
    );
  }
}

class _Dashes extends CustomPainter {
  _Dashes(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2)).deflate(0.5));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 6) {
        canvas.drawPath(m.extractPath(d, (d + 3).clamp(0, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onKey});

  final ValueChanged<String> onKey;

  @override
  Widget build(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '00', '0', 'del'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 3,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: 2.35,
        padding: EdgeInsets.zero,
        children: [
          for (final k in keys)
            PNPressable(
              onTap: () => onKey(k),
              semanticLabel: k == 'del' ? 'Delete' : k,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF1D2547),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x1AFFFFFF)),
                ),
                child: k == 'del'
                    ? const Icon(Icons.backspace_outlined, size: 20, color: PNFrost.text)
                    : Text(k, style: PNFrost.style(21, FontWeight.w500)),
              ),
            ),
        ],
      ),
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
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
        padding: EdgeInsets.fromLTRB(18, 18, 18, 16 + mq.padding.bottom),
        decoration: const BoxDecoration(
          color: Color(0xFF0F1530),
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
          border: Border(top: BorderSide(color: Color(0x26FFFFFF))),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Add a note', style: PNFrost.style(20, FontWeight.w700)),
            const SizedBox(height: 4),
            Text('Only you and the recipient see it.', style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted)),
            const SizedBox(height: 14),
            Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0x14FFFFFF),
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: const Color(0x26FFFFFF)),
              ),
              child: TextField(
                controller: _c,
                autofocus: true,
                maxLength: 40,
                cursorColor: PNFrost.text,
                style: PNFrost.style(15, FontWeight.w500),
                onSubmitted: (v) => Navigator.of(context).pop(v.trim()),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  counterText: '',
                  hintText: 'e.g. Rent · November',
                  hintStyle: PNFrost.style(15, FontWeight.w400, color: const Color(0x66FFFFFF)),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (widget.initial.isNotEmpty) ...[
                  Expanded(
                    child: PNPressable(
                      onTap: () => Navigator.of(context).pop(''),
                      semanticLabel: 'Remove note',
                      child: Container(
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0x1FFFFFFF),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Text('Remove', style: PNFrost.style(14, FontWeight.w600)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: PNPressable(
                    onTap: () => Navigator.of(context).pop(_c.text.trim()),
                    semanticLabel: 'Save note',
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: PNFrost.text, borderRadius: BorderRadius.circular(24)),
                      child: Text('Save', style: PNFrost.style(14, FontWeight.w700, color: const Color(0xFF0B1230))),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Schedule transfer: how often, a start and an end date. Pops `(schedule,)`, or `(null,)` to remove it.
class _ScheduleSheet extends StatefulWidget {
  const _ScheduleSheet({required this.initial});

  final FrostSchedule? initial;

  @override
  State<_ScheduleSheet> createState() => _ScheduleSheetState();
}

class _ScheduleSheetState extends State<_ScheduleSheet> {
  late String _freq = widget.initial?.frequency ?? 'Monthly';
  late DateTime? _start = widget.initial?.start, _end = widget.initial?.end;

  bool get _ok => _start != null && _end != null && _end!.isAfter(_start!);

  Future<void> _date(bool start) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final first = start ? today : (_start ?? today).add(const Duration(days: 1));
    final d = await showDatePicker(
      context: context,
      firstDate: first,
      lastDate: today.add(const Duration(days: 365 * 5)),
      initialDate: (start ? _start : _end) ?? first,
      builder: (c, child) => Theme(
        data: ThemeData.dark().copyWith(
          colorScheme: const ColorScheme.dark(primary: Color(0xFF9DB8FF), surface: Color(0xFF0F1530)),
        ),
        child: child!,
      ),
    );
    if (d == null) return;
    setState(() {
      if (start) {
        _start = d;
        if (_end != null && !_end!.isAfter(d)) _end = null;
      } else {
        _end = d;
      }
    });
  }

  Widget _dateField(String label, DateTime? d, bool start) => Expanded(
    child: PNPressable(
      onTap: () => _date(start),
      semanticLabel: label,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(25),
          border: Border.all(color: const Color(0x26FFFFFF)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
            const SizedBox(height: 2),
            Text(
              d == null ? 'Pick a date' : FrostSchedule.day(d),
              style: PNFrost.style(14, FontWeight.w600, color: d == null ? const Color(0x66FFFFFF) : PNFrost.text),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(18, 18, 18, 16 + mq.padding.bottom),
      decoration: const BoxDecoration(
        color: Color(0xFF0F1530),
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        border: Border(top: BorderSide(color: Color(0x26FFFFFF))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Schedule transfer', style: PNFrost.style(20, FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            'Automate this transfer on a schedule that fits your needs.',
            style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted),
          ),
          const SizedBox(height: 14),
          FrostChoice(
            options: const ['Daily', 'Weekly', 'Monthly'],
            value: _freq,
            onPick: (f) => setState(() => _freq = f),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _dateField('Start from', _start, true),
              const SizedBox(width: 10),
              _dateField('End on', _end, false),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              if (widget.initial != null) ...[
                Expanded(
                  child: PNPressable(
                    onTap: () => Navigator.of(context).pop((null,)),
                    semanticLabel: 'Remove schedule',
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0x1FFFFFFF),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Text('Remove', style: PNFrost.style(14, FontWeight.w600)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: PNPressable(
                  onTap: _ok
                      ? () => Navigator.of(context).pop((FrostSchedule(frequency: _freq, start: _start!, end: _end!),))
                      : null,
                  semanticLabel: 'Save schedule',
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _ok ? PNFrost.text : const Color(0x1FFFFFFF),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Text(
                      'Save',
                      style: PNFrost.style(
                        14,
                        FontWeight.w700,
                        color: _ok ? const Color(0xFF0B1230) : const Color(0x66FFFFFF),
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
