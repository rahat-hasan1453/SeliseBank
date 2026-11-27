import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../design_system/design_system.dart';
import '../addmoney/add_money_screen.dart' show AddMoneyStart;
import 'account_state.dart';
import 'my_qr_card.dart';
import '../business/business_mode.dart' show inBusiness;
import '../../brand/brand_config.dart';

/// Account bottom sheet, opened from the header's "My Account" capsule.
///
/// Inset Liquid Glass sheet (8pt from the edges, 34pt corners) with a grabber
/// over a dimmed scrim. Two detents: medium (balance, A/C no., statement) and
/// large (Your QR with the receive details, Account limits, Add money). It
/// slides up from the bottom and keeps the same frosted glass at every height.
/// The balance shows on open and masks itself after [_AccountSheetState.peek];
/// it also re-masks on close and when the app goes to the background.
///
/// Before the account is open ([noAccount]: stage 0 or 0.x) it shows only
/// "You don't have an account yet" and the way to open (or finish opening)
/// one. A Simplified account's tier chip and "Increase limits" open the
/// upgrade ([onUpgrade]); a Regular account shows neither. [showAddMoney]
/// false leaves out the Add money section (from My Bennys).
Future<void> showAccountSheet(
  BuildContext context, {
  required AccountState account,
  required void Function(String) toast,
  void Function(AddMoneyStart start)? onAddMoney,
  ({String label, VoidCallback onTap})? noAccount,
  VoidCallback? onUpgrade,
  bool showAddMoney = true,
}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: 'Close',
      transitionDuration: PNMotion.sheetIn,
      reverseTransitionDuration: PNMotion.base,
      pageBuilder: (ctx, a, _) => _AccountSheet(
        animation: a,
        account: account,
        toast: toast,
        onAddMoney: onAddMoney,
        noAccount: noAccount,
        onUpgrade: onUpgrade,
        showAddMoney: showAddMoney,
      ),
    ),
  );
}

class _AccountSheet extends StatefulWidget {
  const _AccountSheet({
    required this.animation,
    required this.account,
    required this.toast,
    this.onAddMoney,
    this.noAccount,
    this.onUpgrade,
    this.showAddMoney = true,
  });

  final Animation<double> animation;
  final AccountState account;
  final void Function(String) toast;

  /// Opens Add Money. Without it the rows only say what they are.
  final void Function(AddMoneyStart start)? onAddMoney;

  /// No account yet: the sheet only offers to open (or finish opening) one.
  final ({String label, VoidCallback onTap})? noAccount;

  /// Opens the upgrade to Regular. Null: a toast.
  final VoidCallback? onUpgrade;

  /// The Add money section (Home); My Bennys leaves it out.
  final bool showAddMoney;

  static const medium = .5;
  static const large = .92;

