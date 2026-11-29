import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../dashboard/data/home_controller.dart' show TileSize;
import '../transfer/flow_ui.dart' show flowAmber;
import 'topup_data.dart';
import 'topup_history.dart';
import 'topup_who.dart' show OperatorLogo, PersonAvatar;
import '../../brand/brand_config.dart';

/// What the Top Up widget asks Home to open. Every way in that names a
/// person and an amount or pack lands on the review; the PIN still follows.
abstract final class TopUpAction {
  /// "Review:{number}:{amount}".
  static String review(String number, int amount) => 'Review:$number:$amount';

  /// "Pack:{number}:{packId}".
  static String pack(String number, String packId) => 'Pack:$number:$packId';

  /// "Amount:{number}" / "Packs:{number}": that step for the person.
  static String amount(String number) => 'Amount:$number';
  static String packs(String number) => 'Packs:$number';

  /// "Who?" with the number field focused.
  static const search = 'Search';
}

/// Me, then up to three people (favourites first, then recent).
List<TopUpPerson> widgetPeople({
  List<TopUpPerson> favorites = mockTopUpFavorites,
  List<TopUpPerson> recent = mockTopUpRecent,
}) => [
  myNumber,
  ...[...favorites, ...recent.where((r) => !favorites.any((f) => f.number == r.number))].take(3),
];

/// Someone the app knows, by number.
TopUpPerson personFor(String number) =>
    [myNumber, ...mockTopUpFavorites, ...mockTopUpRecent].where((p) => p.number == number).firstOrNull ??
    TopUpPerson(name: formatMobile(number), number: number, color: const Color(0xFFD7C4FF));

String _first(TopUpPerson p) => p.isMe ? 'Me' : p.name.split(' ').first;
String _taka(int v) => '৳$v';
const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Top Up on Home: one tap to the review for the people you top up.
/// - S: a pack bought here that's ending (amber, Renew), else My number's
///   last top-up with "Again".
/// - M: you and three people (tap: their last amount; hold: the amount
///   step), unless a pack is ending or someone usually tops up about now.
/// - L: My number's pack (or last top-up), then pick a person and an amount
///   or one of their operator's packs.
/// Only packs bought in PrimeNOW are known: their validity, never what's left.
class TopUpWidget extends StatefulWidget {
  const TopUpWidget({super.key, required this.size, required this.history, required this.open});

  final TileSize size;
  final TopUpHistory history;
  final void Function([String? action]) open;

  @override
  State<TopUpWidget> createState() => _TopUpWidgetState();
}

class _TopUpWidgetState extends State<TopUpWidget> {
  /// L: whose amounts and packs show (Me first).
  TopUpPerson _selected = myNumber;

