import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../transfer/who_step.dart' show transferMatch;

/// A glass search field in the page ("Search Bennys").
class BennySearchField extends StatelessWidget {
  const BennySearchField({super.key, required this.controller, required this.hint});
  final TextEditingController controller;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNNativeGlass(
      height: 48,
      child: Row(
        children: [
          const SizedBox(width: 14),
          PNIcon(PNGlyph.search, size: 17, color: c.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.search,
              style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 16),
              cursorColor: transferMatch,
              decoration: InputDecoration.collapsed(
                hintText: hint,
                hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 15),
              ),
            ),
          ),
          const SizedBox(width: 14),
        ],
      ),
    );
  }
}
