import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import 'frost_amount_step.dart' show FrostDashedChip, showFrostNoteSheet;
import 'frost_bank_directory.dart';
import 'frost_form.dart';
import 'frost_save_bene_sheet.dart';
import 'frost_transfer_data.dart';
import 'frost_transfer_money.dart';

/// A bank or wallet to send to (demo list until the NPSB / MFS directory API).
class FrostInst {
  const FrostInst(this.name, this.mono, this.color, {this.short, this.logo});

  final String name;
  final String mono;
  final Color color;
  final String? short;

  /// Asset path of the bank's logo, or null for its letters.
  final String? logo;

  String get label => short ?? name;
}

const _logo = 'assets/transfer_frost/banks/';

/// A bank's round mark: its logo on a white disc, or its letters on its colour.
/// Wallet marks (.svg) are white glass marks, so they sit on the wallet's colour.
class FrostBankMark extends StatelessWidget {
  const FrostBankMark(this.bank, {super.key, this.size = 40});

  final FrostInst bank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final logo = bank.logo;
    final onColour = logo == null || logo.endsWith('.svg');
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: logo == null ? null : EdgeInsets.all(size * (onColour ? 0.2 : 0.14)),
      decoration: BoxDecoration(color: onColour ? bank.color : Colors.white, shape: BoxShape.circle),
      child: logo == null
          ? Text(bank.mono, style: PNFrost.style(size * 0.32, FontWeight.w700))
          : logo.endsWith('.svg')
          ? SvgPicture.asset(logo, fit: BoxFit.contain)
          : Image.asset(logo, fit: BoxFit.contain),
    );
  }
}

const frostPopularBanks = [
  FrostInst('BRAC Bank', 'BR', Color(0xFF1E4E9C), short: 'BRAC', logo: '${_logo}brac.png'),
  FrostInst('City Bank', 'CB', Color(0xFFC0392B), short: 'City', logo: '${_logo}city.png'),
  FrostInst('Dutch-Bangla Bank', 'DB', Color(0xFF1B7A3E), short: 'DBBL', logo: '${_logo}dbbl.png'),
  FrostInst('Eastern Bank', 'EB', Color(0xFF0E6E8C), short: 'EBL', logo: '${_logo}ebl.png'),
  FrostInst('Islami Bank', 'IB', Color(0xFF2E7D32), short: 'IBBL', logo: '${_logo}islami.png'),
  FrostInst('Mutual Trust Bank', 'MT', Color(0xFF8E2C48), short: 'MTB', logo: '${_logo}mtb.png'),
  FrostInst('HSBC', 'HS', Color(0xFFB71C1C), logo: '${_logo}hsbc.png'),
  FrostInst('Citibank', 'CI', Color(0xFF1565C0), short: 'Citi', logo: '${_logo}citi.png'),
];

const frostAllBanks = [
  FrostInst('AB Bank', 'AB', Color(0xFF6A4FC9), logo: '${_logo}ab.png'),
  FrostInst('Bank Asia', 'BA', Color(0xFF3A5BA0), logo: '${_logo}bankasia.png'),
  ...frostPopularBanks,
  FrostInst('Dhaka Bank', 'DH', Color(0xFF0D47A1), logo: '${_logo}dhaka.png'),
  FrostInst('Jamuna Bank', 'JB', Color(0xFF7B5E2A), logo: '${_logo}jamuna.png'),
  FrostInst('One Bank', 'OB', Color(0xFF00897B), logo: '${_logo}one.png'),
  FrostInst('Pubali Bank', 'PB', Color(0xFF4E342E), logo: '${_logo}pubali.png'),
  FrostInst('Sonali Bank', 'SB', Color(0xFFB8860B), logo: '${_logo}sonali.png'),
  FrostInst('Standard Chartered', 'SC', Color(0xFF00796B), logo: '${_logo}sc.png'),
  FrostInst('Trust Bank', 'TB', Color(0xFF283593), logo: '${_logo}trust.png'),
  FrostInst('United Commercial Bank', 'UC', Color(0xFFAD1457), logo: '${_logo}ucb.png'),
];


