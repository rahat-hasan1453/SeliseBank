import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../contacts/bennys_save.dart' show favoriteFromReceipt;
import '../contacts/contacts_data.dart' show AccountKind, ContactAccount;
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../transfer/done_step.dart';
import '../transfer/flow_ui.dart';
import '../transfer/pin_sheet.dart';
import '../transfer/transfer_flow.dart' show receiptDateTime;
import '../transfer/transfer_keypad.dart';
import '../transfer/who_step.dart' show transferMatch;
import '../bills/otp_sheet.dart';
import 'topup_data.dart';
import 'topup_history.dart';
import 'topup_flow.dart';
import 'topup_who.dart';
import '../dashboard/data/latest_release.dart' show inLatest, latestRecord;
import '../transactions/data/transactions.dart' show TxnCategory;
import '../../brand/brand_config.dart';

/// Mobile top-up, in Transfer's conversational style: who, the operator
/// (detected from the number, changeable), prepaid or postpaid (once per
/// number), an amount or a pack, review, PIN (and OTP when needed), done.
/// Options sit under the question; the bottom panel holds the keypad and
/// primary buttons.
class TopUpScreen extends StatefulWidget {
  const TopUpScreen({
    super.key,
    this.favorites = mockTopUpFavorites,
    this.recent = mockTopUpRecent,
    this.directory = const MockTopUpDirectory(),
    this.contacts = const MockContacts(),
    this.memory,
    this.to,
    this.scope,
    this.fromName = 'Mariah Khatun',
    this.fromAccount = '290122309621',
    this.amount,
    this.pack,
    this.startAt = TopUpStart.auto,
    this.history,
  });

  /// From the Home widget: with [to], the amount or pack already chosen, so
  /// the flow opens on the review (the PIN still follows).
  final int? amount;
  final Pack? pack;

  /// Where to open: the review once [to] and what to add are known, or the
  /// amount or packs step, or "Who?" with the field focused.
  final TopUpStart startAt;

  /// Where a paid top-up is recorded (the widget's history).
  final TopUpHistory? history;

  /// The account the money leaves (holder and number), for the receipt.
  final String fromName;
  final String fromAccount;

  final List<TopUpPerson> favorites;
  final List<TopUpPerson> recent;
  final TopUpDirectory directory;
  final ContactsSource contacts;
  final Map<String, KnownNumber>? memory;

  /// Opens with this person's number already pinned (from My Bennys).
  final TopUpPerson? to;

  /// Opened from a contact's page: starts on one of their top-up numbers,
  /// and the recipient can only change to another of them.
  final FlowScope<TopUpPerson>? scope;

  @override
  State<TopUpScreen> createState() => _TopUpScreenState();
}

class _TopUpScreenState extends State<TopUpScreen> {
  /// "+": the New number page is showing (‹ in the header).
  bool _newEntry = false;

