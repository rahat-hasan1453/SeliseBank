import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';
import '../../beneficiary/frost_bene_page.dart';
import '../qr_scanner.dart';
import 'frost_transfer_data.dart';

/// Step 1 · "Who are you sending to?" (Figma 07 / 08).
///
/// A search field (name or account number) with a QR button, the "Account
/// found" card once a number resolves, Recent faces and Saved beneficiaries.
class FrostWhoStep extends StatefulWidget {
  const FrostWhoStep({super.key, required this.onPick});

  final ValueChanged<FrostPerson> onPick;

  @override
  State<FrostWhoStep> createState() => _FrostWhoStepState();
}

class _FrostWhoStepState extends State<FrostWhoStep> {
  final _field = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final q = await showQrScanner(context);
    if (q == null || !mounted) return;
    final p =
        lookupAccount(q.account) ??
        FrostPerson(name: q.name ?? q.account, short: q.name?.split(' ').first ?? '', account: q.account);
    widget.onPick(p);
  }

  @override
  Widget build(BuildContext context) {
    final found = lookupAccount(_q);
    final digits = _q.replaceAll(RegExp(r'\D'), '');
    // A full number is a lookup, not a filter: the list stays whole (Figma 08).
    final saved = digits.length >= 10 ? frostSaved : filterSaved(_q);
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
      children: [
        Text('Who are you sending to?', style: PNFrost.style(24, FontWeight.w700)),
        const SizedBox(height: 18),
        _SearchField(controller: _field, onChanged: (v) => setState(() => _q = v), onScan: _scan),
        if (found != null) ...[
          const SizedBox(height: 14),
          _FoundCard(person: found, onTap: () => widget.onPick(found)),
        ] else if (digits.length >= 10) ...[
          const SizedBox(height: 14),
          const _NotFound(),
        ],
        const SizedBox(height: 22),
        const _Label('Recent'),
        const SizedBox(height: 10),
        SizedBox(
          height: 82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: frostRecent.length,
            separatorBuilder: (_, _) => const SizedBox(width: 18),
            itemBuilder: (_, i) => _RecentFace(person: frostRecent[i], onTap: () => widget.onPick(frostRecent[i])),
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            const _Label('Saved beneficiaries'),
            const Spacer(),
            PNPressable(
              onTap: () async {
                await FrostBenePage.open(context);
                if (mounted) setState(() {});
              },
              semanticLabel: 'Manage beneficiaries',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text('Manage', style: PNFrost.style(12.5, FontWeight.w600, color: const Color(0xFF9DB8FF))),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (saved.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Text('No saved match', style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted)),
          )
        else
          _SavedList(people: saved, onPick: widget.onPick),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: PNFrost.style(11, FontWeight.w500, color: PNFrost.textMuted, tracking: 0.6));
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged, required this.onScan});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          height: 52,
          padding: const EdgeInsets.only(left: 16, right: 8),
          decoration: BoxDecoration(
            color: const Color(0x14FFFFFF),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: const Color(0x26FFFFFF)),
          ),
          child: Row(
            children: [
              const HugeIcon(icon: HugeIcons.strokeRoundedSearch01, size: 18, color: PNFrost.textMuted),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: controller,
                  onChanged: onChanged,
                  cursorColor: PNFrost.text,
                  keyboardType: TextInputType.text,
                  style: PNFrost.style(15, FontWeight.w500),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: 'Name or account number',
                    hintStyle: PNFrost.style(15, FontWeight.w400, color: const Color(0x66FFFFFF)),
                  ),
                ),
              ),
              PNPressable(
                onTap: onScan,
                semanticLabel: 'Scan a QR code',
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF9DB8FF)),
                  child: const Center(
                    child: HugeIcon(icon: HugeIcons.strokeRoundedQrCode, size: 20, color: Color(0xFF0B1A5C)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The face: a photo, or initials on a muted circle.
class FrostAvatar extends StatelessWidget {
  const FrostAvatar({super.key, required this.person, this.size = 52});

  final FrostPerson person;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF2B3563)),
      child: person.photo != null
          ? Image.asset(person.photo!, fit: BoxFit.cover, filterQuality: FilterQuality.high)
          : Center(
              child: Text(
                person.initials,
                style: PNFrost.style(size * 0.3, FontWeight.w600, color: const Color(0xFFDCE4FF)),
              ),
            ),
    );
  }
}

class _RecentFace extends StatelessWidget {
  const _RecentFace({required this.person, required this.onTap});

  final FrostPerson person;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PNPressable(
      onTap: onTap,
      semanticLabel: 'Send to ${person.name}',
      child: SizedBox(
        width: 58,
        child: Column(
          children: [
            FrostAvatar(person: person, size: 56),
            const SizedBox(height: 8),
            Text(person.short, maxLines: 1, style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textSoft)),
          ],
        ),
      ),
    );
  }
}

class _SavedList extends StatelessWidget {
  const _SavedList({required this.people, required this.onPick});

  final List<FrostPerson> people;
  final ValueChanged<FrostPerson> onPick;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PNFrost.cardBase,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < people.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: Color(0x14FFFFFF)),
            PNPressable(
              onTap: () => onPick(people[i]),
              semanticLabel: 'Send to ${people[i].name}',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    FrostAvatar(person: people[i], size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(people[i].name, style: PNFrost.style(15, FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(
                            'A/C ${people[i].accountLabel} · ${Brand.bank}',
                            style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted),
                          ),
                        ],
                      ),
                    ),
                    if (people[i].starred) const Icon(Icons.star_rounded, size: 20, color: Color(0xFFF2C14E)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Figma 08: the number resolved to someone; tap to carry on.
class _FoundCard extends StatelessWidget {
  const _FoundCard({required this.person, required this.onTap});

  final FrostPerson person;
  final VoidCallback onTap;

  static const _green = Color(0xFF4FD18B);

  @override
  Widget build(BuildContext context) {
    return PNPressable(
      onTap: onTap,
      semanticLabel: 'Account found: ${person.name}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
        decoration: BoxDecoration(
          color: const Color(0x1A4FD18B),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0x664FD18B)),
        ),
        child: Row(
          children: [
            FrostAvatar(person: person, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(person.name, style: PNFrost.style(15, FontWeight.w700)),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 13, color: _green),
                      const SizedBox(width: 5),
                      Text('Account found · ${Brand.bank}', style: PNFrost.style(12, FontWeight.w500, color: _green)),
                    ],
                  ),
                ],
              ),
            ),
            const HugeIcon(icon: HugeIcons.strokeRoundedArrowRight02, size: 20, color: Color(0xFFBFD0FF)),
          ],
        ),
      ),
    );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x26FFFFFF)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, size: 18, color: PNFrost.textMuted),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'No ${Brand.bank} account with that number',
              style: PNFrost.style(13, FontWeight.w500, color: PNFrost.textSoft),
            ),
          ),
        ],
      ),
    );
  }
}
