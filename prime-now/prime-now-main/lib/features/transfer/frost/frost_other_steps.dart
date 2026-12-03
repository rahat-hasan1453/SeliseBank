import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import 'frost_bank_directory.dart';
import 'frost_form.dart';
import 'frost_transfer_data.dart';

/// A bank or wallet to send to (demo list until the NPSB / MFS directory API).
class FrostInst {
  const FrostInst(this.name, this.mono, this.color, {this.short});

  final String name;
  final String mono;
  final Color color;
  final String? short;

  String get label => short ?? name;
}

const frostPopularBanks = [
  FrostInst('BRAC Bank', 'BR', Color(0xFF1E4E9C), short: 'BRAC'),
  FrostInst('City Bank', 'CB', Color(0xFFC0392B), short: 'City'),
  FrostInst('Dutch-Bangla Bank', 'DB', Color(0xFF1B7A3E), short: 'DBBL'),
  FrostInst('Eastern Bank', 'EB', Color(0xFF0E6E8C), short: 'EBL'),
  FrostInst('Islami Bank', 'IB', Color(0xFF2E7D32), short: 'IBBL'),
  FrostInst('Mutual Trust Bank', 'MT', Color(0xFF8E2C48), short: 'MTB'),
  FrostInst('HSBC', 'HS', Color(0xFFB71C1C)),
  FrostInst('Citibank', 'CI', Color(0xFF1565C0), short: 'Citi'),
];

const frostAllBanks = [
  FrostInst('AB Bank', 'AB', Color(0xFF6A4FC9)),
  FrostInst('Bank Asia', 'BA', Color(0xFF3A5BA0)),
  ...frostPopularBanks,
  FrostInst('Dhaka Bank', 'DH', Color(0xFF0D47A1)),
  FrostInst('Jamuna Bank', 'JB', Color(0xFF7B5E2A)),
  FrostInst('One Bank', 'OB', Color(0xFF00897B)),
  FrostInst('Pubali Bank', 'PB', Color(0xFF4E342E)),
  FrostInst('Sonali Bank', 'SB', Color(0xFFB8860B)),
  FrostInst('Standard Chartered', 'SC', Color(0xFF00796B)),
  FrostInst('Trust Bank', 'TB', Color(0xFF283593)),
  FrostInst('United Commercial Bank', 'UC', Color(0xFFAD1457)),
];

const frostWallets = [
  FrostInst('bKash', 'bK', Color(0xFFE2136E)),
  FrostInst('Nagad', 'Ng', Color(0xFFEC1C24)),
  FrostInst('OK Wallet', 'OK', Color(0xFF00A651)),
  FrostInst('Rocket', 'Rk', Color(0xFF8C3494)),
  FrostInst('Islamic Wallet', 'IW', Color(0xFF2E7D32)),
  FrostInst('mCash', 'mC', Color(0xFF1E88E5)),
  FrostInst('SureCash', 'SC', Color(0xFF00897B)),
  FrostInst('TAP', 'TP', Color(0xFFF57C00)),
  FrostInst('UPay', 'UP', Color(0xFF3949AB)),
];

/// Demo wallet contacts.
const frostWalletContacts = [('Shuvo Ahmed', '01911334455'), ('Nabila Islam', '01712889001'), ('Ammu', '01819456120')];

/// "Which bank?": search, the user's four banks, then A–Z in letter groups
/// with a scrubber down the right edge.
class FrostBankPickStep extends StatefulWidget {
  const FrostBankPickStep({super.key, required this.onPick});

  final ValueChanged<FrostInst> onPick;

  @override
  State<FrostBankPickStep> createState() => _FrostBankPickStepState();
}

class _FrostBankPickStepState extends State<FrostBankPickStep> {
  final _q = TextEditingController();
  final _keys = <String, GlobalKey>{};
  String? _letter;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  static String _first(FrostInst b) => b.name[0].toUpperCase();

  bool _match(FrostInst b, String q) {
    if (RegExp(r'^\d+$').hasMatch(q)) {
      final code = frostBankCode(b);
      return q.length <= 3 ? code.startsWith(q) : q.startsWith(code);
    }
    return b.name.toLowerCase().contains(q) || b.label.toLowerCase().contains(q);
  }

