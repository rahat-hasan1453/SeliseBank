import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../contacts/benny_book.dart' show BennysDemo, bennyBook;
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../onboarding/onboarding_ui.dart' show ChoiceList;
import '../upcoming/schedule_sheet.dart' show scheduledTransfer;
import '../upcoming/upcoming_data.dart';
import '../upcoming/upcoming_screen.dart' show PaymentMark, UpcomingNote, confirmScheduleCheck;
import '../upcoming/when_rows.dart';
import 'pin_sheet.dart';
import 'qr_scanner.dart';
import 'account_directory.dart' show primeNowFor;
import 'bank_data.dart' show bankDirectory, bankNamed, popularBanks;
import 'bank_step.dart';
import 'flow_ui.dart';
import 'done_step.dart';
import 'transfer_data.dart';
import 'transfer_flow.dart';
import 'transfer_keypad.dart';
import 'who_step.dart';
import '../dashboard/data/latest_release.dart' show inLatest, latestRecord;
import '../transactions/data/transactions.dart' show TxnCategory;
import '../../brand/brand_config.dart';

/// Transfer Money, as a conversation: one question at a time in large type,
/// each answer pinned above as a glass card (tap to change it), and the
/// current question's controls in a Liquid Glass panel at the bottom.
class TransferScreen extends StatefulWidget {
  const TransferScreen({
    super.key,
    this.to,
    this.scope,
    this.scanFirst = false,
    this.searchFirst = false,
    this.onIncreaseLimits,
    this.favorites = mockFavorites,
    this.recent = mockRecent,
    this.filter,
    this.fromName = 'Mariah Khatun',
    this.fromAccount = '290122309621',
    this.onSent,
    this.scheduleInto,
    this.amount,
  });

  /// Schedule Transfer (from Upcoming Payments): the same questions, then
  /// "When should it go?"; the slide schedules it into this book instead of
  /// sending. Done pops the new schedule's id.
  final UpcomingBook? scheduleInto;

  /// With [to]: the amount filled in too (Pay it now on a failed payment).
  final int? amount;

  /// A transfer went through: who was paid (Home keeps a new customer's
  /// Recent with it).
  final ValueChanged<Favorite>? onSent;

  /// The account the money leaves (holder and number), for the receipt.
  final String fromName;
  final String fromAccount;

  /// Opened from a Home shortcut: Q1 lists only these saved people
  /// (Favorites: favourites only; bKash / Nagad / Bank: that kind of account).
  final ContactFilter? filter;

  /// Starred people, and people paid before who aren't starred.
  final List<Favorite> favorites;
  final List<Favorite> recent;

  /// Opens with this favourite already pinned, at "How much?".
  final Favorite? to;

  /// Opened from a contact's page: starts on one of their accounts, and the
  /// recipient can only change to another of them.
  final FlowScope<Favorite>? scope;

  /// Opens straight into the QR scanner.
  final bool scanFirst;

  /// Opens with the Q1 field focused and the keyboard up (the Large
  /// widget's search bar).
  final bool searchFirst;

