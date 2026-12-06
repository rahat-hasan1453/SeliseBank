import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../design_system/design_system.dart';
import '../topup/frost/frost_recharge_page.dart' show FrostRechargePage, FrostMobile;
import '../transfer/frost/frost_flow_shell.dart';
import '../transfer/frost/frost_form.dart';
import '../transfer/frost/frost_transfer_page.dart';
import 'frost_bene_data.dart';
import 'frost_bene_page.dart';
import 'frost_bene_widgets.dart';

const _sheetFill = Color(0xFF0E1533);
const _red = Color(0xFFFF6B6B);

/// One beneficiary's sheet: who they are, Favourite / Edit / Remove, and
/// Send money.
Future<void> showBeneDetail(BuildContext context, FrostBene bene) async {
  final go = await showModalBottomSheet<_Go>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: _sheetFill,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => _DetailSheet(id: bene.id),
  );
  if (go == null || !context.mounted) return;
  final now = frostBenes.all.where((b) => b.id == bene.id).firstOrNull;
  if (now == null) return;
  switch (go) {
    case _Go.send:
      await openBeneTransfer(context, now);
    case _Go.edit:
      await Navigator.of(context, rootNavigator: true).push(beneRoute(_EditPage(bene: now)));
    case _Go.remove:
      final sure = await _confirmRemove(context, now);
      if (sure == true) {
        frostBenes.remove(now);
        if (context.mounted) showPNToast(context, '${now.title} removed');
      }
  }
}

enum _Go { send, edit, remove }

/// Fund Transfer with [bene] already chosen: it opens on How much?.
/// [replace] swaps the current page for it (Add's done screen).
/// A saved mobile number opens Mobile recharge on the amount instead.
Future<void> openBeneTransfer(BuildContext context, FrostBene bene, {bool replace = false}) {
  final page = bene.kind == BeneKind.mobile
      ? FrostRechargePage(to: FrostMobile(bene.title, bene.number, postpaid: bene.postpaid))
      : FrostTransferPage(
    title: 'Fund transfer',
    mode: switch (bene.kind) {
      BeneKind.wallet => FrostTransferMode.wallet,
      BeneKind.own => FrostTransferMode.own,
      BeneKind.card when bene.inst == null => FrostTransferMode.own,
      _ => FrostTransferMode.otherBank,
    },
    to: bene.person,
  );
  final nav = Navigator.of(context, rootNavigator: true);
  return replace ? nav.pushReplacement(beneRoute(page)) : nav.push(beneRoute(page));
}

class _DetailSheet extends StatelessWidget {
  const _DetailSheet({required this.id});

  final String id;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: frostBenes,
    builder: (context, _) {
      final b = frostBenes.all.where((x) => x.id == id).firstOrNull;
      if (b == null) return const SizedBox(height: 120);
      return Padding(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 12 + MediaQuery.of(context).padding.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: const Color(0x40FFFFFF), borderRadius: BorderRadius.circular(2)),
            ),
            const SizedBox(height: 20),
            BeneAvatar(bene: b, size: 64),
            const SizedBox(height: 12),
            Text(b.title, textAlign: TextAlign.center, style: PNFrost.style(20, FontWeight.w700)),
            const SizedBox(height: 3),
            Text(
              b.line,
              textAlign: TextAlign.center,
              style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Round(
                  icon: HugeIcons.strokeRoundedStar,
                  label: 'Favourite',
                  on: b.fav,
                  onTap: () => frostBenes.update(b.copyWith(fav: !b.fav)),
                ),
                const SizedBox(width: 30),
                _Round(
                  icon: HugeIcons.strokeRoundedPencilEdit02,
                  label: 'Edit',
                  onTap: () => Navigator.pop(context, _Go.edit),
                ),
                const SizedBox(width: 30),
                _Round(
                  icon: HugeIcons.strokeRoundedDelete02,
                  label: 'Remove',
                  color: _red,
                  onTap: () => Navigator.pop(context, _Go.remove),
                ),
              ],
            ),
            const SizedBox(height: 20),
            BeneRows(beneRows(b)),
            const SizedBox(height: 16),
            FrostCta(
              label: beneSendLabel(b),
              onTap: () => Navigator.pop(context, _Go.send),
            ),
          ],
        ),
      );
    },
  );
}