  void _jump(String l, {bool animate = true}) {
    if (l == _letter) return;
    final ctx = _keys[l]?.currentContext;
    if (ctx == null) return;
    HapticFeedback.selectionClick();
    setState(() => _letter = l);
    Scrollable.ensureVisible(
      ctx,
      duration: animate ? const Duration(milliseconds: 220) : Duration.zero,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim().toLowerCase();
    final all = [...frostAllBanks]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    final hits = all.where((b) => _match(b, q)).toList();
    final groups = <String, List<FrostInst>>{};
    for (final b in all) {
      groups.putIfAbsent(_first(b), () => []).add(b);
    }
    for (final l in groups.keys) {
      _keys.putIfAbsent(l, GlobalKey.new);
    }
    final top = frostBankShortcuts();
    final browsing = q.isEmpty;
    final bottom = 24 + MediaQuery.of(context).padding.bottom;

    // Expand: a short result list must still start at the top (the flow's
    // AnimatedSwitcher centres whatever is smaller than the screen).
    return Stack(
      fit: StackFit.expand,
      children: [
        SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(16, 18, browsing ? 30 : 16, bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FrostH1('Which bank?'),
              const SizedBox(height: 16),
              FrostSearch(
                controller: _q,
                hint: 'Bank name or routing number',
                onChanged: (_) => setState(() => _letter = null),
              ),
              if (browsing) ...[
                const SizedBox(height: 22),
                FrostLabel(top.yours ? 'Your banks' : 'Popular'),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final b in top.banks)
                      Expanded(
                        child: _Tile(inst: b, onTap: () => widget.onPick(b)),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                const FrostLabel('All banks'),
                const SizedBox(height: 2),
                for (final e in groups.entries)
                  Padding(
                    key: _keys[e.key],
                    padding: const EdgeInsets.only(top: 10),
                    child: _BankGroup(banks: e.value, onPick: widget.onPick),
                  ),
              ] else if (hits.isEmpty)
                _NoBank(query: _q.text.trim())
              else ...[
                const SizedBox(height: 22),
                FrostLabel('${hits.length} found'),
                const SizedBox(height: 10),
                _BankGroup(banks: hits, onPick: widget.onPick, query: q),
              ],
            ],
          ),
        ),
        if (browsing)
          Positioned(
            top: 0,
            bottom: 0,
            right: 2,
            child: Center(
              child: _Scrubber(letters: groups.keys.toList(), active: _letter, onLetter: _jump),
            ),
          ),
      ],
    );
  }
}

/// The A–Z rail: tap a letter, or drag along it.
class _Scrubber extends StatelessWidget {
  const _Scrubber({required this.letters, required this.active, required this.onLetter});

  final List<String> letters;
  final String? active;
  final void Function(String l, {bool animate}) onLetter;

  static const _h = 19.0;

