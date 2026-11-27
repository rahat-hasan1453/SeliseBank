import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design_system/design_system.dart';
import '../../addmoney/add_money_data.dart';
import '../../addmoney/add_money_screen.dart' show SourceAvatar, sampleAddMoneyBook;
import '../data/home_controller.dart';
import '../overlays/widget_sheets.dart' show showGlassSheet;
import '../../../brand/brand_config.dart';

/// Opens Add Money from the widget: [from] prefilled (on the amount step), or
/// with an [amount] too (on the review; the code check still runs), or
/// [newSource] for adding a first source.
typedef AddMoneyFrom = void Function({MoneySource? from, int? amount, bool newSource});

/// The Add Money widget at the larger sizes. Each size skips more of the
/// flow:
/// - Medium (4×2): "from {source} ▾" (tap to change it) and quick amounts
///   that open the review with source and amount filled in; "+" for another
///   amount.
/// - Large (4×4): where the money goes, the three most recently used sources
///   (each opens the amount step), and the quick amounts for the top one.
/// With nothing saved, both offer to add a first source instead.
/// (Small is the standard app card; the icon is the app icon.)
class AddMoneyWidget extends StatelessWidget {
  const AddMoneyWidget({super.key, required this.size, required this.add, this.book, this.toAccount = '290122309621'});

  final TileSize size;
  final AddMoneyFrom add;

  /// Saved sources and history. Defaults to the sample customer's.
  final AddMoneyBook? book;

  /// Where the money lands (the customer's Prime NOW account).
  final String toAccount;

  static String _taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');

  @override
  Widget build(BuildContext context) {
    final b = book ?? sampleAddMoneyBook;
    return ListenableBuilder(
      listenable: b,
      builder: (context, _) => size == TileSize.l ? _large(context, b) : _medium(context, b),
    );
  }

  Future<void> _change(BuildContext context, AddMoneyBook b) async {
    final s = await showGlassSheet<MoneySource>(context, builder: (_) => _SourcePicker(book: b));
    if (s != null) b.pick(s);
  }

  Widget _medium(BuildContext context, AddMoneyBook b) {
    final c = context.pn.colors;
    final src = b.lastUsed;
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const PNAppTile(PNApp.addmoney, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const PNAccentTitle('Add', ' Money', compact: true),
                    if (src == null)
                      Text('Add your first source', style: PNTypography.caption1.copyWith(color: c.textSecondary))
                    else
                      _FromLine(source: src, onTap: () => _change(context, b)),
                  ],
                ),
              ),
            ],
          ),
          const Spacer(),
          if (src == null)
            _WideButton(label: 'Add a source', onTap: () => add(newSource: true))
          else
            _Chips(amounts: quickAddAmounts(b.history), source: src, add: add),
        ],
      ),
    );
  }

  Widget _large(BuildContext context, AddMoneyBook b) {
    final c = context.pn.colors;
    final sources = b.recentSources.take(3).toList();
    final top = sources.firstOrNull;
    final last4 = toAccount.replaceAll(' ', '');
    final label = PNTypography.caption2Medium.copyWith(color: c.textSecondary);
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const PNAppTile(PNApp.addmoney, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const PNAccentTitle('Add', ' Money', compact: true),
                    // The balance stays hidden on Home, as everywhere.
                    Text(
                      'To ${Brand.app} ••${last4.substring(last4.length - 4)} · ৳ ••••',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PNTypography.caption1.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text('Your sources', style: label),
          const SizedBox(height: 4),
          if (sources.isEmpty)
            _SourceRow(
              avatar: PNGlassIcon(size: 34, child: PNIcon(PNGlyph.plus, size: 16, color: c.textPrimary)),
              title: 'Add your first source',
              line: 'A ${Brand.bank} account or card',
              onTap: () => add(newSource: true),
            )
          else
            for (final s in sources)
              _SourceRow(
                avatar: SourceAvatar(s, size: 34),
                title: s.shortLine,
                line: switch (b.lastAddFrom(s)) {
                  final r? => 'Last added ${_taka(r.amount)} · ${_shortDay(r.at)}',
                  null => 'Not used yet',
                },
                onTap: () => add(from: s),
              ),
          const Spacer(),
          if (top != null) ...[
            Text('Quick amount · ${top.isCard ? top.brand ?? 'Card' : 'Account'} ••${top.last4}', style: label),
            const SizedBox(height: 8),
            _Chips(amounts: quickAddAmounts(b.history), source: top, add: add),
          ],
        ],
      ),
    );
  }

  static String _shortDay(DateTime d) {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${d.day} ${m[d.month - 1]}';
  }
}