  /// "Increase limits ›" when over the daily limit.
  final VoidCallback? onIncreaseLimits;

  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen> {
  late final TransferFlow _flow = TransferFlow(to: widget.scope?.options[widget.scope!.initial].value ?? widget.to);

  /// From a contact: which of their accounts is being paid, and whether
  /// "Which account?" is up.
  late int _scoped = widget.scope?.initial ?? 0;
  bool _choosingAccount = false;

  /// What the recipient cards do: reopen Q1, or stay inside the contact
  /// (nothing at all when they have one account to pay).
  VoidCallback? get _changeRecipient {
    final scope = widget.scope;
    if (scope == null) return () => _flow.edit(TransferStep.who);
    return scope.canChange ? () => setState(() => _choosingAccount = true) : null;
  }

  /// Another of the contact's accounts: the amount and note stay.
  void _pickScoped(int i) {
    HapticFeedback.selectionClick();
    setState(() {
      _choosingAccount = false;
      if (i == _scoped) return;
      _scoped = i;
      _flow.pickFavorite(widget.scope!.options[i].value);
    });
  }

  late var _favorites = [...widget.favorites];
  late var _recent = [...widget.recent];

  /// The demo's "Who has this customer paid before?" redraws Q1 fresh.
  int _demoRun = 0;

  /// The demo's choice holds for the session; until one is made, Home's
  /// data decides (the lists passed in). Favourites are starred Bennys, so
  /// "no Bennys" hides them app-wide, as My Bennys' "No Bennys" demo does.
  void _applyHistoryDemo() {
    final demo = transferHistoryDemo;
    if (demo == null) return;
    _recent = _withPaid(demo == TransferHistory.none ? const [] : mockRecent);
    _favorites = demo == TransferHistory.full ? [...mockFavorites] : [];
    bennyBook.demo = demo == TransferHistory.full ? BennysDemo.normal : BennysDemo.none;
    bennyBook.changed();
  }

  /// The demo's history, with anyone actually paid this session on top (so
  /// "People you pay will show up here." stays true under the demo too).
  List<Favorite> _withPaid(List<Favorite> base) => [
    ...transferSessionPaid,
    ...base.where((b) => !transferSessionPaid.any((p) => p.account == b.account)),
  ];

  Future<void> _historyDemo() async {
    final pick = await showGlassSheet<TransferHistory>(
      context,
      builder: (ctx) {
        final c = ctx.pn.colors;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('Demo', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0x80F5A524)),
                  ),
                  child: Text(
                    'Demo only',
                    style: PNTypography.caption3Semi.copyWith(color: const Color(0xFFF5C26B), fontSize: 10),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('Who has this customer paid before?', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            const SizedBox(height: 12),
            ChoiceList<TransferHistory>(
              items: [for (final h in TransferHistory.values) (value: h, title: h.label, line: h.line, tag: null)],
              current: _currentHistory,
              onPick: (h) => popIfCurrent(ctx, h),
            ),
          ],
        );
      },
    );
    if (pick == null || !mounted) return;
    setState(() {
      transferHistoryDemo = pick;
      _applyHistoryDemo();
      _demoRun++;
    });
  }

  TransferHistory get _currentHistory => bennyBook.shown.isNotEmpty
      ? TransferHistory.full
      : _recent.isNotEmpty
      ? TransferHistory.recentOnly
      : TransferHistory.none;
  late ContactFilter? _filter = widget.filter;

  /// Only the first Q1 opens focused, not one returned to later.
  late bool _searchFirst = widget.searchFirst;

  // ── Scheduling (Schedule Transfer) ──

  bool get _scheduling => widget.scheduleInto != null;
  late WhenDraft _when = WhenDraft.defaults(widget.scheduleInto?.today ?? DateTime.now());

  /// "When should it go?" was answered; [_editingWhen]: its card was tapped.
  bool _whenSet = false;
  bool _editingWhen = false;

  /// Scheduled: the screen shows what was set up.
  ScheduledPayment? _scheduled;

  /// The When question is up: everything else is answered.
  bool get _askWhen => _scheduling && _flow.step == TransferStep.review && (!_whenSet || _editingWhen);

  void _whenContinue() {
    if (_when.inPast(widget.scheduleInto!.now)) {
      showPNToast(context, 'Pick a time later than now');
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _whenSet = true;
      _editingWhen = false;
    });
  }

  Future<void> _schedule() async {
    final book = widget.scheduleInto!;
    final ok = await confirmScheduleCheck(context, _flow.total);
    if (!ok || !mounted) return;
    HapticFeedback.heavyImpact();
    final p = scheduledTransfer(
      id: book.newId(),
      payee: _flow.payee!,
      amount: _flow.amount ?? 0,
      when: _when,
      speed: _flow.speed,
      note: _flow.note,
    );
    book.add(p);
    setState(() => _scheduled = p);
  }

  @override
  void initState() {
    super.initState();
    _applyHistoryDemo();
    if (widget.amount case final a? when widget.to != null) _flow.setAmount(a);
    _flow.addListener(_onFlow);
    if (widget.scanFirst) WidgetsBinding.instance.addPostFrameCallback((_) => _scan());
  }

  @override
  void dispose() {
    _flow.removeListener(_onFlow);
    _flow.dispose();
    super.dispose();
  }

  void _onFlow() {
    // Another card tapped while When was open: When waits on the review.
    if (_flow.step != TransferStep.review) _editingWhen = false;
    final p = _flow.payee;
    if (_flow.step == TransferStep.verify || (p != null && isWallet(p.bank) && p.name == null)) _flow.lookup();
  }

  /// A mobile number, or changing the wallet, asks "Which wallet?", not the bank list.
  bool get _choosingWallet =>
      _flow.step == TransferStep.bank &&
      !_choosingChannel &&
      (isWallet(_flow.payee?.bank) || (_flow.payee?.bank == null && _flow.walletNumber));

  /// "+": the New transfer page is showing (‹ in the header).
  bool _newEntry = false;

  /// The New transfer page is showing (the + was tapped).
  bool get _newPage => _newEntry && _flow.step == TransferStep.who;

  /// A typed, pasted or scanned number: "Where should it go?" before anything else.
  bool get _choosingChannel => _flow.step == TransferStep.bank && _flow.payee?.bank == null && _flow.askChannel;

  /// A channel picked: it's pinned, and the flow goes on from there.
  void _pickChannel(TransferChannel ch) {
    HapticFeedback.selectionClick();
    switch (ch) {
      case TransferChannel(:final wallet?):
        _flow.pickBank(wallet);
      case TransferChannel(linked: final account?):
        _flow.linkedPrimeNow(account);
      case TransferChannel(own: true):
        _flow.pickBank(ownBank);
      case _ when isMobileNumber(_flow.payee!.account):
        _flow.askAccountNumber();
      case _:
        _flow.otherBank();
    }
  }

  /// A tap on "Which wallet?" commits: another wallet replaces this one (its
  /// name is looked up again); the current one just closes the question.
  void _pickWallet(String wallet) {
    HapticFeedback.selectionClick();
    if (wallet == _flow.payee!.bank) {
      _flow.cancelEdit();
    } else {
      _flow.pickBank(wallet);
    }
  }

  Future<void> _scan() async {
    final q = await showQrScanner(context);
    if (q != null) _flow.scanned(q);
  }

  Future<void> _send() async {
    final ok = await showPinSheet(context, amount: _flow.total);
    if (ok == true && mounted) {
      HapticFeedback.heavyImpact();
      _flow.markSent();
      _paid();
    }
  }

  /// Whoever was just paid goes to the top of Recent (unless starred), here
  /// and, through [TransferScreen.onSent], next time.
  void _paid() {
    final p = _flow.payee;
    if (p == null) return;
    final f = Favorite(
      name: p.name ?? group4(p.account),
      account: p.account,
      bank: p.bank ?? ownBank,
      color: Color(p.color ?? 0xFFB9A7FF),
      lastAmount: _flow.amount ?? 0,
    );
    if (!_favorites.any((x) => x.account == f.account)) {
      setState(() {
        _recent
          ..removeWhere((x) => x.account == f.account)
          ..insert(0, f);
      });
    }
    transferSessionPaid
      ..removeWhere((x) => x.account == f.account)
      ..insert(0, f);
    if (inLatest) {
      latestRecord(name: f.name, channel: 'Transfer', category: TxnCategory.transfer, amount: f.lastAmount.toDouble());
    }
    widget.onSent?.call(f);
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
              builder: (context, _) => Column(
                children: [
                  if (_scheduled == null)
                    FlowHeader(
                      title: _scheduling ? 'Schedule' : 'Transfer',
                      accent: _scheduling ? ' Transfer' : ' Money',
                      // The New page is a page in place: ‹ back to the people, not ✕.
                      onClose: _newPage ? null : () => Navigator.of(context).maybePop(),
                      onBack: _newPage ? () => setState(() => _newEntry = false) : null,
                      // Demo only: who this customer has paid before.
                      onTitleHold: _historyDemo,
                    ),
                  if (_flow.step == TransferStep.who && _filter != null && _scheduled == null && !_newEntry)
                    FlowFilterBar(title: _filter!.title, onClear: () => setState(() => _filter = null)),
                  if (_scheduled != null)
                    Expanded(child: _scheduledPage())
                  else if (_choosingAccount && _flow.step != TransferStep.done)
                    Expanded(
                      child: ScopedAccountStep(scope: widget.scope!, selected: _scoped, onPick: _pickScoped),
                    )
                  else if (_flow.step == TransferStep.who)
                    Expanded(
                      child: WhoStep(
                        key: ValueKey((_flow.draft, _filter, _demoRun)),
                        flow: _flow,
                        newMode: _newEntry,
                        onNewMode: (v) => setState(() => _newEntry = v),
                        favorites: [..._favorites.where((f) => _filter?.matches(f) ?? true)],
                        recent: _filter == ContactFilter.favorites
                            ? const []
                            : [..._recent.where((f) => _filter?.matches(f) ?? true)],
                        onScan: _scan,
                        wallet: _filter?.wallet,
                        focusOnOpen: _searchFirst,
                        onOpenFocused: () => _searchFirst = false,
                        banksOnly: _filter == ContactFilter.bank,
                        walletsOnly: _filter == ContactFilter.anyWallet,
                      ),
                    )
                  else if (_flow.step == TransferStep.bank && !_choosingWallet && !_choosingChannel)
                    Expanded(
                      child: BankStep(
                        key: ValueKey(_flow.payee?.account),
                        onPick: (bank, branch) => _flow.pickBank(bank, branch: branch),
                        toCard: _flow.viaOtherBank
                            ? Column(children: [_toCard(_flow.payee!), const SizedBox(height: 8), _whereCard()])
                            : _toCard(_flow.payee!),
                        recent: [
                          for (final b in _recentBanks)
                            if (!_flow.viaOtherBank || (b != ownBank && b != primeNow)) b,
                        ],
                        popular: [
                          for (final b in popularBanks)
                            if (!_flow.viaOtherBank || (b != ownBank && b != primeNow)) b,
                        ],
                        banks: _flow.viaOtherBank
                            ? [
                                for (final b in bankDirectory)
                                  if (b.name != ownBank && b.name != primeNow) b,
                              ]
                            : bankDirectory,
                      ),
                    )
                  else if (_flow.step == TransferStep.done)
                    Expanded(
                      child: DoneStep(
                        key: ValueKey(_flow.reference),
                        flow: _flow,
                        canSave: _canSave,
                        onSave: _saveRecipient,
                        fromName: widget.fromName,
                        fromAccount: widget.fromAccount,
                        onDone: () => Navigator.of(context).maybePop(),
                      ),
                    )
                  else ...[
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
                        child: _conversation(context),
                      ),
                    ),
                    if (_flow.step == TransferStep.note)
                      NoteStep(onDone: _flow.setNote)
                    else if (_askWhen)
                      FlowPanel(child: _whenPanel())
                    else if (!_choosingWallet && !_choosingChannel) // the pills are the controls
                      FlowPanel(child: _panel(context)),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Conversation: pinned answers, then the question ──

  Widget _conversation(BuildContext context) {
    final f = _flow;
    final s = f.step;
    final wallet = isWallet(f.payee?.bank) ? f.payee!.bank! : null;
    final cards = <Widget>[
      if (f.payee != null && s != TransferStep.who) _toCard(f.payee!),
      if (f.viaOtherBank && s != TransferStep.who && s != TransferStep.bank) _whereCard(),
      if (wallet != null && s != TransferStep.bank)
        PinnedCard(
          key: const ValueKey('wallet'),
          label: 'Wallet transfer',
          leading: WalletAvatar(wallet),
          value: wallet,
          // From a contact only the To card changes the account (bKash to
          // Nagad too): this one just says how the money goes.
          onEdit: widget.scope == null ? () => f.edit(TransferStep.bank) : null,
        ),
      if (f.amount != null && s != TransferStep.amount)
        PinnedCard(
          key: const ValueKey('amount'),
          label: 'Amount',
          leading: const GlyphAvatar(PNGlyph.send),
          value: pnTaka(f.amount!, decimals: false).replaceFirst(' ', ''),
          onEdit: () => f.edit(TransferStep.amount),
        ),
      if (f.speed != null && f.amount != null && s != TransferStep.speed)
        PinnedCard(
          key: const ValueKey('speed'),
          label: 'Speed',
          leading: GlyphAvatar(f.speed == TransferSpeed.instant ? PNGlyph.zap : PNGlyph.clock),
          // Scheduled: what each payment costs.
          value: _scheduling ? '${f.speed!.label} · ${f.speed!.rail}' : f.speed!.label,
          detail: _scheduling ? (f.fee > 0 ? '৳${f.fee} each time' : 'Free') : f.speed!.rail,
          onEdit: () => f.edit(TransferStep.speed),
        ),
      if (f.note != null && s != TransferStep.note)
        PinnedCard(
          key: const ValueKey('note'),
          label: 'Note',
          leading: const GlyphAvatar(PNGlyph.edit),
          value: f.note!.isEmpty ? 'No note' : f.note!,
          onEdit: () => f.edit(TransferStep.note),
        ),
      if (_scheduling && _whenSet && !_askWhen && s == TransferStep.review)
        PinnedCard(
          key: const ValueKey('when'),
          label: 'When',
          leading: const GlyphAvatar(PNGlyph.calendar),
          value: _when.firstLine(widget.scheduleInto!.today),
          detail: _when.detail,
          onEdit: () => setState(() => _editingWhen = true),
        ),
    ];
    final (q, sub) = _askWhen
        ? ('When should it go?', 'It pays automatically on the day. Nothing leaves your account before then.')
        : _scheduling && s == TransferStep.review
        ? ('Ready to schedule', 'Check everything above. Tap any card to change it.')
        : _choosingChannel
        ? ('Where should it go?', 'Pick the channel for this number.')
        : _question(s);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: 8), child: card),
        // The note question sits at the bottom with its options (NoteStep).
        if (s != TransferStep.note) ...[
          const SizedBox(height: 14),
          FlowQuestion(
            key: ValueKey((s, _choosingWallet, _choosingChannel, _askWhen)),
            title: q,
            subtitle: sub,
            // A typed number may be a bank account after all; a saved contact's isn't.
            below: _choosingWallet && f.payee!.source != ToSource.favorite ? _NotAWallet(onBank: f.treatAsBank) : null,
          ),
        ],
        if (_scheduling && s == TransferStep.review && !_askWhen) ...[
          const SizedBox(height: 12),
          UpcomingNote(
            'Nothing leaves your account today. ${_when.repeat == null ? 'It goes' : 'The first payment goes'} on '
            '${weekdayShort(_when.date)} ${dayMonth(_when.date)} at ${_when.time}.',
          ),
        ],
        // Channels sit under the question; a tap commits (no panel).
        if (_choosingChannel) ...[
          const SizedBox(height: 16),
          _ChannelList(account: f.payee!.account, onPick: _pickChannel),
        ],
        // Wallet options sit under the question; a tap commits (no panel).
        if (_choosingWallet) ...[
          const SizedBox(height: 16),
          _WalletList(selected: f.payee!.bank, onSelect: _pickWallet),
        ],
      ],
    );
  }

  /// "Where · Another bank": the answer to "Where should it go?", pinned.
  Widget _whereCard() => PinnedCard(
    key: const ValueKey('where'),
    label: 'Where',
    leading: const PNGlassIcon(size: 38, child: PNIcon(PNGlyph.bank, size: 18, color: Colors.white)),
    value: 'Another bank',
    onEdit: _flow.channelAgain,
  );

  Widget _toCard(Payee p) => PinnedCard(
    key: const ValueKey('to'),
    label: p.source == ToSource.favorite ? 'To' : 'To · ${p.source.label}',
    leading: _ToAvatar(payee: p, walletNumber: _flow.walletNumber),
    value: _toValue(p),
    detail: _toDetail(p),
    verified: p.verified,
    onEdit: _changeRecipient,
  );

  /// Banks sent to before, most recent first, for "Which bank?" (wallets aren't banks).
  List<String> get _recentBanks {
    final people = [..._recent, ..._favorites]..sort((a, b) => a.daysAgo.compareTo(b.daysAgo));
    return {
      for (final p in people)
        if (!isWallet(p.bank)) p.bank,
    }.toList();
  }

  String _toValue(Payee p) {
    if (p.verified && p.name != null) {
      return p.source == ToSource.favorite ? p.name! : '✓ Verified · ${p.name}';
    }
    // A typed name (other banks) isn't verified: shown as typed.
    if (p.bank == null && _flow.walletNumber) return phoneGroup(p.account);
    return p.name ?? accountDisplay(p.account, p.bank);
  }

  String? _toDetail(Payee p) {
    if (p.bank == null) return null;
    // Wallets: the full mobile number (it's how people know them), or
    // "Finding name…" while the wallet looks the holder up.
    if (isWallet(p.bank)) {
      return p.name != null ? '${p.bank} · ${phoneGroup(p.account)}' : '${p.bank} · Finding name…';
    }
    final branch = p.branch == null ? '' : ' · ${p.branch} branch';
    // The number is the value until there's a name.
    return p.name != null ? '${p.bank}$branch •• ${p.last4}' : '${p.bank}$branch';
  }

  (String, String?) _question(TransferStep s) => switch (s) {
    TransferStep.who => ('Whom are you sending to?', null),
    TransferStep.bank => _choosingWallet ? ('Which wallet?', null) : ('Which bank?', null),
    TransferStep.verify => ('Is this the right person?', null),
    TransferStep.name => ('What’s their name?', 'As it appears on their ${_flow.payee?.bank} account.'),
    TransferStep.amount => ('How much?', null),
    TransferStep.speed => ('How fast?', 'Other banks: Instant (NPSB) or next working day (BEFTN).'),
    TransferStep.note => ('Add a note?', null),
    TransferStep.review => ('Ready to send', 'Check everything above. Tap any card to change it.'),
    TransferStep.done => ('', null),
  };

  // ── Bottom panel: the current question's controls ──

  Widget _panel(BuildContext context) {
    final f = _flow;
    return switch (f.step) {
      TransferStep.who => const SizedBox.shrink(), // its own layout (WhoStep)
      // Banks have their own layout (BankStep); wallets are pills under the question.
      TransferStep.bank => const SizedBox.shrink(),
      TransferStep.verify => _VerifyPanel(flow: f),
      TransferStep.name => _NamePanel(key: const ValueKey('name'), initial: f.payee?.name, onDone: f.setName),
      TransferStep.amount => AmountEntry(
        key: const ValueKey('amount'),
        balance: f.balance,
        initial: f.amount,
        quick: [
          // Nothing sent before (a contact's account): no "Last" chip.
          if ((f.lastAmount ?? 0) > 0) ('Last ৳${f.lastAmount}', f.lastAmount!),
          ('৳1,000', 1000),
          ('৳5,000', 5000),
        ],
        issue: (v) => switch (f.amountProblem(v)) {
          'limit' => (
            message:
                'Over your ${pnTaka(f.dailyLimit, decimals: false).replaceFirst(' ', '')} daily limit for Simplified accounts.',
            action: 'Increase limits',
            onAction: widget.onIncreaseLimits,
          ),
          'balance' => (message: 'That’s more than your available balance.', action: null, onAction: null),
          _ => null,
        },
        onContinue: f.setAmount,
      ),
      TransferStep.speed => _SpeedPanel(onPick: f.setSpeed),
      TransferStep.note => const SizedBox.shrink(), // under the question
      TransferStep.review when _scheduling => SlideToSend(
        key: const ValueKey('schedule'),
        label: 'Slide to schedule',
        onComplete: _schedule,
      ),
      TransferStep.review => _ReviewPanel(flow: f, onSend: _send),
      TransferStep.done => const SizedBox.shrink(), // its own layout (DoneStep)
    };
  }

  /// "When should it go?": Date, Time, Repeats (and Ends), then Continue.
  Widget _whenPanel() => Column(
    key: const ValueKey('when'),
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      WhenRows(
        draft: _when,
        today: widget.scheduleInto!.today,
        onChanged: (w) => setState(() => _when = w),
        inSheet: false,
      ),
      const SizedBox(height: 12),
      PNButton(label: 'Continue', expand: true, onPressed: _whenContinue),
    ],
  );

  /// Scheduled: the success page, saying what was set up. Done goes back
  /// to Upcoming Payments with it ringed.
  Widget _scheduledPage() {
    final p = _scheduled!;
    final w = _when;
    return SuccessPage(
      title: 'Transfer scheduled',
      amount: p.amount,
      status: 'to ${p.name}',
      fromName: widget.fromName,
      fromAccount: widget.fromAccount,
      toAvatar: PaymentMark(p, size: 40),
      toTitle: p.name,
      toDetail: p.sub,
      details: [
        successDetail(
          w.repeat == null ? 'Pays on' : 'First payment',
          '${weekdayShort(w.date)} ${dayMonth(w.date)}, ${w.time}',
        ),
        successDetail('Repeats', w.repeatText),
        if (w.repeat != null) successDetail('Ends', w.endText),
        if (p.speed != null) successDetail('Speed', p.speed!),
        if (p.note != null) successDetail('Note', p.note!),
      ],
      footnote: 'Nothing has left your account. We’ll tell you the day before if your balance is lower than this.',
      share: false,
      onDone: () => popIfCurrent(context, p.id),
      shareName: '',
      shareText: '',
    );
  }

  /// Account-number recipients who aren't favourites yet can be saved.
  bool get _canSave {
    final p = _flow.payee;
    return p != null && p.source != ToSource.favorite && !_favorites.any((f) => f.account == p.account);
  }

  /// Done's Save to favorites (true) and its undo (false).
  void _saveRecipient(bool save) {
    final p = _flow.payee!;
    if (!save) {
      setState(() => _favorites.removeWhere((f) => f.account == p.account));
      return;
    }
    setState(
      () => _favorites.add(
        Favorite(
          name: p.name ?? group4(p.account),
          account: p.account,
          bank: p.bank ?? ownBank,
          color: const Color(0xFFB9A7FF),
          lastAmount: _flow.amount ?? 0,
        ),
      ),
    );
  }
}