  TopUpHistory get _h => widget.history;
  void _open([String? a]) => widget.open(a);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _h,
    builder: (context, _) => switch (widget.size) {
      TileSize.s || TileSize.icon => _small(context),
      TileSize.m => _medium(context),
      TileSize.l => _large(context),
    },
  );

  /// The pack ending, or (forced in Profile) My number's current pack.
  TopUpRecord? get _ending =>
      _h.packEnding ?? (_h.forced == TopUpCard.packEnding ? _h.currentPack(myNumber.number) : null);

  int _lastAmount(TopUpPerson p) => _h.lastFor(p.number)?.price ?? p.lastAmount ?? TopUpConfig.popular;

  // ── S ──

  Widget _small(BuildContext context) {
    final c = context.pn.colors;
    final ending = _h.card == TopUpCard.packEnding ? _ending : null;
    if (ending != null) {
      final pack = ending.pack!;
      final left = _h.daysUntil(ending.endsAt!);
      final who = personFor(ending.number);
      return PNCard(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        onTap: _open,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const PNAppTile(PNApp.topup, size: 44),
                const Spacer(),
                Text(
                  left <= 1 ? (left <= 0 ? 'Today' : '1 day') : '$left days',
                  style: PNTypography.caption1Semi.copyWith(color: context.pn.colors.amberText),
                ),
              ],
            ),
            const Spacer(),
            Text('${pack.title} pack', style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
            Text(
              'ends ${_weekdays[ending.endsAt!.weekday - 1]} · ${_first(who)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption2.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 8),
            _LightPill(
              label: 'Renew ${_taka(ending.price)}',
              onTap: () => _open(TopUpAction.pack(ending.number, pack.id)),
            ),
          ],
        ),
      );
    }
    final last = _h.lastFor(myNumber.number);
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      onTap: _open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PNAppTile(PNApp.topup, size: 44),
              const Spacer(),
              if (last != null)
                Text(_ago(_h.daysAgo(last.at)), style: PNTypography.caption2.copyWith(color: c.textSecondary))
              else
                // As released: someone new, from the corner.
                PNNewPill(onTap: () => _open(TopUpAction.search)),
            ],
          ),
          const Spacer(),
          const PNAccentTitle('Top', ' Up'),
          Row(
            children: [
              Text('My number · ', style: PNTypography.caption2.copyWith(color: c.textSecondary)),
              OperatorLogo(myNumber.operator!, size: 16),
            ],
          ),
          const SizedBox(height: 8),
          if (last != null)
            _LightPill(
              label: 'Again ${_taka(last.price)}',
              onTap: () => _open(
                last.isPack
                    ? TopUpAction.pack(myNumber.number, last.packId!)
                    : TopUpAction.review(myNumber.number, last.price),
              ),
            )
          else
            _LightPill(
              label: 'Top up ${_taka(TopUpConfig.popular)}',
              onTap: () => _open(TopUpAction.review(myNumber.number, TopUpConfig.popular)),
            ),
        ],
      ),
    );
  }

  String _ago(int d) => d == 0 ? 'today' : '${d}d ago';

  // ── M ──

  Widget _medium(BuildContext context) {
    final card = _h.card;
    final ending = _ending;
    final rhythm = _h.rhythm ?? (card == TopUpCard.rhythm ? _demoRhythm : null);
    if (card == TopUpCard.packEnding && ending != null) return _mEnding(context, ending);
    if (card == TopUpCard.rhythm && rhythm != null) return _mRhythm(context, rhythm);
    return _mPeople(context);
  }

  /// Forced in Profile with nobody due: Ammu, as in the mock.
  TopUpRhythm get _demoRhythm => (number: '01713556600', gap: 14, amount: 500, daysAgo: 12);

  Widget _mPeople(BuildContext context) {
    final c = context.pn.colors;
    return PNCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      onTap: _open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: PNAccentTitle('Top', ' Up')),
              PNPressable(
                onTap: () => _open(TopUpAction.search),
                scale: .95,
                semanticLabel: 'Any number',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                  child: Row(
                    children: [
                      PNIcon(PNGlyph.search, size: 14, color: c.textSecondary),
                      const SizedBox(width: 4),
                      Text('Any number', style: PNTypography.caption2Medium.copyWith(color: c.textSecondary)),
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
              for (final p in widgetPeople())
                _PersonChip(
                  person: p,
                  amount: _lastAmount(p),
                  size: 46,
                  onTap: () => _open(TopUpAction.review(p.number, _lastAmount(p))),
                  onLongPress: () => _open(TopUpAction.amount(p.number)),
                ),
              _NewChip(size: 46, onTap: _open),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mEnding(BuildContext context, TopUpRecord r) {
    final c = context.pn.colors;
    final pack = r.pack!;
    final left = _h.daysUntil(r.endsAt!);
    final used = (_h.now.difference(r.at).inHours / (pack.days * 24)).clamp(0.0, 1.0);
    final who = personFor(r.number);
    return PNCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
      onTap: _open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const PNAppTile(PNApp.topup, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(who.name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                    Text(
                      '${pack.title} · ${pack.validity}',
                      style: PNTypography.caption2.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              Text(
                left <= 0 ? 'ends today' : 'ends in $left day${left == 1 ? '' : 's'}',
                style: PNTypography.caption1Semi.copyWith(color: context.pn.colors.amberText),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _Bar(value: used, color: flowAmber),
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: _LightPill(
                  label: 'Renew ${_taka(r.price)}',
                  onTap: () => _open(TopUpAction.pack(r.number, pack.id)),
                ),
              ),
              const SizedBox(width: 8),
              _GlassChip(label: 'Other pack', onTap: () => _open(TopUpAction.packs(r.number))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mRhythm(BuildContext context, TopUpRhythm r) {
    final c = context.pn.colors;
    final p = personFor(r.number);
    return PNCard(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      onTap: _open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _Badged(person: p, size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_first(p)} usually tops up now',
                      style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                    ),
                    Text(
                      'Every ~${r.gap} days · last ${_taka(r.amount)}, ${r.daysAgo} days ago',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: PNTypography.caption2.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              PNPressable(
                onTap: () => _h.snooze(r.number),
                scale: .9,
                semanticLabel: 'Not now',
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: PNIcon(PNGlyph.close, size: 16, color: c.textSecondary),
                ),
              ),
            ],
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Row(
              children: [
                Expanded(
                  child: _LightPill(
                    label: 'Send ${_taka(r.amount)}',
                    onTap: () => _open(TopUpAction.review(r.number, r.amount)),
                  ),
                ),
                const SizedBox(width: 8),
                _GlassChip(label: 'Other amount', onTap: () => _open(TopUpAction.amount(r.number))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── L ──

  Widget _large(BuildContext context) {
    final c = context.pn.colors;
    final me = myNumber;
    final pack = _h.currentPack(me.number);
    final last = _h.lastFor(me.number);
    final sel = _selected;
    final selLast = _lastAmount(sel);
    final op = sel.operator ?? detectOperator(sel.number);
    final packs = op == null || !(sel.type?.packs ?? true)
        ? const <Pack>[]
        : // Prices are mock (MockTopUpDirectory) until the operators' API.
          ([...mockPacks(op)]..sort((a, b) {
                final t = (a.tag == 'Best value' ? 0 : 1).compareTo(b.tag == 'Best value' ? 0 : 1);
                return t != 0 ? t : a.price.compareTo(b.price);
              }))
              .take(3)
              .toList();
    final muted = PNTypography.caption2.copyWith(color: c.textSecondary);
    final label = PNTypography.caption1Semi.copyWith(color: c.textPrimary);
    return PNCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: PNAccentTitle('Top', ' Up')),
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
          // My number.
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: Colors.white.withValues(alpha: c.isDark ? .08 : .45),
              border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .16 : .6)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'My number · ${formatMobile(me.number)} · ${me.operator!.mark} ${me.type!.label}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted,
                ),
                const SizedBox(height: 4),
                if (pack != null) ...[
                  Row(
                    children: [
                      Expanded(child: Text('${pack.pack!.title} · ${pack.pack!.validity}', style: label)),
                      Text(
                        'ends in ${_h.daysUntil(pack.endsAt!)} days',
                        style: PNTypography.caption2Medium.copyWith(
                          color: _h.daysUntil(pack.endsAt!) <= 3 ? context.pn.colors.amberText : c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  _Bar(
                    value: (_h.now.difference(pack.at).inHours / (pack.pack!.days * 24)).clamp(0.0, 1.0),
                    color: _h.daysUntil(pack.endsAt!) <= 3 ? context.pn.colors.amberText : c.accentWord,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Bought ${pack.at.day} ${_months[pack.at.month - 1]} in ${Brand.app}',
                          style: muted,
                        ),
                      ),
                      _SmallPill(
                        label: 'Renew ${_taka(pack.price)}',
                        onTap: () => _open(TopUpAction.pack(me.number, pack.packId!)),
                      ),
                    ],
                  ),
                ] else
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          last == null
                              ? 'No top-ups yet'
                              : 'Last top-up ${_taka(last.price)} · ${_h.daysAgo(last.at)}d ago',
                          style: label,
                        ),
                      ),
                      _SmallPill(
                        label: last == null ? 'Top up' : 'Again',
                        onTap: () => _open(TopUpAction.review(me.number, last?.price ?? TopUpConfig.popular)),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final p in widgetPeople())
                _PersonChip(
                  person: p,
                  size: 38,
                  selected: p.number == sel.number,
                  onTap: () => setState(() => _selected = p),
                ),
              _NewChip(size: 38, onTap: _open),
            ],
          ),
          const SizedBox(height: 8),
          Text('Amount for ${_first(sel) == 'Me' ? 'me' : _first(sel)}', style: label),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final (i, a) in const [50, 100, 200, 500].indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _AmountChip(
                    label: _taka(a),
                    last: a == selLast,
                    onTap: () => _open(TopUpAction.review(sel.number, a)),
                  ),
                ),
              ],
            ],
          ),
          if (packs.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Packs for ${op!.label}', style: label),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final (i, p) in packs.indexed) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: _PackTile(pack: p, onTap: () => _open(TopUpAction.pack(sel.number, p.id))),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.color});
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(3),
    child: LinearProgressIndicator(
      value: value,
      minHeight: 5,
      color: color,
      backgroundColor: Colors.white.withValues(alpha: context.pn.isDark ? .12 : .5),
    ),
  );
}

/// A light pill: white, ink text (the one-tap action).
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
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17)),
      child: Text(label, maxLines: 1, style: PNTypography.caption1Semi.copyWith(color: PNPalette.ink)),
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
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Text(label, style: PNTypography.caption2Medium.copyWith(color: PNPalette.ink)),
    ),
  );
}

