import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import '../../settings/settings_data.dart';
import '../../transfer/frost/frost_form.dart';

/// Who is signed in on the frost Home, and what My Profile changes (name,
/// email, photo, address). Kept while the app runs, so Home's photo and the
/// Profile page follow every edit.
final frostProfile = SettingsState(const SettingsProfile());

/// The account My QR receives into: Home's Smart Savers (demo data).
const frostQrAccount = (name: 'Smart Savers', last4: '4135');

/// What a sender gets with the QR, besides the name and bank (demo data).
const frostQrBranch = [('Branch', 'Head Office'), ('District', 'Dhaka South'), ('Routing number', '080273874')];

/// The profile photo, or initials on a blue disc. With [ring], a thin
/// blue-to-teal ring sits around it with a dark gap (the Profile pages).
class FrostAvatar extends StatelessWidget {
  const FrostAvatar({super.key, required this.photo, required this.initials, this.size = 64, this.ring = true});

  final ImageProvider? photo;
  final String initials;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final face = ClipOval(
      child: photo != null
          ? Image(image: photo!, fit: BoxFit.cover, width: double.infinity, height: double.infinity)
          : Container(
              color: const Color(0xFF2B3A6B),
              alignment: Alignment.center,
              child: Text(initials, style: PNFrost.style(size * .3, FontWeight.w700)),
            ),
    );
    if (!ring) return SizedBox.square(dimension: size, child: face);
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .035),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF9DB8FF), Color(0xFF7A5CE0), Color(0xFF2A8C8C)],
        ),
      ),
      child: Container(
        padding: EdgeInsets.all(size * .035),
        decoration: const BoxDecoration(shape: BoxShape.circle, color: PNFrost.canvas),
        child: face,
      ),
    );
  }
}

/// One glass card holding rows, with a hairline between each.
class FrostGroup extends StatelessWidget {
  const FrostGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => FrostCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const Divider(height: 1, thickness: 1, indent: 16, endIndent: 16, color: Color(0x14FFFFFF)),
          children[i],
        ],
      ],
    ),
  );
}

/// A row of the Profile page: a round glass icon, the title (and a line
/// under it), then a chevron or [trailing].
class FrostSettingRow extends StatelessWidget {
  const FrostSettingRow({
    super.key,
    required this.icon,
    required this.title,
    this.sub,
    this.trailing,
    this.onTap,
    this.tint = PNFrost.text,
  });

  final List<List<dynamic>> icon;
  final String title;
  final String? sub;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: tint == PNFrost.text ? const Color(0x14FFFFFF) : tint.withValues(alpha: .12),
            ),
            child: Center(child: HugeIcon(icon: icon, size: 19, color: tint)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: PNFrost.style(15, FontWeight.w600, color: tint)),
                if (sub != null) ...[
                  const SizedBox(height: 2),
                  Text(sub!, style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
                ],
              ],
            ),
          ),
          trailing ?? const Icon(Icons.chevron_right_rounded, size: 20, color: PNFrost.textMuted),
        ],
      ),
    );
    return onTap == null ? row : PNPressable(onTap: onTap, semanticLabel: title, child: row);
  }
}

/// A label with its value under it, and an optional action on the right
/// (My Profile's rows).
class FrostInfoRow extends StatelessWidget {
  const FrostInfoRow(this.label, this.value, {super.key, this.action, this.dim = false});

  final String label;
  final String value;

  /// "Edit" / "Add" pill.
  final Widget? action;

  /// Not given yet ("Not available").
  final bool dim;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
              const SizedBox(height: 3),
              Text(
                value,
                style: PNFrost.style(15, dim ? FontWeight.w400 : FontWeight.w600, color: dim ? PNFrost.textMuted : PNFrost.text),
              ),
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(width: 10), action!],
      ],
    ),
  );
}

/// The dark bottom sheet the Profile pages open (photo options, edits).
Future<T?> showFrostSheet<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  backgroundColor: const Color(0xFF0E1533),
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
  builder: (c) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(c).bottom),
    child: SafeArea(
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 18, 16, 12), child: builder(c)),
    ),
  ),
);