  late final _favorites = [...widget.favorites];
  late final TopUpFlow _flow = TopUpFlow(memory: widget.memory, favorites: _favorites);
  final _packs = <Operator, Future<List<Pack>>>{};
  int? _validity; // pack filter: null = All
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    final to = widget.scope?.options[widget.scope!.initial].value ?? widget.to;
    if (to != null) _flow.pickPerson(to);
    if (to != null && _flow.type != null) {
      if (widget.pack case final p?) {
        _flow.choosePack(p);
      } else if (widget.amount case final a?) {
        _flow
          ..setDraft(a)
          ..confirmAmount();
      } else if (widget.startAt == TopUpStart.packs && _flow.tabEnabled(PackKind.internet)) {
        _flow.setTab(PackKind.internet);
      }
    }
  }

  late int _scoped = widget.scope?.initial ?? 0;
  bool _choosingAccount = false;

  /// Another of the contact's numbers. The amount and note stay; a pack
  /// stays only on the same operator.
  void _pickScoped(int i) {
    HapticFeedback.selectionClick();
    final f = _flow;
    setState(() {
      _choosingAccount = false;
      if (i == _scoped) return;
      _scoped = i;
      final (amount, pack, note, tab, operator) = (f.amount, f.pack, f.note, f.tab, f.operator);
      f.pickPerson(widget.scope!.options[i].value);
      f
        ..amount = amount
        ..note = note;
      if (f.operator == operator) {
        f
          ..pack = pack
          ..tab = tab;
      }
    });
  }

  @override
  void dispose() {
    _flow.dispose();
    super.dispose();
  }

  String _taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');

  Future<void> _pay() async {
    final ok = await showPinSheet(context, amount: _flow.total);
    if (ok != true || !mounted) return;
    if (_flow.otpRequired) {
      final otp = await showOtpSheet(context);
      if (otp != true || !mounted) return;
    }
    HapticFeedback.heavyImpact();
    _flow.markPaid();
    (widget.history ?? topUpHistory).add(
      TopUpRecord(number: _flow.number!, price: _flow.total, at: _flow.paidAt!, packId: _flow.pack?.id),
    );
    if (inLatest) {
      latestRecord(
        name: _flow.isMe ? 'My number' : _flow.name ?? _flow.number!,
        channel: 'Top Up',
        category: TxnCategory.topUp,
        amount: _flow.total.toDouble(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Scaffold(
      backgroundColor: c.canvas,
      resizeToAvoidBottomInset: true,
      body: Stack(
        children: [
          const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
          SafeArea(
            bottom: false,
            child: ListenableBuilder(
              listenable: _flow,
              builder: (context, _) {
                final step = _flow.step;
                final panel = _panel(context);
                return Column(
                  children: [
                    // New number is a page in place: ‹ back to the people, no ✕.
                    FlowHeader(
                      title: 'Top',
                      accent: ' Up',
                      onClose: _newEntry && step == TopUpSteps.who ? null : () => Navigator.of(context).maybePop(),
                      onBack: _newEntry && step == TopUpSteps.who ? () => setState(() => _newEntry = false) : null,
                    ),
                    if (_choosingAccount && step != TopUpSteps.done)
                      Expanded(
                        child: ScopedAccountStep(scope: widget.scope!, selected: _scoped, onPick: _pickScoped),
                      )
                    else if (step == TopUpSteps.who)
                      Expanded(
                        child: TopUpWho(
                          autofocus: widget.startAt == TopUpStart.search,
                          newMode: _newEntry,
                          onNewMode: (v) => setState(() => _newEntry = v),
                          favorites: _favorites,
                          recent: widget.recent,
                          contacts: widget.contacts,
                          onPick: (p) {
                            _saved = false;
                            _flow.pickPerson(p);
                          },
                          onNumber: (n) {
                            _saved = false;
                            _flow.enterNumber(n);
                          },
                        ),
                      )
                    else if (step == TopUpSteps.done)
                      Expanded(child: _success(context))
                    else ...[
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
                          child: _conversation(context),
                        ),
                      ),
                      if (panel != null) FlowPanel(child: panel),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ── Conversation: pinned answers, the question, its options ──

  Widget _toCard() {
    final f = _flow;
    final n = formatMobile(f.number!);
    final person = TopUpPerson(name: f.name ?? n, number: f.number!, color: const Color(0xFFB9A7FF), isMe: f.isMe);
    return PinnedCard(
      key: const ValueKey('to'),
      label: f.isMe ? 'To · My number' : 'To',
      leading: f.name != null || f.isMe
          ? PersonAvatar(person, size: 38)
          : OperatorLogo(f.operator ?? Operator.gp, size: 38),
      value: f.isMe ? n : (f.name ?? n),
      lines: [
        if (f.name != null && !f.isMe) n,
        [f.operator?.label, f.type?.label].nonNulls.join(' · '),
      ],
      confirmed: f.detected && widget.scope == null ? 'Operator detected · tap to change' : null,
      // From a contact the card asks "Which account?" (or nothing, with one number).
      onEdit: widget.scope == null
          ? f.editOperator
          : widget.scope!.canChange
          ? () => setState(() => _choosingAccount = true)
          : null,
    );
  }

  Widget _conversation(BuildContext context) {
    final f = _flow;
    final step = f.step;
    final cards = <Widget>[
      _toCard(),
      if (step != TopUpSteps.what && f.amount != null)
        PinnedCard(
          key: const ValueKey('amount'),
          label: 'Amount',
          leading: const GlyphAvatar(PNGlyph.zap),
          value: _taka(f.amount!),
          onEdit: f.editWhat,
        ),
      if (step != TopUpSteps.what && f.pack != null)
        PinnedCard(
          key: const ValueKey('pack'),
          label: f.pack!.kindLabel,
          leading: const GlyphAvatar(PNGlyph.wifi),
          value: '${f.pack!.title} · ${f.pack!.validity} · ${_taka(f.pack!.price)}',
          onEdit: f.editWhat,
        ),
    ];
    final (q, sub) = switch (step) {
      TopUpSteps.operator => ('Which operator?', 'We guessed from the number. Change it if they switched.'),
      TopUpSteps.type => ('Prepaid or postpaid?', 'We’ll remember this for ${formatMobile(f.number!)}.'),
      TopUpSteps.what => ('What do you want to add?', null),
      _ => ('Ready to top up', null),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: 8), child: card),
        const SizedBox(height: 14),
        FlowQuestion(key: ValueKey(step), title: q, subtitle: sub),
        const SizedBox(height: 16),
        switch (step) {
          TopUpSteps.operator => _operatorGrid(),
          TopUpSteps.type => _typeTiles(),
          TopUpSteps.what => _what(context),
          _ => _reviewExtras(context),
        },
      ],
    );
  }

  Widget _operatorGrid() {
    final f = _flow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Grid(
          columns: 3,
          children: [
            for (final o in Operator.values)
              _Tile(
                selected: o == f.operator,
                semanticLabel: o.label,
                onTap: () => f.setOperator(o),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    OperatorLogo(o, size: 40),
                    const SizedBox(height: 8),
                    _TileText(o.label, selected: o == f.operator, small: true),
                  ],
                ),
              ),
          ],
        ),
        _Link(label: 'Use a different number', onTap: f.startOver),
      ],
    );
  }

  Widget _typeTiles() {
    final f = _flow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final t in f.types)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _Tile(
              selected: false,
              semanticLabel: '${t.label}, ${t.hint}',
              onTap: () {
                HapticFeedback.selectionClick();
                f.setType(t);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _TileText(t.label, selected: false),
                          const SizedBox(height: 2),
                          Text(t.hint, style: PNTypography.caption1.copyWith(color: context.pn.colors.textSecondary)),
                        ],
                      ),
                    ),
                    PNIcon(PNGlyph.chevronRight, size: 18, color: context.pn.colors.textSecondary),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _what(BuildContext context) {
    final c = context.pn.colors;
    final f = _flow;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Segmented(flow: f, onChanged: () => _validity = null),
        if (!(f.type?.packs ?? true)) ...[
          const SizedBox(height: 8),
          Text('Packs are for prepaid numbers only', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        ],
        const SizedBox(height: 12),
        if (f.tab == PackKind.amount) _amount(context) else _packList(context),
      ],
    );
  }

  Widget _amount(BuildContext context) {
    final c = context.pn.colors;
    final f = _flow;
    final last = f.lastAmount;
    final issue = f.draftIssue;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Text(
            _taka(f.draftValue),
            style: PNTypography.amountXL.copyWith(
              color: f.draftValue == 0 ? c.textSecondary : (issue != null ? flowAmber : c.textPrimary),
              fontSize: 38,
            ),
          ),
        ),
        Center(
          child: Text(
            issue ?? '${_taka(f.range.min)} to ${_taka(f.range.max)}',
            style: PNTypography.caption1.copyWith(color: issue != null ? flowAmber : c.textSecondary),
          ),
        ),
        const SizedBox(height: 12),
        _Grid(
          columns: 3,
          children: [
            for (final v in TopUpConfig.quickAmounts)
              _Tile(
                minHeight: 50,
                selected: f.draftValue == v,
                semanticLabel: [
                  _taka(v),
                  if (v == last) 'last',
                  if (last == null && v == TopUpConfig.popular) 'popular',
                ].join(', '),
                onTap: () {
                  HapticFeedback.selectionClick();
                  f.setDraft(v);
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _TileText(_taka(v), selected: f.draftValue == v),
                    if (v == last || (last == null && v == TopUpConfig.popular))
                      Text(
                        v == last ? 'Last' : 'Popular',
                        style: PNTypography.caption3Semi.copyWith(
                          color: f.draftValue == v ? Colors.white : transferMatch,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _packList(BuildContext context) {
    final c = context.pn.colors;
    final f = _flow;
    final future = _packs.putIfAbsent(f.operator!, () => widget.directory.packs(f.operator!));
    return FutureBuilder<List<Pack>>(
      future: future,
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.all(30),
            child: Center(child: CircularProgressIndicator.adaptive()),
          );
        }
        final ofKind = snap.data!.where((p) => p.kind == f.tab).toList();
        final filters = validityFilters(ofKind);
        final shown = ofKind.where((p) => _validity == null || p.days == _validity).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(
                children: [
                  for (final v in filters) ...[
                    _FilterChip(
                      label: v == null ? 'All' : (v == 1 ? '1 day' : '$v days'),
                      selected: v == _validity,
                      onTap: () => setState(() => _validity = v),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final p in shown)
              PNPressable(
                onTap: () {
                  HapticFeedback.selectionClick();
                  f.choosePack(p);
                },
                scale: .98,
                semanticLabel: '${p.title}, ${p.validity}, ${_taka(p.price)}',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    p.title,
                                    style: PNTypography.titleL.copyWith(color: c.textPrimary, fontSize: 19),
                                  ),
                                ),
                                if (p.tag != null) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: transferMatch.withValues(alpha: .16),
                                      borderRadius: BorderRadius.circular(99),
                                      border: Border.all(color: transferMatch.withValues(alpha: .5)),
                                    ),
                                    child: Text(
                                      p.tag!,
                                      style: PNTypography.caption3Semi.copyWith(color: transferMatch),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(p.validity, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                          ],
                        ),
                      ),
                      Text(_taka(p.price), style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 17)),
                      const SizedBox(width: 6),
                      PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _reviewExtras(BuildContext context) {
    final c = context.pn.colors;
    final f = _flow;
    return f.note.isEmpty
        ? Align(
            alignment: Alignment.centerLeft,
            child: _Link(label: '+ Add a note', onTap: _addNote, left: true),
          )
        : PNPressable(
            onTap: _addNote,
            semanticLabel: 'Note: ${f.note}. Change',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Note · ',
                      style: TextStyle(color: c.textSecondary),
                    ),
                    TextSpan(text: f.note),
                    TextSpan(
                      text: '  Edit',
                      style: TextStyle(color: transferMatch),
                    ),
                  ],
                ),
                style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
              ),
            ),
          );
  }

  Future<void> _addNote() async {
    final v = await showGlassSheet<String>(context, builder: (_) => _NoteSheet(initial: _flow.note));
    if (v != null) _flow.setNote(v);
  }

  // ── Bottom panel ──

  Widget? _panel(BuildContext context) {
    final c = context.pn.colors;
    final f = _flow;
    return switch (f.step) {
      TopUpSteps.operator => SizedBox(
        key: const ValueKey('op-done'),
        width: double.infinity,
        child: FlowChip(label: 'Done', primary: true, height: 48, onTap: f.doneOperator),
      ),
      TopUpSteps.what when f.tab == PackKind.amount => Column(
        key: const ValueKey('keypad'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Compact keys so both rows of amount tiles stay visible above.
          TransferKeypad(onKey: f.key, keyHeight: 42),
          const SizedBox(height: 10),
          PNButton(label: 'Continue', expand: true, onPressed: f.canContinue ? f.confirmAmount : null),
        ],
      ),
      TopUpSteps.review => Column(
        key: const ValueKey('review'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Total · no fee', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
              ),
              Text(_taka(f.total), style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24)),
            ],
          ),
          const SizedBox(height: 12),
          SlideToSend(label: 'Slide to top up', onComplete: _pay),
        ],
      ),
      _ => null,
    };
  }

  // ── Done ──

  Widget _success(BuildContext context) {
    final f = _flow;
    final p = f.pack;
    final n = formatMobile(f.number!);
    final person = TopUpPerson(name: f.name ?? n, number: f.number!, color: const Color(0xFFB9A7FF), isMe: f.isMe);
    return SuccessPage(
      key: ValueKey(f.reference),
      title: 'Top-up successful',
      feedbackFeature: 'Top up',
      amount: f.total, // the price paid, also for a pack
      status: 'Added just now',
      fromName: widget.fromName,
      fromAccount: widget.fromAccount,
      toAvatar: f.name != null || f.isMe ? PersonAvatar(person, size: 40) : OperatorLogo(f.operator!, size: 40),
      toTitle: f.name ?? n,
      toDetail: '${f.operator!.label} · ${f.type!.label} · $n',
      details: [
        if (p != null) successDetail(p.kindLabel, '${p.title} · ${p.validity}'),
        successDetail('Transaction ID', f.reference ?? '', copy: true),
        if (f.note.isNotEmpty) successDetail('Notes', f.note),
        successDetail('Date & time', receiptDateTime(f.paidAt ?? DateTime.now())),
      ],
      // Your own number and saved numbers are favourites already.
      inFavorites: !f.canSave || _saved,
      onFavorite: _toggleSave,
      onDone: () => Navigator.of(context).maybePop(),
      shareName: '${Brand.app} top-up ${f.reference}',
      shareText: '${Brand.app} top-up · Transaction ID ${f.reference}',
    );
  }

  Future<void> _toggleSave() async {
    final f = _flow;
    if (!_saved && !f.canSave) {
      showPNToast(context, 'Already in favorites');
      return;
    }
    // Whose number is it? A new one asks; one a Benny has says so, with Undo.
    final account = ContactAccount(
      kind: AccountKind.topup,
      title: f.operator!.label,
      number: normalizeMobile(f.number!),
      type: f.type!.label,
    );
    if (!_saved && !f.isMe) {
      final who = await favoriteFromReceipt(
        context,
        (account: account, name: f.name),
        paid: f.total.round(),
        onUndo: () {
          if (mounted && _saved) _toggleSave();
        },
      );
      if (who == null || !mounted) return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      if (_saved) {
        _favorites.removeWhere((p) => p.number == f.number);
      } else {
        _favorites.add(
          TopUpPerson(
            name: f.name ?? formatMobile(f.number!),
            number: f.number!,
            color: const Color(0xFFB9A7FF),
            operator: f.operator,
            type: f.type,
            lastAmount: f.total,
            daysAgo: 0,
          ),
        );
      }
      _saved = !_saved;
    });
  }
}

