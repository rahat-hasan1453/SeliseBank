import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import 'bank_data.dart';
import 'transfer_data.dart' show ownBank, primeNow;
import 'who_step.dart' show MatchHighlight, TransferLabel, transferMatch;

/// "Which bank?", built like Q1: the pinned To card and the question, a list
/// in the middle (Recent, Popular, All banks A–Z with an index scrubber) and
/// one search field docked at the bottom. Letters search banks by name, short
/// name or alias; digits are a routing number, which also gives the branch.
class BankStep extends StatefulWidget {
  const BankStep({
    super.key,
    required this.onPick,
    required this.toCard,
    this.recent = const [],
    this.popular = popularBanks,
    this.banks = bankDirectory,
    this.routing = const StubRoutingDirectory(),
  });

  /// The chosen bank, with the branch when it came from a routing number.
  final void Function(String bank, String? branch) onPick;

  /// The pinned "To" card, shown above the question.
  final Widget toCard;

  /// Banks sent to before, most recent first (up to 3 are shown).
  final List<String> recent;

  /// The Popular grid, in order (bank names).
  final List<String> popular;
  final List<BankInfo> banks;
  final RoutingDirectory routing;

  @override
  State<BankStep> createState() => _BankStepState();
}

class _BankStepState extends State<BankStep> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _letterKeys = <String, GlobalKey>{};
  String? _scrubbed;

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String get _query => _text.text.trim();
  bool get _searching => _query.isNotEmpty;
  bool get _digits => RegExp(r'^[\d\s-]+$').hasMatch(_query);

  List<BankInfo> get _sorted => [...widget.banks]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  List<String> get _letters => {for (final b in _sorted) b.letter}.toList();

  void _pick(BankInfo b) {
    HapticFeedback.selectionClick();
    widget.onPick(b.name, null);
  }

  void _pickBranch(Branch br) {
    HapticFeedback.selectionClick();
    widget.onPick(br.bank, br.branch);
  }

  /// A–Z index: scrolls the letter's header to the top.
  void _jump(String letter) {
    if (_scrubbed == letter) return;
    _scrubbed = letter;
    HapticFeedback.selectionClick();
    final ctx = _letterKeys[letter]?.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 120));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              SingleChildScrollView(
                controller: _scroll,
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge + 8, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    widget.toCard,
                    const SizedBox(height: 14),
                    // The title gives the results room while there's text.
                    AnimatedSize(
                      duration: PNMotion.base,
                      curve: PNMotion.press,
                      alignment: Alignment.topLeft,
                      child: _searching
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.only(bottom: 18),
                              child: Text(
                                'Which bank?',
                                style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24, height: 1.2),
                              ),
                            ),
                    ),
                    ...!_searching
                        ? _idle(context)
                        : _digits
                        ? _routing(context)
                        : _results(context),
                  ],
                ),
              ),
              if (!_searching)
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _Scrubber(letters: _letters, onLetter: _jump, onEnd: () => _scrubbed = null),
                  ),
                ),
            ],
          ),
        ),
        _field(context),
      ],
    );
  }

  // ── Idle: Recent, Popular, All banks ──

  List<Widget> _idle(BuildContext context) {
    final c = context.pn.colors;
    final recent = widget.recent.map(bankNamed).nonNulls.take(3).toList();
    final popular = widget.popular.map(bankNamed).nonNulls.take(8).toList();
    final sorted = _sorted;
    return [
      if (recent.isNotEmpty) ...[
        const TransferLabel('Recent'),
        for (final b in recent) _BankRow(bank: b, onTap: () => _pick(b)),
        const SizedBox(height: 18),
      ],
      const TransferLabel('Popular'),
      for (var r = 0; r < (popular.length / 4).ceil(); r++)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = r * 4; i < r * 4 + 4; i++)
                Expanded(
                  child: i < popular.length
                      ? _GridBank(bank: popular[i], onTap: () => _pick(popular[i]))
                      : const SizedBox(),
                ),
            ],
          ),
        ),
      const SizedBox(height: 6),
      const TransferLabel('All banks'),
      for (var i = 0; i < sorted.length; i++) ...[
        if (i == 0 || sorted[i].letter != sorted[i - 1].letter)
          Padding(
            key: _letterKeys.putIfAbsent(sorted[i].letter, GlobalKey.new),
            padding: const EdgeInsets.only(top: 10, bottom: 2),
            child: Text(sorted[i].letter, style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
          ),
        _BankRow(bank: sorted[i], onTap: () => _pick(sorted[i])),
      ],
    ];
  }

  // ── Letters: one result list ──

  List<Widget> _results(BuildContext context) {
    final c = context.pn.colors;
    final matches = matchBanks(_query, banks: _sorted);
    if (matches.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Text(
            'No bank matches “$_query”.\nTry the routing number from a cheque.',
            textAlign: TextAlign.center,
            style: PNTypography.body.copyWith(color: c.textSecondary, height: 1.4),
          ),
        ),
      ];
    }
    return [
      TransferLabel('${matches.length} ${matches.length == 1 ? 'bank' : 'banks'}'),
      for (final m in matches) _BankRow(bank: m.bank, query: _query, alias: m.alias, onTap: () => _pick(m.bank)),
    ];
  }

  // ── Digits: a routing number ──

  List<Widget> _routing(BuildContext context) {
    final c = context.pn.colors;
    final digits = _query.replaceAll(RegExp(r'\D'), '');
    Widget note(String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(text, style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.4)),
    );
    if (digits.length != routingLength) {
      return [note('Routing numbers are $routingLength digits (${digits.length}/$routingLength)')];
    }
    final br = widget.routing.lookup(digits);
    if (br == null) {
      return [note('No branch found for routing $digits. Check the number, or search by bank name.')];
    }
    return [_RoutingCard(key: ValueKey(digits), branch: br, onTap: () => _pickBranch(br))];
  }

  // ── The docked field (Q1's, without the QR button) ──

  Widget _field(BuildContext context) {
    final c = context.pn.colors;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 6, 10, keyboard ? 8 : MediaQuery.paddingOf(context).bottom + 6),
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
                // iOS namePhonePad, as on Q1: letters, with the phone pad one key away.
                keyboardType: TextInputType.name,
                textInputAction: TextInputAction.search,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.none,
                style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17),
                cursorColor: transferMatch,
                decoration: InputDecoration.collapsed(
                  hintText: 'Bank name or routing number',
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
    );
  }
}

