import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../design_system/design_system.dart';
import '../transfer/frost/frost_flow_shell.dart';
import '../transfer/frost/frost_form.dart';
import 'frost_bene_add_page.dart';
import 'frost_bene_data.dart';
import 'frost_bene_detail.dart';
import 'frost_bene_widgets.dart';

/// Beneficiaries, opened from Fund Transfer's "Beneficiaries" chip.
///
/// One page, no picker sheet first: a tab for each kind (our bank, other
/// banks, wallets, cards), a search, favourites on top, then everyone else.
/// Tapping a row opens its sheet (Send money, Favourite, Edit, Remove); the
/// round + in the header adds one of the kind on the open tab.
class FrostBenePage extends StatefulWidget {
  const FrostBenePage({super.key, this.kind = BeneKind.own, this.forFlow = false});

  /// The tab it opens on.
  final BeneKind kind;

  /// Opened from a transfer: a beneficiary added here goes straight back to
  /// that transfer (the page closes with it).
  final bool forFlow;

  static Future<FrostBene?> open(BuildContext context, {BeneKind kind = BeneKind.own, bool forFlow = false}) =>
      Navigator.of(context, rootNavigator: true).push<FrostBene>(beneRoute(FrostBenePage(kind: kind, forFlow: forFlow)));

  @override
  State<FrostBenePage> createState() => _FrostBenePageState();
}

class _FrostBenePageState extends State<FrostBenePage> {
  late BeneKind _kind = widget.kind;
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final b = await FrostBeneAddPage.open(context, kind: _kind);
    if (b == null || !mounted) return;
    if (widget.forFlow) return Navigator.of(context).pop(b);
    setState(() => _kind = b.kind);
  }

  List<FrostBene> _filter(List<FrostBene> l) {
    final s = _q.text.trim().toLowerCase();
    if (s.isEmpty) return l;
    final d = s.replaceAll(RegExp(r'\D'), '');
    return l
        .where(
          (b) =>
              b.name.toLowerCase().contains(s) ||
              (b.nickname?.toLowerCase().contains(s) ?? false) ||
              (b.inst?.name.toLowerCase().contains(s) ?? false) ||
              (d.isNotEmpty && b.number.contains(d)),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return FrostFlowShell(
      title: 'Beneficiaries',
      onLeading: () => Navigator.of(context).pop(),
      trailing: FrostHeaderButton(icon: HugeIcons.strokeRoundedAdd01, label: 'Add beneficiary', onTap: _add),
      child: ListenableBuilder(
        listenable: frostBenes,
        builder: (context, _) {
          final mine = frostBenes.ofKind(_kind);
          final hits = _filter(mine);
          final favs = hits.where((b) => b.fav).toList();
          final rest = hits.where((b) => !b.fav).toList();
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: PNFrostSegment(
                  labels: [for (final k in BeneKind.values) k.tab],
                  index: _kind.index,
                  height: 44,
                  fontSize: 14,
                  scrollable: true,
                  onChanged: (i) => setState(() => _kind = BeneKind.values[i]),
                ),
              ),
              if (mine.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: FrostSearch(controller: _q, hint: _hint, onChanged: (_) => setState(() {})),
                ),
              Expanded(
                child: mine.isEmpty
                    ? _Empty(kind: _kind, onAdd: _add)
                    : hits.isEmpty
                    ? _NoMatch(query: _q.text)
                    : ListView(
                        padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
                        children: [
                          if (favs.isNotEmpty) ...[
                            const FrostLabel('Favourites'),
                            const SizedBox(height: 10),
                            _Group(benes: favs),
                            const SizedBox(height: 20),
                          ],
                          if (rest.isNotEmpty) ...[
                            FrostLabel(favs.isEmpty ? '${rest.length} saved' : 'All'),
                            const SizedBox(height: 10),
                            _Group(benes: rest),
                          ],
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  String get _hint => switch (_kind) {
    BeneKind.wallet || BeneKind.mobile => 'Name or mobile number',
    BeneKind.card => 'Name or card number',
    _ => 'Name or account number',
  };
}

/// The fade-and-rise every frost page opens with.
PageRouteBuilder<T> beneRoute<T>(Widget page) => PageRouteBuilder<T>(
  opaque: true,
  transitionDuration: const Duration(milliseconds: 380),
  reverseTransitionDuration: const Duration(milliseconds: 260),
  pageBuilder: (_, _, _) => page,
  transitionsBuilder: (_, a, _, child) {
    final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  },
);

/// Rows in one glass card, like Fund Transfer's saved list.
class _Group extends StatelessWidget {
  const _Group({required this.benes});

  final List<FrostBene> benes;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: PNFrost.cardBase,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0x1FFFFFFF)),
    ),
    child: Column(
      children: [
        for (var i = 0; i < benes.length; i++) ...[
          if (i > 0) const Divider(height: 1, thickness: 1, indent: 70, color: Color(0x14FFFFFF)),
          _Row(bene: benes[i]),
        ],
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.bene});

  final FrostBene bene;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: () => showBeneDetail(context, bene),
    semanticLabel: bene.title,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          BeneAvatar(bene: bene, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bene.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNFrost.style(15, FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  bene.line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted),
                ),
              ],
            ),
          ),
          if (bene.fav) ...[
            const Icon(Icons.star_rounded, size: 18, color: Color(0xFFF2C14E)),
            const SizedBox(width: 6),
          ],
          const Icon(Icons.chevron_right_rounded, size: 20, color: PNFrost.textMuted),
        ],
      ),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.kind, required this.onAdd});

  final BeneKind kind;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const HugeIcon(icon: HugeIcons.strokeRoundedUserGroup, size: 36, color: PNFrost.textMuted),
          const SizedBox(height: 12),
          Text('No ${kind.tab.toLowerCase()} saved yet', style: PNFrost.style(16, FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            'Save someone once, then send to them in a tap.',
            textAlign: TextAlign.center,
            style: PNFrost.style(13, FontWeight.w500, color: PNFrost.textMuted),
          ),
          const SizedBox(height: 16),
          BeneGlassButton(icon: HugeIcons.strokeRoundedAdd01, label: 'Add beneficiary', onTap: onAdd),
        ],
      ),
    ),
  );
}

class _NoMatch extends StatelessWidget {
  const _NoMatch({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const HugeIcon(icon: HugeIcons.strokeRoundedSearch01, size: 36, color: PNFrost.textMuted),
          const SizedBox(height: 12),
          Text('No match for “$query”', textAlign: TextAlign.center, style: PNFrost.style(16, FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            'Try a name, nickname or number.',
            textAlign: TextAlign.center,
            style: PNFrost.style(13, FontWeight.w500, color: PNFrost.textMuted),
          ),
        ],
      ),
    ),
  );
}
