import 'package:flutter/material.dart';

import '../theme/pn_theme.dart';
import '../tokens/pn_tokens.dart';
import '../tokens/pn_typography.dart';
import 'pn_pressable.dart';

/// Grouped list container (r20, hairline border). Rows are separated by dividers.
class PNListGroup extends StatelessWidget {
  const PNListGroup({super.key, required this.children, this.title});

  final List<Widget> children;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final group = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.groupFill,
        borderRadius: BorderRadius.circular(PNRadius.lg),
        border: Border.all(color: c.groupBorder),
        boxShadow: c.isDark ? null : const [BoxShadow(color: Color(0x0F000000), offset: Offset(0, 1), blurRadius: 2)],
      ),
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: c.groupBorder),
            children[i],
          ],
        ],
      ),
    );
    if (title == null) return group;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: PNSpace.x2),
          child: Text(title!, style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
        ),
        group,
      ],
    );
  }
}

/// Key/value row (Account holder · Mariah · [copy]). Or a navigation row with
/// [leading] + [title]/[subtitle] + [trailing].
class PNListRow extends StatelessWidget {
  const PNListRow({
    super.key,
    this.label,
    this.title,
    this.subtitle,
    this.value,
    this.leading,
    this.trailing,
    this.onTap,
  });

  /// Left key column (110px) — key/value layout.
  final String? label;
  final String? title;
  final String? subtitle;
  final String? value;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final row = Container(
      constraints: const BoxConstraints(minHeight: PNSize.listRow),
      padding: EdgeInsets.only(left: PNSpace.x4, right: trailing == null ? PNSpace.x4 : PNSpace.x2),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: PNSpace.x3)],
          if (label != null)
            SizedBox(
              width: 110,
              child: Text(label!, style: PNTypography.label.copyWith(color: c.textSecondary)),
            ),
          if (title == null && value == null && subtitle == null)
            // Key + trailing only (e.g. a badge and a link): trailing takes the rest.
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: FittedBox(fit: BoxFit.scaleDown, child: trailing),
              ),
            )
          else ...[
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (title != null || value != null)
                      Text(
                        title ?? value!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PNTypography.bodySemi.copyWith(color: c.textPrimary, letterSpacing: .3),
                      ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                    ],
                  ],
                ),
              ),
            ),
            ?trailing,
          ],
        ],
      ),
    );
    return onTap == null ? row : PNPressable(onTap: onTap, scale: .99, child: row);
  }
}