  @override
  State<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<_AccountSheet> with WidgetsBindingObserver {
  void _addMoney(String label, AddMoneyStart start) =>
      widget.onAddMoney == null ? widget.toast(label) : widget.onAddMoney!(start);

  final _sheet = DraggableScrollableController();

  /// How long the balance stays visible after the sheet opens.
  static const peek = Duration(seconds: 3);

  bool _shown = true; // balance: shown on open, masked after [peek]
  Timer? _peekTimer;
  bool _closing = false;

  String? _copied;
  Timer? _copiedTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _peekTimer = Timer(peek, () {
      if (mounted) setState(() => _shown = false);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sheet.dispose();
    _copiedTimer?.cancel();
    _peekTimer?.cancel();
    super.dispose();
  }

  /// Copy with in-sheet glass toast (~1.4s) + light haptic.
  void _copy(String text, {String message = 'Copied'}) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    _copiedTimer?.cancel();
    setState(() => _copied = message);
    _copiedTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _copied = null);
    });
  }

  void _share(String text) => SharePlus.instance.share(ShareParams(text: text));

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _shown) {
      _peekTimer?.cancel();
      setState(() => _shown = false);
    }
  }

  /// Only while it's on top, and marked closing only once it is (a close
  /// that didn't happen must not block the next one).
  void _close() {
    if (_closing || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  /// Closes the sheet, then does [then] (opens a flow over Home). Popped
  /// at once: [_close]'s maybePop would wait and then leave the sheet open
  /// under the new flow.
  void _closeThen(VoidCallback then) {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop();
    then();
  }

  void _upgrade() => widget.onUpgrade == null
      ? widget.toast('Opening upgrade to Regular')
      : _closeThen(widget.onUpgrade!);

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final mq = MediaQuery.of(context);
    final curved = CurvedAnimation(parent: widget.animation, curve: PNMotion.sheet, reverseCurve: Curves.easeIn);
    return Stack(
      children: [
        // Dimmed scrim; tap to close.
        Positioned.fill(
          child: GestureDetector(
            onTap: _close,
            child: FadeTransition(
              opacity: widget.animation,
              child: ColoredBox(color: Colors.black.withValues(alpha: .38)),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(8, mq.padding.top + 8, 8, 8 + mq.padding.bottom),
          child: NotificationListener<DraggableScrollableNotification>(
            onNotification: (n) {
              if (n.extent < .2) _close();
              return false;
            },
            child: DraggableScrollableSheet(
              controller: _sheet,
              initialChildSize: _AccountSheet.medium,
              minChildSize: 0,
              // Without an account there's nothing more to pull up.
              maxChildSize: widget.noAccount == null ? _AccountSheet.large : _AccountSheet.medium,
              snap: true,
              snapSizes: widget.noAccount == null ? const [_AccountSheet.medium] : const [],
              // Slides up from the bottom edge.
              builder: (context, scroll) => SlideTransition(
                position: Tween(begin: const Offset(0, 1.1), end: Offset.zero).animate(curved),
                child: PNNativeGlass(
                  radius: 34,
                  // Dark: untinted regular glass; readability comes from the scrim below.
                  tint: c.isDark ? null : const Color(0x8CFFFFFF),
                  child: Stack(
                    children: [
                      if (c.isDark)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: .25),
                                borderRadius: BorderRadius.circular(34),
                              ),
                            ),
                          ),
                        ),
                      Material(
                        type: MaterialType.transparency,
                        // Follows the account: Regular after an upgrade.
                        child: ListenableBuilder(
                          listenable: widget.account,
                          builder: (context, _) => ListView(
                            controller: scroll,
                            padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                            children: [
                              Center(
                                child: Container(
                                  width: PNSize.grabberW,
                                  height: PNSize.grabberH,
                                  margin: const EdgeInsets.only(bottom: PNSpace.x4),
                                  decoration: BoxDecoration(color: c.grabber, borderRadius: BorderRadius.circular(99)),
                                ),
                              ),
                              if (widget.noAccount case final open?)
                                ..._noAccount(context, open)
                              else ...[
                                ..._medium(context),
                                const SizedBox(height: PNSpace.x6),
                                ..._large(context),
                              ],
                            ],
                          ),
                        ),
                      ),
                      // In-sheet copy feedback.
                      Positioned(
                        top: 28,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          child: Center(
                            child: AnimatedSwitcher(
                              duration: PNMotion.fast,
                              child: _copied == null
                                  ? const SizedBox.shrink()
                                  : PNNativeGlass(
                                      key: ValueKey(_copied),
                                      height: 36,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 16),
                                        child: Center(
                                          widthFactor: 1,
                                          child: Text(
                                            _copied!,
                                            style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Stage 0 / 0.x: no account details, limits or upgrade yet.
  List<Widget> _noAccount(BuildContext context, ({String label, VoidCallback onTap}) open) {
    final c = context.pn.colors;
    return [
      Align(
        alignment: Alignment.centerRight,
        child: _GlassIconButton(icon: PNGlyph.close, label: 'Close', size: 32, onTap: _close),
      ),
      const SizedBox(height: PNSpace.x4),
      Text(
        'You don’t have an account yet',
        textAlign: TextAlign.center,
        style: PNTypography.title.copyWith(color: c.textPrimary),
      ),
      const SizedBox(height: PNSpace.x6),
      PNButton(label: open.label, size: PNButtonSize.lg, expand: true, onPressed: () => _closeThen(open.onTap)),
    ];
  }

  List<Widget> _medium(BuildContext context) {
    final c = context.pn.colors;
    final a = widget.account;
    return [
      Row(
        children: [
          // SME accounts have no tiers: no chip in business.
          if (!inBusiness) _TierChip(simplified: a.simplified, onUpgrade: _upgrade),
          const Spacer(),
          _GlassIconButton(icon: PNGlyph.close, label: 'Close', size: 32, onTap: _close),
        ],
      ),
      const SizedBox(height: PNSpace.x5),
      Text('Available balance', style: PNTypography.label.copyWith(color: c.textSecondary)),
      const SizedBox(height: 4),
      Row(
        children: [
          Expanded(
            child: AnimatedSwitcher(
              duration: PNMotion.fast,
              child: Align(
                key: ValueKey(_shown),
                alignment: Alignment.centerLeft,
                child: PNAmount(a.balance, hidden: !_shown),
              ),
            ),
          ),
          PNIconButton(
            icon: _shown ? PNGlyph.eyeOff : PNGlyph.eye,
            semanticLabel: _shown ? 'Hide balance' : 'Show balance',
            onPressed: () {
              _peekTimer?.cancel();
              setState(() => _shown = !_shown);
            },
          ),
        ],
      ),
      const SizedBox(height: PNSpace.x5),
      Row(
        children: [
          Expanded(
            child: _QuickAction(
              icon: PNGlyph.copy,
              title: 'A/C no.',
              subtitle: a.maskedNo,
              semanticLabel: 'Copy account number',
              onTap: () => _copy(a.accountNo.replaceAll(' ', ''), message: 'Account number copied'),
            ),
          ),
          const SizedBox(width: PNSpace.x2_5),
          Expanded(
            child: _QuickAction(
              icon: PNGlyph.fileText,
              title: 'Statement',
              subtitle: 'This month',
              semanticLabel: 'Statement',
              onTap: () => widget.toast('Opening statement'),
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _large(BuildContext context) {
    final c = context.pn.colors;
    final a = widget.account;
    return [
      // 1 · Your QR, with the details to receive money from any bank or MFS
      _SectionTitle('Your QR'),
      _SheetCard(
        child: Column(
          children: [
            // The same card as My QR, so it reads the same everywhere.
            MyQrCard(name: a.name, last4: a.last4, payload: a.payLink()),
            const SizedBox(height: PNSpace.x3),
            for (final d in a.receiveDetails) _DetailRow(label: d.label, value: d.value),
            const SizedBox(height: PNSpace.x2),
            Divider(height: 1, color: c.divider),
            const SizedBox(height: PNSpace.x3),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _RoundAction(icon: PNGlyph.share, label: 'Share', onTap: () => _share(a.payLink())),
                _RoundAction(
                  icon: PNGlyph.download,
                  label: 'Save',
                  onTap: () => widget.toast('Saving to Photos isn’t available yet'),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: PNSpace.x6),

      // 2 · Account limits
      _SectionTitle('Account limits'),
      _SheetCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _LimitRow(label: 'Daily transfer', used: a.dailyUsed, limit: a.dailyLimit),
            const SizedBox(height: PNSpace.x4),
            _LimitRow(label: 'Monthly transfer', used: a.monthlyUsed, limit: a.monthlyLimit),
            const SizedBox(height: PNSpace.x3),
            if (a.simplified) ...[
              Divider(height: 1, color: c.divider),
              PNPressable(
                onTap: _upgrade,
                scale: .98,
                semanticLabel: 'Increase limits with Full KYC',
                child: SizedBox(
                  height: 48,
                  child: Row(
                    children: [
                      PNIcon(PNGlyph.sparkles, size: 18, color: c.textPrimary),
                      const SizedBox(width: 6),
                      Text('Increase limits', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                      const Spacer(),
                      Text('Full KYC', style: PNTypography.caption1Semi.copyWith(color: c.link)),
                      PNIcon(PNGlyph.chevronRight, size: 16, color: c.link),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      // 3 · Add money
      if (widget.showAddMoney) ...[
        const SizedBox(height: PNSpace.x6),
        _SectionTitle('Add money'),
        _SheetCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              // The first two open Add Money part-way in; salary is its own feature.
              _NavRow(label: 'From card', onTap: () => _addMoney('From card', AddMoneyStart.primeNumber)),
              _NavRow(label: 'bKash / Nagad', onTap: () => _addMoney('bKash / Nagad', AddMoneyStart.other)),
              _NavRow(
                label: 'Salary into this account',
                last: true,
                onTap: () => widget.toast('Salary into this account'),
              ),
            ],
          ),
        ),
      ],
    ];
  }
}

class _TierChip extends StatelessWidget {
  const _TierChip({required this.simplified, required this.onUpgrade});

  final bool simplified;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final style = PNTypography.caption1Semi.copyWith(letterSpacing: 0);
    return PNPressable(
      onTap: simplified ? onUpgrade : null,
      scale: .95,
      semanticLabel: simplified ? 'Simplified account. Upgrade' : 'Regular account',
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: c.tintFill, borderRadius: BorderRadius.circular(PNRadius.full)),
        child: Center(
          widthFactor: 1,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: simplified ? 'Simplified' : 'Regular',
                  style: TextStyle(color: c.textPrimary),
                ),
                if (simplified)
                  TextSpan(
                    text: ' · Upgrade',
                    style: TextStyle(color: c.link),
                  ),
              ],
            ),
            style: style,
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.semanticLabel,
  });

  final PNGlyph icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .96,
      semanticLabel: semanticLabel,
      child: Container(
        height: 92,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.groupFill,
          borderRadius: BorderRadius.circular(PNRadius.lg),
          border: Border.all(color: c.groupBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PNIcon(icon, size: 22, color: c.textPrimary),
            const Spacer(),
            Text(title, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, letterSpacing: 0)),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.caption2.copyWith(color: c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Sheet building blocks ─────────────────────────

/// Content card inside the sheet: subtle tint (~7% white), 1px 10% border, r24.
class _SheetCard extends StatelessWidget {
  const _SheetCard({required this.child, this.padding = const EdgeInsets.all(PNSpace.x4)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: .07) : Colors.white.withValues(alpha: .7),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: dark ? Colors.white.withValues(alpha: .1) : Colors.black.withValues(alpha: .06)),
      ),
      child: child,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: PNSpace.x2_5),
      child: Text(title, style: PNTypography.title.copyWith(color: c.textPrimary)),
    );
  }
}

/// Muted label on the left, value on the right.
class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(label, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
          const SizedBox(width: PNSpace.x3),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, letterSpacing: 0),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  const _NavRow({required this.label, required this.onTap, this.last = false});

  final String label;
  final VoidCallback onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .99,
      semanticLabel: label,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: c.divider)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(label, style: PNTypography.bodyMedium.copyWith(color: c.textPrimary)),
            ),
            PNIcon(PNGlyph.chevronRight, size: 18, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// "৳12,500 of ৳50,000" + 6pt bar: green, amber from 80% used.
class _LimitRow extends StatelessWidget {
  const _LimitRow({required this.label, required this.used, required this.limit});

  final String label;
  final double used;
  final double limit;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final f = limit <= 0 ? 0.0 : (used / limit).clamp(0.0, 1.0);
    final bar = f >= .8 ? const Color(0xFFF5A524) : PNPalette.successA;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: PNTypography.label.copyWith(color: c.textSecondary)),
            ),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '৳${pnTaka(used, decimals: false, symbol: false)}',
                    style: TextStyle(color: c.textPrimary),
                  ),
                  TextSpan(text: ' of ৳${pnTaka(limit, decimals: false, symbol: false)}'),
                ],
              ),
              style: PNTypography.caption1Semi.copyWith(color: c.textSecondary, letterSpacing: 0),
            ),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, box) => Container(
            height: 6,
            width: box.maxWidth,
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: c.isDark ? Colors.white.withValues(alpha: .1) : const Color(0x14000000),
              borderRadius: BorderRadius.circular(3),
            ),
            child: Container(
              width: box.maxWidth * f,
              height: 6,
              decoration: BoxDecoration(color: bar, borderRadius: BorderRadius.circular(3)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Liquid Glass round icon button (copy, close).
class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({required this.icon, required this.label, required this.size, required this.onTap});

  final PNGlyph icon;
  final String label;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .9,
      semanticLabel: label,
      child: PNNativeGlass(
        width: size,
        height: size,
        interactive: true,
        child: Center(
          child: PNIcon(icon, size: size * .46, color: c.textPrimary),
        ),
      ),
    );
  }
}

/// 44pt round glass action with a caption (QR Share / Save / Copy link).
class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.icon, required this.label, required this.onTap});

  final PNGlyph icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .92,
      semanticLabel: label,
      child: Column(
        children: [
          PNNativeGlass(
            width: 44,
            height: 44,
            interactive: true,
            child: Center(child: PNIcon(icon, size: 20, color: c.textPrimary)),
          ),
          const SizedBox(height: 4),
          Text(label, style: PNTypography.caption2Medium.copyWith(color: c.textSecondary)),
        ],
      ),
    );
  }
}

/// QR on a solid white tile (r22, never glass, so it always scans), brand mark centred,
/// high error correction.
class ReceiveQr extends StatelessWidget {
  const ReceiveQr({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 184,
      height: 184,
      padding: const EdgeInsets.all(6),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
      child: Semantics(
        label: 'Your ${Brand.app} QR code',
        image: true,
        child: Image.asset('assets/account/receive_qr.png', filterQuality: FilterQuality.none),
      ),
    );
  }
}