/// The MFS services (Figma "Select MFS Service"), with the wallet marks in assets/transfer.
const frostMfsServices = [
  FrostInst('bKash', 'bK', Color(0xFFE2136E), logo: 'assets/transfer/bkash.svg'),
  FrostInst('Nagad', 'Ng', Color(0xFFEC1C24), logo: 'assets/transfer/nagad.svg'),
  FrostInst('Rocket', 'Rk', Color(0xFF8C3494), logo: 'assets/transfer/rocket.svg'),
  FrostInst('U-Pay', 'UP', Color(0xFF3949AB), logo: 'assets/transfer/upay.svg'),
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


const frostBranches = [
  'Gulshan Avenue · Routing 060261726',
  'Motijheel · Routing 060272841',
  'Dhanmondi · Routing 060260437',
  'Uttara · Routing 060264359',
];


/// Own Accounts · "To which account?": the customer's own accounts and cards.
class FrostOwnAccountPickStep extends StatelessWidget {
  const FrostOwnAccountPickStep({super.key, required this.onPick, this.except});

  final ValueChanged<FrostAccount> onPick;

  /// The account the money leaves from, when already picked: left out.
  final String? except;

  @override
  Widget build(BuildContext context) {
    Widget option(FrostAccount a) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FrostOption(
        title: a.name,
        sub: '-${a.no} · ${a.type}',
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: const Color(0xFF1E2750), borderRadius: BorderRadius.circular(11)),
          child: Center(
            child: HugeIcon(icon: a.icon, size: 18, color: const Color(0xFFDCE4FF)),
          ),
        ),
        trailing: Text('৳${fmtTaka(a.balance)}', style: PNFrost.style(13.5, FontWeight.w600)),
        onTap: () => onPick(a),
      ),
    );
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
      children: [
        const FrostH1('To which account?', sub: 'Move money between your own accounts and cards.'),
        const SizedBox(height: 20),
        const FrostLabel('Accounts'),
        const SizedBox(height: 10),
        for (final a in frostAccounts)
          if (a.no != except) option(a),
        const SizedBox(height: 10),
        const FrostLabel('Cards'),
        const SizedBox(height: 10),
        for (final a in frostCards) option(a),
      ],
    );
  }
}

/// How an other-bank transfer goes (Figma "Transfer Method").
enum FrostMethod {
  npsb('NPSB', 'Instant', 'Up to ৳50,000 a day', '৳10', 'npsb.png', max: 50000),
  beftn('BEFTN', 'Next working day', 'Up to ৳5,00,000 a day', 'Free', 'beftn.svg', max: 500000),
  rtgs('RTGS', 'Same day', 'For large amounts · up to ৳5,00,000', '৳10', 'rtgs.svg', min: 100000, max: 500000);

  const FrostMethod(this.code, this.speed, this.limits, this.fee, this.icon, {this.min = 0, required this.max});

  final String code, speed, limits, fee;

  /// File in assets/transfer_frost/methods/ (from the MTB Neo Figma).
  final String icon;

  /// The amounts it can carry (demo limits until the limits API).
  final int min, max;

  /// "Instant · NPSB"
  String get label => '$speed · $code';

  /// Why it can't carry [amount], or null when it can.
  String? why(int amount) {
    if (amount > max) return 'Over the ৳${fmtTaka(max)} ${this == rtgs ? 'limit' : 'daily limit'}';
    if (amount > 0 && amount < min) return 'For ৳${fmtTaka(min)} or more';
    return null;
  }

  /// The method an amount goes by: [picked] if it can carry it, else the
  /// first that can (NPSB, then BEFTN, then RTGS).
  static FrostMethod pick(FrostMethod? picked, int amount) {
    if (picked != null && picked.why(amount) == null) return picked;
    return values.firstWhere((m) => m.why(amount) == null, orElse: () => picked ?? npsb);
  }
}

/// Other banks · How much?'s "Send by": the three methods with radios; one
/// that can't carry the amount is greyed out with the reason.
class FrostSendByList extends StatelessWidget {
  const FrostSendByList({super.key, required this.amount, required this.method, required this.onPick});

  final int amount;
  final FrostMethod method;
  final ValueChanged<FrostMethod> onPick;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final m in FrostMethod.values) ...[
        if (m != FrostMethod.npsb) const SizedBox(height: 8),
        _SendByRow(m, amount: amount, selected: m == method, onTap: () => onPick(m)),
      ],
    ],
  );
}

class _SendByRow extends StatelessWidget {
  const _SendByRow(this.m, {required this.amount, required this.selected, required this.onTap});

