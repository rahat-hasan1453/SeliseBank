import 'package:flutter/material.dart';

/// The mobile operators, in the operator sheet's order.
const frostOperators = ['Grameenphone', 'Banglalink', 'Robi', 'Airtel', 'Teletalk'];

/// The operator from the first three digits; null when unknown.
String? frostOperator(String n) {
  if (n.length < 3) return null;
  return switch (n.substring(0, 3)) {
    '017' || '013' => 'Grameenphone',
    '019' || '014' => 'Banglalink',
    '018' => 'Robi',
    '016' => 'Airtel',
    '015' => 'Teletalk',
    _ => null,
  };
}

/// A whole Bangladesh mobile number with a known operator.
bool frostMobileOk(String n) => RegExp(r'^01[3-9]\d{8}$').hasMatch(n) && frostOperator(n) != null;

/// "01821 445190"
String frostMobileLabel(String n) => n.length > 5 ? '${n.substring(0, 5)} ${n.substring(5)}' : n;

/// An operator's logo on a white disc.
class FrostOperatorMark extends StatelessWidget {
  const FrostOperatorMark(this.operator, {super.key, this.size = 38});

  final String operator;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.18),
    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
    child: Image.asset(
      'assets/topup_frost/operators/${operator.toLowerCase().replaceAll('grameenphone', 'gp')}.png',
      fit: BoxFit.contain,
      semanticLabel: operator,
    ),
  );
}
