import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import 'frost_form.dart';

/// What the Save beneficiary sheet hands back: a nickname ('' removes the
/// save) and whether they go in favourites.
typedef FrostSaveAs = ({String nickname, bool fav});

/// "Save as beneficiary" from To whom? (a new NCC account): the same sheet as
/// "Add a note", asking for a nickname (required) and offering favourites.
/// Pops the answer, or null when dismissed.
Future<FrostSaveAs?> showFrostSaveBeneSheet(
  BuildContext context, {
  String nickname = '',
  bool fav = false,
  String title = 'Save as beneficiary',
}) =>
    showModalBottomSheet<FrostSaveAs>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SaveBeneSheet(nickname: nickname, fav: fav, title: title),
    );

class _SaveBeneSheet extends StatefulWidget {
  const _SaveBeneSheet({required this.nickname, required this.fav, required this.title});

  /// "Save as beneficiary", or "Save number" (Mobile recharge).
  final String title;

  final String nickname;
  final bool fav;

  @override
  State<_SaveBeneSheet> createState() => _SaveBeneSheetState();
}

class _SaveBeneSheetState extends State<_SaveBeneSheet> {
  late final _c = TextEditingController(text: widget.nickname);
  late bool _fav = widget.fav;

  bool get _ok => _c.text.trim().isNotEmpty;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _save() {
    if (_ok) Navigator.of(context).pop((nickname: _c.text.trim(), fav: _fav));
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
        padding: EdgeInsets.fromLTRB(18, 18, 18, 16 + mq.padding.bottom),
        decoration: const BoxDecoration(
          color: Color(0xFF0F1530),
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
          border: Border(top: BorderSide(color: Color(0x26FFFFFF))),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: PNFrost.style(20, FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              'Pick a name you’ll recognise next time.',
              style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted),
            ),
            const SizedBox(height: 14),
            Container(
              height: 50,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0x14FFFFFF),
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: const Color(0x26FFFFFF)),
              ),
              child: TextField(
                controller: _c,
                autofocus: true,
                maxLength: 30,
                textCapitalization: TextCapitalization.words,
                cursorColor: PNFrost.text,
                style: PNFrost.style(15, FontWeight.w500),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _save(),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  counterText: '',
                  hintText: 'Nickname',
                  hintStyle: PNFrost.style(15, FontWeight.w400, color: const Color(0x66FFFFFF)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            FrostToggleRow(
              title: 'Add to favourites',
              sub: 'Show at the top',
              value: _fav,
              onChanged: (v) => setState(() => _fav = v),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (widget.nickname.isNotEmpty) ...[
                  Expanded(
                    child: PNPressable(
                      onTap: () => Navigator.of(context).pop((nickname: '', fav: false)),
                      semanticLabel: 'Don’t save',
                      child: Container(
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(24)),
                        child: Text('Don’t save', style: PNFrost.style(14, FontWeight.w600)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: PNPressable(
                    onTap: _ok ? _save : null,
                    semanticLabel: _ok ? 'Save beneficiary' : 'Save, enter a nickname first',
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _ok ? PNFrost.text : const Color(0x1FFFFFFF),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Text(
                        'Save',
                        style: PNFrost.style(
                          14,
                          FontWeight.w700,
                          color: _ok ? const Color(0xFF0B1230) : const Color(0x66FFFFFF),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