// ───────────────────────────── Frame ─────────────────────────────

// ───────────────────────────── Pinned cards ─────────────────────────────

class _ToAvatar extends StatelessWidget {
  const _ToAvatar({required this.payee, this.walletNumber = false});
  final Payee payee;

  /// A mobile number whose wallet isn't chosen yet.
  final bool walletNumber;

  @override
  Widget build(BuildContext context) {
    final wallet = isWallet(payee.bank) || (payee.bank == null && walletNumber);
    // A wallet's holder is looked up: their initials once found.
    if (payee.name == null || (payee.color == null && !wallet)) {
      return GlyphAvatar(
        payee.source == ToSource.qr
            ? PNGlyph.qrCode
            : wallet
            ? PNGlyph.phone
            : PNGlyph.bank,
      );
    }
    final words = payee.name!.split(' ').where((w) => w.isNotEmpty && !w.endsWith('.')).toList();
    final initials = (words.isEmpty ? [payee.name!] : words).take(2).map((p) => p[0]).join().toUpperCase();
    return _Initials(initials: initials, color: Color(payee.color ?? 0xFFD7C4FF), size: 38);
  }
}

class _Initials extends StatelessWidget {
  const _Initials({required this.initials, required this.color, required this.size});
  final String initials;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color,
      border: Border.all(color: Colors.white.withValues(alpha: .5), width: 1.5),
    ),
    alignment: Alignment.center,
    child: Text(
      initials,
      style: PNTypography.caption1Semi.copyWith(color: PNPalette.ink, fontSize: size * .32),
    ),
  );
}

