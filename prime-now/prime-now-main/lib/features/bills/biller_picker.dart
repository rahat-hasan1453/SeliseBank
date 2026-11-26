import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../transfer/bank_data.dart' show BankInfo;
import '../transfer/bank_step.dart' show BankLogo;
import '../transfer/flow_ui.dart' show FlowEmptyLine;
import '../transfer/transfer_data.dart' show group4;
import '../transfer/who_step.dart' show MatchHighlight, TransferLabel, transferMatch;
import '../contacts/benny_pickers.dart';
import '../contacts/contacts_data.dart';
import 'bill_data.dart';

/// A biller's logo: content on a white plate (monogram until artwork lands).
class BillerLogo extends StatelessWidget {
  const BillerLogo(this.monogram, {super.key, required this.size});
  final String monogram;
  final double size;

  @override
  Widget build(BuildContext context) => BankLogo(
    bank: BankInfo(monogram, short: monogram),
    size: size,
  );
}

/// How a saved biller's stored number reads ("Account 1023 4471", "Visa •• 1234").
String savedLine(SavedBiller s) {
  final b = s.biller;
  if (b.isCard) {
    // A saved card by its label; a one-time card by its last 4.
    final n = s.values['cardNumber'] ?? '';
    return savedCard(s.values['card'])?.label ?? (n.length >= 4 ? 'Card •• ${n.substring(n.length - 4)}' : 'Card');
  }
  final f = b.fields.where((f) => f.kind == FieldKind.number && s.values.containsKey(f.key)).firstOrNull;
  return f == null ? b.name : '${f.lineLabel} ${group4(s.values[f.key]!)}';
}

/// "Which bill are you paying?": favourites, the kinds to pay a new bill
/// (seven, then See all), and every bill paid before, over one search field
/// docked at the bottom. See all or a kind opens the All Billers sheet, with
/// a chip per kind. Letters filter billers by name, category or type; digits
/// find saved billers by their stored account, meter, student ID or card last 4.
class BillerPicker extends StatefulWidget {
  const BillerPicker({
    super.key,
    required this.saved,
    required this.onPick,
    required this.onPickSaved,
    this.onPickCard,
    this.onPickOwnCard,
    this.recent = const [],
    this.onPickRecent,
    this.now,
    this.initialKind,
    this.onKindShown,
  });

  /// Opens the All Billers sheet on this kind's chip once the screen has
  /// slid in (the Home widget's category).
  final BillCategory? initialKind;

  /// The sheet for [initialKind] has been opened: it opens once only.
  final VoidCallback? onKindShown;

  final List<SavedBiller> saved;
  final ValueChanged<Biller> onPick;
  final ValueChanged<SavedBiller> onPickSaved;

  /// A favourite Benny's credit card (as a one-time card), or your own (its last 4).
  final ValueChanged<OneTimeCard>? onPickCard;
  final ValueChanged<String>? onPickOwnCard;

  /// Bills paid before, newest first, one per biller + account.
  final List<RecentBill> recent;

  /// A recent that isn't a favourite: opens with its answers filled in.
  final ValueChanged<RecentBill>? onPickRecent;

  /// For "3d ago".
  final DateTime? now;

  @override
  State<BillerPicker> createState() => _BillerPickerState();
}

