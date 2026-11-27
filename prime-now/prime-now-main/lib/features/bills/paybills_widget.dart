import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/data/home_controller.dart' show TileSize;
import 'bill_data.dart';
import 'biller_picker.dart' show BillerLogo;
import 'paybills_status.dart';

/// What the Pay Bills widget asks Home to open.
abstract final class PayBillsAction {
  /// "Saved:{index}": that saved biller, its answers filled in.
  static String saved(int i) => 'Saved:$i';

  /// "Category:{label}": All billers with that kind's chip.
  static String category(BillCategory c) => 'Category:${c.label}';
}

String _taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Oct" from "2026-10".
String _mon(String? key) => key == null ? '' : _months[int.parse(key.split('-')[1]) - 1];

/// "4521 •••• 9083".
String maskedToken(String t) => '${t.substring(0, 4)} •••• ${t.substring(t.length - 4)}';

/// The category row: Electricity, Water, Internet, Card, Education (More is
/// the full picker).
const _categories = [
  BillCategory.electricity,
  BillCategory.water,
  BillCategory.internet,
  BillCategory.creditCard,
  BillCategory.education,
];

/// Pay Bills on Home: the billers you pay, two taps from paying. (When bills
/// are due is the Upcoming widget's.)
/// - S: the unpaid bill (Pay now), else a prepaid meter (Recharge), else
///   all paid.
/// - M: four billers with their status (৳ due, Paid, Pay, Recharge), + New.
/// - L: every saved biller with its line, status and action (a prepaid
///   token copies in full, never shown), and the categories.
/// Status colour is on chips and text only.
class PayBillsWidget extends StatelessWidget {
  const PayBillsWidget({super.key, required this.size, required this.book, required this.open});