class _GlassChip extends StatelessWidget {
  const _GlassChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .96,
      semanticLabel: label,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          color: Colors.white.withValues(alpha: c.isDark ? .1 : .55),
          border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
        ),
        child: Text(label, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
      ),
    );
  }
}

class _AmountChip extends StatelessWidget {
  const _AmountChip({required this.label, required this.last, required this.onTap});
  final String label;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .95,
      semanticLabel: last ? '$label, last amount' : label,
      child: Container(
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: Colors.white.withValues(alpha: c.isDark ? .1 : .55),
          border: Border.all(
            color: last ? c.accentWord : Colors.white.withValues(alpha: c.isDark ? .22 : .7),
            width: last ? 1.5 : 1,
          ),
        ),
        child: Text(label, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
      ),
    );
  }
}

class _PackTile extends StatelessWidget {
  const _PackTile({required this.pack, required this.onTap});
  final Pack pack;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .96,
      semanticLabel: '${pack.title}, ${pack.validity}, ৳${pack.price}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: Colors.white.withValues(alpha: c.isDark ? .1 : .55),
          border: Border.all(
            color: pack.tag == 'Best value'
                ? c.accentWord.withValues(alpha: .8)
                : Colors.white.withValues(alpha: c.isDark ? .22 : .7),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              pack.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
            ),
            Text(
              '${pack.validity} · ৳${pack.price}',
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

/// An avatar with the operator's mark at its corner.
class _Badged extends StatelessWidget {
  const _Badged({required this.person, required this.size});
  final TopUpPerson person;
  final double size;

  @override
  Widget build(BuildContext context) {
    final op = person.operator ?? detectOperator(person.number);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          PersonAvatar(person, size: size),
          if (op != null) Positioned(right: -3, bottom: -3, child: OperatorLogo(op, size: size * .42)),
        ],
      ),
    );
  }
}

