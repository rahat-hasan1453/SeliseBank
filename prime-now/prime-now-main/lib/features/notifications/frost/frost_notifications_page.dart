import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import 'frost_notice_data.dart';

/// Notifications, from the bell at the top of Home.
///
/// Content follows the PrimeNOW UX Figma ("Notifications"). The layout is
/// the app's own frost look: filter chips with counts, what needs doing
/// pinned on top in tinted cards (the bill shows its amount large), then
/// Today and Earlier. Offers carry their art; updates are compact rows.
/// Unread ones have a blue dot; opening one reads it; swipe left removes it,
/// with Undo.
class FrostNotificationsPage extends StatefulWidget {
  const FrostNotificationsPage({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(
    context,
    rootNavigator: true,
  ).push(CupertinoPageRoute<void>(builder: (_) => const FrostNotificationsPage()));

  @override
  State<FrostNotificationsPage> createState() => _FrostNotificationsPageState();
}

class _FrostNotificationsPageState extends State<FrostNotificationsPage> {
  final _store = FrostNoticeStore.instance;
  var _filter = FrostNoticeFilter.all;

  void _open(FrostNotice n) {
    _store.markRead(n);
    showPNToast(context, '${n.cta ?? n.title} · coming soon');
  }

  void _remove(FrostNotice n) {
    final at = _store.notices.indexOf(n);
    _store.remove(n);
    showPNToast(context, 'Notification removed', action: (label: 'Undo', onTap: () => _store.restore(n, at)));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _store,
    builder: (context, _) {
      final shown = [
        for (final n in _store.notices)
          if (_filter.shows(n.kind)) n,
      ];
      final action = shown.where((n) => n.needsAction).toList();
      final today = shown.where((n) => !n.needsAction && n.today).toList();
      final earlier = shown.where((n) => !n.needsAction && !n.today).toList();
      Widget section(String label, List<FrostNotice> list, {String? note}) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                FrostLabel(label),
                if (note != null) ...[
                  const SizedBox(width: 8),
                  Text(note, style: PNFrost.style(11, FontWeight.w600, color: const Color(0xFFFFC56B))),
                ],
              ],
            ),
            const SizedBox(height: 8),
            for (final n in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _Swipe(key: ValueKey(n.id), onRemove: () => _remove(n), child: _card(n)),
              ),
          ],
        ),
      );
      return FrostFlowShell(
        title: 'Notifications',
        onLeading: () => Navigator.of(context).pop(),
        child: Column(
          children: [
            // Filters, and "Mark all read" while anything is unread.
            SizedBox(
              height: 52,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                children: [
                  for (final f in FrostNoticeFilter.values) ...[
                    _Chip(
                      label: f.label,
                      count: _store.notices.where((n) => f.shows(n.kind)).length,
                      on: f == _filter,
                      onTap: () => setState(() => _filter = f),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 10, 0),
              child: Row(
                children: [
                  Text(
                    _store.unread == 0 ? 'All caught up' : '${_store.unread} unread',
                    style: PNFrost.style(12.5, FontWeight.w500, color: PNFrost.textMuted),
                  ),
                  const Spacer(),
                  if (_store.unread > 0)
                    PNPressable(
                      onTap: _store.markAllRead,
                      semanticLabel: 'Mark all read',
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                        child: Row(
                          children: [
                            const HugeIcon(icon: HugeIcons.strokeRoundedTickDouble02, size: 16, color: Color(0xFF9DB8FF)),
                            const SizedBox(width: 5),
                            Text(
                              'Mark all read',
                              style: PNFrost.style(12.5, FontWeight.w600, color: const Color(0xFF9DB8FF)),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: shown.isEmpty
                  ? const _Empty()
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                      children: [
                        if (action.isNotEmpty) section('Needs your action', action),
                        if (today.isNotEmpty) section('Today', today),
                        if (earlier.isNotEmpty) section('Earlier', earlier),
                      ],
                    ),
            ),
          ],
        ),
      );
    },
  );

  Widget _card(FrostNotice n) => switch (n.kind) {
    FrostNoticeKind.urgent || FrostNoticeKind.reminder => _ActionCard(n, onTap: () => _open(n)),
    FrostNoticeKind.offer => _OfferCard(n, onTap: () => _open(n)),
    FrostNoticeKind.chat || FrostNoticeKind.update => _UpdateRow(n, onTap: () => _open(n)),
  };
}

/// Each kind's colour and icon.
(Color, List<List<dynamic>>) _look(FrostNotice n) => switch (n.kind) {
  FrostNoticeKind.urgent => (const Color(0xFFFFC56B), HugeIcons.strokeRoundedAlert02),
  FrostNoticeKind.reminder => (const Color(0xFF9DB8FF), HugeIcons.strokeRoundedAlarmClock),
  FrostNoticeKind.offer => (const Color(0xFFFF9EC7), HugeIcons.strokeRoundedDiscount),
  FrostNoticeKind.chat => (const Color(0xFF6FD6C4), HugeIcons.strokeRoundedCustomerService01),
  FrostNoticeKind.update => (
    const Color(0xFF7BE89A),
    n.title.contains('ddress') ? HugeIcons.strokeRoundedLocation01 : HugeIcons.strokeRoundedCheckmarkBadge01,
  ),
};

/// A tinted circle with the kind's icon.
class _Disc extends StatelessWidget {
  const _Disc(this.n, {this.size = 40});

  final FrostNotice n;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (tint, icon) = _look(n);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: tint.withValues(alpha: .14)),
      child: Center(child: HugeIcon(icon: icon, size: size * .5, color: tint)),
    );
  }
}

/// The blue unread dot.
class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => Container(
    width: 8,
    height: 8,
    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF4C7DFF)),
  );
}