  final TileSize size;
  final PayBillsBook book;
  final void Function([String? action]) open;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: book,
    builder: (context, _) {
      if (book.shown.isEmpty) return _empty(context);
      return switch (size) {
        TileSize.s || TileSize.icon => _small(context),
        TileSize.m => _medium(context),
        TileSize.l => _large(context),
      };
    },
  );

  int _index(BillerStatus s) => book.saved.indexOf(s.saved);
  void _openSaved(BillerStatus s) => open(PayBillsAction.saved(_index(s)));

  // ── S ──

  Widget _small(BuildContext context) {
    final c = context.pn.colors;
    final list = book.ordered;
    final due = list.where((s) => s.state == BillerState.due).firstOrNull;
    final meter = list.where((s) => s.state == BillerState.prepaid).firstOrNull;
    final pick = due ?? meter;
    final title = PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15);
    final muted = PNTypography.caption2.copyWith(color: c.textSecondary);
    if (pick == null) {
      return PNCard(
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 12),
        onTap: open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PNAppTile(PNApp.pay, size: 44),
            const Spacer(),
            const PNAccentTitle('Pay', ' Bills'),
            Text('All paid for ${book.monthName}', style: PNTypography.caption2Medium.copyWith(color: c.accentWord)),
            const SizedBox(height: 8),
            _LightPill(label: 'Pay a bill', onTap: open),
          ],
        ),
      );
    }
    final isDue = pick.state == BillerState.due;
    // A bill with no amount to show (as released): "+ New", the biller's
    // name in full, and just "Pay".
    final plain = isDue && pick.amount == null;
    final days = pick.rechargedAt == null
        ? 0
        : DateUtils.dateOnly(book.now).difference(DateUtils.dateOnly(pick.rechargedAt!)).inDays;
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              BillerLogo(pick.biller.monogram, size: 40),
              const Spacer(),
              plain
                  ? PNNewPill(onTap: open)
                  : isDue
                  ? _Chip(label: 'Due ${_taka(pick.amount!)}', color: context.pn.colors.amberText)
                  : const _Chip(label: 'Prepaid'),
            ],
          ),
          const Spacer(),
          Text(pick.saved.nickname, maxLines: 1, overflow: TextOverflow.ellipsis, style: title),
          Text(
            plain
                ? pick.biller.name
                : isDue
                ? '${pick.biller.name} · ${_mon(pick.month)} bill'
                : 'Last ${_taka(pick.amount ?? 0)} · $days day${days == 1 ? '' : 's'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
          const SizedBox(height: 8),
          _LightPill(
            label: plain
                ? 'Pay'
                : isDue
                ? 'Pay now'
                : 'Recharge',
            onTap: () => _openSaved(pick),
          ),
        ],
      ),
    );
  }

  // ── M ──

  Widget _medium(BuildContext context) {
    final c = context.pn.colors;
    final list = book.ordered.take(4).toList();
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: PNAccentTitle('Pay', ' Bills')),
              Text(
                '${_months[book.now.month - 1]} · ${book.paidCount} of ${book.billCount} paid',
                style: PNTypography.caption2Medium.copyWith(color: c.textSecondary),
              ),
            ],
          ),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final s in list)
                PNPressable(
                  onTap: () => _openSaved(s),
                  scale: .94,
                  semanticLabel: '${s.saved.nickname}, ${_status(s)}',
                  child: SizedBox(
                    width: 62,
                    child: Column(
                      children: [
                        BillerLogo(s.biller.monogram, size: 38),
                        const SizedBox(height: 5),
                        Text(
                          s.saved.nickname,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PNTypography.caption2Medium.copyWith(color: c.textPrimary),
                        ),
                        const SizedBox(height: 4),
                        _StatusChip(s),
                      ],
                    ),
                  ),
                ),
              for (var i = list.length; i < 4; i++) const SizedBox(width: 62),
              PNPressable(
                onTap: open,
                scale: .94,
                semanticLabel: 'New biller',
                child: SizedBox(
                  width: 50,
                  child: Column(
                    children: [
                      _GlassCircle(glyph: PNGlyph.plus, size: 38),
                      const SizedBox(height: 5),
                      Text('New', style: PNTypography.caption2Medium.copyWith(color: c.textPrimary)),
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

  static String _status(BillerStatus s) => switch (s.state) {
    BillerState.due => s.amount == null ? 'Pay' : 'Due ${_taka(s.amount!)}',
    BillerState.paid => 'Paid',
    BillerState.card => 'Pay',
    BillerState.prepaid => 'Recharge',
  };

  // ── L ──

  Widget _large(BuildContext context) {
    final c = context.pn.colors;
    final list = book.ordered.take(5).toList();
    final muted = PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 12);
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: PNAccentTitle('Pay', ' Bills')),
              PNPressable(
                onTap: open,
                scale: .95,
                semanticLabel: 'See all',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text('See all ›', style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
                ),
              ),
            ],
          ),
          Text('${book.monthName} · ${_taka(book.paidTotal)} paid · ${book.toGo} to go', style: muted),
          const SizedBox(height: 6),
          for (final s in list) _row(context, s, muted),
          const Spacer(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final cat in _categories)
                _CategoryCell(
                  glyph: cat.glyph,
                  label: cat == BillCategory.creditCard ? 'Card' : cat.label,
                  onTap: () => open(PayBillsAction.category(cat)),
                ),
              _CategoryCell(glyph: PNGlyph.more, label: 'More', onTap: open),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, BillerStatus s, TextStyle muted) {
    final c = context.pn.colors;
    final sub = switch (s.state) {
      BillerState.due => 'Account ${_grouped(s.saved.values['account'] ?? '')} · ${_mon(s.month)} bill',
      BillerState.card => 'Credit card · you type the amount',
      BillerState.paid => 'Paid ${_taka(s.amount ?? 0)} · ${dayMonth(s.paidOn!)}',
      BillerState.prepaid => 'Last token ${maskedToken(s.token!)}',
    };
    return PNPressable(
      onTap: () => _openSaved(s),
      scale: .98,
      semanticLabel: '${s.saved.nickname}, $sub',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            BillerLogo(s.biller.monogram, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.saved.nickname,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
                  ),
                  Row(
                    children: [
                      Flexible(
                        child: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
                      ),
                      if (s.state == BillerState.prepaid && s.token != null)
                        PNPressable(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: s.token!));
                            HapticFeedback.lightImpact();
                            showPNToast(context, 'Token copied');
                          },
                          scale: .9,
                          semanticLabel: 'Copy token',
                          child: Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: PNIcon(PNGlyph.copy, size: 13, color: c.textSecondary),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            if (s.state == BillerState.due && s.amount != null)
              _Chip(label: 'Due ${_taka(s.amount!)}', color: context.pn.colors.amberText)
            else if (s.state == BillerState.paid)
              _Chip(label: 'Paid', color: c.accentWord, check: true),
            if (s.state != BillerState.paid) ...[
              const SizedBox(width: 6),
              _SmallPill(label: s.state == BillerState.prepaid ? 'Recharge' : 'Pay', onTap: () => _openSaved(s)),
            ],
          ],
        ),
      ),
    );
  }

  static String _grouped(String n) => n.replaceAllMapped(RegExp(r'.{1,4}'), (m) => '${m.group(0)} ').trim();

  // ── Empty ──

  Widget _empty(BuildContext context) {
    final c = context.pn.colors;
    final small = size == TileSize.s || size == TileSize.icon;
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (small) const PNAppTile(PNApp.pay, size: 44) else const PNAccentTitle('Pay', ' Bills'),
          const Spacer(),
          if (small) const PNAccentTitle('Pay', ' Bills'),
          Text(
            small ? 'Save a biller, pay in two taps' : 'Save a biller once, pay it in two taps',
            style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: small ? 12 : 13),
          ),
          if (!small) ...[
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final cat in _categories.take(4))
                  _CategoryCell(
                    glyph: cat.glyph,
                    label: cat == BillCategory.creditCard ? 'Card' : cat.label,
                    onTap: () => open(PayBillsAction.category(cat)),
                  ),
                _CategoryCell(glyph: PNGlyph.plus, label: 'More', onTap: open),
              ],
            ),
            if (size == TileSize.l) const Spacer(),
          ],
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.s);
  final BillerStatus s;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return switch (s.state) {
      BillerState.due when s.amount != null => _Chip(label: _taka(s.amount!), color: context.pn.colors.amberText),
      BillerState.paid => _Chip(label: 'Paid', color: c.accentWord, check: true),
      BillerState.prepaid => const _Chip(label: 'Recharge'),
      _ => const _Chip(label: 'Pay'),
    };
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, this.color, this.check = false});
  final String label;
  final Color? color;

  /// "Paid" with the check glyph after it.
  final bool check;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final fg = color ?? c.textPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: color == null
            ? Colors.white.withValues(alpha: c.isDark ? .1 : .5)
            // Light: a white base under the tint, so the amber text keeps AA
            // contrast over a coloured background.
            : c.isDark
            ? fg.withValues(alpha: .14)
            : Color.alphaBlend(fg.withValues(alpha: .07), Colors.white.withValues(alpha: .6)),
        border: Border.all(color: fg.withValues(alpha: color == null ? .2 : .5)),
      ),
      // Scales down rather than clips in a narrow tile.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, maxLines: 1, style: PNTypography.caption3.copyWith(color: fg, fontWeight: FontWeight.w600)),
            if (check) ...[const SizedBox(width: 3), PNIcon(PNGlyph.check, size: 10, color: fg, stroke: 2.6)],
          ],
        ),
      ),
    );
  }
}

