import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../transfer/transfer_data.dart' show phoneGroup;
import '../transfer/who_step.dart' show TransferLabel;
import 'benny_book.dart';
import 'benny_search_field.dart';
import 'bennys_ui.dart';
import 'contacts_data.dart';
import 'your_accounts.dart' show YouAvatar;

/// Transfer, Top Up and Pay Bill pick people from My Bennys, the one list of
/// people. A favourite is a starred Benny; each flow shows the Bennys it can
/// pay, by the kinds of account it uses.
enum BennyUse {
  transfer(
    {AccountKind.prime, AccountKind.bank, AccountKind.wallet},
    'Send to',
    'Pick how',
    'a bank account or wallet',
  ),
  topup({AccountKind.topup}, 'Top up', 'Pick a number', 'a top-up number'),
  card({AccountKind.card}, 'Pay', 'Pick a card', 'a credit card');

  const BennyUse(this.kinds, this.verb, this.pickLine, this.has);
  final Set<AccountKind> kinds;
  final String verb;
  final String pickLine;

  /// "Everyone with a bank account or wallet".
  final String has;
}

/// Narrows a flow's accounts further (Transfer opened for bKash: bKash only).
typedef WayFilter = bool Function(ContactAccount);

/// [c]'s accounts this flow can pay, the last used first.
List<ContactAccount> usableWays(Contact c, BennyUse use, {BennyBook? book, WayFilter? only}) => (book ?? bennyBook)
    .ways(c)
    .where((a) => use.kinds.contains(a.kind) && (only?.call(a) ?? true))
    .toList();

/// Starred Bennys this flow can pay, in My Bennys' order.
List<Contact> favouritesFor(BennyUse use, {BennyBook? book, WayFilter? only}) => [
  // [BennyBook.shown]: nobody on Day 1 or under My Bennys' "No Bennys" demo.
  for (final c in (book ?? bennyBook).shown)
    if (c.favourite && usableWays(c, use, book: book, only: only).isNotEmpty) c,
];

/// Everyone this flow can pay, A–Z.
List<Contact> allFor(BennyUse use, {BennyBook? book, WayFilter? only}) =>
    [
      for (final c in (book ?? bennyBook).shown)
        if (usableWays(c, use, book: book, only: only).isNotEmpty) c,
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

/// "Prime NOW · BRAC Bank · bKash": what a row can pay, in short.
String usableLine(Contact c, BennyUse use, {WayFilter? only}) {
  final ways = usableWays(c, use, only: only);
  final names = [for (final a in ways) use == BennyUse.topup ? '${phoneGroup(a.number)} · ${a.title}' : wayShort(a)];
  return names.take(3).join(' · ') + (names.length > 3 ? ' · +${names.length - 3}' : '');
}

/// The Benny's account to pay: one goes straight on; several ask "Pick how"
/// (the last used first), as Home's Bennys widget does.
Future<ContactAccount?> pickBennyWay(BuildContext context, Contact c, BennyUse use, {WayFilter? only}) async {
  final ways = usableWays(c, use, only: only);
  if (ways.isEmpty) return null;
  if (ways.length == 1) return ways.single;
  final last = bennyBook.lastUsed(c);
  return showGlassSheet<ContactAccount>(
    context,
    builder: (ctx) {
      final col = ctx.pn.colors;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              BennyAvatar(c, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      use == BennyUse.card ? 'Pay ${c.firstName}’s card' : '${use.verb} ${c.firstName}',
                      style: PNTypography.titleL.copyWith(color: col.textPrimary),
                    ),
                    Text(use.pickLine, style: PNTypography.caption1.copyWith(color: col.textSecondary, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final a in ways)
            PNPressable(
              onTap: () => Navigator.of(ctx).pop(a),
              scale: .98,
              semanticLabel: '${a.title}, ${a.numberLine}',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    accountLogo(a, 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.title, style: PNTypography.bodySemi.copyWith(color: col.textPrimary)),
                          Text(
                            a.line,
                            style: PNTypography.caption2.copyWith(color: col.textSecondary, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    if (identical(a, last))
                      Text('Last used', style: PNTypography.caption2.copyWith(color: col.accentWord, fontSize: 12)),
                    const SizedBox(width: 6),
                    PNIcon(PNGlyph.chevronRight, size: 15, color: col.textSecondary),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
        ],
      );
    },
  );
}

/// You (your own accounts, set apart with the YOU badge), then favourite
/// Bennys: one tap each.
class BennyStrip extends StatelessWidget {
  const BennyStrip({
    super.key,
    required this.people,
    required this.onPick,
    this.you,
    this.youLabel = 'You',
    this.youInitials = 'MK',
    this.onLongPress,
    this.badge,
  });

  final List<Contact> people;

  /// A small mark on a Benny's avatar (Pay Bill: their card's bank).
  final Widget? Function(Contact)? badge;
  final ValueChanged<Contact> onPick;

  /// Your own account(s) for this flow, first in the strip.
  final VoidCallback? you;
  final String youLabel;

  /// The customer's initials (My Bennys' default customer is Mariah Khatun).
  final String youInitials;
  final void Function(Contact, Rect)? onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    Widget cell({
      required Widget avatar,
      required String name,
      required VoidCallback onTap,
      String? semantic,
      GestureLongPressCallback? hold,
    }) =>
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: PNPressable(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            onLongPress: hold,
            scale: .92,
            semanticLabel: semantic ?? name,
            child: SizedBox(
              width: 60,
              child: Column(
                children: [
                  SizedBox(height: 56, child: Center(child: avatar)),
                  const SizedBox(height: 4),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.label.copyWith(color: c.textPrimary, letterSpacing: 0),
                  ),
                ],
              ),
            ),
          ),
        );
    // Nothing to show (no You under a wallet filter, no starred Bennys): no
    // empty row; the empty line sits right under the label.
    if (you == null && people.isEmpty) return const SizedBox.shrink();
    // The avatar row, plus one name line at the reader's text size (no clipping at large text).
    final nameLine = MediaQuery.textScalerOf(context).scale(12) * 1.25;
    return SizedBox(
      height: 64 + nameLine + 4,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        children: [
          if (you != null)
            cell(
              avatar: YouAvatar(initials: youInitials, size: 52),
              name: youLabel,
              onTap: you!,
              semantic: '$youLabel, your own',
            ),
          for (final p in people)
            Builder(
              builder: (cellCtx) => cell(
                avatar: switch (badge?.call(p)) {
                  final b? => SizedBox(
                    width: 58,
                    height: 56,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(left: 3, top: 2, child: BennyAvatar(p, size: 52)),
                        Positioned(right: 0, bottom: 0, child: b),
                      ],
                    ),
                  ),
                  _ => BennyAvatar(p, size: 52),
                },
                name: p.firstName,
                onTap: () => onPick(p),
                hold: onLongPress == null
                    ? null
                    : () {
                        final box = cellCtx.findRenderObject()! as RenderBox;
                        onLongPress!(p, box.localToGlobal(Offset.zero) & box.size);
                      },
              ),
            ),
        ],
      ),
    );
  }
}

