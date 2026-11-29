import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import 'frost_transfer_money.dart';

/// "Send from": the sheet that picks the account or card (Figma 11 / 12).
/// The page behind blurs and dims. Returns the choice, or null if dismissed.
Future<FrostAccount?> showSendFromSheet(
  BuildContext context, {
  required int need,
  required FrostAccount? current,
  String title = 'Send from',
  String? hint,
  String cardsNote = '*Card transfers may have additional fees.',
}) {
  return showGeneralDialog<FrostAccount>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (_, _, _) =>
        _SendFromSheet(need: need, current: current, title: title, hint: hint, cardsNote: cardsNote),
    transitionBuilder: (_, a, _, child) {
      final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return Stack(
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: c,
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: const IgnorePointer(child: ColoredBox(color: Color(0x73000000))), // taps reach the barrier
              ),
            ),
          ),
          SlideTransition(
            position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(c),
            child: child,
          ),
        ],
      );
    },
  );
}

class _SendFromSheet extends StatefulWidget {
  const _SendFromSheet({
    required this.need,
    required this.current,
    required this.title,
    required this.hint,
    required this.cardsNote,
  });

  final int need;
  final FrostAccount? current;

  /// Other flows (Scan & Pay) word the sheet their own way; the defaults are
  /// Fund Transfer's.
  final String title;
  final String? hint;
  final String cardsNote;

  @override
  State<_SendFromSheet> createState() => _SendFromSheetState();
}

class _SendFromSheetState extends State<_SendFromSheet> {
  late bool _cards = widget.current?.isCard ?? false;

  @override
  Widget build(BuildContext context) {
    final list = _cards ? frostCards : frostAccounts;
    final bottom = MediaQuery.of(context).padding.bottom;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(18, 10, 18, 16 + bottom),
          decoration: const BoxDecoration(
            color: Color(0xFF0F1530),
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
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
              const SizedBox(height: 18),
              Text(widget.title, style: PNFrost.style(22, FontWeight.w700)),
              const SizedBox(height: 4),
              Text(
                widget.hint ??
                    (widget.need > 0
                        ? 'Sending ৳${fmtTaka(widget.need)} including fee.'
                        : 'Choose which account the money leaves.'),
                style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted),
              ),
              const SizedBox(height: 16),
              _Tabs(cards: _cards, onChanged: (v) => setState(() => _cards = v)),
              const SizedBox(height: 14),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0x14FFFFFF),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0x1FFFFFFF)),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < list.length; i++) ...[
                      if (i > 0) const Divider(height: 1, thickness: 1, color: Color(0x14FFFFFF)),
                      _Row(
                        account: list[i],
                        selected: widget.current?.no == list[i].no,
                        short: widget.need > list[i].balance,
                        onTap: () => Navigator.of(context).pop(list[i]),
                      ),
                    ],
                  ],
                ),
              ),
              if (_cards) ...[
                const SizedBox(height: 12),
                Text(widget.cardsNote, style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.cards, required this.onChanged});

  final bool cards;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, bool value) {
      final on = cards == value;
      return Expanded(
        child: PNPressable(
          onTap: () => onChanged(value),
          semanticLabel: label,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? const Color(0xFF9DB8FF) : Colors.transparent,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              label,
              style: PNFrost.style(14, FontWeight.w600, color: on ? const Color(0xFF0B1A5C) : PNFrost.textSoft),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: const Color(0x66000000), borderRadius: BorderRadius.circular(24)),
      child: Row(children: [tab('Accounts', false), tab('Cards', true)]),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.account, required this.selected, required this.short, required this.onTap});

  final FrostAccount account;
  final bool selected;

  /// Not enough in it for this transfer.
  final bool short;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PNPressable(
      onTap: onTap,
      semanticLabel: account.label,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: const Color(0xFF1E2750), borderRadius: BorderRadius.circular(12)),
              child: Center(
                child: HugeIcon(icon: account.icon, size: 20, color: const Color(0xFFDCE4FF)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(account.name, style: PNFrost.style(14.5, FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    '-${account.no} · ${account.type}',
                    style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted),
                  ),
                ],
              ),
            ),
            Text(
              '৳${fmtTaka(account.balance)}',
              style: PNFrost.style(14, FontWeight.w600, color: short ? const Color(0xFFFF8A8A) : PNFrost.text),
            ),
            if (selected) ...[
              const SizedBox(width: 8),
              const Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF9DB8FF)),
            ],
          ],
        ),
      ),
    );
  }
}
