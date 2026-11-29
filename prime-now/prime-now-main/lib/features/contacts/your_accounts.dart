import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../addmoney/add_money_data.dart';
import '../bills/biller_picker.dart' show BillerLogo;
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../transfer/bank_data.dart' show bankNamed;
import '../transfer/bank_step.dart' show BankLogo;
import '../transfer/transfer_data.dart' show group4, ownBank, primeNow;
import '../transfer/who_step.dart' show TransferLabel;
import '../business/business_mode.dart' show businessLast4, inBusiness;
import '../../brand/brand_config.dart';

/// The customer's own accounts and cards in My Bennys: the "You" card on the
/// list, its page, and one account's details. The same saved list Add Money
/// offers on its first page ([AddMoneyBook]).

const _youGreen = Color(0xFF7BE05A);

/// The You card's glass on the dark skins: a light veil, then the glass.
const _veil = Color(0x33000000);
const _glassTop = Color(0x1FFFFFFF);
const _glassBottom = Color(0x0DFFFFFF);

/// "2 accounts, 2 cards".
String sourcesCount(AddMoneyBook book) {
  String n(int count, String one) => '$count $one${count == 1 ? '' : 's'}';
  final (a, c) = (book.accounts.length, book.cards.length);
  if (a == 0 && c == 0) return 'None saved yet';
  return [if (a > 0) n(a, 'account'), if (c > 0) n(c, 'card')].join(', ');
}

