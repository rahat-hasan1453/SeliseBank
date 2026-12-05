import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:lottie/lottie.dart';

import '../../../design_system/design_system.dart';
import '../../beneficiary/frost_bene_data.dart';
import 'frost_other_steps.dart';
import 'frost_transfer_data.dart';
import 'frost_transfer_money.dart';
import 'frost_verify_sheet.dart';
import 'frost_who_step.dart';

/// Step 5 · Done (Figma 17): the money has gone. A full screen of its own,
/// with a green glow, the receipt, Share / Download / Repeat and "Save to
/// favourites".
class FrostDoneStep extends StatefulWidget {
  const FrostDoneStep({
    super.key,
    required this.to,
    required this.from,
    required this.amount,
    required this.reference,
    required this.when,
    required this.onDone,
    required this.onRepeat,
    this.fee,
    this.savedAs,
    this.savedFav = false,
  });

  /// Overrides [FrostPerson.fee] (BEFTN is free).
  final int? fee;

  /// Saved as a beneficiary with this transfer (NCC Bank accounts' Save
  /// beneficiary): "Saved as …" replaces the save offer. [savedFav]: starred.
  final String? savedAs;
  final bool savedFav;

  final FrostPerson to;
  final FrostAccount from;
  final int amount;
  final String reference;
  final DateTime when;
  final VoidCallback onDone;
  final VoidCallback onRepeat;

  @override
  State<FrostDoneStep> createState() => _FrostDoneStepState();
}

class _FrostDoneStepState extends State<FrostDoneStep> {
  /// Saved already? Then the box stars them; if not, it saves them as a
  /// beneficiary (after a code, like any new beneficiary).
  late FrostBene? _bene = frostBenes.forPerson(widget.to);
  late final bool _wasSaved = _bene != null;

  bool get _fav => _wasSaved ? _bene?.fav ?? false : _bene != null;

  Future<void> _toggle() async {
    final b = _bene;
    if (_wasSaved) {
      if (b == null) return;
      final n = b.copyWith(fav: !b.fav);
      frostBenes.update(n);
      setState(() => _bene = n);
      return;
    }
    if (b != null) {
      frostBenes.remove(b);
      setState(() => _bene = null);
      return;
    }
    final ok = await showFrostVerifySheet(context, verb: 'save');
    if (ok != true || !mounted) return;
    final p = widget.to;
    final kind = p.card
        ? BeneKind.card
        : p.wallet
        ? BeneKind.wallet
        : p.bank != null
        ? BeneKind.otherBank
        : BeneKind.own;
    final inst = p.bank == null ? null : [...frostAllBanks, ...frostWallets].where((x) => x.name == p.bank).firstOrNull;
    setState(
      () => _bene = frostBenes.add(
        FrostBene(
          id: 'new',
          kind: kind,
          name: p.name,
          number: p.account,
          photo: p.photo,
          inst: inst,
          branch: kind == BeneKind.otherBank ? p.branch : null,
          cardType: kind == BeneKind.card ? 'Debit' : null,
        ),
      ),
    );
    showPNToast(context, '${p.short} saved to beneficiaries');
  }

