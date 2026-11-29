import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../design_system/design_system.dart';
import '../bills/biller_picker.dart' show BillerLogo;
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../topup/topup_data.dart' show Operator;
import '../topup/topup_who.dart' show OperatorLogo;
import '../transfer/bank_data.dart';
import '../transfer/bank_step.dart' show BankLogo;
import '../transfer/flow_ui.dart' show WalletMark;
import '../transfer/transfer_data.dart';
import '../transfer/who_step.dart' show MatchHighlight, TransferLabel;
import 'contacts_data.dart';

/// A Benny's pastel initials.
class BennyAvatar extends StatelessWidget {
  const BennyAvatar(this.contact, {super.key, required this.size});
  final Contact contact;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: contact.color,
      border: Border.all(color: Colors.white.withValues(alpha: .55), width: size > 50 ? 2.5 : 2),
    ),
    child: Text(
      contact.initials,
      style: PNTypography.bodySemi.copyWith(color: PNPalette.ink, fontSize: size * .32),
    ),
  );
}

/// The bank behind a credit card, for its plate ("Prime Zero" is Prime Bank's).
BankInfo? cardIssuer(ContactAccount a) =>
    bankNamed(a.cardBank) ?? (a.cardBank.startsWith('Prime') ? bankNamed(ownBank) : null);

/// An account's logo plate, wallet mark or operator logo.
Widget accountLogo(ContactAccount a, double size) => switch (a.kind) {
  AccountKind.wallet => PNGlassIcon(
    size: size,
    child: WalletMark(a.title, size: size * .57),
  ),
  AccountKind.prime || AccountKind.bank => BankLogo(bank: bankNamed(a.title) ?? BankInfo(a.title), size: size),
  AccountKind.topup => switch (operatorOf(a)) {
    final op? => OperatorLogo(op, size: size),
    _ => BillerLogo('SIM', size: size),
  },
  AccountKind.card => switch (cardIssuer(a)) {
    final b? => BankLogo(bank: b, size: size),
    _ => BillerLogo('CARD', size: size),
  },
};

Operator? operatorOf(ContactAccount a) => Operator.values.where((o) => o.label == a.title).firstOrNull;

/// What a way to pay is called on its own: "bKash", "GP top up", "Eastern Bank".
String wayName(ContactAccount a) => switch (a.kind) {
  AccountKind.topup => '${operatorOf(a) == Operator.gp ? 'GP' : a.title} top up',
  AccountKind.card => a.cardBank,
  _ => a.title,
};

/// A bank account or card in few words: "Prime Bank", "EBL", "SCB", "Prime Zero".
String wayShort(ContactAccount a) => switch (a.kind) {
  AccountKind.prime || AccountKind.bank => bankNamed(a.title)?.short ?? a.title,
  AccountKind.card => bankNamed(a.cardBank)?.short ?? a.cardBank,
  _ => wayName(a),
};

/// "01718 090090 · bKash", "Eastern Bank · 1041 0600 1234", "SCB •••• 4417".
String wayLine(ContactAccount a) => switch (a.kind) {
  AccountKind.wallet || AccountKind.topup => '${phoneGroup(a.number)} · ${wayName(a)}',
  AccountKind.card => '${a.cardBank} · •••• ${a.last4}',
  _ => '${a.title} · ${group4(a.number)}',
};

/// A star, filled when [on] (a favourite).
class StarMark extends StatelessWidget {
  const StarMark({super.key, required this.on, this.size = 20, this.color});
  final bool on;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.pn.colors.textPrimary;
    if (!on) return PNIcon(PNGlyph.star, size: size, color: c);
    return SvgPicture.string(
      '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg"><g fill="#000" stroke="#000" '
      'stroke-width="2" stroke-linejoin="round">${PNGlyph.star.body}</g></svg>',
      width: size,
      height: size,
      colorFilter: const ColorFilter.mode(Color(0xFFFFD36B), BlendMode.srcIn),
    );
  }
}