  final FrostMethod m;
  final int amount;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final why = m.why(amount);
    final on = why == null && selected;
    return PNPressable(
      onTap: why == null ? onTap : null,
      semanticLabel: why == null ? m.label : '${m.label}, $why',
      child: Opacity(
        opacity: why == null ? 1 : 0.55,
        child: FrostCard(
          tint: on ? const Color(0xFF9DB8FF) : null,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: on ? const Color(0xFF9DB8FF) : const Color(0x4DFFFFFF), width: 1.6),
                ),
                child: on
                    ? Center(
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF9DB8FF)),
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${m.code} · ${m.speed}', style: PNFrost.style(15, FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(
                      why ?? m.limits,
                      style: PNFrost.style(12, FontWeight.w400, color: why == null ? PNFrost.textMuted : const Color(0xFFF2C14E)),
                    ),
                  ],
                ),
              ),
              Text(m.fee, style: PNFrost.style(14, FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}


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
                  FrostBankMark(banks[i], size: 36),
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

/// New beneficiary, one step: scan to fill in, or type the details. Own bank:
/// the bank is fixed. Other banks: the bank comes from the full "Which bank?"
/// page, the branch is typed, and the account number opens once it is set.
class FrostNewPayeeDetailsStep extends StatefulWidget {
  const FrostNewPayeeDetailsStep({
    super.key,
    required this.bank,
    required this.account,
    required this.name,
    required this.branch,
    required this.onBranch,
    required this.otherBranch,
    required this.onOtherBranch,
    required this.onChanged,
    required this.onChangeBank,
    this.note = '',
    this.onNote,
    this.saveAs,
    this.onSaveAs,
  });

  /// Other banks: the OPTIONAL note (carried to How much?) and the nickname
  /// to save them under after the code.
  final String note;
  final ValueChanged<String>? onNote;
  final FrostSaveAs? saveAs;
  final ValueChanged<FrostSaveAs?>? onSaveAs;

  final FrostInst? bank;
  final TextEditingController account;
  final TextEditingController name;

  /// Own bank: the branch, from a short list.
  final String branch;
  final ValueChanged<String> onBranch;

  /// Other banks: the branch, typed.
  final FrostBranch? otherBranch;
  final ValueChanged<FrostBranch?> onOtherBranch;
  final VoidCallback onChanged;

  /// Null when the bank is fixed (our own bank's new beneficiary).
  final VoidCallback? onChangeBank;

  @override
  State<FrostNewPayeeDetailsStep> createState() => _FrostNewPayeeDetailsStepState();
}

class _FrostNewPayeeDetailsStepState extends State<FrostNewPayeeDetailsStep> {
  final _acctFocus = FocusNode();

  /// Carried over from To whom?: open to edit before the branch is set.
  late final bool _prefilled = widget.account.text.isNotEmpty;

  Future<void> _editNote() async {
    final n = await showFrostNoteSheet(context, initial: widget.note);
    if (n != null) widget.onNote?.call(n);
  }

  Future<void> _editSave() async {
    final s = await showFrostSaveBeneSheet(
      context,
      nickname: widget.saveAs?.nickname ?? '',
      fav: widget.saveAs?.fav ?? false,
    );
    if (s != null) widget.onSaveAs?.call(s.nickname.isEmpty ? null : s);
  }

  @override
  void dispose() {
    _acctFocus.dispose();
    super.dispose();
  }

  Future<void> _pickBranch(BuildContext context) async {
    final b = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF0E1533),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Branch', style: PNFrost.style(18, FontWeight.w700)),
              const SizedBox(height: 12),
              for (final x in frostBranches) ...[
                FrostOption(title: x, selected: x == widget.branch, onTap: () => Navigator.pop(c, x)),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
    if (b != null) widget.onBranch(b);
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bank;
    final other = widget.onChangeBank != null && b != null;
    final save = widget.saveAs;
    const expand = Icon(Icons.expand_more_rounded, size: 20, color: PNFrost.textMuted);
    final nameField = FrostField(
      label: 'Beneficiary name',
      controller: widget.name,
      hint: 'Full name',
      caps: TextCapitalization.words,
      onChanged: (_) => widget.onChanged(),
    );
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        const FrostH1('Their account details', sub: 'Check them with the person you’re paying.'),
        const SizedBox(height: 16),
        FrostOption(
          title: b?.name ?? 'Select bank',
          sub: other ? 'Tap to change bank' : 'Bank',
          leading: b == null
              ? const HugeIcon(icon: HugeIcons.strokeRoundedBank, size: 20, color: PNFrost.textSoft)
              : FrostBankMark(b, size: 36),
          trailing: widget.onChangeBank == null ? const SizedBox.shrink() : expand, // fixed: nothing to open
          onTap: widget.onChangeBank,
        ),
        const SizedBox(height: 10),
        if (other) ...[
          FrostBranchField(
            key: ValueKey(b.name),
            bank: b,
            value: widget.otherBranch,
            onChanged: (br) {
              widget.onOtherBranch(br);
              if (br != null && widget.account.text.isEmpty) frostFocusNext(_acctFocus);
            },
          ),
          const SizedBox(height: 10),
          FrostAccountField(
            controller: widget.account,
            focusNode: _acctFocus,
            enabled: _prefilled || widget.otherBranch != null,
            onChanged: widget.onChanged,
          ),
          const SizedBox(height: 10),
          nameField,
          const SizedBox(height: 12),
          const FrostWarn('Check the name with them. Other banks can\u2019t confirm it before you send.'),
          if (widget.onNote != null || widget.onSaveAs != null) ...[
            const SizedBox(height: 22),
            Text('OPTIONAL', style: PNFrost.style(11, FontWeight.w500, color: PNFrost.textMuted, tracking: 0.6)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FrostDashedChip(
                    icon: HugeIcons.strokeRoundedStickyNote01,
                    label: widget.note.isEmpty ? 'Add note' : widget.note,
                    filled: widget.note.isNotEmpty,
                    onTap: _editNote,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FrostDashedChip(
                    icon: HugeIcons.strokeRoundedUserAdd01,
                    label: save == null ? 'Save beneficiary' : '${save.nickname}${save.fav ? ' \u2605' : ''}',
                    filled: save != null,
                    onTap: _editSave,
                  ),
                ),
              ],
            ),
          ],
        ] else ...[
          FrostAccountField(controller: widget.account, enabled: true, onChanged: widget.onChanged),
          const SizedBox(height: 10),
          FrostOption(
            title: widget.branch,
            sub: 'Branch',
            leading: const Icon(Icons.place_outlined, size: 20, color: PNFrost.textSoft),
            trailing: expand,
            onTap: () => _pickBranch(context),
          ),
          const SizedBox(height: 10),
          nameField,
        ],
      ],
    );
  }
}