class _BillerPickerState extends State<BillerPicker> {
  final _text = TextEditingController();
  Animation<double>? _routeIn;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final k = widget.initialKind;
    if (k == null || _routeIn != null) return;
    // A category from Home: the sheet rises on that chip once Pay Bill has slid in.
    final a = _routeIn = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    widget.onKindShown?.call();
    if (a.status == AnimationStatus.completed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openKind());
    } else {
      a.addStatusListener(_onRouteIn);
    }
  }

  void _onRouteIn(AnimationStatus s) {
    if (s != AnimationStatus.completed) return;
    _routeIn?.removeStatusListener(_onRouteIn);
    _openKind();
  }

  void _openKind() {
    if (mounted) _openAll(widget.initialKind);
  }

  @override
  void dispose() {
    _routeIn?.removeStatusListener(_onRouteIn);
    _text.dispose();
    super.dispose();
  }

  String get _q => _text.text.trim();
  bool get _digits => RegExp(r'^[\d\s-]+$').hasMatch(_q);

  void _pick(Biller b) {
    HapticFeedback.selectionClick();
    widget.onPick(b);
  }

  void _pickSaved(SavedBiller s) {
    HapticFeedback.selectionClick();
    widget.onPickSaved(s);
  }

  /// The favourite a recent is, if it is one.
  SavedBiller? _favoriteOf(RecentBill r) => widget.saved.where((s) => r.sameBill(s.billerId, s.values)).firstOrNull;

  void _pickRecent(RecentBill r) {
    HapticFeedback.selectionClick();
    if (_favoriteOf(r) case final s?) return widget.onPickSaved(s);
    widget.onPickRecent?.call(r);
  }

  /// See all or a kind: the keyboard goes first, then All Billers rises as a
  /// sheet over this screen. A biller picked there continues the flow.
  Future<void> _openAll([BillCategory? kind]) async {
    FocusManager.instance.primaryFocus?.unfocus();
    HapticFeedback.selectionClick();
    final b = await showAllBillersSheet(context, kind: kind);
    if (b != null && mounted) widget.onPick(b);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final searching = _q.isNotEmpty;
    final view = searching ? 'search' : 'first';
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              AnimatedSize(
                duration: PNMotion.base,
                curve: PNMotion.press,
                alignment: Alignment.topLeft,
                child: searching
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: Text(
                          'Which bill are you paying?',
                          style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24, height: 1.2),
                        ),
                      ),
              ),
              // The first screen and search results swap with a short fade.
              AnimatedSwitcher(
                duration: PNMotion.base,
                layoutBuilder: (current, previous) =>
                    Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
                child: Column(
                  key: ValueKey(view),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: switch (view) {
                    'search' => _digits ? _savedResults(context) : _results(context),
                    _ => _first(context),
                  },
                ),
              ),
            ],
          ),
        ),
        _field(context),
      ],
    );
  }

  // ── The first screen ──

  Future<void> _payBenny(Contact c) async {
    final a = await pickBennyWay(context, c, BennyUse.card);
    if (a == null || !mounted) return;
    HapticFeedback.selectionClick();
    widget.onPickCard?.call((
      number: a.number,
      holder: (a.holder ?? c.name).toUpperCase(),
      bank: a.cardBank,
      branch: a.branch,
    ));
  }

  Future<void> _allBennys() async {
    final p = await showAllBennys(context, BennyUse.card);
    if (p != null && mounted) await _payBenny(p);
  }

  /// FAVORITES: you (your own credit card), then starred Bennys with a card,
  /// as in Transfer and Top Up. Saved bills follow.
  List<Widget> _bennys() {
    final favs = favouritesFor(BennyUse.card);
    return [
      // Favourite Bennys with a credit card: the card pill says a tap pays their card.
      const TransferLabel('Favorites'),
      BennyStrip(
        you: savedCards.isEmpty ? null : () => widget.onPickOwnCard?.call(savedCards.first.last4),
        people: favs,
        onPick: _payBenny,
        badge: cardBadge,
      ),
      if (favs.isEmpty)
        const FlowEmptyLine(glyph: PNGlyph.star, text: 'Star Bennys whose cards you pay to keep them here.'),
      const SizedBox(height: 8),
      SeeAllBennysRow(count: allFor(BennyUse.card).length, onTap: _allBennys, label: 'All Bennys with a credit card'),
      const SizedBox(height: 16),
    ];
  }

  List<Widget> _first(BuildContext context) {
    final hasFavs = widget.saved.isNotEmpty;
    final hasRecent = widget.recent.isNotEmpty;
    const starLine = FlowEmptyLine(glyph: PNGlyph.fileText, text: 'Save a bill from its receipt to keep it here.');
    const recentLine = FlowEmptyLine(glyph: PNGlyph.fileText, text: 'Bills you pay will show up here.');
    final grid = [const TransferLabel('Pay a new bill'), const SizedBox(height: 6), _kinds(context)];
    // First time: the kinds are the only thing to do, so they lead; what will appear follows.
    if (!hasFavs && !hasRecent) {
      return [
        ..._bennys(),
        ...grid,
        const SizedBox(height: 18),
        const TransferLabel('Saved bills'),
        starLine,
        const SizedBox(height: 22),
        const TransferLabel('Recent'),
        recentLine,
      ];
    }
    return [
      ..._bennys(),
      const TransferLabel('Saved bills'),
      if (hasFavs)
        SizedBox(
          // The logo, plus two nickname lines at the reader's text size (no clipping at large text).
          height: 58 + MediaQuery.textScalerOf(context).scale(11) * 1.2 * 2 + 4,
          child: ListView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            children: [for (final s in widget.saved) _SavedAvatar(saved: s, onTap: () => _pickSaved(s))],
          ),
        )
      else
        starLine,
      SizedBox(height: hasFavs ? 10 : 22),
      ...grid,
      // As in Transfer: with favourites but no history, Recent is left out.
      if (hasRecent) ...[
        const SizedBox(height: 16),
        const TransferLabel('Recent'),
        for (final r in widget.recent)
          _RecentRow(
            recent: r,
            favorite: _favoriteOf(r),
            now: widget.now ?? DateTime.now(),
            onTap: () => _pickRecent(r),
          ),
      ],
    ];
  }

  /// Seven kinds, then See all: always the 8th tile. Compact (42pt tiles,
  /// cells as tall as tile + label, at any width or text size), so Recent
  /// starts higher.
  Widget _kinds(BuildContext context) => GridView(
    shrinkWrap: true,
    padding: EdgeInsets.zero,
    physics: const NeverScrollableScrollPhysics(),
    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 4,
      mainAxisSpacing: 10,
      crossAxisSpacing: 8,
      // Tile 42 + gap 5 + one 11pt label line, plus a little air.
      mainAxisExtent: 51 + MediaQuery.textScalerOf(context).scale(11) * 1.4,
    ),
    children: [
      for (final k in payBillKinds) _KindTile(label: k.label, glyph: k.glyph, onTap: () => _openAll(k)),
      _KindTile(label: 'See all', glyph: PNGlyph.more, semanticLabel: 'See all billers', all: true, onTap: _openAll),
    ],
  );

  List<Widget> _results(BuildContext context) {
    final c = context.pn.colors;
    final found = matchBillers(_q);
    if (found.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Text(
            'No biller matches “$_q”.',
            textAlign: TextAlign.center,
            style: PNTypography.body.copyWith(color: c.textSecondary),
          ),
        ),
      ];
    }
    return [
      TransferLabel('${found.length} ${found.length == 1 ? 'biller' : 'billers'}'),
      for (final b in found) _BillerRow(biller: b, query: _q, onTap: () => _pick(b)),
    ];
  }

  List<Widget> _savedResults(BuildContext context) {
    final c = context.pn.colors;
    final found = matchSaved(_q, widget.saved);
    if (found.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Text(
            'No saved biller has “$_q”.\nPick the biller, then enter the number.',
            textAlign: TextAlign.center,
            style: PNTypography.body.copyWith(color: c.textSecondary, height: 1.4),
          ),
        ),
      ];
    }
    return [
      const TransferLabel('Saved bills'),
      for (final s in found)
        PNPressable(
          onTap: () => _pickSaved(s),
          scale: .98,
          semanticLabel: '${s.nickname}, ${savedLine(s)}',
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                BillerLogo(s.biller.monogram, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.nickname, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                      MatchHighlight(
                        '${s.biller.name} · ${savedLine(s)}',
                        _q,
                        style: PNTypography.caption2.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  Widget _field(BuildContext context) {
    final c = context.pn.colors;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 6, 10, keyboard ? 8 : MediaQuery.paddingOf(context).bottom + 6),
      child: PNDismissKeyboardOutside(
        child: PNNativeGlass(
          height: 56,
          child: Row(
            children: [
              const SizedBox(width: 16),
              PNIcon(PNGlyph.search, size: 18, color: c.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _text,
                  // iOS namePhonePad, as on Transfer: letters, the phone pad one key away.
                  keyboardType: TextInputType.name,
                  textInputAction: TextInputAction.search,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.none,
                  style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17),
                  cursorColor: transferMatch,
                  // The Search key closes the keyboard; the results stay.
                  onSubmitted: (_) => FocusManager.instance.primaryFocus?.unfocus(),
                  decoration: InputDecoration.collapsed(
                    hintText: 'Biller name or account number',
                    hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 16),
                  ),
                ),
              ),
              if (_text.text.isNotEmpty)
                PNPressable(
                  onTap: _text.clear,
                  scale: .9,
                  semanticLabel: 'Clear',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: PNIcon(PNGlyph.close, size: 16, color: c.textSecondary),
                  ),
                )
              else
                const SizedBox(width: 16),
            ],
          ),
        ),
      ),
    );
  }
}

