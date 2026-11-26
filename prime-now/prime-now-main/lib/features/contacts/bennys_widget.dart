import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../dashboard/data/home_controller.dart' show TileSize;
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../topup/topup_data.dart' show Operator;
import '../transfer/flow_ui.dart' show flowAmber, WalletAvatar;
import '../transfer/transfer_data.dart' show bkash, nagad;
import 'benny_book.dart';
import 'contacts_data.dart';

/// What the Bennys widget asks Home to open.
abstract final class BennyAction {
  /// The list with search focused; a new Benny.
  static const search = 'Search';
  static const add = 'Add';

  /// "Page:{id}": their page (with nothing saved, "What do you want to add
  /// for …?").
  static String page(int id) => 'Page:$id';

  /// "Pay:{id}:{account index}": that account's flow at its amount step.
  static String pay(int id, int account) => 'Pay:$id:$account';
}

String _taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');

String _ago(DateTime now, DateTime at) {
  final d = DateTime(now.year, now.month, now.day).difference(DateTime(at.year, at.month, at.day)).inDays;
  return d <= 0 ? 'today' : (d < 7 ? '${d}d ago' : (d < 31 ? '${d ~/ 7}w ago' : '${d ~/ 30}mo ago'));
}

/// A way to pay, as a small mark: "P", the bank glyph, "bK" / "N", the
/// phone glyph, the card glyph.
({String? text, PNGlyph? glyph}) _mark(ContactAccount a) => switch (a.kind) {
  AccountKind.prime => (text: 'P', glyph: null),
  AccountKind.bank => (text: null, glyph: PNGlyph.bank),
  AccountKind.wallet => (text: a.title == bkash ? 'bK' : (a.title == nagad ? 'N' : a.title[0]), glyph: null),
  AccountKind.topup => (text: null, glyph: PNGlyph.phone),
  AccountKind.card => (text: null, glyph: PNGlyph.card),
};

/// The chip's words on L: "Prime NOW", "bKash", "Top up GP", "Pay card".
String wayLabel(ContactAccount a) => switch (a.kind) {
  AccountKind.topup => 'Top up ${Operator.values.where((o) => o.label == a.title).firstOrNull?.mark ?? a.title}',
  AccountKind.card => 'Pay card',
  _ => a.title,
};

/// The account in words when nothing was paid yet: "City Bank card ••1002".
String _accountWords(ContactAccount a) => switch (a.kind) {
  AccountKind.card => '${a.cardBank} card ••${a.last4}',
  AccountKind.wallet || AccountKind.topup => '${a.title} ${a.numberLine}',
  _ => '${a.title} ••${a.last4}',
};

/// My Bennys on Home: the people, and every way to pay each of them.
/// - S: up to four faces, and how many people and ways there are.
/// - M: four Bennys (each with its ways as tiny chips) and Add; a Benny
///   opens "Pick how".
/// - L: the top Benny (this month's sent and received, hidden until the eye;
///   a chip per account, straight to its flow), the next three, Add a Benny.
/// Order: pinned, then most paid in 90 days, then the rest; nothing saved
/// last.
class BennysWidget extends StatefulWidget {
  const BennysWidget({super.key, required this.size, required this.book, required this.open});

  final TileSize size;
  final BennyBook book;
  final void Function([String? action]) open;

  @override
  State<BennysWidget> createState() => _BennysWidgetState();
}

class _BennysWidgetState extends State<BennysWidget> {
  bool _shown = false;

