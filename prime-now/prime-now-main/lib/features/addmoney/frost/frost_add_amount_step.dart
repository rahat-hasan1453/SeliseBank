import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import 'frost_add_data.dart';
import 'frost_add_widgets.dart';

/// Step 2 · Amount: the card it comes from, the account it goes to, the
/// amount (with words), quick amounts and a keypad that slides up on tap.
class FrostAddAmountStep extends StatefulWidget {
  const FrostAddAmountStep({
    super.key,
    required this.card,
    required this.to,
    required this.amount,
    required this.onAmount,
    required this.onTo,
  });

  final FrostSavedCard card;
  final FrostAccount? to;
  final int amount;
  final ValueChanged<int> onAmount;
  final ValueChanged<FrostAccount> onTo;

  @override
  State<FrostAddAmountStep> createState() => _FrostAddAmountStepState();
}

class _FrostAddAmountStepState extends State<FrostAddAmountStep> {
  bool _pad = false;

  bool get _over => widget.amount > frostTopUpMax;

  void _key(String k) {
    final s = widget.amount == 0 ? '' : widget.amount.toString();
    if (k == 'del') {
      widget.onAmount(int.tryParse(s.isEmpty ? '0' : s.substring(0, s.length - 1)) ?? 0);
    } else if ((s + k).length <= 7) {
      widget.onAmount(int.parse(s + k));
    }
  }

  Future<void> _pickTo() async {
    setState(() => _pad = false);
    final a = await showModalBottomSheet<FrostAccount>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _ToSheet(current: widget.to),
    );
    if (a != null) widget.onTo(a);
  }

  @override
  Widget build(BuildContext context) {
    final words = takaInWords(widget.amount);
    final c = widget.card;
    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _pad = false),
            child: ListView(
              physics: const ClampingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              children: [
                const Padding(padding: EdgeInsets.only(left: 4), child: FrostAddLabel('Adding money from')),
                const SizedBox(height: 8),
                FrostGlass(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      FrostCardBadge(c, large: true),
                      const SizedBox(width: 14),
                      Expanded(child: _Kv('Card number', '•••• ${c.no}')),
                      Expanded(child: _Kv('Card holder', frostCardHolder)),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const Padding(padding: EdgeInsets.only(left: 4), child: FrostAddLabel('Add money to')),
                const SizedBox(height: 8),
                _ToField(account: widget.to, onTap: _pickTo),
                const SizedBox(height: 26),
                PNPressable(
                  onTap: () => setState(() => _pad = true),
                  semanticLabel: 'Enter amount',
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 12, right: 4),
                            child: Text('৳', style: PNFrost.style(24, FontWeight.w600)),
                          ),
                          Text(fmtTaka(widget.amount), style: PNFrost.style(52, FontWeight.w700, height: 1.1)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      if (_over)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.error_outline_rounded, size: 14, color: Color(0xFFFF8A8A)),
                            const SizedBox(width: 4),
                            Text(
                              'Card limit is ৳${fmtTaka(frostTopUpMax)} per top-up',
                              style: PNFrost.style(12.5, FontWeight.w500, color: const Color(0xFFFF8A8A)),
                            ),
                          ],
                        )
                      else
                        Text(
                          words.isNotEmpty
                              ? words
                              : _pad
                              ? 'Enter an amount'
                              : 'Tap to enter an amount',
                          textAlign: TextAlign.center,
                          style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    for (final v in frostTopUpQuick) ...[
                      if (v != frostTopUpQuick.first) const SizedBox(width: 6),
                      Expanded(
                        child: PNPressable(
                          onTap: () => widget.onAmount(v),
                          semanticLabel: '৳${fmtTaka(v)}',
                          child: Container(
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0x0FFFFFFF),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: const Color(0x1AFFFFFF)),
                            ),
                            child: Text(fmtTaka(v), style: PNFrost.style(12, FontWeight.w600)),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _pad ? _Keypad(onKey: _key) : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _Kv extends StatelessWidget {
  const _Kv(this.k, this.v);

  final String k, v;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(k, style: PNFrost.style(10.5, FontWeight.w400, color: PNFrost.textMuted)),
      const SizedBox(height: 2),
      Text(v, maxLines: 1, overflow: TextOverflow.ellipsis, style: PNFrost.style(13.5, FontWeight.w600)),
    ],
  );
}

class _ToField extends StatelessWidget {
  const _ToField({required this.account, required this.onTap});

  final FrostAccount? account;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final a = account;
    return PNPressable(
      onTap: onTap,
      semanticLabel: 'Choose the account to add money to',
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0x26FFFFFF)),
        ),
        child: Row(
          children: [
            HugeIcon(icon: HugeIcons.strokeRoundedBank, size: 16, color: a == null ? PNFrost.textMuted : PNFrost.text),
            const SizedBox(width: 10),
            Text(
              a?.label ?? 'Select account',
              style: PNFrost.style(13.5, FontWeight.w500, color: a == null ? PNFrost.textSoft : PNFrost.text),
            ),
            const Spacer(),
            if (a != null) ...[
              Text('৳${fmtTaka(a.balance)}', style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
              const SizedBox(width: 8),
            ],
            const HugeIcon(icon: HugeIcons.strokeRoundedArrowDown01, size: 16, color: PNFrost.textMuted),
          ],
        ),
      ),
    );
  }
}

class _ToSheet extends StatelessWidget {
  const _ToSheet({required this.current});

  final FrostAccount? current;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Container(
      padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + mq.padding.bottom),
      decoration: const BoxDecoration(
        color: Color(0xFF0B1230),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: Color(0x26FFFFFF))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: const Color(0x40FFFFFF), borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Text('Add money to', style: PNFrost.style(18, FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            'Select the account to receive the money.',
            style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted),
          ),
          const SizedBox(height: 14),
          FrostGlass(
            child: Column(
              children: [
                for (final a in frostAccounts)
                  PNPressable(
                    onTap: () => Navigator.of(context).pop(a),
                    semanticLabel: a.label,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      color: a.label == current?.label ? const Color(0x1F9DB8FF) : Colors.transparent,
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: a.label == current?.label ? const Color(0xFF9DB8FF) : const Color(0x249DB8FF),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: HugeIcon(
                                icon: a.icon,
                                size: 19,
                                color: a.label == current?.label ? const Color(0xFF0A1440) : const Color(0xFFCFE0FF),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(a.name, style: PNFrost.style(13.5, FontWeight.w600)),
                                Text(
                                  '••${a.no} · ${a.type}',
                                  style: PNFrost.style(11, FontWeight.w400, color: PNFrost.textMuted),
                                ),
                              ],
                            ),
                          ),
                          Text('৳${fmtTaka(a.balance)}', style: PNFrost.style(13, FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onKey});

  final ValueChanged<String> onKey;

  @override
  Widget build(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '00', '0', 'del'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 3,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: 2.35,
        padding: EdgeInsets.zero,
        children: [
          for (final k in keys)
            PNPressable(
              onTap: () => onKey(k),
              semanticLabel: k == 'del' ? 'Delete' : k,
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF1D2547),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x1AFFFFFF)),
                ),
                child: k == 'del'
                    ? const Icon(Icons.backspace_outlined, size: 20, color: PNFrost.text)
                    : Text(k, style: PNFrost.style(21, FontWeight.w500)),
              ),
            ),
        ],
      ),
    );
  }
}
