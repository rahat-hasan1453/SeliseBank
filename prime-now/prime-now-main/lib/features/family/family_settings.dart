import 'package:flutter/material.dart';

import '../../design_system/design_system.dart';
import '../card/card_flows.dart' show CardFlowKind, CardHost, openCardFlow;
import '../card/card_state.dart';

import '../onboarding/onboarding_ui.dart' show ChoiceList, InfoLines;
import '../settings/security_screen.dart' show showMpinCheck;
import '../settings/settings_screen.dart' show SettingsGroup, SettingsInnerPage, SettingsRow;
import '../transfer/flow_ui.dart' show AmountEntry, popIfCurrent;
import 'family_data.dart';
import 'family_kid_card.dart';
import 'family_task_sheet.dart' show SheetTop;
import 'family_ui.dart';
import '../../brand/brand_config.dart';

/// A child's settings: their card, their limits, and when they need the
/// parent's OK. Anything that gives the child more freedom asks for the
/// parent's mPIN; tightening is instant.
class KidSettingsPage extends StatefulWidget {
  const KidSettingsPage({super.key, required this.host, required this.kid});
  final FamilyHost host;
  final Kid kid;

  @override
  State<KidSettingsPage> createState() => _KidSettingsPageState();
}

class _KidSettingsPageState extends State<KidSettingsPage> {
  Kid get _k => widget.kid;
  KidSettings get _s => widget.host.family.settingsOf(_k);

  void _toast(String m) => showPNToast(context, m);

  /// The parent's mPIN, for anything that loosens control.
  Future<bool> _mpin(String line) async =>
      await showMpinCheck(context, scrimAlpha: .5, line: line, glyph: PNGlyph.shield, color: PNPalette.lilac) == true;

  /// Applies [change]: loosening asks for the mPIN first; tightening is instant.
  Future<void> _apply({required bool loosens, required String why, required VoidCallback change}) async {
    if (loosens && !await _mpin(why)) return;
    if (!mounted) return;
    setState(change);
    widget.host.family.changed();
    _toast('Saved');
  }

  // ── Card ──

  late final _card = CardController(
    status: CardStatus.active,
    number: '5293 6051 0158 ${_k.account}',
    holder: _k.name.toUpperCase(),
  );

  /// The card controller follows the settings: blocked here is blocked there.
  void _syncCard() => _card.status = _s.card == KidCard.blocked ? CardStatus.blocked : CardStatus.active;

  CardHost get _cardHost {
    _syncCard();
    return CardHost(
      card: _card,
      account: widget.host.account,
      profile: widget.host.profile,
      onAddMoney: widget.host.onAddMoney,
      owner: _k.name,
    );
  }

  Future<void> _block() async {
    final blocked = _s.card == KidCard.blocked;
    final yes = await showPNAlert(
      context,
      title: blocked ? 'Unblock ${_k.possessive} card?' : 'Block ${_k.possessive} card?',
      message: blocked
          ? 'Shops, ATMs and online payments work again right away.'
          : 'Shops, ATMs and online payments stop until you unblock it.',
      confirmLabel: blocked ? 'Unblock' : 'Block',
      cancelLabel: 'Not now',
      destructive: !blocked,
      stacked: true,
    );
    if (yes != true || !mounted) return;
    await _apply(
      loosens: blocked,
      why: 'To unblock ${_k.possessive} card',
      change: () => _s.card = blocked ? KidCard.active : KidCard.blocked,
    );
  }