  BennyBook get _b => widget.book;
  void _open([String? a]) => widget.open(a);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _b,
    builder: (context, _) => switch (widget.size) {
      TileSize.s || TileSize.icon => _small(context),
      TileSize.m => _medium(context),
      TileSize.l => _large(context),
    },
  );

  /// A Benny: "Pick how", or with nothing saved, their add step.
  void _tapBenny(Contact c) => c.accounts.isEmpty
      ? _open(BennyAction.page(c.id))
      : showPickHow(context, book: _b, contact: c, open: widget.open);

  // ── S ──

  Widget _small(BuildContext context) {
    final c = context.pn.colors;
    final people = _b.ordered;
    final ways = people.fold(0, (s, p) => s + p.accounts.length);
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
      onTap: () => _open(people.isEmpty ? BennyAction.add : null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (people.isEmpty)
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: c.isDark ? .1 : .55),
                border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .25 : .7)),
              ),
              child: Center(child: PNIcon(PNGlyph.users, size: 20, color: c.textPrimary)),
            )
          else
            SizedBox(
              height: 44,
              child: Stack(
                children: [
                  for (final (i, p) in people.take(4).indexed)
                    Positioned(left: i * 26.0, child: BennyAvatar(p, size: 40, ring: true)),
                ],
              ),
            ),
          const Spacer(),
          const PNAccentTitle('My', ' Bennys'),
          const SizedBox(height: 2),
          Text(
            people.isEmpty ? 'Add your first Benny' : '${people.length} people · $ways ways to pay',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PNTypography.caption2Medium.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }

  // ── M ──

  Widget _medium(BuildContext context) {
    final c = context.pn.colors;
    final people = _b.ordered.take(4).toList();
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      onTap: _open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: PNAccentTitle('My', ' Bennys')),
              PNPressable(
                onTap: () => _open(BennyAction.search),
                scale: .95,
                semanticLabel: 'Search Bennys',
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Row(
                    children: [
                      PNIcon(PNGlyph.search, size: 14, color: c.textSecondary),
                      const SizedBox(width: 4),
                      Text('Search', style: PNTypography.caption2Medium.copyWith(color: c.textSecondary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final p in people)
                PNPressable(
                  onTap: () => _tapBenny(p),
                  scale: .94,
                  semanticLabel: p.accounts.isEmpty
                      ? '${p.firstName}, no account saved yet'
                      : '${p.firstName}, ${p.accounts.length} ways to pay',
                  child: SizedBox(
                    width: 60,
                    child: Column(
                      children: [
                        Opacity(opacity: p.accounts.isEmpty ? .55 : 1, child: BennyAvatar(p, size: 40)),
                        const SizedBox(height: 4),
                        Text(
                          p.firstName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PNTypography.caption2Medium.copyWith(color: c.textPrimary),
                        ),
                        const SizedBox(height: 3),
                        _KindChips(contact: p),
                      ],
                    ),
                  ),
                ),
              for (var i = people.length; i < 4; i++) const SizedBox(width: 60),
              PNPressable(
                onTap: () => _open(BennyAction.add),
                scale: .94,
                semanticLabel: 'Add a Benny',
                child: SizedBox(
                  width: 52,
                  child: Column(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: c.isDark ? .1 : .55),
                          border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .25 : .7)),
                        ),
                        child: Center(child: PNIcon(PNGlyph.plus, size: 18, color: c.textPrimary)),
                      ),
                      const SizedBox(height: 4),
                      Text('Add', style: PNTypography.caption2Medium.copyWith(color: c.textPrimary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── L ──

  Widget _large(BuildContext context) {
    final c = context.pn.colors;
    final people = _b.ordered;
    final muted = PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12);
    final top = people.where((p) => p.accounts.isNotEmpty).firstOrNull;
    final rest = people.where((p) => p != top).take(3).toList();
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: PNAccentTitle('My', ' Bennys')),
              PNPressable(
                onTap: _open,
                scale: .95,
                semanticLabel: 'See all',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text('See all ›', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (top != null) _topCard(context, top),
          const SizedBox(height: 6),
          for (final p in rest) _row(context, p, muted),
          const Spacer(),
          PNPressable(
            onTap: () => _open(BennyAction.add),
            scale: .97,
            semanticLabel: 'Add a Benny',
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: Colors.white.withValues(alpha: c.isDark ? .1 : .55),
                border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  PNIcon(PNGlyph.plus, size: 16, color: c.textPrimary),
                  const SizedBox(width: 6),
                  Text('Add a Benny', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _topCard(BuildContext context, Contact p) {
    final c = context.pn.colors;
    final m = _b.thisMonth(p);
    final total = m.sent + m.received;
    final ways = _b.ways(p);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Colors.white.withValues(alpha: c.isDark ? .08 : .45),
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .16 : .6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PNPressable(
            onTap: () => _open(BennyAction.page(p.id)),
            scale: .98,
            semanticLabel: '${p.name}, open their page',
            child: Row(
              children: [
                BennyAvatar(p, size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                      ),
                      Text(
                        _b.isPinned(p) ? 'Pinned' : 'Your most paid Benny',
                        style: PNTypography.caption2.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('This month', style: PNTypography.caption2Medium.copyWith(color: c.textSecondary)),
              const Spacer(),
              Text(
                _shown ? 'Sent ${_taka(m.sent)} · Received ${_taka(m.received)}' : 'Sent ৳ •••• · Received ৳ ••••',
                style: PNTypography.caption2Medium.copyWith(color: c.textPrimary),
              ),
              PNPressable(
                onTap: () => setState(() => _shown = !_shown),
                scale: .9,
                semanticLabel: _shown ? 'Hide amounts' : 'Show amounts',
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: PNIcon(_shown ? PNGlyph.eyeOff : PNGlyph.eye, size: 15, color: c.textSecondary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 5,
              child: Row(
                children: [
                  if (total == 0)
                    Expanded(
                      child: ColoredBox(color: Colors.white.withValues(alpha: c.isDark ? .12 : .5)),
                    )
                  else ...[
                    if (m.sent > 0)
                      Expanded(
                        flex: m.sent,
                        child: ColoredBox(color: Colors.white.withValues(alpha: .55)),
                      ),
                    if (m.received > 0)
                      Expanded(
                        flex: m.received,
                        child: ColoredBox(color: c.accentWord),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final a in ways.take(4))
                _WayChip(account: a, onTap: () => _open(BennyAction.pay(p.id, p.accounts.indexOf(a)))),
              if (ways.length > 4)
                _WayChip.more(
                  label: '+${ways.length - 4}',
                  onTap: () => showPickHow(context, book: _b, contact: p, open: widget.open),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, Contact p, TextStyle muted) {
    final c = context.pn.colors;
    final last = _b.sentTo(p).firstOrNull;
    final none = p.accounts.isEmpty;
    final line = none
        ? 'No account saved yet'
        : last != null
        ? 'Last ${_taka(last.amount)} · ${last.via} · ${_ago(_b.now, last.at)}'
        : _accountWords(p.accounts.first);
    return PNPressable(
      onTap: () => _tapBenny(p),
      scale: .98,
      semanticLabel: '${p.name}, $line',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Opacity(opacity: none ? .55 : 1, child: BennyAvatar(p, size: 30)),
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
                    line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: none ? muted.copyWith(color: flowAmber) : muted,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            if (none)
              _WayChip.more(label: '+ Add', onTap: () => _open(BennyAction.page(p.id)))
            else
              for (final t in p.tags.take(2))
                Padding(
                  padding: const EdgeInsets.only(left: 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      color: Colors.white.withValues(alpha: c.isDark ? .1 : .5),
                    ),
                    child: Text(t, style: PNTypography.caption3.copyWith(color: c.textSecondary)),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

/// A Benny's initials on their pastel; [ring] in the card's colour (for
/// overlapping faces).
class BennyAvatar extends StatelessWidget {
  const BennyAvatar(this.contact, {super.key, required this.size, this.ring = false});
  final Contact contact;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: contact.color,
      border: Border.all(
        color: ring ? context.pn.colors.canvas.withValues(alpha: .7) : Colors.white.withValues(alpha: .55),
        width: 2,
      ),
    ),
    child: Text(
      contact.initials,
      style: PNTypography.caption1Semi.copyWith(color: PNPalette.ink, fontSize: size * .34),
    ),
  );
}

/// Under a Benny on M: a tiny chip per kind of account (up to 3, then +n),
/// or one amber + when nothing is saved.
class _KindChips extends StatelessWidget {
  const _KindChips({required this.contact});
  final Contact contact;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    if (contact.accounts.isEmpty) return const _Tiny(text: '+', color: flowAmber);
    final kinds = [for (final k in AccountKind.values) ?contact.accounts.where((a) => a.kind == k).firstOrNull];
    // Shrinks rather than clips in a small preview (the widget gallery).
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, a) in kinds.take(3).indexed) ...[
            if (i > 0) const SizedBox(width: 2),
            _Tiny(text: _mark(a).text, glyph: _mark(a).glyph, color: c.textPrimary),
          ],
          if (kinds.length > 3) ...[
            const SizedBox(width: 2),
            _Tiny(text: '+${kinds.length - 3}', color: c.textSecondary),
          ],
        ],
      ),
    );
  }
}

class _Tiny extends StatelessWidget {
  const _Tiny({required this.color, this.text, this.glyph});
  final String? text;
  final PNGlyph? glyph;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: text != null && text!.length > 1 ? null : 15,
    height: 15,
    constraints: const BoxConstraints(minWidth: 15),
    padding: const EdgeInsets.symmetric(horizontal: 3),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(5),
      color: color.withValues(alpha: .14),
      border: Border.all(color: color.withValues(alpha: .35), width: .8),
    ),
    alignment: Alignment.center,
    child: glyph != null
        ? PNIcon(glyph!, size: 9, color: color)
        : Text(text ?? '', style: PNTypography.caption3.copyWith(color: color, fontSize: 9, height: 1)),
  );
}

class _WayChip extends StatelessWidget {
  const _WayChip({required ContactAccount this.account, required this.onTap}) : label = null;
  const _WayChip.more({required String this.label, required this.onTap}) : account = null;
  final ContactAccount? account;
  final String? label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final a = account;
    final text = label ?? wayLabel(a!);
    return PNPressable(
      onTap: onTap,
      scale: .95,
      semanticLabel: text,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          color: Colors.white.withValues(alpha: c.isDark ? .1 : .55),
          border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (a?.kind == AccountKind.card) ...[
              PNIcon(PNGlyph.card, size: 13, color: c.textPrimary),
              const SizedBox(width: 5),
            ],
            Text(text, style: PNTypography.caption2Medium.copyWith(color: c.textPrimary)),
          ],
        ),
      ),
    );
  }
}

/// "Pay {name} · Pick how": each saved account (the last used first, then
/// by section), at most four, then "+n more · Open {name}'s page". A row
/// opens that flow at its amount step; the security steps still run.
Future<void> showPickHow(
  BuildContext context, {
  required BennyBook book,
  required Contact contact,
  required void Function([String? action]) open,
}) => showGlassSheet<void>(
  context,
  builder: (ctx) {
    final c = ctx.pn.colors;
    final ways = book.ways(contact);
    final last = book.lastUsed(contact);
    final lastPaid = book.sentTo(contact).firstOrNull;
    void go(String action) {
      Navigator.of(ctx).pop();
      open(action);
    }

    String hint(ContactAccount a) {
      if (identical(a, last) && lastPaid != null) return 'Last used · ${_taka(lastPaid.amount)}';
      return switch (a.kind) {
        AccountKind.prime => 'Instant · free',
        AccountKind.topup => a.type ?? '',
        AccountKind.card => a.holder ?? contact.name.toUpperCase(),
        AccountKind.bank => a.branch == null ? '' : '${a.branch} branch',
        AccountKind.wallet => '',
      };
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            BennyAvatar(contact, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Pay ${contact.firstName}', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
                  Text('Pick how', style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final a in ways.take(4))
          PNPressable(
            onTap: () => go(BennyAction.pay(contact.id, contact.accounts.indexOf(a))),
            scale: .98,
            semanticLabel: '${a.title}, ${a.numberLine}',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  _WayGlyph(a),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                        Text(a.numberLine, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12)),
                      ],
                    ),
                  ),
                  Text(
                    hint(a),
                    style: PNTypography.caption2.copyWith(
                      color: identical(a, last) ? c.accentWord : c.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 6),
                  PNIcon(PNGlyph.chevronRight, size: 15, color: c.textSecondary),
                ],
              ),
            ),
          ),
        if (ways.length > 4)
          PNPressable(
            onTap: () => go(BennyAction.page(contact.id)),
            scale: .98,
            semanticLabel: 'Open ${contact.firstName}’s page',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                '+${ways.length - 4} more · Open ${contact.firstName}’s page',
                style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
              ),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  },
);

class _WayGlyph extends StatelessWidget {
  const _WayGlyph(this.account);
  final ContactAccount account;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    if (account.kind == AccountKind.wallet) return WalletAvatar(account.title, size: 38);
    final m = _mark(account);
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), color: c.textPrimary.withValues(alpha: .1)),
      child: Center(
        child: m.glyph != null
            ? PNIcon(m.glyph!, size: 18, color: c.textPrimary)
            : Text(m.text ?? '', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
      ),
    );
  }
}