/// A bank's logo: content, like an avatar, on a white round plate. Prime Bank
/// shows its mark in violet, Prime NOW its green N; banks without artwork
/// show their monogram ("DBBL").
class BankLogo extends StatelessWidget {
  const BankLogo({super.key, required this.bank, required this.size});
  final BankInfo bank;
  final double size;

  @override
  Widget build(BuildContext context) {
    // Prime Bank's plate: its short code, like the other banks' (its name is
    // too long for the plate, and its logo isn't the Prime NOW one).
    final mono = bank.name == ownBank ? 'PBL' : bank.monogram;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
      // Prime NOW has its logo; Prime Bank's own logo is a different one, so
      // its plate is the name, like any other bank's.
      child: bank.name == primeNow
          ? Image.asset('assets/dashboard/logo.png', width: size * .72)
          : Padding(
              padding: EdgeInsets.all(size * .12),
              child: FittedBox(
                child: Text(
                  mono,
                  style: PNTypography.bodySemi.copyWith(
                    color: PNPalette.ink,
                    fontSize: size * (mono.length > 3 ? .26 : .32),
                    letterSpacing: -.2,
                  ),
                ),
              ),
            ),
    );
  }
}

/// 38pt logo, full name (match highlighted, "· DBBL" when an alias matched), chevron.
class _BankRow extends StatelessWidget {
  const _BankRow({required this.bank, required this.onTap, this.query = '', this.alias});
  final BankInfo bank;
  final VoidCallback onTap;
  final String query;
  final String? alias;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: bank.name,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            BankLogo(bank: bank, size: 38),
            const SizedBox(width: 12),
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: MatchHighlight(
                      bank.name,
                      alias == null ? query : '',
                      style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                    ),
                  ),
                  if (alias != null) Text(' · $alias', style: PNTypography.caption1Semi.copyWith(color: transferMatch)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// Popular grid cell: 50pt logo, short label (11.5pt).
class _GridBank extends StatelessWidget {
  const _GridBank({required this.bank, required this.onTap});
  final BankInfo bank;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .92,
      semanticLabel: bank.name,
      child: Column(
        children: [
          BankLogo(bank: bank, size: 50),
          const SizedBox(height: 5),
          Text(
            bank.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PNTypography.caption1.copyWith(color: c.textPrimary, fontSize: 11.5, height: 1.2),
          ),
        ],
      ),
    );
  }
}