  void _cardInfo() {
    _syncCard();
    final blocked = _card.stopped;
    _card.revealed = !blocked;
    showFamSheet<void>(
      context,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTop('${_k.possessive} card'),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (_, box) => KidCardArt(width: box.maxWidth, blocked: blocked),
          ),
          const SizedBox(height: 12),
          KidCardDetails(card: _card, revealed: !blocked),
          const SizedBox(height: 12),
          Text(
            blocked
                ? 'Blocked. Unblock it to see the details and use it again.'
                : 'The virtual card works online. Only you and ${_k.name} can see these details.',
            textAlign: TextAlign.center,
            style: PNTypography.caption1.copyWith(color: ctx.pn.colors.textSecondary),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  /// Ordering a child's card. Not built yet: a short sheet says what they'd
  /// get. The real order flow plugs in here.
  void _orderCard() {
    showFamSheet<void>(
      context,
      builder: (ctx) {
        final c = ctx.pn.colors;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('A card for ${_k.name}', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
            const SizedBox(height: 14),
            InfoLines([
              (PNGlyph.card, 'Free. A numberless ${Brand.app} debit card.'),
              (PNGlyph.eye, 'The card details live in ${_k.possessive} ${Brand.app} Kids app.'),
              (PNGlyph.shield, 'You set the limits and when ${_k.name} needs your OK.'),
            ]),
            const SizedBox(height: 14),
            Text(
              'Ordering is coming soon.',
              textAlign: TextAlign.center,
              style: PNTypography.caption1.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 12),
            PNButton(label: 'Got it', expand: true, onPressed: () => popIfCurrent(ctx)),
          ],
        );
      },
    );
  }

  /// No card yet: an outlined card shape, a line and Order a card.
  Widget _noCard() {
    final c = context.pn.colors;
    return SettingsGroup(
      label: 'Card',
      rows: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 84,
                    height: 54,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white.withValues(alpha: .35), width: 1.2),
                    ),
                    child: Center(child: PNIcon(PNGlyph.card, size: 20, color: c.textSecondary)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      '${_k.name} doesn’t have a card yet',
                      style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              PNButton(label: 'Order a card', expand: true, onPressed: _orderCard),
            ],
          ),
        ),
      ],
    );
  }

  Widget _cardGroup() {
    final c = context.pn.colors;
    if (!_s.hasCard) return _noCard();
    final blocked = _s.card == KidCard.blocked;
    Widget round(PNGlyph g, String label, VoidCallback? onTap) => PNPressable(
      onTap: onTap,
      scale: .92,
      semanticLabel: onTap == null ? '$label, not available while blocked' : label,
      child: Opacity(
        opacity: onTap == null ? .4 : 1,
        child: SizedBox(
          width: 76,
          child: Column(
            children: [
              PNNativeGlass(
                width: 50,
                height: 50,
                interactive: true,
                child: Center(child: PNIcon(g, size: 21, color: c.textPrimary)),
              ),
              const SizedBox(height: 6),
              Text(label, style: PNTypography.caption2Medium.copyWith(color: c.textPrimary)),
            ],
          ),
        ),
      ),
    );
    return SettingsGroup(
      label: 'Card',
      rows: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  // The kids' card art (chip and Mastercard are in the art).
                  KidCardArt(width: 84, blocked: blocked, overlays: false),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_k.possessive} card',
                          style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15.5),
                        ),
                        Text(
                          'Debit card •• ${_k.account}',
                          style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.white.withValues(alpha: .42)),
                          ),
                          child: Text(
                            blocked ? 'Blocked' : 'Active',
                            style: PNTypography.chip.copyWith(
                              color: blocked ? PNPalette.dangerDarkText : PNPalette.neon,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
              const SizedBox(height: 14),
              // Spaced evenly, so a fourth button keeps them balanced.
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  round(PNGlyph.ban, blocked ? 'Unblock' : 'Block', _block),
                  // No new PIN while it's blocked.
                  round(
                    PNGlyph.key,
                    'Card PIN',
                    blocked ? null : () => openCardFlow(context, _cardHost, CardFlowKind.changePin),
                  ),
                  round(PNGlyph.eye, 'Card Info', _cardInfo),
                ],
              ),
            ],
          ),
        ),
        SettingsRow(
          glyph: PNGlyph.globe,
          title: 'Online payments',
          line: 'Websites and apps',
          switchValue: _s.online,
          onSwitch: (v) =>
              _apply(loosens: v, why: 'To turn on ${_k.possessive} online payments', change: () => _s.online = v),
        ),
      ],
    );
  }

  // ── Limits ──

  Future<int?> _amountSheet({required String title, required String used, required int now, int? max}) =>
      showFamSheet<int>(
        context,
        builder: (ctx) {
          final c = ctx.pn.colors;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                textAlign: TextAlign.center,
                style: PNTypography.titleL.copyWith(color: c.textPrimary),
              ),
              const SizedBox(height: 2),
              Text(
                used,
                textAlign: TextAlign.center,
                style: PNTypography.caption1.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: 10),
              AmountEntry(
                key: const ValueKey('limit-amount'),
                balance: 0,
                initial: now,
                quick: const [],
                line: (v) => max != null && v > max
                    ? (text: 'The bank allows up to ${tk(max)}', warn: true)
                    : (text: 'Now ${tk(now)}${max == null ? '' : ' · bank maximum ${tk(max)}'}', warn: false),
                onContinue: (v) => popIfCurrent(ctx, v),
              ),
            ],
          );
        },
      );

  Future<void> _limit({required bool atm}) async {
    final now = atm ? _s.atmLimit : _s.spendLimit;
    final used = atm ? _s.atmUsed : _s.spendUsed;
    final v = await _amountSheet(
      title: atm ? 'Monthly ATM limit' : 'Weekly spending limit',
      used: '${tk(used)} used so far',
      now: now,
      max: bankMaxLimit,
    );
    if (v == null || v == now || !mounted) return;
    await _apply(
      loosens: v > now,
      why: 'To raise ${_k.possessive} limit',
      change: () => atm ? _s.atmLimit = v : _s.spendLimit = v,
    );
  }

  Widget _limitRow({required bool atm}) {
    final c = context.pn.colors;
    final limit = atm ? _s.atmLimit : _s.spendLimit;
    final used = atm ? _s.atmUsed : _s.spendUsed;
    final left = (limit - used).clamp(0, limit);
    return PNPressable(
      onTap: () => _limit(atm: atm),
      scale: .99,
      semanticLabel: '${atm ? 'Monthly ATM limit' : 'Weekly spending limit'}, ${tk(limit)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    atm ? 'Monthly ATM limit' : 'Weekly spending limit',
                    style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                  ),
                ),
                Text(tk(limit), style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                const SizedBox(width: 4),
                PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
              ],
            ),
            const SizedBox(height: 10),
            FamBar(value: limit == 0 ? 1 : used / limit, color: famRing),
            const SizedBox(height: 8),
            Text(
              _s.hasCard
                  ? '${_k.name} has used ${tk(used)} this ${atm ? 'month' : 'week'} · ${tk(left)} left'
                  : '${_k.name} has spent ${tk(used)} by QR this week · ${tk(left)} left',
              style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
            ),
          ],
        ),
      ),
    );
  }

  // ── When does X need your OK? ──

  Future<T?> _choose<T>(String title, List<({T value, String title, String? line, String? tag})> items, T current) =>
      showFamSheet<T>(
        context,
        builder: (ctx) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: PNTypography.titleL.copyWith(color: ctx.pn.colors.textPrimary)),
            const SizedBox(height: 14),
            ChoiceList<T>(items: items, current: current, onPick: (v) => popIfCurrent(ctx, v)),
            const SizedBox(height: 8),
          ],
        ),
      );

  String get _payText => switch (_s.pay) {
    PayAsk.always => 'Ask me every time',
    PayAsk.over => 'Ask me over ${tk(_s.payOver)}',
    PayAsk.never => 'Never ask me',
  };

  /// Without a card, a child only pays by QR.
  String get _payTitle => _s.hasCard ? 'Card and QR payments' : 'QR payments';

  Future<void> _payments() async {
    final v = await _choose<PayAsk>(_payTitle, [
      (value: PayAsk.always, title: 'Ask me every time', line: null, tag: null),
      (value: PayAsk.over, title: 'Ask me over an amount', line: 'Now ${tk(_s.payOver)}', tag: null),
      (value: PayAsk.never, title: 'Never ask me', line: 'Up to their limits', tag: null),
    ], _s.pay);
    if (v == null || !mounted) return;
    var over = _s.payOver;
    if (v == PayAsk.over) {
      final a = await _amountSheet(
        title: 'Ask me over',
        used: '${_s.hasCard ? 'Payments' : 'QR payments'} above this need your OK',
        now: _s.payOver,
      );
      if (a == null || !mounted) return;
      over = a;
    }
    final loosens = v.index > _s.pay.index || (v == PayAsk.over && _s.pay == PayAsk.over && over > _s.payOver);
    if (v == _s.pay && over == _s.payOver) return;
    await _apply(
      loosens: loosens,
      why: 'To ask less often',
      change: () {
        _s.pay = v;
        _s.payOver = over;
      },
    );
  }

  Future<void> _yesNo({
    required String title,
    required bool current,
    required String ask,
    required String askLine,
    required String let,
    required String letLine,
    required void Function(bool) set,
  }) async {
    final v = await _choose<bool>(title, [
      (value: true, title: ask, line: askLine, tag: null),
      (value: false, title: let, line: letLine, tag: null),
    ], current);
    if (v == null || v == current || !mounted) return;
    await _apply(loosens: !v, why: 'To ask less often', change: () => set(v));
  }

  /// Smaller rewards than the amount are approved straight away.
  Future<void> _lessonRewards() async {
    final v = await _choose<BorrowAsk>('Lesson rewards they ask for', [
      (value: BorrowAsk.always, title: 'Ask me every time', line: null, tag: null),
      (
        value: BorrowAsk.over,
        title: 'Ask me over an amount',
        line: 'Smaller ones are approved straight away',
        tag: null,
      ),
    ], _s.lessonAsk);
    if (v == null || !mounted) return;
    var over = _s.lessonOver;
    if (v == BorrowAsk.over) {
      final a = await _amountSheet(title: 'Ask me over', used: 'Rewards above this need your OK', now: _s.lessonOver);
      if (a == null || !mounted) return;
      over = a;
    }
    if (v == _s.lessonAsk && over == _s.lessonOver) return;
    final raised = v == BorrowAsk.over && _s.lessonAsk == BorrowAsk.over && over > _s.lessonOver;
    await _apply(
      loosens: v.index > _s.lessonAsk.index || raised,
      why: 'To ask less often',
      change: () {
        _s.lessonAsk = v;
        _s.lessonOver = over;
      },
    );
  }

  Future<void> _borrowing() async {
    final v = await _choose<BorrowAsk>('Borrowing money', [
      (value: BorrowAsk.always, title: 'Ask me every time', line: null, tag: null),
      (value: BorrowAsk.over, title: 'Ask me over an amount', line: 'Now ${tk(_s.borrowOver)}', tag: null),
    ], _s.borrow);
    if (v == null || !mounted) return;
    var over = _s.borrowOver;
    if (v == BorrowAsk.over) {
      final a = await _amountSheet(
        title: 'Ask me over',
        used: 'Borrowing above this needs your OK',
        now: _s.borrowOver,
      );
      if (a == null || !mounted) return;
      over = a;
    }
    if (v == _s.borrow && over == _s.borrowOver) return;
    final raised = v == BorrowAsk.over && _s.borrow == BorrowAsk.over && over > _s.borrowOver;
    final loosens = v.index > _s.borrow.index || raised;
    await _apply(
      loosens: loosens,
      why: 'To ask less often',
      change: () {
        _s.borrow = v;
        _s.borrowOver = over;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return SettingsInnerPage(
      title: _k.possessive,
      accent: ' Settings',
      children: [
        _cardGroup(),
        SettingsGroup(label: 'Limits', rows: [_limitRow(atm: false), if (s.hasCard) _limitRow(atm: true)]),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: InfoLines([
            (
              PNGlyph.info,
              'You choose ${_k.possessive} limits. The bank allows up to ${tk(bankMaxLimit)} for under-18 accounts.',
            ),
          ]),
        ),
        SettingsGroup(
          label: 'When does ${_k.name} need your OK?',
          rows: [
            SettingsRow(glyph: PNGlyph.qrCode, title: _payTitle, line: _payText, onTap: _payments),
            SettingsRow(
              glyph: PNGlyph.checkCircle,
              title: 'Finished tasks',
              line: s.approveTasks ? 'I check, then pay' : 'Pay as soon as done',
              onTap: () => _yesNo(
                title: 'Finished tasks',
                current: s.approveTasks,
                ask: 'I check, then pay',
                askLine: 'You see their ticks and photos first',
                let: 'Pay as soon as done',
                letLine: 'The reward leaves your account when they tap done',
                set: (v) => s.approveTasks = v,
              ),
            ),
            SettingsRow(
              glyph: PNGlyph.target,
              title: 'Starting a new goal',
              line: s.askGoals ? 'Ask me every time' : 'Never ask me',
              onTap: () => _yesNo(
                title: 'Starting a new goal',
                current: s.askGoals,
                ask: 'Ask me every time',
                askLine: 'You see their plan before it starts',
                let: 'Never ask me',
                letLine: 'Their goal starts straight away',
                set: (v) => s.askGoals = v,
              ),
            ),
            SettingsRow(
              glyph: PNGlyph.plus,
              title: 'Adding money to a goal',
              line: s.askTopUp ? 'Ask me every time' : 'Never ask me',
              onTap: () => _yesNo(
                title: 'Adding money to a goal',
                current: s.askTopUp,
                ask: 'Ask me every time',
                askLine: 'You OK each top-up',
                let: 'Never ask me',
                letLine: 'From their own balance, it just goes in',
                set: (v) => s.askTopUp = v,
              ),
            ),
            SettingsRow(
              glyph: PNGlyph.request,
              title: 'Borrowing money',
              line: s.borrow == BorrowAsk.always ? 'Ask me every time' : 'Ask me over ${tk(s.borrowOver)}',
              onTap: _borrowing,
            ),
            SettingsRow(
              glyph: PNGlyph.bookOpen,
              title: 'Lesson rewards they ask for',
              line: s.lessonAsk == BorrowAsk.always ? 'Ask me every time' : 'Ask me over ${tk(s.lessonOver)}',
              onTap: _lessonRewards,
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 14),
          child: InfoLines([
            (PNGlyph.lock, 'Anything that gives ${_k.name} more freedom asks for your mPIN. Tightening is instant.'),
          ]),
        ),
      ],
    );
  }
}