/// A Benny's ways to pay as a tiny row of logos: up to [max], then "+n".
class WayIcons extends StatelessWidget {
  const WayIcons(this.contact, {super.key, this.size = 20, this.max = 4});
  final Contact contact;
  final double size;
  final int max;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final ways = contact.ways;
    // A business Benny: its role first (Supplier, Salary…), then its logos.
    final role = contact.role;
    if (role != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Text(
            role,
            style: PNTypography.caption2.copyWith(color: c.textSecondary, fontWeight: FontWeight.w600),
          ),
          for (final a in ways.take(2)) accountLogo(a, size),
        ],
      );
    }
    if (ways.isEmpty) {
      return Text('No accounts yet', style: PNTypography.caption2.copyWith(color: c.textSecondary));
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        for (final a in ways.take(max)) accountLogo(a, size),
        if (ways.length > max)
          Container(
            height: size,
            constraints: BoxConstraints(minWidth: size),
            padding: const EdgeInsets.symmetric(horizontal: 5),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size / 2),
              color: Colors.white.withValues(alpha: c.isDark ? .12 : .6),
            ),
            child: Text(
              '+${ways.length - max}',
              style: PNTypography.caption3Semi.copyWith(color: c.textPrimary.withValues(alpha: .85)),
            ),
          ),
      ],
    );
  }
}

/// A wallet or top-up on a phone number's row: its mark and name.
class WayBadge extends StatelessWidget {
  const WayBadge(this.account, {super.key});
  final ContactAccount account;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(3, 3, 8, 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        color: Colors.white.withValues(alpha: c.isDark ? .1 : .6),
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .16 : .7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          accountLogo(account, 16),
          const SizedBox(width: 4),
          Text(wayName(account), style: PNTypography.caption3Semi.copyWith(color: c.textPrimary.withValues(alpha: .9))),
        ],
      ),
    );
  }
}

/// A Benny to pick: avatar, name, a line, and [trailing] (a tick, a chevron).
class BennyPickRow extends StatelessWidget {
  const BennyPickRow({
    super.key,
    required this.contact,
    required this.onTap,
    this.line,
    this.lineColor,
    this.highlight = '',
    this.trailing,
    this.dim = false,
  });
  final Contact contact;
  final VoidCallback? onTap;
  final String? line;
  final Color? lineColor;

  /// Digits in [line] to highlight (a last-4 search), as recent rows do.
  final String highlight;
  final Widget? trailing;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Opacity(
      opacity: dim ? .45 : 1,
      child: PNPressable(
        onTap: onTap,
        scale: .98,
        semanticLabel: [contact.name, ?line].join(', '),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              BennyAvatar(contact, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      contact.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                    ),
                    if (line != null)
                      MatchHighlight(
                        line!,
                        highlight,
                        style: PNTypography.caption2.copyWith(color: lineColor ?? c.textSecondary),
                      ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// "01718 090090 · 6 more": a Benny's first number and how much else they hold.
String bennySummary(Contact p) {
  final first = p.phones.firstOrNull?.number ?? (p.phone.isEmpty ? null : p.phone);
  final rest = p.ways.length - (p.phones.firstOrNull?.ways.length ?? 0);
  if (first == null) return p.ways.isEmpty ? 'No accounts yet' : '${p.ways.length} ways to pay';
  return rest <= 0 ? phoneGroup(first) : '${phoneGroup(first)} · $rest more';
}

/// "Move to another Benny": everyone but [from], favourites first.
Future<Contact?> pickOtherBenny(
  BuildContext context, {
  required List<Contact> all,
  required Contact from,
  required String what,
}) {
  final others = byFavourite([
    for (final c in all)
      if (!identical(c, from)) c,
  ]);
  return showGlassSheet<Contact>(
    context,
    builder: (ctx) {
      final c = ctx.pn.colors;
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .7),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Move to another Benny', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
              const SizedBox(height: 4),
              Text(what, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
              for (final (label, list) in [('Favourites', others.favourites), ('Bennys', others.rest)])
                if (list.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  TransferLabel(label),
                  for (final p in list)
                    BennyPickRow(contact: p, line: bennySummary(p), onTap: () => Navigator.of(ctx).pop(p)),
                ],
            ],
          ),
        ),
      );
    },
  );
}
