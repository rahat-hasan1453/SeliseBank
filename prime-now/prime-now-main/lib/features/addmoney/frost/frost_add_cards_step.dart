import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import 'frost_add_data.dart';
import 'frost_add_widgets.dart';

/// Step 1 · Saved cards: pick the card the money comes from. ⋯ on a card
/// opens Edit / Delete.
class FrostAddCardsStep extends StatefulWidget {
  const FrostAddCardsStep({super.key, required this.cards, required this.onPick, required this.onDelete});

  final List<FrostSavedCard> cards;
  final ValueChanged<FrostSavedCard> onPick;
  final ValueChanged<FrostSavedCard> onDelete;

  @override
  State<FrostAddCardsStep> createState() => _FrostAddCardsStepState();
}

class _FrostAddCardsStepState extends State<FrostAddCardsStep> {
  int? _menu;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _menu = null),
      child: ListView(
        physics: const ClampingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
        children: [
          const _Hero(),
          const SizedBox(height: 24),
          const Padding(padding: EdgeInsets.only(left: 4), child: FrostAddLabel('Saved cards')),
          const SizedBox(height: 10),
          if (widget.cards.isEmpty)
            FrostGlass(
              padding: const EdgeInsets.all(18),
              child: Text(
                'No saved cards yet. Add a VISA or Mastercard to get started.',
                textAlign: TextAlign.center,
                style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted),
              ),
            ),
          for (var i = 0; i < widget.cards.length; i++) ...[
            _CardTile(
              card: widget.cards[i],
              menu: _menu == i,
              onTap: () => widget.onPick(widget.cards[i]),
              onMenu: () => setState(() => _menu = _menu == i ? null : i),
              onEdit: () {
                setState(() => _menu = null);
                showPNToast(context, 'Card nickname and expiry can be edited');
              },
              onDelete: () {
                setState(() => _menu = null);
                widget.onDelete(widget.cards[i]);
              },
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: 82,
          height: 78,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: 72,
                height: 72,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0x479DB8FF), Color(0x0F9DB8FF)],
                  ),
                  border: Border.all(color: const Color(0x599DB8FF)),
                  boxShadow: const [
                    BoxShadow(color: Color(0x669DB8FF), blurRadius: 30, offset: Offset(0, 10), spreadRadius: -10),
                  ],
                ),
                child: const HugeIcon(icon: HugeIcons.strokeRoundedWallet02, size: 34, color: Color(0xFFCFE0FF)),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF9DB8FF),
                    border: Border.all(color: PNFrost.canvas, width: 3),
                  ),
                  child: const Icon(Icons.add_rounded, size: 15, color: Color(0xFF0A1440)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text('Add money', style: PNFrost.style(22, FontWeight.w700)),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'Top up your account from your VISA or Mastercard in seconds.',
            textAlign: TextAlign.center,
            style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted, height: 1.45),
          ),
        ),
      ],
    );
  }
}

class _CardTile extends StatelessWidget {
  const _CardTile({
    required this.card,
    required this.menu,
    required this.onTap,
    required this.onMenu,
    required this.onEdit,
    required this.onDelete,
  });

  final FrostSavedCard card;
  final bool menu;
  final VoidCallback onTap, onMenu, onEdit, onDelete;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        PNPressable(
          onTap: onTap,
          semanticLabel: 'Add money from ${card.label}',
          child: FrostGlass(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    Text('•••• ${card.no}', style: PNFrost.style(14, FontWeight.w600)),
                    Container(
                      width: 1,
                      height: 12,
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      color: const Color(0x40FFFFFF),
                    ),
                    Text(frostCardHolder, style: PNFrost.style(14, FontWeight.w500, color: PNFrost.textSoft)),
                    const Spacer(),
                    PNPressable(
                      onTap: onMenu,
                      semanticLabel: 'Card options',
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x12FFFFFF)),
                        child: const HugeIcon(
                          icon: HugeIcons.strokeRoundedMoreHorizontal,
                          size: 17,
                          color: PNFrost.textSoft,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    FrostCardBadge(card),
                    const SizedBox(width: 10),
                    Text(card.type, style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (menu)
          Positioned(
            right: 14,
            top: 50,
            child: Container(
              width: 130,
              decoration: BoxDecoration(
                color: const Color(0xFF1A1B20),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0x1AFFFFFF)),
                boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 30, offset: Offset(0, 12))],
              ),
              child: Column(
                children: [
                  _MenuRow(HugeIcons.strokeRoundedEdit02, 'Edit', PNFrost.text, onEdit),
                  const Divider(height: 1, color: Color(0x0FFFFFFF)),
                  _MenuRow(HugeIcons.strokeRoundedDelete02, 'Delete', const Color(0xFFFF8A8A), onDelete),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow(this.icon, this.label, this.color, this.onTap);

  final List<List<dynamic>> icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          HugeIcon(icon: icon, size: 16, color: color),
          const SizedBox(width: 8),
          Text(label, style: PNFrost.style(13, FontWeight.w600, color: color)),
        ],
      ),
    ),
  );
}