// ───────────────────────────── Panels ─────────────────────────────

/// The beneficiary's name for another bank: a native glass field (caps) and
/// Continue. Names can't be looked up outside Prime Bank.
class _NamePanel extends StatefulWidget {
  const _NamePanel({super.key, required this.onDone, this.initial});
  final ValueChanged<String> onDone;
  final String? initial;

  @override
  State<_NamePanel> createState() => _NamePanelState();
}

class _NamePanelState extends State<_NamePanel> {
  late final _text = TextEditingController(text: widget.initial ?? '');

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _valid => _text.text.trim().length >= 2;

  void _submit() {
    if (!_valid) return;
    HapticFeedback.selectionClick();
    widget.onDone(_text.text);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PNNativeGlass(
          height: 52,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: TextField(
                controller: _text,
                autofocus: true,
                keyboardType: TextInputType.name,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                textInputAction: TextInputAction.done,
                maxLength: 60,
                style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17, letterSpacing: .5),
                decoration: InputDecoration.collapsed(
                  hintText: 'Beneficiary name',
                  hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 16),
                ).copyWith(counterText: ''),
                onSubmitted: (_) => _submit(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        const FlowWarning('Check the name with them. Other banks can’t confirm it before you send.'),
        const SizedBox(height: 10),
        PNButton(label: 'Continue', expand: true, onPressed: _valid ? _submit : null),
      ],
    );
  }
}