// ───────────────────────────── Pieces ─────────────────────────────

/// Fixed-column grid of equal tiles.
class _Grid extends StatelessWidget {
  const _Grid({required this.columns, required this.children});
  final int columns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var r = 0; r < (children.length / columns).ceil(); r++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              for (var i = r * columns; i < r * columns + columns; i++) ...[
                if (i > r * columns) const SizedBox(width: 8),
                Expanded(child: i < children.length ? children[i] : const SizedBox()),
              ],
            ],
          ),
        ),
    ],
  );
}

/// A clear glass tile (r18); purple glass when selected.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.selected,
    required this.onTap,
    required this.child,
    required this.semanticLabel,
    this.minHeight = 62,
  });
  final double minHeight;
  final bool selected;
  final VoidCallback onTap;
  final Widget child;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    return PNPressable(
      onTap: onTap,
      scale: .96,
      semanticLabel: selected ? '$semanticLabel, selected' : semanticLabel,
      child: AnimatedContainer(
        duration: PNMotion.fast,
        constraints: BoxConstraints(minHeight: minHeight),
        padding: EdgeInsets.symmetric(vertical: minHeight < 62 ? 6 : 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: selected ? context.pn.colors.accent.withAlpha(0xD9) : Colors.white.withValues(alpha: dark ? .08 : .55),
          border: Border.all(
            color: selected ? Colors.white.withValues(alpha: .35) : Colors.white.withValues(alpha: dark ? .16 : .7),
          ),
        ),
        child: child,
      ),
    );
  }
}

