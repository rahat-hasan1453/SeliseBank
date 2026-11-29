import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../circle/circle_sheets.dart' show TickBox;
import '../transfer/flow_ui.dart';
import '../transfer/who_step.dart' show TransferLabel;
import 'bennys_ui.dart';
import 'contacts_data.dart';

/// Merge Bennys: "Who's the same person?" (suggestions first: a shared
/// phone or account number), then "Keep which name?" with what the merged
/// Benny will hold. No PIN: no money moves. Pops the merged Benny.
class MergeBennysScreen extends StatefulWidget {
  const MergeBennysScreen({super.key, required this.all, this.picked = const []});

  /// Every Benny; the merged ones leave this list.
  final List<Contact> all;

  /// Ticked already (from a Benny's page, or the list's "merge?" hint).
  final List<Contact> picked;

  @override
  State<MergeBennysScreen> createState() => _MergeBennysScreenState();
}

class _MergeBennysScreenState extends State<MergeBennysScreen> {
  late final Set<int> _ids = {for (final c in widget.picked) c.id};
  bool _review = false;
  Contact? _keep;

  List<Contact> get _chosen => [
    for (final c in widget.all)
      if (_ids.contains(c.id)) c,
  ];

  void _toggle(Contact c) {
    HapticFeedback.selectionClick();
    setState(() => _ids.contains(c.id) ? _ids.remove(c.id) : _ids.add(c.id));
  }

  void _merge() {
    final keep = _keep ?? _chosen.first;
    HapticFeedback.mediumImpact();
    mergeInto(widget.all, keep, _chosen);
    Navigator.of(context).pop(keep);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final chosen = _chosen;
    final keep = _keep != null && chosen.contains(_keep) ? _keep! : chosen.firstOrNull;
    return PopScope(
      canPop: !_review,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _review = false);
      },
      child: Scaffold(
        backgroundColor: c.canvas,
        body: Stack(
          children: [
            const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  FlowHeader(
                    title: 'Merge',
                    accent: ' Bennys',
                    onClose: () => Navigator.of(context).pop(),
                    onBack: _review ? () => setState(() => _review = false) : null,
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
                      children: _review ? _reviewBody(context, chosen, keep!) : _selectBody(context),
                    ),
                  ),
                  // Docked plainly, as Edit account's Save changes: no panel
                  // round a lone button.
                  Padding(
                    padding: EdgeInsets.fromLTRB(10, 6, 10, MediaQuery.paddingOf(context).bottom + 6),
                    child: _review
                        ? PNButton(label: 'Merge into ${keep!.name}', expand: true, onPressed: _merge)
                        : PNButton(
                            label: chosen.length < 2 ? 'Merge Bennys' : 'Merge ${chosen.length} Bennys',
                            expand: true,
                            onPressed: chosen.length < 2 ? null : () => setState(() => _review = true),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Who's the same person? ──

  List<Widget> _selectBody(BuildContext context) {
    final all = widget.all;
    // Anyone sharing a number with someone else: likely the same person.
    final alike = [
      for (final p in all)
        if (all.any((o) => !identical(o, p) && o.numbers.any(p.numbers.contains))) p,
    ];
    final rest = [
      for (final p in all)
        if (!alike.contains(p)) p,
    ];
    Widget row(Contact p) => BennyPickRow(
      contact: p,
      line: bennySummary(p),
      onTap: () => _toggle(p),
      trailing: TickBox(on: _ids.contains(p.id)),
    );
    return [
      const FlowQuestion(
        title: 'Who’s the same person?',
        subtitle: 'Pick 2 or more. Their numbers, accounts and cards become one Benny.',
      ),
      if (alike.isNotEmpty) ...[
        const SizedBox(height: 18),
        const TransferLabel('Looks like the same person'),
        for (final p in alike) row(p),
      ],
      if (rest.isNotEmpty) ...[
        const SizedBox(height: 18),
        const TransferLabel('Everyone'),
        for (final p in rest) row(p),
      ],
    ];
  }

  // ── Keep which name? ──

  List<Widget> _reviewBody(BuildContext context, List<Contact> chosen, Contact keep) {
    final c = context.pn.colors;
    final after = mergePreview(chosen);
    final names = <String, Contact>{for (final p in chosen) p.name: p};
    String list(List<ContactAccount> xs) => xs.map(wayShort).join(', ');
    return [
      for (final p in chosen)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: PinnedCard(
            key: ValueKey('merge-${p.id}'),
            label: 'Merging',
            leading: BennyAvatar(p, size: 38),
            value: p.name,
            detail: bennySummary(p),
            onEdit: () => setState(() => _review = false),
          ),
        ),
      const SizedBox(height: 14),
      const FlowQuestion(title: 'Keep which name?'),
      const SizedBox(height: 12),
      for (final e in names.entries)
        PNPressable(
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _keep = e.value);
          },
          scale: .98,
          semanticLabel: '${e.key}${e.value == keep ? ', selected' : ''}',
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                _Radio(on: e.value == keep),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(e.key, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.white.withValues(alpha: c.isDark ? .11 : .55),
          border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'After merging, ${keep.name} has',
              style: PNTypography.caption1Semi.copyWith(color: c.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 6),
            _Fact(_count(after.phones, 'phone number'), after.shared == 0 ? null : '${after.shared} shared, kept once'),
            _Fact(_count(after.banks.length, 'bank account'), after.banks.isEmpty ? null : list(after.banks)),
            _Fact(_count(after.cards.length, 'credit card'), after.cards.isEmpty ? null : list(after.cards)),
            const _Fact('Payment history', 'combined'),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Text(
        'Nothing is deleted. You can move an account out again from ${keep.firstName}’s page.',
        textAlign: TextAlign.center,
        style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.4),
      ),
    ];
  }

  static String _count(int n, String noun) => '$n $noun${n == 1 ? '' : 's'}';
}

/// One line of "After merging": what, and the detail on the right.
class _Fact extends StatelessWidget {
  const _Fact(this.label, this.detail);
  final String label;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(label, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 14)),
          ),
          if (detail != null) ...[
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                detail!,
                textAlign: TextAlign.right,
                style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A round radio: ringed, filled green when chosen.
class _Radio extends StatelessWidget {
  const _Radio({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return AnimatedContainer(
      duration: PNMotion.fast,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: on ? c.kvPositive : c.textPrimary.withValues(alpha: .45), width: 2),
      ),
      padding: const EdgeInsets.all(3),
      child: on
          ? DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, color: c.kvPositive),
            )
          : null,
    );
  }
}