class _VerifyPanel extends StatelessWidget {
  const _VerifyPanel({required this.flow});
  final TransferFlow flow;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final name = flow.candidateName;
    final p = flow.payee!;
    if (flow.notFound) {
      return NotFoundPanel(
        bank: p.bank!,
        number: p.account,
        line: 'Check the number and try again.',
        onEditNumber: flow.rejectName,
      );
    }
    if (name == null) {
      return const SizedBox(height: 96, child: Center(child: CircularProgressIndicator.adaptive()));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(name, style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        Text('${p.bank} •• ${p.last4}', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        const SizedBox(height: 10),
        const FlowWarning('First time sending here. Only send to people you know.'),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FlowChip(label: 'Yes, that’s them', primary: true, height: 46, onTap: flow.confirmName),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FlowChip(label: 'No, edit number', height: 46, onTap: flow.rejectName),
            ),
          ],
        ),
      ],
    );
  }
}

/// One answer to "Where should it go?": a wallet, Prime NOW linked to the
/// mobile, Prime Bank, or another bank (its own question next).
class TransferChannel {
  const TransferChannel({this.wallet, this.linked, this.own = false});
  final String? wallet;
  final String? linked;
  final bool own;
}

/// "Where should it go?", ordered by the digits. An 11-digit mobile number:
/// Mobile wallet (bKash, Nagad) first, then Bank account (Prime NOW linked to
/// this mobile, when the lookup finds one; another bank). An account number:
/// Bank account (Prime Bank, another bank) first, then the wallets, dimmed.
class _ChannelList extends StatelessWidget {
  const _ChannelList({required this.account, required this.onPick});
  final String account;
  final ValueChanged<TransferChannel> onPick;