  String get _stamp {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final w = widget.when;
    final h = w.hour % 12 == 0 ? 12 : w.hour % 12;
    final mm = w.minute.toString().padLeft(2, '0');
    return '$h:$mm ${w.hour < 12 ? 'AM' : 'PM'} · ${w.day.toString().padLeft(2, '0')} ${m[w.month - 1]} ${w.year}';
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final fee = widget.fee ?? widget.to.fee(widget.amount);
    return Scaffold(
      backgroundColor: PNFrost.canvas,
      body: Stack(
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 380,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.6),
                  radius: 1.0,
                  colors: [Color(0x663CC765), Color(0x00040716)],
                ),
              ),
            ),
          ),
          Column(
            children: [
              Expanded(
                child: ListView(
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(16, mq.padding.top + 56, 16, 12),
                  children: [
                    Center(
                      // The animation has a lot of empty canvas around the circle, so it is drawn
                      // larger than its box and clipped to it.
                      child: SizedBox(
                        height: 104,
                        width: 104,
                        child: OverflowBox(
                          maxHeight: 320,
                          maxWidth: 320,
                          child: Lottie.asset(
                            'assets/transfer_frost/success.json',
                            repeat: false,
                            height: 320,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Center(
                      child: Text(
                        '৳${fmtTaka(widget.amount + fee)}',
                        style: PNFrost.style(44, FontWeight.w700, height: 1.1),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Center(
                      child: Text(
                        'sent to ${widget.to.name}',
                        style: PNFrost.style(15, FontWeight.w400, color: PNFrost.textSoft),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: Text(
                        '$_stamp · Ref ${widget.reference}',
                        style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: PNFrost.cardBase,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0x1FFFFFFF)),
                      ),
                      child: Column(
                        children: [
                          _Row('From', widget.from.label),
                          _Row('To', '${widget.to.accountLabel} · ${widget.to.bankName}', top: true),
                          _Row('Amount + fee', '৳${fmtTaka(widget.amount)} + ৳${fmtTaka(fee)}', top: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _Action(
                          icon: HugeIcons.strokeRoundedShare08,
                          label: 'Share',
                          onTap: () => showPNToast(context, 'Receipt shared'),
                        ),
                        const SizedBox(width: 26),
                        _Action(
                          icon: HugeIcons.strokeRoundedDownload04,
                          label: 'Download',
                          onTap: () => showPNToast(context, 'Receipt saved'),
                        ),
                        const SizedBox(width: 26),
                        _Action(icon: HugeIcons.strokeRoundedRepeat, label: 'Repeat', onTap: widget.onRepeat),
                      ],
                    ),
                    if (widget.savedAs != null) ...[
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        decoration: BoxDecoration(
                          color: PNFrost.cardBase,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0x1FFFFFFF)),
                        ),
                        child: Row(
                          children: [
                            FrostAvatar(person: widget.to, size: 40),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Saved as ${widget.savedAs}', style: PNFrost.style(13.5, FontWeight.w600)),
                                  const SizedBox(height: 1),
                                  Text(
                                    widget.savedFav ? 'In your favourites' : 'In your beneficiaries',
                                    style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.check_circle_rounded, size: 22, color: Color(0xFF4FD18B)),
                          ],
                        ),
                      ),
                    ]
                    // Only someone not saved yet (a typed account number) is offered to save.
                    else if (!frostSaved.any((p) => p.account == widget.to.account)) ...[
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: BoxDecoration(
                        color: PNFrost.cardBase,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0x1FFFFFFF)),
                      ),
                      child: Row(
                        children: [
                          FrostAvatar(person: widget.to, size: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _wasSaved
                                      ? 'Add ${widget.to.short} to favourites'
                                      : 'Save ${widget.to.short} as a beneficiary',
                                  style: PNFrost.style(13.5, FontWeight.w600),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  _wasSaved ? 'Show them first next time' : 'Send again in one tap next time',
                                  style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted),
                                ),
                              ],
                            ),
                          ),
                          PNPressable(
                            onTap: _toggle,
                            semanticLabel: _wasSaved ? 'Add to favourites' : 'Save as a beneficiary',
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: _fav ? const Color(0xFF9DB8FF) : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: _fav ? const Color(0xFF9DB8FF) : const Color(0x66FFFFFF),
                                  width: 1.5,
                                ),
                              ),
                              child: _fav ? const Icon(Icons.check_rounded, size: 18, color: Color(0xFF0A1440)) : null,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + mq.padding.bottom),
                child: PNPressable(
                  onTap: widget.onDone,
                  semanticLabel: 'Done',
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: PNFrost.text, borderRadius: BorderRadius.circular(26)),
                    child: Text('Done', style: PNFrost.style(15, FontWeight.w700, color: const Color(0xFF0B1230))),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.top = false});

  final String label;
  final String value;
  final bool top;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: top ? const Border(top: BorderSide(color: Color(0x14FFFFFF))) : null,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted)),
          Flexible(
            child: Text(value, style: PNFrost.style(12.5, FontWeight.w600), textAlign: TextAlign.right),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});

  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PNPressable(
      onTap: onTap,
      semanticLabel: label,
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0x14FFFFFF),
              border: Border.all(color: const Color(0x26FFFFFF)),
            ),
            child: Center(
              child: HugeIcon(icon: icon, size: 19, color: PNFrost.text),
            ),
          ),
          const SizedBox(height: 6),
          Text(label, style: PNFrost.style(11.5, FontWeight.w500, color: PNFrost.textSoft)),
        ],
      ),
    );
  }
}