/// Saved biller: 52pt logo plate and its nickname.
class _SavedAvatar extends StatelessWidget {
  const _SavedAvatar({required this.saved, required this.onTap});
  final SavedBiller saved;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final card = savedCard(saved.values['card']);
    return PNPressable(
      onTap: onTap,
      scale: .92,
      semanticLabel: '${saved.nickname}, ${saved.biller.name}',
      child: SizedBox(
        width: 74,
        child: Column(
          children: [
            BillerLogo(card != null ? card.network.toUpperCase() : saved.biller.monogram, size: 52),
            const SizedBox(height: 6),
            Text(
              saved.nickname,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption2Medium.copyWith(color: c.textPrimary, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }
}

/// Logo, name (match highlighted), type line in small tracked caps.
class _BillerRow extends StatelessWidget {
  const _BillerRow({required this.biller, required this.onTap, this.query = ''});
  final Biller biller;
  final VoidCallback onTap;
  final String query;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '${biller.name}, ${biller.type.label.toLowerCase()}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            BillerLogo(biller.monogram, size: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MatchHighlight(biller.name, query, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                  const SizedBox(height: 2),
                  MatchHighlight(
                    query.isEmpty ? biller.type.label : '${biller.type.label} · ${biller.category.label.toUpperCase()}',
                    query,
                    style: PNTypography.caption3Semi.copyWith(color: c.textSecondary, fontSize: 11, letterSpacing: 1.1),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A kind on the first screen: a 42pt glass tile and its name; See all is
/// an outlined tile (no glass) with ⋯.
class _KindTile extends StatelessWidget {
  const _KindTile({
    required this.label,
    required this.glyph,
    required this.onTap,
    this.semanticLabel,
    this.all = false,
  });
  final String label;
  final PNGlyph glyph;
  final VoidCallback onTap;
  final String? semanticLabel;
  final bool all;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .94,
      semanticLabel: semanticLabel ?? label,
      child: Column(
        children: [
          if (all)
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: Colors.white.withValues(alpha: .3)),
              ),
              child: PNIcon(glyph, size: 16, color: c.textPrimary),
            )
          else
            PNGlassIcon(size: 42, child: PNGlyphMark(svgBody: glyph.body, size: 18)),
          const SizedBox(height: 5),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PNTypography.caption3Semi.copyWith(color: c.textPrimary, fontSize: 11, letterSpacing: 0),
          ),
        ],
      ),
    );
  }
}

/// A kind on All billers: the chosen one in the primary gradient.
class _KindChip extends StatelessWidget {
  const _KindChip({super.key, required this.label, required this.semanticLabel, required this.on, required this.onTap});
  final String label;
  final String semanticLabel;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        selected: on,
        child: PNPressable(
          onTap: onTap,
          scale: .95,
          semanticLabel: semanticLabel,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(17),
              gradient: on ? c.primaryGradient : null,
              color: on ? null : Colors.white.withValues(alpha: .12),
              border: Border.all(color: Colors.white.withValues(alpha: on ? .3 : .22)),
            ),
            child: Text(label, style: PNTypography.caption1Semi.copyWith(color: on ? c.primaryInk : c.textPrimary)),
          ),
        ),
      ),
    );
  }
}