/// A round glass action with its label under it (as on the transfer receipt).
class _Round extends StatelessWidget {
  const _Round({required this.icon, required this.label, required this.onTap, this.on = false, this.color});

  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;
  final bool on;
  final Color? color;

  static const _gold = Color(0xFFF2C14E);

  @override
  Widget build(BuildContext context) {
    final ink = on ? _gold : color ?? PNFrost.text;
    return PNPressable(
      onTap: onTap,
      semanticLabel: on ? 'Remove from favourites' : label,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: on ? const Color(0x26F2C14E) : const Color(0x14FFFFFF),
              border: Border.all(color: on ? const Color(0x80F2C14E) : const Color(0x1FFFFFFF)),
            ),
            child: Center(
              child: on
                  ? const Icon(Icons.star_rounded, size: 22, color: _gold)
                  : HugeIcon(icon: icon, size: 20, color: ink),
            ),
          ),
          const SizedBox(height: 6),
          Text(label, style: PNFrost.style(12, FontWeight.w500, color: color ?? PNFrost.textSoft)),
        ],
      ),
    );
  }
}

Future<bool?> _confirmRemove(BuildContext context, FrostBene b) => showModalBottomSheet<bool>(
  context: context,
  backgroundColor: _sheetFill,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
  builder: (c) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          BeneAvatar(bene: b, size: 52),
          const SizedBox(height: 12),
          Text('Remove ${b.title}?', textAlign: TextAlign.center, style: PNFrost.style(20, FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            'They won’t show up in your saved list. You can add them again any time.',
            textAlign: TextAlign.center,
            style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: PNPressable(
                  onTap: () => Navigator.pop(c, true),
                  semanticLabel: 'Remove',
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0x1FFF6B6B),
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: const Color(0x66FF6B6B)),
                    ),
                    child: Text('Remove', style: PNFrost.style(15, FontWeight.w700, color: _red)),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FrostCta(label: 'Keep', onTap: () => Navigator.pop(c, false)),
              ),
            ],
          ),
        ],
      ),
    ),
  ),
);

/// Nickname and favourite only. The account itself is locked: a different
/// account is a different person, so it goes through Add (and its OTP).
class _EditPage extends StatefulWidget {
  const _EditPage({required this.bene});

  final FrostBene bene;

  @override
  State<_EditPage> createState() => _EditPageState();
}

class _EditPageState extends State<_EditPage> {
  late final _nick = TextEditingController(text: widget.bene.nickname ?? '');
  late bool _fav = widget.bene.fav;

  bool get _changed => _nick.text.trim() != (widget.bene.nickname ?? '') || _fav != widget.bene.fav;

  @override
  void dispose() {
    _nick.dispose();
    super.dispose();
  }

  void _save() {
    frostBenes.update(widget.bene.copyWith(nickname: _nick.text.trim(), fav: _fav));
    Navigator.of(context).pop();
    showPNToast(context, 'Changes saved');
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bene;
    return FrostFlowShell(
      title: 'Edit beneficiary',
      onLeading: () => Navigator.of(context).pop(),
      cta: FrostCta(label: 'Save changes', enabled: _changed, onTap: _save),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        children: [
          Center(child: BeneAvatar(bene: b, size: 72)),
          const SizedBox(height: 12),
          Text(b.name, textAlign: TextAlign.center, style: PNFrost.style(20, FontWeight.w700)),
          const SizedBox(height: 22),
          FrostField(
            label: 'Nickname (optional)',
            controller: _nick,
            hint: 'e.g. Ammu, Landlord',
            maxLength: 24,
            caps: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          FrostToggleRow(
            title: 'Favourite',
            sub: 'Show at the top and in Fund Transfer',
            value: _fav,
            onChanged: (v) => setState(() => _fav = v),
          ),
          const SizedBox(height: 22),
          const FrostLabel('Details'),
          const SizedBox(height: 10),
          BeneRows([
            for (final r in beneRows(b))
              if (r.$1 != 'Nickname') r,
          ]),
          const BeneLockNote('These can’t be changed. To send to a different account, add it as a new beneficiary.'),
        ],
      ),
    );
  }
}