  void _at(double dy, {bool animate = false}) {
    final i = (dy / _h).floor().clamp(0, letters.length - 1);
    onLetter(letters[i], animate: animate);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Jump to letter',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (d) => _at(d.localPosition.dy - 6, animate: true),
      onVerticalDragStart: (d) => _at(d.localPosition.dy - 6),
      onVerticalDragUpdate: (d) => _at(d.localPosition.dy - 6),
      child: Container(
        width: 24,
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0x0FFFFFFF),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0x14FFFFFF)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final l in letters)
              SizedBox(
                height: _h,
                child: Center(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: 18,
                    height: 18,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: l == active ? const Color(0x33FFFFFF) : const Color(0x00FFFFFF),
                    ),
                    child: Text(
                      l,
                      style: PNFrost.style(
                        10.5,
                        FontWeight.w700,
                        color: l == active ? PNFrost.text : PNFrost.textMuted,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Banks as one glass card of rows.
class _BankGroup extends StatelessWidget {
  const _BankGroup({required this.banks, required this.onPick, this.query = ''});

  final List<FrostInst> banks;
  final ValueChanged<FrostInst> onPick;
  final String query;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: PNFrost.cardBase,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0x1FFFFFFF)),
    ),
    child: Column(
      children: [
        for (var i = 0; i < banks.length; i++) ...[
          if (i > 0) const Divider(height: 1, thickness: 1, indent: 62, color: Color(0x14FFFFFF)),
          PNPressable(
            onTap: () => onPick(banks[i]),
            semanticLabel: banks[i].name,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                children: [
                  FrostMono(banks[i].mono, banks[i].color, size: 36),
                  const SizedBox(width: 12),
                  Expanded(child: _Highlight(banks[i].name, query, style: PNFrost.style(15, FontWeight.w600))),
                  const Icon(Icons.chevron_right_rounded, size: 20, color: PNFrost.textMuted),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// [text] with the part that matches [query] in full white, the rest softer.
class _Highlight extends StatelessWidget {
  const _Highlight(this.text, this.query, {required this.style});

  final String text;
  final String query;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final i = query.isEmpty ? -1 : text.toLowerCase().indexOf(query.toLowerCase());
    if (i < 0) return Text(text, style: style, maxLines: 1, overflow: TextOverflow.ellipsis);
    final soft = style.copyWith(color: PNFrost.textSoft, fontWeight: FontWeight.w500);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text.substring(0, i), style: soft),
          TextSpan(text: text.substring(i, i + query.length), style: style),
          TextSpan(text: text.substring(i + query.length), style: soft),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _NoBank extends StatelessWidget {
  const _NoBank({required this.query});

  final String query;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 48, 24, 0),
    child: Column(
      children: [
        const HugeIcon(icon: HugeIcons.strokeRoundedBank, size: 34, color: PNFrost.textMuted),
        const SizedBox(height: 12),
        Text('No bank found', style: PNFrost.style(17, FontWeight.w700)),
        const SizedBox(height: 6),
        Text(
          'Nothing matches “$query”. Check the spelling, or type the routing number from their cheque book.',
          textAlign: TextAlign.center,
          style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted),
        ),
      ],
    ),
  );
}

/// The branch, typed: suggestions show up as the user types (name or
/// routing number); no list to scroll. Editing a picked branch clears it.
class FrostBranchField extends StatefulWidget {
  const FrostBranchField({super.key, required this.bank, required this.value, required this.onChanged});

  final FrostInst bank;
  final FrostBranch? value;
  final ValueChanged<FrostBranch?> onChanged;

  @override
  State<FrostBranchField> createState() => _FrostBranchFieldState();
}

class _FrostBranchFieldState extends State<FrostBranchField> {
  late final _c = TextEditingController(text: widget.value?.name ?? '');
  final _focus = FocusNode();

  @override
  void dispose() {
    _c.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _pick(FrostBranch b) {
    _c.text = b.name;
    widget.onChanged(b);
  }

  @override
  Widget build(BuildContext context) {
    final picked = widget.value;
    final q = _c.text.trim();
    final hits = picked == null ? frostBranchSuggestions(widget.bank, q) : const <FrostBranch>[];
    final note = PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostField(
          label: 'Branch',
          controller: _c,
          focusNode: _focus,
          hint: 'Start typing, e.g. Gulshan',
          caps: TextCapitalization.words,
          action: TextInputAction.done,
          onSubmitted: (_) {
            if (picked == null && hits.isNotEmpty) _pick(hits.first);
          },
          trailing: picked != null
              ? const Icon(Icons.check_circle_rounded, size: 20, color: Color(0xFF6FD39A))
              : const HugeIcon(icon: HugeIcons.strokeRoundedLocation01, size: 18, color: PNFrost.textMuted),
          onChanged: (_) {
            if (widget.value != null) widget.onChanged(null);
            setState(() {});
          },
        ),
        if (picked != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
            child: Text('Routing ${picked.routing}', style: note),
          )
        else if (q.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
            child: Text('Type the branch name or its routing number', style: note),
          )
        else if (hits.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
            child: Text('No ${widget.bank.label} branch matches “$q”', style: note),
          )
        else ...[
          const SizedBox(height: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              color: PNFrost.cardBase,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0x1FFFFFFF)),
            ),
            child: Column(
              children: [
                for (var i = 0; i < hits.length; i++) ...[
                  if (i > 0) const Divider(height: 1, thickness: 1, indent: 46, color: Color(0x14FFFFFF)),
                  PNPressable(
                    onTap: () => _pick(hits[i]),
                    semanticLabel: '${hits[i].name} branch',
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          const HugeIcon(icon: HugeIcons.strokeRoundedLocation01, size: 18, color: PNFrost.textSoft),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _Highlight(hits[i].name, q, style: PNFrost.style(14.5, FontWeight.w600)),
                                const SizedBox(height: 1),
                                Text('Routing ${hits[i].routing}', style: note),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The account number, locked until a branch is picked.
class FrostAccountField extends StatelessWidget {
  const FrostAccountField({
    super.key,
    required this.controller,
    required this.enabled,
    required this.onChanged,
    this.focusNode,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onChanged;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final n = controller.text.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FrostField(
          label: 'Account number',
          controller: controller,
          focusNode: focusNode,
          enabled: enabled,
          digits: true,
          maxLength: 16,
          hint: enabled ? 'e.g. 15010099007126' : 'Pick the branch first',
          trailing: enabled
              ? null
              : const HugeIcon(icon: HugeIcons.strokeRoundedSquareLock02, size: 18, color: PNFrost.textMuted),
          onChanged: (_) => onChanged(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
          child: Text(
            !enabled
                ? 'Opens once the branch is set'
                : n > 0 && n < 10
                ? '${10 - n} more digits'
                : '10–16 digits',
            style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
          ),
        ),
      ],
    );
  }
}

/// Focus [node] once the field it belongs to has been enabled (next frame).
void frostFocusNext(FocusNode node) => WidgetsBinding.instance.addPostFrameCallback((_) => node.requestFocus());

/// "Their account details": bank, branch (typed), account number (opens once
/// the branch is set), then the beneficiary's name.
class FrostAccountDetailsStep extends StatefulWidget {
  const FrostAccountDetailsStep({
    super.key,
    required this.bank,
    required this.account,
    required this.name,
    required this.branch,
    required this.onBranch,
    required this.onChanged,
    required this.onChangeBank,
  });

  final FrostInst bank;
  final TextEditingController account;
  final TextEditingController name;
  final FrostBranch? branch;
  final ValueChanged<FrostBranch?> onBranch;
  final VoidCallback onChanged;
  final VoidCallback onChangeBank;

  @override
  State<FrostAccountDetailsStep> createState() => _FrostAccountDetailsStepState();
}

class _FrostAccountDetailsStepState extends State<FrostAccountDetailsStep> {
  final _acctFocus = FocusNode();

  @override
  void dispose() {
    _acctFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
    children: [
      FrostH1('Their account details', sub: 'As it appears on their ${widget.bank.name} account.'),
      const SizedBox(height: 16),
      FrostOption(
        title: widget.bank.name,
        sub: 'Tap to change bank',
        leading: FrostMono(widget.bank.mono, widget.bank.color, size: 36),
        onTap: widget.onChangeBank,
      ),
      const SizedBox(height: 10),
      FrostBranchField(
        key: ValueKey(widget.bank.name),
        bank: widget.bank,
        value: widget.branch,
        onChanged: (b) {
          widget.onBranch(b);
          if (b != null && widget.account.text.isEmpty) frostFocusNext(_acctFocus);
        },
      ),
      const SizedBox(height: 10),
      FrostAccountField(
        controller: widget.account,
        focusNode: _acctFocus,
        enabled: widget.branch != null,
        onChanged: widget.onChanged,
      ),
      const SizedBox(height: 10),
      FrostField(
        label: 'Beneficiary name',
        controller: widget.name,
        hint: 'Full name',
        caps: TextCapitalization.words,
        onChanged: (_) => widget.onChanged(),
      ),
      const SizedBox(height: 12),
      const FrostWarn('Check the name with them. Other banks can’t confirm it before you send.'),
    ],
  );
}

/// "Which wallet?": nine MFS wallets.
class FrostWalletPickStep extends StatelessWidget {
  const FrostWalletPickStep({super.key, required this.onPick, required this.onBank});

  final ValueChanged<FrostInst> onPick;
  final VoidCallback onBank;

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
    children: [
      const FrostH1('Which wallet?', sub: 'Money arrives instantly. No fee.'),
      const SizedBox(height: 18),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.05,
        children: [
          for (final w in frostWallets)
            PNPressable(
              onTap: () => onPick(w),
              semanticLabel: w.name,
              child: FrostCard(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FrostMono(w.mono, w.color, size: 42),
                    const SizedBox(height: 8),
                    Text(
                      w.name,
                      style: PNFrost.style(12.5, FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 18),
      Center(
        child: PNPressable(
          onTap: onBank,
          semanticLabel: 'Send to a bank account instead',
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              'Not a wallet? It’s a bank account number',
              style: PNFrost.style(13.5, FontWeight.w600, color: const Color(0xFF9DB8FF)),
            ),
          ),
        ),
      ),
    ],
  );
}

/// "Send to bKash number": the number, or a contact.
class FrostWalletNumberStep extends StatelessWidget {
  const FrostWalletNumberStep({
    super.key,
    required this.wallet,
    required this.number,
    required this.onChanged,
    required this.onContact,
  });

  final FrostInst wallet;
  final TextEditingController number;
  final VoidCallback onChanged;
  final ValueChanged<FrostPerson> onContact;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
    children: [
      FrostH1('Send to ${wallet.name} number'),
      const SizedBox(height: 16),
      FrostField(
        label: '${wallet.name} number',
        controller: number,
        digits: true,
        maxLength: 11,
        hint: '01XXX XXXXXX',
        prefix: FrostMono(wallet.mono, wallet.color, size: 32),
        onChanged: (_) => onChanged(),
      ),
      const SizedBox(height: 20),
      FrostLabel('${wallet.name} contacts'),
      const SizedBox(height: 10),
      for (final (n, no) in frostWalletContacts) ...[
        Builder(
          builder: (_) {
            final p = FrostPerson(name: n, short: n.split(' ').first, account: no, bank: wallet.name, wallet: true);
            return FrostOption(
              title: n,
              sub: p.accountLabel,
              leading: FrostMono(p.initials, const Color(0xFF2B3563), size: 38),
              onTap: () => onContact(p),
            );
          },
        ),
        const SizedBox(height: 8),
      ],
    ],
  );
}

/// One of "Your banks": the logo badge and the bank's name.
class _Tile extends StatelessWidget {
  const _Tile({required this.inst, required this.onTap});

  final FrostInst inst;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: inst.name,
    child: Column(
      children: [
        FrostMono(inst.mono, inst.color, size: 52),
        const SizedBox(height: 8),
        Text(
          inst.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: PNFrost.style(12.5, FontWeight.w600),
        ),
      ],
    ),
  );
}