  @override
  Widget build(BuildContext context) {
    final mobile = isMobileNumber(account);
    final linked = mobile ? primeNowFor(account) : null;
    final walletRows = [
      for (final w in const [bkash, nagad])
        _ChannelRow(
          leading: WalletMark(w, size: 26),
          title: w,
          subtitle: mobile ? 'Instant' : 'Needs an 11-digit mobile number',
          onTap: mobile ? () => onPick(TransferChannel(wallet: w)) : null,
        ),
    ];
    final bankRows = [
      if (mobile && linked != null)
        _ChannelRow(
          leading: BankLogo(bank: bankNamed(primeNow)!, size: 34),
          title: '${Brand.app} account',
          subtitle: 'Linked to this mobile · Instant · free',
          onTap: () => onPick(TransferChannel(linked: linked)),
        ),
      if (!mobile)
        _ChannelRow(
          leading: BankLogo(bank: bankNamed(ownBank)!, size: 34),
          title: '${Brand.bank} account',
          subtitle: 'Instant · free',
          onTap: () => onPick(const TransferChannel(own: true)),
        ),
      _ChannelRow(
        leading: const PNGlassIcon(size: 34, child: PNIcon(PNGlyph.bank, size: 17, color: Colors.white)),
        title: 'Another bank',
        subtitle: mobile ? 'Enter their account number' : 'Instant or next working day',
        onTap: () => onPick(const TransferChannel()),
      ),
    ];
    final sections = [('Mobile wallet', walletRows), ('Bank account', bankRows)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, (label, rows)) in (mobile ? sections : sections.reversed).indexed) ...[
          if (i > 0) const SizedBox(height: 10),
          TransferLabel(label),
          ...rows,
        ],
      ],
    );
  }
}