/// "Urgent" / "Reminder" / "Offer" with the time.
class _Meta extends StatelessWidget {
  const _Meta(this.n, {this.tag});

  final FrostNotice n;
  final String? tag;

  @override
  Widget build(BuildContext context) {
    final (tint, _) = _look(n);
    return Row(
      children: [
        if (tag != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: tint.withValues(alpha: .16), borderRadius: BorderRadius.circular(10)),
            child: Text(tag!, style: PNFrost.style(11, FontWeight.w700, color: tint)),
          ),
          const SizedBox(width: 8),
        ],
        Text(n.time, style: PNFrost.style(11.5, FontWeight.w500, color: PNFrost.textMuted)),
        const Spacer(),
        if (!n.read) const _Dot(),
      ],
    );
  }
}

/// The small white pill inside a card.
class _CtaPill extends StatelessWidget {
  const _CtaPill(this.label, {required this.onTap, this.glass = false});

  final String label;
  final VoidCallback onTap;

  /// Glass instead of white (offers and chat, which aren't musts).
  final bool glass;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: glass ? const Color(0x14FFFFFF) : PNFrost.text,
        borderRadius: BorderRadius.circular(17),
        border: glass ? Border.all(color: const Color(0x33FFFFFF)) : null,
      ),
      // As wide as the label, not the card.
      child: Center(
        widthFactor: 1,
        child: Text(
          label,
          style: PNFrost.style(13, FontWeight.w700, color: glass ? PNFrost.text : const Color(0xFF0B1230)),
        ),
      ),
    ),
  );
}

/// Urgent and reminders: tinted, pinned on top. A bill shows its amount.
class _ActionCard extends StatelessWidget {
  const _ActionCard(this.n, {required this.onTap});