/// "from Account ••5267 ▾": tap to pick another saved source.
class _FromLine extends StatelessWidget {
  const _FromLine({required this.source, required this.onTap});
  final MoneySource source;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .97,
      semanticLabel: 'From ${source.shortLine}. Change',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                'from ${source.shortLine.replaceAll('•• ', '••')}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: PNTypography.caption1.copyWith(color: c.textSecondary),
              ),
            ),
            const SizedBox(width: 2),
            PNIcon(PNGlyph.chevronDown, size: 14, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// Three quick amounts and "+", as equal glass chips.
class _Chips extends StatelessWidget {
  const _Chips({required this.amounts, required this.source, required this.add});
  final List<int> amounts;
  final MoneySource source;
  final AddMoneyFrom add;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final a in amounts) ...[
        Expanded(
          child: _Chip(
            label: AddMoneyWidget._taka(a),
            semanticLabel: 'Add ${AddMoneyWidget._taka(a)} from ${source.shortLine}',
            onTap: () => add(from: source, amount: a),
          ),
        ),
        const SizedBox(width: 8),
      ],
      Expanded(
        child: _Chip(
          glyph: PNGlyph.plus,
          semanticLabel: 'Another amount from ${source.shortLine}',
          onTap: () => add(from: source),
        ),
      ),
    ],
  );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.semanticLabel, required this.onTap, this.label, this.glyph});
  final String? label;
  final PNGlyph? glyph;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      scale: .94,
      semanticLabel: semanticLabel,
      child: PNGlass(
        height: 40,
        radius: BorderRadius.circular(20),
        color: Colors.white.withValues(alpha: .1),
        child: Center(
          child: label != null
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label!, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13)),
                )
              : PNIcon(glyph!, size: 16, color: c.textPrimary),
        ),
      ),
    );
  }
}

/// One full-width glass button ("Add a source").
class _WideButton extends StatelessWidget {
  const _WideButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .97,
      semanticLabel: label,
      child: PNGlass(
        height: 40,
        radius: BorderRadius.circular(20),
        color: Colors.white.withValues(alpha: .1),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PNIcon(PNGlyph.plus, size: 15, color: c.textPrimary),
            const SizedBox(width: 6),
            Text(label, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

/// A source row on Large: its mark, "Account ••5267", the last add, ›.
class _SourceRow extends StatelessWidget {
  const _SourceRow({required this.avatar, required this.title, required this.line, required this.onTap});
  final Widget avatar;
  final String title;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '$title. $line',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SizedBox.square(dimension: 34, child: avatar),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title.replaceAll('•• ', '••'),
                    style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 14),
                  ),
                  Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// Pick which saved source the widget adds from.
class _SourcePicker extends StatelessWidget {
  const _SourcePicker({required this.book});
  final AddMoneyBook book;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final current = book.lastUsed;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text('Add money from', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        ),
        for (final s in book.saved)
          PNPressable(
            onTap: () => Navigator.of(context).pop(s),
            scale: .98,
            semanticLabel: '${s.shortLine}${current != null && s.sameAs(current) ? ', selected' : ''}',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  SourceAvatar(s, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.shortLine, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                        Text(s.type ?? s.kindLabel, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                      ],
                    ),
                  ),
                  if (current != null && s.sameAs(current)) PNIcon(PNGlyph.check, size: 18, color: c.accentWord),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