/// A channel: its mark, name and one line. Null [onTap]: dimmed, not a choice.
class _ChannelRow extends StatelessWidget {
  const _ChannelRow({required this.leading, required this.title, required this.subtitle, required this.onTap});
  final Widget leading;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Opacity(
        opacity: onTap == null ? .45 : 1,
        child: PNPressable(
          onTap: onTap,
          scale: .96,
          semanticLabel: '$title, $subtitle',
          child: Container(
            constraints: const BoxConstraints(minHeight: 58),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              color: Colors.white.withValues(alpha: c.isDark ? .08 : .55),
              border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .16 : .7)),
            ),
            child: Row(
              children: [
                SizedBox(width: 34, child: Center(child: leading)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 14)),
                      Text(subtitle, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                    ],
                  ),
                ),
                if (onTap != null) PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Which wallet?": every wallet for the same mobile number as a glass pill
/// under the question, like "How fast?" but left-aligned so the marks and
/// names scan as a list. A tap commits; the current wallet is purple glass.
/// Drawn by Flutter: native glass doesn't belong in a scrolling list.
class _WalletList extends StatelessWidget {
  const _WalletList({required this.selected, required this.onSelect});

  /// The current wallet; null when none is chosen yet.
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      children: [
        for (final w in wallets)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PNPressable(
              onTap: () => onSelect(w),
              scale: .95,
              semanticLabel: w == selected ? '$w, selected' : w,
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  color: w == selected
                      ? context.pn.colors.accent.withAlpha(0xD9)
                      : Colors.white.withValues(alpha: c.isDark ? .08 : .55),
                  border: Border.all(
                    color: w == selected
                        ? Colors.white.withValues(alpha: .35)
                        : Colors.white.withValues(alpha: c.isDark ? .16 : .7),
                  ),
                ),
                child: Row(
                  children: [
                    // One column of marks, whatever each one's own width.
                    SizedBox(width: 34, child: Center(child: WalletMark(w, size: 26))),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        w,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: PNTypography.caption1Semi.copyWith(
                          color: w == selected ? Colors.white : c.textPrimary,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Under "Which wallet?": "Not a wallet? It's a bank account number", the
/// second sentence a link to "Which bank?" with the same number.
class _NotAWallet extends StatelessWidget {
  const _NotAWallet({required this.onBank});
  final VoidCallback onBank;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final style = PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13);
    return Row(
      children: [
        Text('Not a wallet? ', style: style),
        PNPressable(
          onTap: () {
            HapticFeedback.selectionClick();
            onBank();
          },
          scale: .97,
          semanticLabel: 'It’s a bank account number',
          child: Text(
            'It’s a bank account number',
            style: style.copyWith(
              color: c.textPrimary,
              decoration: TextDecoration.underline,
              decorationColor: c.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _SpeedPanel extends StatelessWidget {
  const _SpeedPanel({required this.onPick});
  final ValueChanged<TransferSpeed> onPick;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FlowChip(label: 'Instant · NPSB', icon: PNGlyph.zap, height: 52, onTap: () => onPick(TransferSpeed.instant)),
      const SizedBox(height: 8),
      FlowChip(
        label: 'Next working day · BEFTN',
        icon: PNGlyph.clock,
        height: 52,
        onTap: () => onPick(TransferSpeed.nextDay),
      ),
    ],
  );
}

class _ReviewPanel extends StatelessWidget {
  const _ReviewPanel({required this.flow, required this.onSend});
  final TransferFlow flow;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                flow.fee > 0 ? 'Total (incl. ৳${flow.fee} fee)' : 'Total',
                style: PNTypography.caption1.copyWith(color: c.textSecondary),
              ),
            ),
            Text(
              pnTaka(flow.total, decimals: false).replaceFirst(' ', ''),
              style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SlideToSend(onComplete: onSend),
      ],
    );
  }
}

/// Demo only: who this customer has paid before (hold "Transfer Money").
enum TransferHistory {
  none('No one yet', 'First transfer: no Bennys, nobody recent'),
  recentOnly('Recent people, no Bennys', 'Paid a few people, saved none'),
  full('Bennys and recent', 'What Transfer shows today');

  const TransferHistory(this.label, this.line);
  final String label;
  final String line;
}

/// The demo's choice, for the rest of the session; null follows Home.
TransferHistory? transferHistoryDemo;

/// Everyone paid this session, newest first (the demo's lists include them).
final transferSessionPaid = <Favorite>[];
