import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import 'frost_bill_data.dart';
import 'frost_bill_widgets.dart';

/// Step 1 · "Who are you paying?": category chips, search, Saved bills and the
/// biller list.
class FrostBillPickStep extends StatefulWidget {
  const FrostBillPickStep({super.key, required this.cat, required this.onCat, required this.onPick});

  final int cat;
  final ValueChanged<int> onCat;

  /// A biller (and, for a saved bill, its customer number).
  final void Function(FrostBiller biller, String customer) onPick;

  @override
  State<FrostBillPickStep> createState() => _FrostBillPickStepState();
}

class _FrostBillPickStepState extends State<FrostBillPickStep> {
  String _q = '';
  final _onKey = GlobalKey();

  /// A hub key can open on a category far along the row; bring its chip into view.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _onKey.currentContext;
      if (c != null) Scrollable.ensureVisible(c, alignment: .5);
    });
  }

  /// A category chip: 44pt tall, the minimum touch target.
  Widget _catChip(int i) {
    final on = i == widget.cat;
    final ink = on ? frostInk : const Color(0xB3FFFFFF);
    return PNPressable(
      key: on ? _onKey : null,
      onTap: () => widget.onCat(i),
      semanticLabel: frostBillCats[i].name,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: on ? frostBlue : const Color(0x0FFFFFFF),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: on ? frostBlue : const Color(0x1FFFFFFF)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(frostBillCats[i].icon, size: 18, color: ink),
            const SizedBox(width: 8),
            Text(frostBillCats[i].name, style: PNFrost.style(14, FontWeight.w600, color: ink)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cat = frostBillCats[widget.cat];
    final q = _q.trim().toLowerCase();
    final list = cat.billers.where((b) => q.isEmpty || b.name.toLowerCase().contains(q)).toList();
    final saved = q.isEmpty ? frostSavedBills.where((s) => s.cat == widget.cat).toList() : <FrostSavedBill>[];
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
      children: [
        Text('Who are you paying?', style: PNFrost.style(24, FontWeight.w700)),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (var i = 0; i < frostBillCats.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                _catChip(i),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: frostGlass(radius: 16),
          child: Row(
            children: [
              const Icon(Icons.search_rounded, size: 20, color: Color(0x80FFFFFF)),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  onChanged: (v) => setState(() => _q = v),
                  cursorColor: frostBlue,
                  style: PNFrost.style(15, FontWeight.w500),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    hintText: 'Search billers',
                    hintStyle: PNFrost.style(15, FontWeight.w500, color: const Color(0x47FFFFFF)),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (saved.isNotEmpty) ...[
          const SizedBox(height: 20),
          _Label('Saved bills'),
          const SizedBox(height: 10),
          for (final s in saved)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PNPressable(
                onTap: () => widget.onPick(frostBillCats[s.cat].billers[s.biller], s.customer),
                semanticLabel: s.name,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: frostGlass(),
                  child: Row(
                    children: [
                      FrostBillerLogo(frostBillCats[s.cat].billers[s.biller], size: 36),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.name, style: PNFrost.style(14, FontWeight.w600)),
                            Text(s.customer, style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
        const SizedBox(height: 18),
        _Label('${cat.name} billers'),
        const SizedBox(height: 10),
        Container(
          decoration: frostGlass(radius: 20),
          child: list.isEmpty
              ? Padding(
                  padding: const EdgeInsets.all(22),
                  child: Center(
                    child: Text(
                      'No billers match “$_q”',
                      style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted),
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < list.length; i++)
                      PNPressable(
                        onTap: () => widget.onPick(list[i], ''),
                        semanticLabel: list[i].name,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            border: i == 0 ? null : const Border(top: BorderSide(color: Color(0x0FFFFFFF))),
                          ),
                          child: Row(
                            children: [
                              FrostBillerLogo(list[i]),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(list[i].name, style: PNFrost.style(14, FontWeight.w600)),
                                    Text(cat.name, style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded, size: 20, color: Color(0x80FFFFFF)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: PNFrost.style(11, FontWeight.w600, color: PNFrost.textMuted, tracking: .8));
}
