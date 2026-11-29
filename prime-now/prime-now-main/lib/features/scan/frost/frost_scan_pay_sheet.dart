import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import 'frost_scan_data.dart';

/// The pay sheet over the scanner (prototype `#paysh`): the merchant, the
/// amount typed on the system keyboard, quick chips, "Pay from" and Pay.
class FrostScanPaySheet extends StatefulWidget {
  const FrostScanPaySheet({
    super.key,
    required this.from,
    required this.onClose,
    required this.onPickFrom,
    required this.onPay,
  });

  final FrostAccount from;
  final VoidCallback onClose;

  /// Opens the "Pay from" sheet with the amount typed so far.
  final void Function(double amount) onPickFrom;
  final void Function(double amount) onPay;

  @override
  State<FrostScanPaySheet> createState() => FrostScanPaySheetState();
}

class FrostScanPaySheetState extends State<FrostScanPaySheet> {
  static const _blue = Color(0xFF9DB8FF);
  static const _ink = Color(0xFF0B1230);
  static const _bg = Color(0xFF11131B);

  final _field = TextEditingController();
  final _focus = FocusNode();

  double get amount => double.tryParse(_field.text.replaceAll(',', '')) ?? 0;

  @override
  void initState() {
    super.initState();
    _field.addListener(() => setState(() {}));
  }

  /// The sheet has risen: the keyboard opens at once.
  void focus() => _focus.requestFocus();

  @override
  void dispose() {
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _chip(int v) {
    _field.value = TextEditingValue(
      text: '$v',
      selection: TextSelection.collapsed(offset: '$v'.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final v = amount;
    final f = widget.from;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
      decoration: const BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        border: Border(top: BorderSide(color: Color(0x24FFFFFF))),
      ),
      child: Stack(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 5,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .2),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              _merchant(),
              const SizedBox(height: 22),
              Text(
                'Enter amount',
                style: PNFrost.style(13, FontWeight.w400, color: Colors.white.withValues(alpha: .6)),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('৳', style: PNFrost.style(44, FontWeight.w700)),
                  const SizedBox(width: 6),
                  IntrinsicWidth(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 26),
                      child: TextField(
                        controller: _field,
                        focusNode: _focus,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                          _OneDot(),
                          LengthLimitingTextInputFormatter(9),
                        ],
                        cursorColor: _blue,
                        style: PNFrost.style(44, FontWeight.w700),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          hintText: '0',
                          hintStyle: PNFrost.style(44, FontWeight.w700, color: Colors.white.withValues(alpha: .25)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < frostScanChips.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => _chip(frostScanChips[i]),
                      child: Container(
                        height: 34,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(17),
                          color: Colors.white.withValues(alpha: .07),
                          border: Border.all(color: Colors.white.withValues(alpha: .12)),
                        ),
                        child: Text(fmtTaka(frostScanChips[i]), style: PNFrost.style(13, FontWeight.w600)),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 22),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.onPickFrom(v),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.only(left: 8, right: 14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    color: Colors.white.withValues(alpha: .06),
                    border: Border.all(color: Colors.white.withValues(alpha: .12)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: const Alignment(-.5, -1),
                            end: const Alignment(.5, 1),
                            colors: f.isCard
                                ? const [Color(0xFF3A4160), Color(0xFF1D2236)]
                                : const [Color(0xFF6A63D6), Color(0xFF2C2A78)],
                          ),
                        ),
                        child: Center(
                          child: HugeIcon(icon: f.icon, color: Colors.white, size: 16),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Pay from',
                        style: PNFrost.style(12.5, FontWeight.w400, color: Colors.white.withValues(alpha: .55)),
                      ),
                      const SizedBox(width: 10),
                      Text(f.name, style: PNFrost.style(14, FontWeight.w600)),
                      const SizedBox(width: 10),
                      Text(
                        '••${f.no}',
                        style: PNFrost.style(12.5, FontWeight.w400, color: Colors.white.withValues(alpha: .55)),
                      ),
                      const SizedBox(width: 10),
                      HugeIcon(
                        icon: HugeIcons.strokeRoundedArrowDown01,
                        color: Colors.white.withValues(alpha: .5),
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              GestureDetector(
                onTap: v > 0 ? () => widget.onPay(v) : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: double.infinity,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(29),
                    color: v > 0 ? PNFrost.text : Colors.white.withValues(alpha: .08),
                  ),
                  child: Text(
                    v > 0 ? 'Pay ৳ ${fmtPaisa(v)}' : 'Pay',
                    style: PNFrost.style(
                      17,
                      FontWeight.w700,
                      color: v > 0 ? _ink : Colors.white.withValues(alpha: .35),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            right: 0,
            top: 8,
            child: Semantics(
              button: true,
              label: 'Cancel',
              child: GestureDetector(
                onTap: widget.onClose,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: .08)),
                  child: const Center(
                    child: HugeIcon(icon: HugeIcons.strokeRoundedCancel01, color: Colors.white, size: 17),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _merchant() => Column(
    children: [
      Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF00704A),
              boxShadow: [
                const BoxShadow(color: _bg, spreadRadius: 3),
                BoxShadow(color: Colors.white.withValues(alpha: .18), spreadRadius: 4),
              ],
            ),
            child: Container(
              margin: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withValues(alpha: .85), width: 1.5),
              ),
              child: const Center(
                child: HugeIcon(icon: HugeIcons.strokeRoundedCoffee01, color: Colors.white, size: 26),
              ),
            ),
          ),
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: 22,
              height: 22,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: _bg),
              child: const Icon(Icons.verified_rounded, color: Color(0xFF6EE7A8), size: 18),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Text(frostMerchantName, style: PNFrost.style(19, FontWeight.w600)),
      const SizedBox(height: 4),
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          HugeIcon(icon: HugeIcons.strokeRoundedLocation01, color: Colors.white.withValues(alpha: .6), size: 13),
          const SizedBox(width: 4),
          Text(
            frostMerchantPlace,
            style: PNFrost.style(13, FontWeight.w400, color: Colors.white.withValues(alpha: .6)),
          ),
        ],
      ),
    ],
  );
}

/// Only one dot in the amount (prototype: `replace(/(\..*)\./g,'$1')`).
class _OneDot extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue next) =>
      '.'.allMatches(next.text).length > 1 ? old : next;
}
