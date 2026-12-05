import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import 'frost_transfer_data.dart';
import 'frost_transfer_money.dart';
import 'frost_who_step.dart';

/// Step 3 · Review (Figma 14): who it's from and to, the amount and fee,
/// and the note if there is one. "Confirm & verify" sits in the page's CTA.
class FrostReviewStep extends StatelessWidget {
  const FrostReviewStep({
    super.key,
    required this.to,
    required this.from,
    required this.amount,
    required this.note,
    this.sender = 'Mariah Khatun',
    this.fee,
    this.speed,
    this.onSpeed,
    this.schedule,
    this.saveAs,
    this.saveFav = false,
  });

  /// "Monthly, Jan - Mar" when the transfer repeats.
  final String? schedule;

  /// The nickname the recipient will be saved under after the code, if any
  /// (NCC Bank accounts' Save beneficiary); [saveFav] stars them.
  final String? saveAs;
  final bool saveFav;

  /// Overrides [FrostPerson.fee] (BEFTN to another bank is free).
  final int? fee;

  /// Other banks: "Instant · NPSB"; tapping opens the speed sheet.
  final String? speed;
  final VoidCallback? onSpeed;

  final FrostPerson to;
  final FrostAccount from;
  final int amount;
  final String note;

  /// The signed-in customer (demo until the profile API).
  final String sender;

  @override
  Widget build(BuildContext context) {
    final fee = this.fee ?? to.fee(amount);
    return ListView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: PNFrost.cardBase,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0x26FFFFFF)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: _Party(
                  tag: 'From',
                  name: sender,
                  sub: '${from.name} -${from.no}',
                  avatar: _Initials(sender),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(left: 38),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    height: 22,
                    child: CustomPaint(painter: _Connector(), size: const Size(2, 22)),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: _Party(
                  tag: 'To',
                  name: to.name,
                  sub: '${to.accountLabel} · ${to.bankName}',
                  avatar: FrostAvatar(person: to, size: 44),
                ),
              ),
              const Divider(height: 1, thickness: 1, color: Color(0x14FFFFFF)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  children: [
                    _Line('Amount', '৳${fmtTaka(amount)}', big: true),
                    const SizedBox(height: 10),
                    if (speed != null) ...[
                      PNPressable(
                        onTap: onSpeed,
                        semanticLabel: 'Change speed',
                        child: Row(
                          children: [
                            Expanded(child: _Line('Speed', speed!)),
                            const Icon(Icons.chevron_right_rounded, size: 18, color: PNFrost.textMuted),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (schedule != null) ...[_Line('Schedule', schedule!), const SizedBox(height: 10)],
                    _Line('Fee', fee == 0 ? 'Free' : '৳${fmtTaka(fee)}'),
                    const SizedBox(height: 10),
                    _Line('Total', '৳${fmtTaka(amount + fee)}'),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (note.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: PNFrost.cardBase,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0x1FFFFFFF)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Note', style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
                const SizedBox(height: 3),
                Text(note, style: PNFrost.style(14, FontWeight.w600)),
              ],
            ),
          ),
        ],
        if (saveAs != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: PNFrost.cardBase,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0x1FFFFFFF)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Will be saved as', style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
                      const SizedBox(height: 3),
                      Text(saveAs!, style: PNFrost.style(14, FontWeight.w600)),
                    ],
                  ),
                ),
                if (saveFav) const Icon(Icons.star_rounded, size: 20, color: Color(0xFFF2C14E)),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Party extends StatelessWidget {
  const _Party({required this.tag, required this.name, required this.sub, required this.avatar});

  final String tag;
  final String name;
  final String sub;
  final Widget avatar;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        avatar,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tag.toUpperCase(), style: PNFrost.style(10, FontWeight.w500, color: PNFrost.textMuted, tracking: 0.6)),
              const SizedBox(height: 2),
              Text(name, style: PNFrost.style(15.5, FontWeight.w700)),
              const SizedBox(height: 1),
              Text(sub, style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Initials extends StatelessWidget {
  const _Initials(this.name);

  final String name;

  @override
  Widget build(BuildContext context) {
    final i = name.split(' ').take(2).map((p) => p[0]).join().toUpperCase();
    return Container(
      width: 44,
      height: 44,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF9DB8FF)),
      child: Center(child: Text(i, style: PNFrost.style(14, FontWeight.w700, color: const Color(0xFF0B1A5C)))),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.big = false});

  final String label;
  final String value;
  final bool big;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: PNFrost.style(13.5, FontWeight.w400, color: PNFrost.textSoft)),
        Text(value, style: PNFrost.style(big ? 18 : 13.5, big ? FontWeight.w700 : FontWeight.w500)),
      ],
    );
  }
}

/// The dotted line between From and To.
class _Connector extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0x4DFFFFFF)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (double y = 2; y < size.height; y += 5) {
      canvas.drawLine(Offset(1, y), Offset(1, y + 1.5), p);
    }
  }

  @override
  bool shouldRepaint(_Connector old) => false;
}