/// "All Bennys": everyone this flow can pay, with its own search;
/// favourites first, then A–Z. Pops the Benny.
Future<Contact?> showAllBennys(BuildContext context, BennyUse use, {WayFilter? only, String? has}) =>
    showGlassSheet<Contact>(
      context,
      tall: true,
      builder: (ctx) => _AllBennys(use: use, only: only, has: has),
    );

class _AllBennys extends StatefulWidget {
  const _AllBennys({required this.use, this.only, this.has});
  final BennyUse use;
  final WayFilter? only;

  /// "Everyone with bKash" when narrowed.
  final String? has;

  @override
  State<_AllBennys> createState() => _AllBennysState();
}

class _AllBennysState extends State<_AllBennys> {
  final _q = TextEditingController();

  @override
  void initState() {
    super.initState();
    _q.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final all = matchContacts(allFor(widget.use, only: widget.only), _q.text);
    final favs = [for (final p in all) if (p.favourite) p];
    final rest = [for (final p in all) if (!p.favourite) p];
    Widget row(Contact p) => BennyPickRow(
      contact: p,
      line: usableLine(p, widget.use, only: widget.only),
      onTap: () => Navigator.of(context).pop(p),
      trailing: PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('All Bennys', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 2),
        Text(
          'Everyone with ${widget.has ?? widget.use.has}',
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 12),
        BennySearchField(controller: _q, hint: 'Search Bennys'),
        const SizedBox(height: 6),
        Expanded(
          child: ListView(
            padding: EdgeInsets.zero,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              for (final (label, list) in [('Favorites', favs), ('Bennys', rest)])
                if (list.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  TransferLabel(label),
                  for (final p in list) row(p),
                ],
              if (all.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: Text(
                    'No Benny matches “${_q.text.trim()}”.',
                    textAlign: TextAlign.center,
                    style: PNTypography.body.copyWith(color: c.textSecondary),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Pay Bill's mark on a Benny: a card pill, styled like the YOU badge, so a
/// tap reads as "pay their card".
Widget? cardBadge(Contact c) {
  if (usableWays(c, BennyUse.card).isEmpty) return null;
  return Builder(
    builder: (context) {
      final accent = context.pn.colors.accent;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: accent),
        ),
        child: PNIcon(PNGlyph.card, size: 11, color: accent),
      );
    },
  );
}

/// Under the Favorites strip, full width: "All Bennys with a top-up number · 12 ›"
/// (those this flow can pay). Opens the All Bennys sheet; hidden at 0.
class SeeAllBennysRow extends StatelessWidget {
  const SeeAllBennysRow({super.key, required this.count, required this.onTap, this.label = 'See all Bennys'});
  final int count;
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    // Nobody to list (Day 1, or no one with this kind of account): no row.
    if (count == 0) return const SizedBox.shrink();
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '$label, $count',
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: Colors.white.withValues(alpha: c.isDark ? .07 : .5),
          border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .14 : .7)),
        ),
        child: Row(
          children: [
            PNIcon(PNGlyph.users, size: 17, color: c.textPrimary),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 14))),
            Text('$count', style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
            const SizedBox(width: 4),
            PNIcon(PNGlyph.chevronRight, size: 14, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}
