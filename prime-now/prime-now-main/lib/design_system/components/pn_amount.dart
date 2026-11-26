import 'package:flutter/material.dart';

import '../theme/pn_theme.dart';
import '../tokens/pn_typography.dart';

/// Taka formatting with South-Asian grouping: 1,25,00,000.00
String pnTaka(num value, {bool decimals = true, bool symbol = true}) {
  final neg = value < 0;
  final fixed = value.abs().toStringAsFixed(decimals ? 2 : 0);
  final parts = fixed.split('.');
  var whole = parts[0];
  if (whole.length > 3) {
    final last3 = whole.substring(whole.length - 3);
    var rest = whole.substring(0, whole.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) groups.insert(0, rest);
    whole = '${groups.join(',')},$last3';
  }
  final body = parts.length > 1 ? '$whole.${parts[1]}' : whole;
  return '${neg ? '-' : ''}${symbol ? '৳ ' : ''}$body';
}

/// Compact taka for tight spots: ৳950, ৳10.7k, ৳1.25L, ৳2.4Cr.
String pnTakaShort(num value) {
  final v = value.abs();
  String trim(double x, int d) => x.toStringAsFixed(d).replaceFirst(RegExp(r'\.?0+$'), '');
  final body = v >= 10000000
      ? '${trim(v / 10000000, 1)}Cr'
      : v >= 100000
      ? '${trim(v / 100000, 2)}L'
      : v >= 1000
      ? '${trim(v / 1000, 1)}k'
      : v.toStringAsFixed(0);
  return '${value < 0 ? '-' : ''}৳$body';
}

/// Large balance: small ৳ + big tabular amount. Masks when [hidden].
class PNAmount extends StatelessWidget {
  const PNAmount(this.value, {super.key, this.hidden = false, this.color, this.large = true});

  final num value;
  final bool hidden;
  final Color? color;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? context.pn.colors.textPrimary;
    final text = hidden ? '••••••' : pnTaka(value, symbol: false);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text('৳', style: PNTypography.currency.copyWith(color: fg)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: (large ? PNTypography.amountXL : PNTypography.amountL).copyWith(color: fg),
          ),
        ),
      ],
    );
  }
}