/// A round scan button with its label under it.
class _ScanOption extends StatelessWidget {
  const _ScanOption({required this.icon, required this.label, required this.onTap});

  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Column(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0x14FFFFFF),
            border: Border.all(color: const Color(0x26FFFFFF)),
          ),
          child: Center(child: HugeIcon(icon: icon, size: 22, color: PNFrost.text)),
        ),
        const SizedBox(height: 8),
        Text(label, style: PNFrost.style(13, FontWeight.w500)),
      ],
    ),
  );
}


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
        leading: FrostBankMark(widget.bank, size: 36),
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
                    FrostBankMark(w, size: 42),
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
        prefix: FrostBankMark(wallet, size: 32),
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


/// MFS · step 1 "Which service?": bKash, Nagad, Rocket or U-Pay.
class FrostMfsPickStep extends StatelessWidget {
  const FrostMfsPickStep({super.key, required this.wallet, required this.onPick});

  final FrostInst? wallet;
  final ValueChanged<FrostInst> onPick;

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
    children: [
      const FrostH1('Which MFS service?', sub: 'Money arrives instantly. No fee.'),
      const SizedBox(height: 18),
      for (final w in frostMfsServices) ...[
        FrostOption(
          title: w.name,
          leading: FrostBankMark(w, size: 36),
          trailing: const Icon(Icons.chevron_right_rounded, size: 20, color: PNFrost.textMuted),
          selected: w.name == wallet?.name,
          onTap: () => onPick(w),
        ),
        const SizedBox(height: 8),
      ],
    ],
  );
}

/// MFS · a new number: one step, the service fixed, Scan QR to fill it in.
class FrostWalletDetailsStep extends StatelessWidget {
  const FrostWalletDetailsStep({
    super.key,
    required this.wallet,
    required this.number,
    required this.name,
    required this.onChanged,
    required this.onScanQr,
  });

  final FrostInst wallet;
  final TextEditingController number, name;
  final VoidCallback onChanged, onScanQr;

  @override
  Widget build(BuildContext context) {
    final n = number.text.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        const FrostH1('Their wallet details', sub: 'Scan to fill them in, or type them.'),
        const SizedBox(height: 16),
        FrostCard(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Center(child: _ScanOption(icon: HugeIcons.strokeRoundedQrCode, label: 'Scan QR', onTap: onScanQr)),
        ),
        const SizedBox(height: 16),
        FrostOption(
          title: wallet.name,
          sub: 'MFS service',
          leading: FrostBankMark(wallet, size: 36),
          trailing: const SizedBox.shrink(), // chosen on step 1
        ),
        const SizedBox(height: 10),
        FrostField(
          label: '${wallet.name} number',
          controller: number,
          digits: true,
          maxLength: 11,
          hint: '01XXXXXXXXX',
          onChanged: (_) => onChanged(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
          child: Text(
            n > 0 && n < 11 ? '${11 - n} more digits' : '11 digits, starting 01',
            style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
          ),
        ),
        const SizedBox(height: 10),
        FrostField(label: 'Beneficiary name', controller: name, hint: 'Full name', onChanged: (_) => onChanged()),
        const SizedBox(height: 12),
        FrostWarn('Check the name with them. ${wallet.name} can’t confirm it before you send.'),
      ],
    );
  }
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
        FrostBankMark(inst, size: 52),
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