/// The customer's initials, with a small "YOU" badge.
class YouAvatar extends StatelessWidget {
  const YouAvatar({super.key, required this.initials, required this.size});
  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size + 6,
    height: size + 4,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFB9E894),
            border: Border.all(color: Colors.white.withValues(alpha: .55), width: size > 50 ? 2.5 : 2),
          ),
          child: Text(
            initials,
            style: PNTypography.bodySemi.copyWith(color: PNPalette.ink, fontSize: size * .32),
          ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: size > 50 ? 6 : 4, vertical: 1),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: context.pn.colors.accent, width: 1),
            ),
            child: Text(
              'YOU',
              style: PNTypography.caption3Semi.copyWith(
                color: context.pn.colors.accent,
                fontSize: size > 50 ? 10 : 7.5,
                letterSpacing: .4,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// At the top of the list, set apart from people: green-tinted glass, your
/// initials with "YOU", "Prime NOW •• 9621 · 2 accounts, 2 cards".
class YouCard extends StatelessWidget {
  const YouCard({super.key, required this.name, required this.initials, required this.book, required this.onTap});
  final String name;
  final String initials;
  final AddMoneyBook book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    // Business: the business account is "you" here.
    final line = inBusiness ? 'Business account •• $businessLast4' : '${Brand.app} •• 9621 · ${sourcesCount(book)}';
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '$name, you. $line',
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        // Dark: glass with a soft green tint over a light veil (black 20%), so
        // it reads on the bright glow without looking blackened; lighter at
        // the top, like the app's glass cards.
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: c.isDark ? null : _youGreen.withValues(alpha: .18),
          gradient: c.isDark
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.alphaBlend(_youGreen.withValues(alpha: .14), Color.alphaBlend(_glassTop, _veil)),
                    Color.alphaBlend(_youGreen.withValues(alpha: .10), Color.alphaBlend(_glassBottom, _veil)),
                  ],
                )
              : null,
          border: Border.all(color: _youGreen.withValues(alpha: c.isDark ? .75 : .55)),
        ),
        child: Row(
          children: [
            YouAvatar(initials: initials, size: 46),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                  Text(
                    line,
                    style: PNTypography.caption2.copyWith(
                      color: c.isDark ? Colors.white.withValues(alpha: .8) : c.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// An account's or card's mark: the Prime Bank plate, or the card network.
Widget sourceMark(MoneySource s, double size) => s.isCard
    ? BillerLogo(s.brand == 'Mastercard' ? 'MC' : 'VISA', size: size)
    : BankLogo(bank: bankNamed(ownBank)!, size: size);

/// "Account •• 5267" over "Savings · Mariah Khatun".
class YourSourceRow extends StatelessWidget {
  const YourSourceRow({super.key, required this.source, required this.holder, required this.onTap});
  final MoneySource source;
  final String holder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final s = source;
    final sub = [?s.type, holder].join(' · ');
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '${s.shortLine}, $sub',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            sourceMark(s, 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.shortLine, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                  Text(sub, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// Your page: the hero, this account, then your Prime Bank accounts and cards.
class YourAccounts extends StatelessWidget {
  const YourAccounts({
    super.key,
    required this.name,
    required this.initials,
    required this.book,
    required this.onOpen,
    required this.onThisAccount,
  });
  final String name;
  final String initials;
  final AddMoneyBook book;
  final ValueChanged<MoneySource> onOpen;

  /// The account sheet, as on Home.
  final VoidCallback onThisAccount;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final (accounts, cards) = (book.accounts, book.cards);
    Widget group(String label, List<MoneySource> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        TransferLabel(label),
        for (final s in items) YourSourceRow(source: s, holder: name, onTap: () => onOpen(s)),
      ],
    );
    return ListView(
      padding: EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, MediaQuery.paddingOf(context).bottom + 84),
      children: [
        Column(
          children: [
            YouAvatar(initials: initials, size: 76),
            const SizedBox(height: 10),
            Text(name, style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 22, height: 1.2)),
            const SizedBox(height: 2),
            Text(
              'Your accounts and cards',
              style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const TransferLabel('This account'),
        ThisAccount(name: name, onTap: onThisAccount),
        if (accounts.isNotEmpty) group('Your ${Brand.bank} accounts', accounts),
        if (cards.isNotEmpty) group('Your ${Brand.bank} cards', cards),
        if (accounts.isEmpty && cards.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 30),
            child: Text(
              'Add a ${Brand.bank} account or card of yours to add money from it in a few taps.',
              textAlign: TextAlign.center,
              style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.4),
            ),
          ),
      ],
    );
  }
}

/// Your Prime NOW account, the one in this app: the You card's green-tinted
/// glass, so it reads as yours. It opens the account sheet; it can't be removed.
class ThisAccount extends StatelessWidget {
  const ThisAccount({super.key, required this.name, required this.onTap});
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final sub = 'Savings · $name';
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: PNPressable(
        onTap: onTap,
        scale: .98,
        semanticLabel: '${Brand.app} •• 9621, $sub',
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.alphaBlend(_youGreen.withValues(alpha: .14), Color.alphaBlend(_glassTop, _veil)),
                Color.alphaBlend(_youGreen.withValues(alpha: .10), Color.alphaBlend(_glassBottom, _veil)),
              ],
            ),
            border: Border.all(color: _youGreen.withValues(alpha: .75)),
          ),
          child: Row(
            children: [
              BankLogo(bank: bankNamed(primeNow)!, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${Brand.app} •• 9621', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                    Text(sub, style: PNTypography.caption2.copyWith(color: Colors.white.withValues(alpha: .8))),
                  ],
                ),
              ),
              PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

/// What was asked of an account's details.
enum YourSourceAction { addMoney, remove }

/// One of your accounts or cards: its details, "Add money from this
/// account", and "Remove from my accounts" (asked again in an alert).
Future<YourSourceAction?> showYourSource(BuildContext context, MoneySource s, {required String holder}) =>
    showGlassSheet<YourSourceAction>(
      context,
      builder: (_) => _YourSourceSheet(source: s, holder: holder),
    );

class _YourSourceSheet extends StatelessWidget {
  const _YourSourceSheet({required this.source, required this.holder});
  final MoneySource source;
  final String holder;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final s = source;
    final noun = s.isCard ? 'card' : 'account';
    final kind = s.isCard ? (s.type ?? 'card').toLowerCase() : '${(s.type ?? '').toLowerCase()} account'.trim();
    final rows = <(String, String, bool)>[
      if (s.isCard) ...[
        ('Card number', '•••• •••• •••• ${s.last4}', false),
        ('Name on card', s.name, false),
        if (s.type != null) ('Type', s.type!, false),
        if (s.expiry != null) ('Expires', s.expiry!, false),
      ] else ...[
        ('Account number', group4(s.number), true),
        ('Name', s.name, false),
        if (s.branch != null) ('Branch', s.branch!, false),
        if (s.type != null) ('Type', s.type!, false),
      ],
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            sourceMark(s, 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.shortLine, style: PNTypography.titleL.copyWith(color: c.textPrimary)),
                  Text(
                    s.isCard
                        ? 'Your ${Brand.bank} ${s.brand ?? ''} $kind'.replaceAll('  ', ' ')
                        : 'Your ${Brand.bank} $kind',
                    style: PNTypography.caption1.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final (i, (label, value, copy)) in rows.indexed)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              border: i == 0 ? null : Border(top: BorderSide(color: c.textPrimary.withValues(alpha: .1))),
            ),
            child: Row(
              children: [
                Text(label, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
                const Spacer(),
                if (copy)
                  PNPressable(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: s.number));
                      HapticFeedback.lightImpact();
                      showPNToast(context, 'Account number copied');
                    },
                    scale: .95,
                    semanticLabel: 'Copy account number $value',
                    child: Row(
                      children: [
                        Text(value, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13)),
                        const SizedBox(width: 6),
                        PNIcon(PNGlyph.copy, size: 14, color: c.textSecondary),
                      ],
                    ),
                  )
                else
                  Text(value, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13)),
              ],
            ),
          ),
        const SizedBox(height: 12),
        FlowAction(
          label: 'Add money from this $noun',
          onTap: () => Navigator.of(context).pop(YourSourceAction.addMoney),
        ),
        PNPressable(
          onTap: () async {
            final ok = await showPNAlert(
              context,
              title: 'Remove ${s.shortLine}?',
              message: 'It will no longer be saved as one of your ${noun}s, here or in Add Money.',
              confirmLabel: 'Remove',
              destructive: true,
            );
            if (ok == true && context.mounted) Navigator.of(context).pop(YourSourceAction.remove);
          },
          scale: .97,
          semanticLabel: 'Remove from my accounts',
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Remove from my accounts',
              textAlign: TextAlign.center,
              style: PNTypography.caption1Semi.copyWith(color: c.danger, fontSize: 14),
            ),
          ),
        ),
      ],
    );
  }
}

/// The sheet's one primary action: the primary button, full width.
class FlowAction extends StatelessWidget {
  const FlowAction({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNButton(label: label, expand: true, size: PNButtonSize.lg, onPressed: onTap);
}