  final FrostNotice n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (tint, _) = _look(n);
    return PNPressable(
      onTap: onTap,
      semanticLabel: n.title,
      child: FrostCard(
        tint: tint,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Disc(n, size: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Meta(n, tag: n.kind == FrostNoticeKind.urgent ? 'Urgent' : 'Reminder'),
                  const SizedBox(height: 6),
                  Text(n.title, style: PNFrost.style(15.5, FontWeight.w700)),
                  const SizedBox(height: 3),
                  if (n.amount != null)
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: pnTaka(n.amount!.toDouble(), decimals: false),
                            style: PNFrost.style(20, FontWeight.w700, tracking: -.2),
                          ),
                          TextSpan(
                            text: '   ${n.body}',
                            style: PNFrost.style(12.5, FontWeight.w500, color: PNFrost.textSoft),
                          ),
                        ],
                      ),
                    )
                  else
                    Text(n.body, style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft)),
                  if (n.cta != null) ...[
                    const SizedBox(height: 12),
                    _CtaPill(n.cta!, onTap: onTap),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Products and offers: words on the left, the art on the right.
class _OfferCard extends StatelessWidget {
  const _OfferCard(this.n, {required this.onTap});

  final FrostNotice n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: n.title,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: FrostCard(
        padding: EdgeInsets.zero,
        child: Stack(
          children: [
            // A full picture bleeds off the corner; an app icon (with its own
            // round plate) sits whole inside it.
            if (n.art != null)
              n.art!.contains('/ic_')
                  ? Positioned(right: 14, bottom: 14, child: Image.asset(n.art!, width: 80, height: 80))
                  : Positioned(right: -10, bottom: -12, child: Image.asset(n.art!, width: 112, height: 112)),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Meta(n, tag: 'Offer'),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(right: 96),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(n.title, style: PNFrost.style(15.5, FontWeight.w700)),
                        const SizedBox(height: 3),
                        Text(n.body, style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft)),
                      ],
                    ),
                  ),
                  if (n.cta != null) ...[
                    const SizedBox(height: 12),
                    _CtaPill(n.cta!, onTap: onTap, glass: true),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Chat and updates: one compact row.
class _UpdateRow extends StatelessWidget {
  const _UpdateRow(this.n, {required this.onTap});

  final FrostNotice n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: n.title,
    child: FrostCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Disc(n, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(n.title, style: PNFrost.style(14.5, FontWeight.w600))),
                    const SizedBox(width: 8),
                    Text(n.time, style: PNFrost.style(11.5, FontWeight.w500, color: PNFrost.textMuted)),
                    if (!n.read) ...[const SizedBox(width: 8), const _Dot()],
                  ],
                ),
                const SizedBox(height: 3),
                Text(n.body, style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textSoft)),
                if (n.cta != null) ...[
                  const SizedBox(height: 10),
                  _CtaPill(n.cta!, onTap: onTap, glass: true),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Swipe left to remove: a red bin shows behind.
class _Swipe extends StatelessWidget {
  const _Swipe({super.key, required this.child, required this.onRemove});

  final Widget child;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Dismissible(
    key: key!,
    direction: DismissDirection.endToStart,
    onDismissed: (_) => onRemove(),
    background: Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 22),
      decoration: BoxDecoration(color: const Color(0x33FF6B6B), borderRadius: BorderRadius.circular(20)),
      child: const HugeIcon(icon: HugeIcons.strokeRoundedDelete02, size: 22, color: Color(0xFFFF9A9A)),
    ),
    child: child,
  );
}

/// A filter: label and count; the picked one in white.
class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.count, required this.on, required this.onTap});

  final String label;
  final int count;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
      decoration: BoxDecoration(
        color: on ? PNFrost.text : const Color(0x12FFFFFF),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: on ? PNFrost.text : const Color(0x1FFFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: PNFrost.style(13, FontWeight.w600, color: on ? const Color(0xFF0B1230) : PNFrost.text)),
          const SizedBox(width: 6),
          Container(
            constraints: const BoxConstraints(minWidth: 20),
            height: 20,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: on ? const Color(0x1A0B1230) : const Color(0x1FFFFFFF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count',
              style: PNFrost.style(11, FontWeight.w700, color: on ? const Color(0xFF0B1230) : PNFrost.textSoft),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Nothing under this filter.
class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.only(bottom: 80),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0x14FFFFFF)),
            child: const Center(
              child: HugeIcon(icon: HugeIcons.strokeRoundedNotificationOff01, size: 28, color: PNFrost.textSoft),
            ),
          ),
          const SizedBox(height: 14),
          Text('No notifications here', style: PNFrost.style(16, FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            'New ones show up here as they come in.',
            style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted),
          ),
        ],
      ),
    ),
  );
}