/// "Routing 060261724 · BRAC Bank · Gulshan branch · Use ›". Purple glass, pops in.
class _RoutingCard extends StatelessWidget {
  const _RoutingCard({super.key, required this.branch, required this.onTap});
  final Branch branch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bank = bankNamed(branch.bank) ?? BankInfo(branch.bank);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: const Cubic(.34, 1.36, .64, 1),
      builder: (_, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.scale(scale: .92 + .08 * t, alignment: Alignment.topCenter, child: child),
      ),
      child: PNPressable(
        onTap: onTap,
        scale: .97,
        semanticLabel: 'Use ${branch.bank}, ${branch.branch} branch',
        child: PNNativeGlass(
          radius: 20,
          tint: context.pn.colors.accent.withAlpha(0x59),
          interactive: true,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                BankLogo(bank: bank, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Routing ${branch.routing}',
                        style: PNTypography.caption2Medium.copyWith(color: Colors.white.withValues(alpha: .8)),
                      ),
                      Text(
                        '${branch.bank} · ${branch.branch} branch',
                        style: PNTypography.bodySemi.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
                Text('Use ›', style: PNTypography.caption1Semi.copyWith(color: transferMatch)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A–Z index on the right edge: tap or drag a letter to jump to it.
class _Scrubber extends StatelessWidget {
  const _Scrubber({required this.letters, required this.onLetter, required this.onEnd});
  final List<String> letters;
  final ValueChanged<String> onLetter;
  final VoidCallback onEnd;

  static const _row = 14.0;

  void _at(Offset p) {
    final i = (p.dy / _row).floor().clamp(0, letters.length - 1);
    onLetter(letters[i]);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Bank index',
    child: GestureDetector(
      key: const ValueKey('bank-index'),
      behavior: HitTestBehavior.opaque,
      onTapDown: (d) => _at(d.localPosition),
      onTapUp: (_) => onEnd(),
      onVerticalDragStart: (d) => _at(d.localPosition),
      onVerticalDragUpdate: (d) => _at(d.localPosition),
      onVerticalDragEnd: (_) => onEnd(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final l in letters)
              SizedBox(
                height: _row,
                child: Center(
                  child: Text(
                    l,
                    style: PNTypography.caption2Medium.copyWith(color: transferMatch, fontSize: 9.5, height: 1),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// A card's branch: a searchable list under the pinned biller card.
class BranchStep extends StatefulWidget {
  const BranchStep({super.key, required this.bank, required this.toCard, required this.onPick, this.current});
  final String bank;
  final Widget toCard;
  final ValueChanged<String> onPick;

  /// The branch saved now, marked "Current" (when editing).
  final String? current;

  @override
  State<BranchStep> createState() => _BranchStepState();
}

class _BranchStepState extends State<BranchStep> {
  final _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final q = _text.text.trim().toLowerCase();
    final branches = mockBranches.where((b) => b.toLowerCase().contains(q)).toList();
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              widget.toCard,
              const SizedBox(height: 14),
              if (q.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: Text(
                    'Which branch?',
                    style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24, height: 1.2),
                  ),
                ),
              TransferLabel('${widget.bank} branches'),
              for (final b in branches)
                PNPressable(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    widget.onPick(b);
                  },
                  scale: .98,
                  semanticLabel: b == widget.current ? '$b branch, current' : '$b branch',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(b, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                        ),
                        if (b == widget.current)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Text('Current', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                          ),
                        PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
                      ],
                    ),
                  ),
                ),
              if (branches.isEmpty)
                Text(
                  'No branch matches “${_text.text.trim()}”.',
                  style: PNTypography.body.copyWith(color: c.textSecondary),
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(10, 6, 10, keyboard ? 8 : MediaQuery.paddingOf(context).bottom + 6),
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
                    autocorrect: false,
                    style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17),
                    cursorColor: transferMatch,
                    decoration: InputDecoration.collapsed(
                      hintText: 'Branch name',
                      hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 16),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