class _PersonChip extends StatelessWidget {
  const _PersonChip({
    required this.person,
    required this.size,
    required this.onTap,
    this.amount,
    this.onLongPress,
    this.selected = false,
  });
  final TopUpPerson person;
  final double size;
  final int? amount;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      onLongPress: onLongPress,
      scale: .94,
      semanticLabel: [_first(person), if (amount != null) '৳$amount', if (selected) 'selected'].join(', '),
      child: SizedBox(
        width: size + 16,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: selected ? c.accentWord : Colors.transparent, width: 2),
              ),
              child: _Badged(person: person, size: size),
            ),
            const SizedBox(height: 4),
            Text(
              _first(person),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption2Medium.copyWith(color: c.textPrimary),
            ),
            if (amount != null) Text('৳$amount', style: PNTypography.caption3.copyWith(color: c.textSecondary)),
          ],
        ),
      ),
    );
  }
}

class _NewChip extends StatelessWidget {
  const _NewChip({required this.size, required this.onTap});
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .94,
      semanticLabel: 'New number',
      child: SizedBox(
        width: size + 16,
        child: Column(
          children: [
            Container(
              width: size + 4,
              height: size + 4,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: c.isDark ? .1 : .55),
                border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .25 : .7)),
              ),
              child: Center(
                child: PNIcon(PNGlyph.plus, size: size * .4, color: c.textPrimary),
              ),
            ),
            const SizedBox(height: 4),
            Text('New', style: PNTypography.caption2Medium.copyWith(color: c.textPrimary)),
          ],
        ),
      ),
    );
  }
}