/// "3d ago", and the long form for screen readers ("3 days ago").
(String, String) billAgo(DateTime at, DateTime now) {
  final d = now.difference(at).inDays;
  String n(int x, String unit) => '$x $unit${x == 1 ? '' : 's'} ago';
  if (d < 1) return ('Today', 'today');
  if (d < 7) return ('${d}d ago', n(d, 'day'));
  if (d < 30) return ('${d ~/ 7}w ago', n(d ~/ 7, 'week'));
  return ('${d ~/ 30}mo ago', n(d ~/ 30, 'month'));
}

/// A bill paid before: logo, its name (or the saved bill's nickname), the
/// number, the last amount and when. No star: bills are saved from the receipt.
class _RecentRow extends StatelessWidget {
  const _RecentRow({
    required this.recent,
    required this.favorite,
    required this.now,
    required this.onTap,
  });
  final RecentBill recent;
  final SavedBiller? favorite;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final r = recent;
    final b = r.biller;
    final asSaved = SavedBiller(nickname: favorite?.nickname ?? b.name, billerId: r.billerId, values: r.values);
    final number = savedLine(asSaved);
    final card = savedCard(r.values['card']);
    final fav = favorite;
    // The number once: a card favourite named "Visa •• 1234" doesn't repeat it.
    final line = fav == null
        ? number
        : fav.nickname == number
        ? b.name
        : '${b.name} · $number';
    final amount = pnTaka(r.amount, decimals: false).replaceFirst(' ', '');
    final (ago, agoLong) = billAgo(r.at, now);
    // The number it was paid to: a card's (saved or one-time), else the first answer.
    final paidTo = b.isCard
        ? (card?.last4 ?? r.values['cardNumber'] ?? '')
        : (r.values.values.isEmpty ? '' : r.values.values.first);
    final last4 = paidTo.replaceAll(RegExp(r'\D'), '');
    final ending = last4.length < 4 ? last4 : last4.substring(last4.length - 4);
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: [
        ?fav?.nickname,
        b.name,
        if (ending.isNotEmpty) '${b.isCard ? 'card' : 'account'} ending $ending',
        'paid $amount',
        agoLong,
      ].join(', '),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            BillerLogo(card != null ? card.network.toUpperCase() : b.monogram, size: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fav?.nickname ?? b.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                  ),
                  Text(
                    line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.caption2.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text('$amount · $ago', style: PNTypography.caption2.copyWith(color: c.textSecondary)),
            // No star: favourites are Bennys; a bill is saved from its receipt.
          ],
        ),
      ),
    );
  }
}

