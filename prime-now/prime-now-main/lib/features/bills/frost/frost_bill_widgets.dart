import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design_system/design_system.dart';
import 'frost_bill_data.dart';

const frostBlue = Color(0xFF9DB8FF);
const frostInk = Color(0xFF0A1440);

BoxDecoration frostGlass({double radius = 18}) => BoxDecoration(
  color: PNFrost.cardBase,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: const Color(0x1FFFFFFF)),
);

/// Biller badge: the brand logo if there is one, otherwise coloured initials.
class FrostBillerLogo extends StatelessWidget {
  const FrostBillerLogo(this.biller, {super.key, this.size = 40});

  final FrostBiller biller;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (biller.logo != null) {
      final f = switch (biller.logo) {
        'titas' => 0.96,
        'karnaphuli' => 0.68,
        _ => 0.62,
      };
      return Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
        clipBehavior: Clip.antiAlias,
        child: Center(
          child: Image.asset(
            'assets/bill_frost/${biller.logo}.png',
            width: size * f,
            height: size * f,
            fit: biller.logo == 'karnaphuli' ? BoxFit.contain : BoxFit.cover,
          ),
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: biller.color, borderRadius: BorderRadius.circular(size * .3)),
      alignment: Alignment.center,
      child: Text(biller.initials, style: PNFrost.style(size * .3, FontWeight.w800, tracking: .3)),
    );
  }
}

/// A labelled glass text field (Customer number, Mobile number, Remarks).
class FrostField extends StatelessWidget {
  const FrostField({
    super.key,
    required this.label,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.digits = false,
    this.maxLength,
    this.bad = false,
    this.keyboard,
    this.focusNode,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final bool digits;
  final int? maxLength;
  final bool bad;
  final TextInputType? keyboard;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 8),
      decoration: frostGlass(radius: 16).copyWith(
        border: Border.all(color: bad ? const Color(0x80FF6363) : const Color(0x1FFFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: PNFrost.style(11, FontWeight.w400, color: PNFrost.textMuted)),
          TextField(
            controller: controller,
            focusNode: focusNode,
            onChanged: onChanged,
            keyboardType: keyboard ?? (digits ? TextInputType.number : TextInputType.text),
            inputFormatters: [
              if (digits) FilteringTextInputFormatter.digitsOnly,
              if (maxLength != null) LengthLimitingTextInputFormatter(maxLength),
            ],
            cursorColor: frostBlue,
            style: PNFrost.style(15, FontWeight.w600),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: const EdgeInsets.only(top: 3),
              hintText: hint,
              hintStyle: PNFrost.style(15, FontWeight.w500, color: const Color(0x47FFFFFF)),
            ),
          ),
        ],
      ),
    );
  }
}

/// The "Paying to <biller>" strip at the top of the details and amount steps.
class FrostPayingTo extends StatelessWidget {
  const FrostPayingTo(this.biller, {super.key});

  final FrostBiller biller;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: frostGlass(),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PAYING TO',
                  style: PNFrost.style(10.5, FontWeight.w500, color: PNFrost.textMuted, tracking: .5),
                ),
                const SizedBox(height: 1),
                Text(biller.name, style: PNFrost.style(14, FontWeight.w600)),
              ],
            ),
          ),
          FrostBillerLogo(biller, size: 36),
        ],
      ),
    );
  }
}

/// Label / value pair, used by the review and done cards.
class FrostKv extends StatelessWidget {
  const FrostKv(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
        const SizedBox(height: 2),
        Text(value, style: PNFrost.style(13.5, FontWeight.w600)),
      ],
    );
  }
}

/// Blue checkbox (never a switch) used for "save" options.
class FrostCheck extends StatelessWidget {
  const FrostCheck({super.key, required this.on, required this.onTap});

  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PNPressable(
      onTap: onTap,
      semanticLabel: 'Save this bill',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: on ? frostBlue : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: on ? frostBlue : const Color(0x66FFFFFF), width: 1.5),
        ),
        child: on ? const Icon(Icons.check_rounded, size: 18, color: frostInk) : null,
      ),
    );
  }
}