class _LightPill extends StatelessWidget {
  const _LightPill({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    scale: .96,
    semanticLabel: label,
    child: Container(
      height: 34,
      width: double.infinity,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17)),
      child: Text(label, style: PNTypography.caption1Semi.copyWith(color: PNPalette.ink)),
    ),
  );
}

class _SmallPill extends StatelessWidget {
  const _SmallPill({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    scale: .95,
    semanticLabel: label,
    child: Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 11),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(13)),
      child: Text(label, style: PNTypography.caption2Medium.copyWith(color: PNPalette.ink)),
    ),
  );
}

class _GlassCircle extends StatelessWidget {
  const _GlassCircle({required this.glyph, required this.size});
  final PNGlyph glyph;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: c.isDark ? .1 : .55),
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .25 : .7)),
      ),
      child: Center(
        child: PNIcon(glyph, size: size * .42, color: c.textPrimary),
      ),
    );
  }
}

class _CategoryCell extends StatelessWidget {
  const _CategoryCell({required this.glyph, required this.label, required this.onTap});
  final PNGlyph glyph;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .94,
      semanticLabel: label,
      child: SizedBox(
        width: 50,
        child: Column(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: c.textPrimary.withValues(alpha: .1),
              ),
              child: Center(child: PNIcon(glyph, size: 18, color: c.textPrimary)),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption3.copyWith(color: c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