/// All Billers, a sheet over Pay Bill's first screen (the History sheet's
/// shell): its own "Search billers", scoped to the chosen chip, then the
/// billers by kind. Swipe down, the scrim, ✕ or back return to the first
/// screen; picking a biller closes it and returns that biller.
Future<Biller?> showAllBillersSheet(BuildContext context, {BillCategory? kind}) =>
    pushInsetSheet<Biller>(context, (a) => _AllBillersSheet(animation: a, kind: kind));

class _AllBillersSheet extends StatefulWidget {
  const _AllBillersSheet({required this.animation, this.kind});
  final Animation<double> animation;
  final BillCategory? kind;

  @override
  State<_AllBillersSheet> createState() => _AllBillersSheetState();
}

class _AllBillersSheetState extends State<_AllBillersSheet> {
  final _search = TextEditingController();
  final _chips = ScrollController();
  final _chosenKey = GlobalKey();
  late BillCategory? _kind = widget.kind;

  /// The drag notification can ask to close more than once.
  bool _closing = false;

  static final _kinds = {for (final b in billers) b.category}.toList()..sort((a, b) => a.label.compareTo(b.label));

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    if (_kind != null) _reveal(animate: false);
  }

  @override
  void dispose() {
    _search.dispose();
    _chips.dispose();
    super.dispose();
  }

  /// Marked closing only once it really closes (a close while something is
  /// on top must not block the next one).
  void _close([Biller? b]) {
    if (_closing || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    _closing = true;
    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop<Biller>(b);
  }

  /// The chosen chip to the middle of its row: at once on open, animated after.
  void _reveal({bool animate = true}) => WidgetsBinding.instance.addPostFrameCallback((_) {
    final box = _chosenKey.currentContext?.findRenderObject();
    if (box == null || !_chips.hasClients) return;
    _chips.position.ensureVisible(
      box,
      alignment: .5,
      duration: animate ? PNMotion.base : Duration.zero,
      curve: PNMotion.press,
    );
  });

  void _choose(BillCategory? k) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (k == _kind) return;
    HapticFeedback.selectionClick();
    setState(() => _kind = k);
    if (k != null) _reveal();
  }

  /// No match on a kind: the same search over every biller.
  void _searchAll() {
    HapticFeedback.selectionClick();
    setState(() => _kind = null);
    _chips.animateTo(0, duration: PNMotion.base, curve: PNMotion.press);
  }

  @override
  Widget build(BuildContext context) =>
      PNInsetSheet(animation: widget.animation, onClose: _close, builder: (context, scroll) => _list(context, scroll));

  Widget _list(BuildContext context, ScrollController scroll) {
    final c = context.pn.colors;
    final q = _search.text.trim();
    final byKind = <BillCategory, List<Biller>>{};
    for (final b in q.isEmpty ? billers : matchBillers(q)) {
      byKind.putIfAbsent(b.category, () => []).add(b);
    }
    final kind = _kind;
    // Kinds with no match are left out.
    final shown = [
      for (final k in kind == null ? _kinds : [kind])
        if (byKind[k]?.isNotEmpty ?? false) k,
    ];
    Widget pad(Widget w) => Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: w);
    return ListView(
      controller: scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(0, 10, 0, 24 + MediaQuery.viewInsetsOf(context).bottom),
      children: [
        const PNGrabber(),
        pad(
          SizedBox(
            height: 32,
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text('All Billers', style: PNTypography.title.copyWith(color: c.textPrimary)),
                  ),
                ),
                PNPressable(
                  onTap: _close,
                  scale: .9,
                  semanticLabel: 'Close',
                  child: PNNativeGlass(
                    width: 32,
                    height: 32,
                    interactive: true,
                    child: Center(child: PNIcon(PNGlyph.close, size: 15, color: c.textPrimary)),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        pad(
          PNDismissKeyboardOutside(
            child: PNTextField(
              controller: _search,
              hint: 'Search billers',
              keyboardType: TextInputType.name,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => FocusManager.instance.primaryFocus?.unfocus(),
              autocorrect: false,
              prefix: PNIcon(PNGlyph.search, size: 18, color: c.textSecondary),
              suffix: _search.text.isEmpty
                  ? null
                  : PNPressable(
                      onTap: _search.clear,
                      scale: .9,
                      semanticLabel: 'Clear search',
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: PNIcon(PNGlyph.close, size: 16, color: c.textSecondary),
                      ),
                    ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 36,
          // Every chip is built (not lazily), so the chosen one can be scrolled to.
          child: SingleChildScrollView(
            controller: _chips,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                _KindChip(
                  label: 'All',
                  semanticLabel: 'Show all billers',
                  on: kind == null,
                  onTap: () => _choose(null),
                ),
                for (final k in _kinds)
                  _KindChip(
                    key: kind == k ? _chosenKey : null,
                    label: k.label,
                    semanticLabel: 'Show ${k.label} billers',
                    on: kind == k,
                    onTap: () => _choose(k),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (shown.isEmpty)
          pad(
            Padding(
              padding: const EdgeInsets.only(top: 28),
              child: Column(
                children: [
                  Text(
                    kind == null ? 'No biller matches “$q”.' : 'No ${kind.label} biller matches “$q”.',
                    textAlign: TextAlign.center,
                    style: PNTypography.body.copyWith(color: c.textSecondary),
                  ),
                  if (kind != null)
                    PNPressable(
                      onTap: _searchAll,
                      scale: .96,
                      semanticLabel: 'Search all billers',
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text('Search all billers', style: PNTypography.bodySemi.copyWith(color: c.link)),
                      ),
                    ),
                ],
              ),
            ),
          ),
        for (final k in shown)
          pad(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TransferLabel(k.label),
                for (final b in byKind[k]!)
                  _BillerRow(
                    biller: b,
                    query: q,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _close(b);
                    },
                  ),
                const SizedBox(height: 14),
              ],
            ),
          ),
      ],
    );
  }
}
