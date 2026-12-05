import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../design_system/design_system.dart';
import '../transfer/frost/frost_form.dart';
import '../transfer/frost/frost_other_steps.dart' show FrostBankMark;
import '../transfer/frost/frost_who_step.dart';
import '../topup/frost/frost_operator.dart';
import 'frost_bene_data.dart';

/// The face (photo or initials) with the bank / wallet badge on its corner;
/// cards wear a small VISA / Mastercard chip instead.
class BeneAvatar extends StatelessWidget {
  const BeneAvatar({super.key, required this.bene, this.size = 44});

  final FrostBene bene;
  final double size;

  @override
  Widget build(BuildContext context) {
    final badge = size * 0.42;
    final Widget? corner = switch (bene.kind) {
      BeneKind.own => null,
      BeneKind.card => BeneCardChip(network: bene.network, width: badge * 1.45),
      BeneKind.mobile => DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: PNFrost.canvas, width: 1.5)),
        child: FrostOperatorMark(bene.operator, size: badge),
      ),
      _ => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(badge * 0.3 + 1.5),
          border: Border.all(color: PNFrost.canvas, width: 1.5),
        ),
        child: FrostBankMark(bene.inst!, size: badge),
      ),
    };
    return SizedBox(
      width: size + (corner == null ? 0 : 4),
      height: size + (corner == null ? 0 : 3),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          FrostAvatar(person: bene.person, size: size),
          if (corner != null) Positioned(right: 0, bottom: 0, child: corner),
        ],
      ),
    );
  }
}

/// A tiny card face: VISA wordmark or the two Mastercard circles.
class BeneCardChip extends StatelessWidget {
  const BeneCardChip({super.key, required this.network, this.width = 26});

  final String network;
  final double width;

  @override
  Widget build(BuildContext context) {
    final h = width * 0.66, d = h * 0.56;
    return Container(
      width: width,
      height: h,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(h * 0.22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: network == 'visa'
              ? const [Color(0xFF2B4FD8), Color(0xFF14287A)]
              : const [Color(0xFF3A3D48), Color(0xFF16171C)],
        ),
        border: Border.all(color: PNFrost.canvas, width: 1.5),
      ),
      child: network == 'visa'
          ? Text('VISA', style: PNFrost.style(h * 0.36, FontWeight.w800, color: Colors.white, tracking: .3))
          : SizedBox(
              width: d * 1.6,
              height: d,
              child: Stack(
                children: [
                  Positioned(left: 0, child: _dot(d, const Color(0xFFEB001B))),
                  Positioned(left: d * 0.6, child: _dot(d, const Color(0xF2F79E1B))),
                ],
              ),
            ),
    );
  }

  Widget _dot(double d, Color c) => Container(
    width: d,
    height: d,
    decoration: BoxDecoration(shape: BoxShape.circle, color: c),
  );
}

/// The glass pill used for small actions (Clear filters, Add beneficiary…).
class BeneGlassButton extends StatelessWidget {
  const BeneGlassButton({super.key, required this.icon, required this.label, required this.onTap, this.color});

  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  /// Label and icon colour (red for Remove).
  final Color? color;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: BoxDecoration(
        color: const Color(0x12FFFFFF),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          HugeIcon(icon: icon, size: 17, color: color ?? PNFrost.text),
          const SizedBox(width: 7),
          Text(label, style: PNFrost.style(14, FontWeight.w600, color: color ?? PNFrost.text)),
        ],
      ),
    ),
  );
}

/// Label / value rows in one glass card (review, detail).
class BeneRows extends StatelessWidget {
  const BeneRows(this.rows, {super.key});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => FrostCard(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const Divider(height: 1, thickness: 1, color: Color(0x14FFFFFF)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rows[i].$1, style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(rows[i].$2, textAlign: TextAlign.right, style: PNFrost.style(13.5, FontWeight.w600)),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

/// The main action's label: "Send money", "Send to card" or "Recharge".
String beneSendLabel(FrostBene b) => switch (b.kind) {
  BeneKind.card => 'Send to card',
  BeneKind.mobile => 'Recharge',
  _ => 'Send money',
};

/// The label / value rows a beneficiary shows (review, detail sheet).
List<(String, String)> beneRows(FrostBene b) => b.kind == BeneKind.mobile
    ? [
        ('Name', b.title),
        ('Mobile number', frostMobileLabel(b.number)),
        ('Operator', b.operator),
        ('Connection', b.connection),
      ]
    : [
  ('Name', b.name),
  if (b.nickname?.isNotEmpty ?? false) ('Nickname', b.nickname!),
  switch (b.kind) {
    BeneKind.wallet => ('Wallet', b.inst!.name),
    BeneKind.card => ('Card', '${b.network == 'visa' ? 'VISA' : 'Mastercard'} ${b.cardType}'),
    _ => ('Bank', b.bankName),
  },
  if (b.kind == BeneKind.card) ('Issued by', b.bankName),
  (
    switch (b.kind) {
      BeneKind.wallet => 'Mobile number',
      BeneKind.card => 'Card number',
      _ => 'Account number',
    },
    b.kind == BeneKind.card ? '•••• •••• •••• ${b.number.substring(b.number.length - 4)}' : b.person.accountLabel,
  ),
  if (b.branch != null) ('Branch', b.branch!.split(' · ').first),
  if (b.branch != null) ('Routing', b.branch!.split('Routing ').last),
];

/// "Locked" note under details that can't change.
class BeneLockNote extends StatelessWidget {
  const BeneLockNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: HugeIcon(icon: HugeIcons.strokeRoundedSquareLock02, size: 14, color: PNFrost.textMuted),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
        ),
      ],
    ),
  );
}