class _TileText extends StatelessWidget {
  const _TileText(this.text, {required this.selected, this.small = false});
  final String text;
  final bool selected;
  final bool small;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: (small ? PNTypography.caption1Semi : PNTypography.bodySemi).copyWith(
      color: selected ? Colors.white : context.pn.colors.textPrimary,
      fontSize: small ? 12.5 : 17,
    ),
  );
}

/// Amount · Internet · Minutes · Offers in a glass track; pack tabs dim for postpaid.
class _Segmented extends StatelessWidget {
  const _Segmented({required this.flow, required this.onChanged});
  final TopUpFlow flow;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(99),
        color: Colors.white.withValues(alpha: c.isDark ? .08 : .5),
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .14 : .7)),
      ),
      child: Row(
        children: [
          for (final k in PackKind.values)
            Expanded(
              child: Opacity(
                opacity: flow.tabEnabled(k) ? 1 : .35,
                child: PNPressable(
                  onTap: flow.tabEnabled(k)
                      ? () {
                          HapticFeedback.selectionClick();
                          onChanged();
                          flow.setTab(k);
                        }
                      : null,
                  scale: .96,
                  semanticLabel: [
                    k.label,
                    if (flow.tab == k) 'selected',
                    if (!flow.tabEnabled(k)) 'unavailable',
                  ].join(', '),
                  child: AnimatedContainer(
                    duration: PNMotion.fast,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      color: flow.tab == k ? context.pn.colors.accent.withAlpha(0xD9) : Colors.transparent,
                    ),
                    child: Text(
                      k.label,
                      style: PNTypography.caption1Semi.copyWith(
                        color: flow.tab == k ? Colors.white : c.textPrimary,
                        letterSpacing: 0,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .95,
      semanticLabel: selected ? '$label, selected' : label,
      child: AnimatedContainer(
        duration: PNMotion.fast,
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(99),
          color: selected ? Colors.white : Colors.white.withValues(alpha: c.isDark ? .08 : .5),
          border: Border.all(color: Colors.white.withValues(alpha: selected ? 1 : (c.isDark ? .16 : .7))),
        ),
        child: Text(label, style: PNTypography.caption1Semi.copyWith(color: selected ? PNPalette.ink : c.textPrimary)),
      ),
    );
  }
}

/// A small underlined text link.
class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap, this.left = false});
  final String label;
  final VoidCallback onTap;
  final bool left;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final link = PNPressable(
      onTap: onTap,
      scale: .96,
      semanticLabel: label,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: left ? 0 : 12, vertical: 12),
        child: Text(
          label,
          style: PNTypography.caption1Semi.copyWith(
            color: c.textPrimary,
            decoration: TextDecoration.underline,
            decorationColor: c.textPrimary.withValues(alpha: .6),
          ),
        ),
      ),
    );
    return left ? link : Center(child: link);
  }
}

class _NoteSheet extends StatefulWidget {
  const _NoteSheet({required this.initial});
  final String initial;

  @override
  State<_NoteSheet> createState() => _NoteSheetState();
}

class _NoteSheetState extends State<_NoteSheet> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Add a note', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 12),
        PNNativeGlass(
          height: 50,
          overlay: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              child: TextField(
                controller: _text,
                autofocus: true,
                maxLength: 60,
                textCapitalization: TextCapitalization.sentences,
                style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17),
                decoration: const InputDecoration.collapsed(hintText: 'Note').copyWith(counterText: ''),
                onSubmitted: (v) => Navigator.of(context).pop(v),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        FlowChip(label: 'Done', primary: true, height: 48, onTap: () => Navigator.of(context).pop(_text.text)),
      ],
    );
  }
}
