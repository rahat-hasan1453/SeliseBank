import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:share_plus/share_plus.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';
import '../../account/my_qr_card.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import 'frost_profile_widgets.dart';

/// Profile → My QR: the receive QR (the app's white card, so it always
/// scans), Share and Copy, then what a sender gets. Content follows the
/// Figma "QR" screen.
class FrostMyQrPage extends StatelessWidget {
  const FrostMyQrPage({super.key, this.account = frostQrAccount});

  /// The account money goes into (Smart Savers unless Account details says).
  final ({String name, String last4}) account;

  static Future<void> open(BuildContext context, {({String name, String last4}) account = frostQrAccount}) =>
      Navigator.of(
        context,
        rootNavigator: true,
      ).push(CupertinoPageRoute<void>(builder: (_) => FrostMyQrPage(account: account)));

  /// Name, bank, account, branch, district, routing.
  static List<(String, String)> details(String name, [({String name, String last4}) account = frostQrAccount]) => [
    ('Name', name),
    ('Bank', Brand.bank),
    ('Account', '${account.name} •• ${account.last4}'),
    ...frostQrBranch,
  ];

  @override
  Widget build(BuildContext context) {
    final name = frostProfile.displayName;
    final card = MyQrCard(name: name, last4: account.last4);
    final rows = details(name, account);
    final text = [for (final (l, v) in rows) '$l: $v'].join('\n');
    return FrostFlowShell(
      title: 'My QR',
      onLeading: () => Navigator.of(context).pop(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          Text(
            'Anyone can scan this to send you money.',
            textAlign: TextAlign.center,
            style: PNFrost.style(13.5, FontWeight.w400, color: PNFrost.textSoft),
          ),
          const SizedBox(height: 16),
          Center(
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 300), child: card),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: FrostCta(
                  label: 'Share QR',
                  onTap: () => SharePlus.instance.share(
                    ShareParams(text: 'Send money to me on ${Brand.app}\n$text\n${card.data}', subject: 'My QR'),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _GlassButton(
                  icon: HugeIcons.strokeRoundedCopy01,
                  label: 'Copy details',
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: text));
                    showPNToast(context, 'Account details copied');
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          const FrostLabel('What the sender gets'),
          const SizedBox(height: 8),
          FrostGroup(
            children: [
              for (final (l, v) in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      const HugeIcon(icon: HugeIcons.strokeRoundedTick02, size: 16, color: Color(0xFF7BE89A)),
                      const SizedBox(width: 10),
                      Text(l, style: PNFrost.style(13.5, FontWeight.w400, color: PNFrost.textSoft)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(v, textAlign: TextAlign.right, style: PNFrost.style(14, FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          FrostCard(
            tint: const Color(0xFF7BE89A),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                const HugeIcon(icon: HugeIcons.strokeRoundedSecurityCheck, size: 18, color: Color(0xFF9BEFB2)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Your balance, transactions and PIN are never shared.',
                    style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The glass partner of [FrostCta]: same height, icon and label.
class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.icon, required this.label, required this.onTap});

  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 52,
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          HugeIcon(icon: icon, size: 18, color: PNFrost.text),
          const SizedBox(width: 8),
          Text(label, style: PNFrost.style(15, FontWeight.w700)),
        ],
      ),
    ),
  );
}
