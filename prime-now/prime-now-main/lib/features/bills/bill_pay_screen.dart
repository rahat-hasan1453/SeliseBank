import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../contacts/bennys_save.dart' show favoriteFromReceipt;
import '../contacts/contacts_data.dart' show AccountKind, ContactAccount;
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton, showGlassSheet;
import '../onboarding/onboarding_ui.dart' show ChoiceList;
import '../transfer/bank_step.dart';
import '../transfer/done_step.dart';
import '../transfer/flow_ui.dart';
import '../transfer/pin_sheet.dart';
import '../transfer/transfer_data.dart' show group4;
import '../transfer/transfer_flow.dart' show receiptDateTime;
import '../transfer/transfer_keypad.dart';
import '../transfer/who_step.dart' show transferMatch;
import '../upcoming/schedule_sheet.dart' show billLine, billName, scheduledBill, scheduleFromSuccess;
import '../upcoming/upcoming_data.dart' hide dayMonth;
import '../upcoming/upcoming_screen.dart' show PaymentMark, UpcomingNote, confirmScheduleCheck, openUpcomingPayments;
import '../upcoming/when_rows.dart';
import 'bill_data.dart';
import 'bill_flow.dart';
import 'biller_picker.dart';
import 'otp_sheet.dart';
import '../dashboard/data/latest_release.dart' show inLatest, latestRecord;
import '../transactions/data/transactions.dart' show TxnCategory;
import '../../brand/brand_config.dart';

/// Pay Bill, in Transfer's conversational style: "Which bill are you
/// paying?", then the biller's own questions one at a time (from its schema),
/// each answer accumulating on the pinned biller card; the fetched bill to
/// confirm; the amount and note; Slide to pay; PIN (and OTP when needed); the
/// success screen.
class BillPayScreen extends StatefulWidget {
  const BillPayScreen({
    super.key,
    this.saved = mockSavedBillers,
    this.directory = const MockBillDirectory(),
    this.today,
    this.card,
    this.scope,
    this.fromName = 'Mariah Khatun',
    this.fromAccount = '290122309621',
    this.start,
    this.kind,
    this.recent,
    this.onPaid,
    this.scheduleInto,
    this.amount,
  });

  /// Schedule Bill Payment (from Upcoming Payments): the same questions,
  /// then "When should it go?"; the slide schedules it into this book. Done
  /// pops the new schedule's id.
  final UpcomingBook? scheduleInto;

  /// With [start]: the amount filled in too (Pay it now on a failed payment).
  final int? amount;

  /// A bill was paid: which biller, and the total (NOW Buddy's note when
  /// the chat sent you here). Nothing else changes.
  final void Function(String biller, int total)? onPaid;

  /// From the Home widget: opens on this saved biller, its answers filled in
  /// (a postpaid bill is fetched and waits to be confirmed; a card or meter
  /// asks the amount). The PIN, and OTP when needed, still follow.
  final SavedBiller? start;

  /// The picker opens on All billers with this kind's chip (a category from Home).
  final BillCategory? kind;

  /// Bills paid before, newest first (null: the mock history; empty: none,
  /// Day 1). Bills paid this session go on top either way.
  final List<RecentBill>? recent;

  /// The account the money leaves (holder and number), for the receipt.
  final String fromName;
  final String fromAccount;

  /// Opens on someone's credit card as a one-time card (from My Bennys):
  /// its number, holder and bank are answered already. Without a [branch]
  /// that question is still asked.
  final OneTimeCard? card;

  /// Opened from a contact's page: starts on one of their credit cards, and
  /// the card can only change to another of them.
  final FlowScope<OneTimeCard>? scope;

  final List<SavedBiller> saved;
  final BillDirectory directory;
  final DateTime? today;

  @override
  State<BillPayScreen> createState() => _BillPayScreenState();
}

class _BillPayScreenState extends State<BillPayScreen> {
  late final BillFlow _flow = BillFlow(directory: widget.directory, today: widget.today);
  late List<SavedBiller> _saved = [...widget.saved];
  bool _savedNow = false;

  /// Paid this session first, then the history (one row per biller + account).
  late List<RecentBill> _recent = _withPaid(widget.recent ?? mockRecentBills(_flow.today));

  /// [base] with the bills paid this session on top (so "Bills you pay will
  /// show up here." stays true under the demo too).
  List<RecentBill> _withPaid(List<RecentBill> base) => [
    ...billSessionPaid,
    for (final r in base)
      if (!billSessionPaid.any((p) => p.sameBill(r.billerId, r.values))) r,
  ];

  /// Home's category: the All Billers sheet opens on it once, on the first
  /// visit to the picker (closing it, or coming back from a bill, lands on
  /// the first screen).
  late BillCategory? _startKind = widget.kind;

  /// Demo only: which favourites and history this customer has; the picker
  /// starts over (on the first screen) after a pick.
  int _demoRun = 0;

  void _applyHistoryDemo() {
    final demo = billHistoryDemo;
    if (demo == null) return;
    final favs = demo == BillHistory.favoritesOnly || demo == BillHistory.full;
    final history = demo == BillHistory.recentOnly || demo == BillHistory.full;
    _saved = favs ? [...mockSavedBillers] : [];
    _recent = _withPaid(history ? mockRecentBills(_flow.today) : const []);
  }

  BillHistory get _currentHistory => switch ((_saved.isNotEmpty, _recent.isNotEmpty)) {
    (false, false) => BillHistory.none,
    (false, true) => BillHistory.recentOnly,
    (true, false) => BillHistory.favoritesOnly,
    (true, true) => BillHistory.full,
  };

  Future<void> _historyDemo() async {
    final pick = await showGlassSheet<BillHistory>(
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
            Text('Which bills has this customer paid?', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            const SizedBox(height: 12),
            ChoiceList<BillHistory>(
              items: [for (final h in BillHistory.values) (value: h, title: h.label, line: h.line, tag: null)],
              current: _currentHistory,
              onPick: (h) => popIfCurrent(ctx, h),
            ),
          ],
        );
      },
    );
    if (pick == null || !mounted) return;
    setState(() {
      billHistoryDemo = pick;
      _applyHistoryDemo();
      _demoRun++;
      _startKind = null;
    });
  }

  /// A bill just paid goes to the top of Recent, here and next time.
  void _addRecent() {
    final b = _flow.biller;
    if (b == null) return;
    final r = RecentBill(billerId: b.id, values: _savable(), amount: _flow.total, at: DateTime.now());
    for (final list in [_recent, billSessionPaid]) {
      list
        ..removeWhere((x) => x.sameBill(r.billerId, r.values))
        ..insert(0, r);
    }
  }

  @override
  void initState() {
    super.initState();
    final card = widget.scope?.options[widget.scope!.initial].value ?? widget.card;
    if (card != null) {
      _flow
        ..pick(billerById('card'))
        ..chooseCard('new');
      _setCard(card);
    }
    _applyHistoryDemo();
    _flow.addListener(_onFlow);
    if (widget.start case final s?) {
      _flow.pickSaved(s); // runs _onFlow: a postpaid bill starts loading
      if (widget.amount case final a? when s.biller.amount == AmountMode.entered) _flow.setAmount(a);
    }
  }

  // ── Scheduling (Schedule Bill Payment, and Schedule on the success screen) ──

  bool get _scheduling => widget.scheduleInto != null;
  UpcomingBook get _book => widget.scheduleInto ?? upcomingBook;
  late WhenDraft _when = WhenDraft.defaults(_book.today);
  bool _whenSet = false;
  bool _editingWhen = false;
  ScheduledPayment? _scheduled;

  /// Scheduled from the success screen: its round action says so.
  String? _scheduledFromSuccess;

  bool get _askWhen => _scheduling && _flow.step == BillSteps.review && (!_whenSet || _editingWhen);

  void _whenContinue() {
    if (_when.inPast(_book.now)) {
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
    final ok = await confirmScheduleCheck(context, _flow.total, code: _flow.otpRequired);
    if (!ok || !mounted) return;
    HapticFeedback.heavyImpact();
    final p = scheduledBill(id: _book.newId(), flow: _flow, when: _when);
    _book.add(p);
    setState(() => _scheduled = p);
  }

  /// The success screen's Schedule (in Remind monthly's place); once it's
  /// scheduled, the action opens Upcoming Payments instead.
  Future<void> _scheduleThis() async {
    if (_scheduledFromSuccess case final id?) {
      openUpcomingPayments(context, ring: id, fromAccount: widget.fromAccount);
      return;
    }
    final f = _flow;
    final b = f.biller!;
    final mark = PaymentMark(
      ScheduledPayment(
        id: '',
        kind: PayKind.bill,
        name: billName(f),
        sub: '',
        amount: f.total,
        start: _book.today,
        hour: 0,
        minute: 0,
        glyph: b.category.glyph,
      ),
    );
    final id = await scheduleFromSuccess(
      context,
      book: _book,
      kind: PayKind.bill,
      mark: mark,
      headline: '${_taka(f.total)} to ${billName(f)}',
      line: billLine(f),
      checkAmount: f.total,
      code: f.otpRequired,
      fromAccount: widget.fromAccount,
      build: (id, w) => scheduledBill(id: id, flow: f, when: w),
    );
    if (id != null && mounted) setState(() => _scheduledFromSuccess = id);
  }

  void _setCard(OneTimeCard card) => _flow
    ..answer('cardNumber', card.number)
    ..answer('holder', card.holder)
    ..pickBank(card.bank, card.branch);

  late int _scoped = widget.scope?.initial ?? 0;
  bool _choosingAccount = false;

  /// Another of the contact's cards: the amount and note stay.
  void _pickScoped(int i) {
    HapticFeedback.selectionClick();
    setState(() {
      _choosingAccount = false;
      if (i == _scoped) return;
      _scoped = i;
      _setCard(widget.scope!.options[i].value);
    });
  }

  @override
  void dispose() {
    _flow.removeListener(_onFlow);
    _flow.dispose();
    super.dispose();
  }

  void _onFlow() {
    if (_flow.currentField?.kind == FieldKind.fetch && _flow.fetchState == FetchState.idle) _flow.fetch();
    if (_flow.currentField?.kind == FieldKind.latestFetch) _flow.loadLatest();
    if (_flow.step == BillSteps.pick) {
      _savedNow = false;
    } else {
      _startKind = null;
    }
    // Another card tapped while When was open: When waits on the review.
    if (_flow.step != BillSteps.review) _editingWhen = false;
  }

  String _taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');

  Future<void> _pay() async {
    final ok = await showPinSheet(context, amount: _flow.total, verb: 'pay');
    if (ok != true || !mounted) return;
    if (_flow.otpRequired) {
      final otp = await showOtpSheet(context);
      if (otp != true || !mounted) return;
    }
    HapticFeedback.heavyImpact();
    _flow.markPaid();
    _addRecent();
    if (inLatest) {
      latestRecord(
        name: _flow.biller?.name ?? 'Bill',
        channel: 'Bill Payment',
        category: TxnCategory.bills,
        amount: _flow.total.toDouble(),
      );
    }
    widget.onPaid?.call(_flow.biller?.name ?? 'Bill', _flow.total);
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
                final kind = _flow.currentField?.kind;
                return Column(
                  children: [
                    if (_scheduled == null)
                      FlowHeader(
                        title: _scheduling ? 'Schedule' : 'Pay',
                        accent: _scheduling ? ' Bill Payment' : ' Bill',
                        onClose: () => Navigator.of(context).maybePop(),
                        // Demo only: hold the title for the first screen's cases.
                        onTitleHold: step == BillSteps.pick && !_scheduling ? _historyDemo : null,
                      ),
                    if (_scheduled != null)
                      Expanded(child: _scheduledPage())
                    else if (_choosingAccount && step != BillSteps.done)
                      Expanded(
                        child: ScopedAccountStep(scope: widget.scope!, selected: _scoped, onPick: _pickScoped),
                      )
                    else if (step == BillSteps.pick)
                      Expanded(
                        child: BillerPicker(
                          key: ValueKey(_demoRun),
                          saved: _saved,
                          onPick: _flow.pick,
                          onPickSaved: _flow.pickSaved,
                          onPickCard: (card) {
                            _flow
                              ..pick(billerById('card'))
                              ..chooseCard('new');
                            _setCard(card);
                          },
                          onPickOwnCard: (last4) => _flow
                            ..pick(billerById('card'))
                            ..chooseCard(last4),
                          recent: _recent,
                          onPickRecent: (r) => _flow.pickFilled(r.biller, r.values),
                          now: _flow.today,
                          initialKind: _startKind,
                          onKindShown: () => _startKind = null,
                        ),
                      )
                    else if (kind == FieldKind.bank)
                      Expanded(
                        child: BankStep(key: const ValueKey('bank'), onPick: _flow.pickBank, toCard: _billerCard()),
                      )
                    else if (kind == FieldKind.branch)
                      Expanded(
                        child: BranchStep(
                          bank: _flow.values['bank'] ?? '',
                          toCard: _billerCard(),
                          onPick: (b) => _flow.answer('branch', b),
                        ),
                      )
                    else if (step == BillSteps.done)
                      Expanded(child: _success(context))
                    else ...[
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
                          child: _conversation(context),
                        ),
                      ),
                      if (_flow.step == BillSteps.note)
                        NoteStep(onDone: _flow.setNote, suggestions: const ['This month', 'Family', 'Office'])
                      else if (_askWhen)
                        FlowPanel(child: _whenPanel())
                      else
                        FlowPanel(child: _panel(context)),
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

  // ── Conversation: pinned answers, then the question ──

  /// The biller card: answers accumulate as small lines; after the fetch, the
  /// customer in green. Tapping it starts over.
  Widget _billerCard() {
    final f = _flow;
    final b = f.biller!;
    return PinnedCard(
      key: const ValueKey('biller'),
      label: f.saved == null ? b.category.label : '${f.saved!.nickname} · ${b.category.label}',
      leading: BillerLogo(b.monogram, size: 38),
      value: b.name,
      valueTag: b.type.label,
      lines: _lines(),
      confirmed: f.bill != null ? '✓ ${f.bill!.customer}' : null,
      // From a contact the card asks "Which account?" (or nothing, with one card).
      onEdit: widget.scope == null
          ? f.startOver
          : widget.scope!.canChange
          ? () => setState(() => _choosingAccount = true)
          : null,
    );
  }

  List<String> _lines() {
    final f = _flow;
    final v = f.values;
    final lines = <String>[];
    var monthPinned = false;
    // A month picked on the grid rides on the first identifying line ("Account 1023 4471 · Sep 2026").
    String withMonth(String line) {
      if (monthPinned || v['month'] == null) return line;
      monthPinned = true;
      return '$line · ${monthLabel(v['month']!)}';
    }

    for (final field in f.fields) {
      final x = v[field.key];
      if (x == null) continue;
      switch (field.kind) {
        case FieldKind.number when field.key == 'cardNumber':
          lines.add('Card •• ${f.cardLast4}${v['holder'] == null ? '' : ' · ${v['holder']}'}');
        case FieldKind.number:
          lines.add(
            withMonth('${field.lineLabel} ${field.prefix == null ? group4(x) : '${field.prefix} ${_mobile(x)}'}'),
          );
        case FieldKind.cardPick:
          final card = f.card;
          if (card != null) lines.add('Card •• ${card.last4} · ${card.holder}');
        case FieldKind.bank:
          lines.add('$x${v['branch'] == null ? '' : ' · ${v['branch']}'}');
        case FieldKind.text || FieldKind.branch || FieldKind.fetch || FieldKind.latestFetch:
          break;
      }
    }
    return lines;
  }

  /// "1712 345678".
  String _mobile(String d) => d.length <= 4 ? d : '${d.substring(0, 4)} ${d.substring(4)}';

  Widget _conversation(BuildContext context) {
    final f = _flow;
    final step = f.step;
    final mode = f.biller!.amount;
    final cards = <Widget>[
      _billerCard(),
      if (f.amount != null && mode != AmountMode.fetched && step != BillSteps.amount)
        PinnedCard(
          key: const ValueKey('amount'),
          label: 'Amount',
          leading: const GlyphAvatar(PNGlyph.send),
          value: _taka(f.amount!),
          onEdit: () => f.edit(BillSteps.amount),
        ),
      if (f.note != null && step != BillSteps.note)
        PinnedCard(
          key: const ValueKey('note'),
          label: 'Note',
          leading: const GlyphAvatar(PNGlyph.edit),
          value: f.note!.isEmpty ? 'No note' : f.note!,
          onEdit: () => f.edit(BillSteps.note),
        ),
      if (_scheduling && _whenSet && !_askWhen && step == BillSteps.review)
        PinnedCard(
          key: const ValueKey('when'),
          label: 'When',
          leading: const GlyphAvatar(PNGlyph.calendar),
          value: _when.firstLine(_book.today),
          detail: _when.detail,
          onEdit: () => setState(() => _editingWhen = true),
        ),
    ];
    final (q, sub) = _askWhen
        ? ('When should it go?', 'It pays automatically on the day. Nothing leaves your account before then.')
        : _scheduling && step == BillSteps.review
        ? ('Ready to schedule', 'Check everything above. Tap any card to change it.')
        : _question();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final card in cards) Padding(padding: const EdgeInsets.only(bottom: 8), child: card),
        // The note question sits at the bottom with its options (NoteStep).
        if (step != BillSteps.note) ...[
          const SizedBox(height: 14),
          FlowQuestion(key: ValueKey((step, f.latestView, f.bill?.paid, _askWhen)), title: q, subtitle: sub),
        ],
        if (_scheduling && step == BillSteps.review && !_askWhen) ...[
          const SizedBox(height: 12),
          UpcomingNote(
            'Nothing leaves your account today. ${_when.repeat == null ? 'It goes' : 'The first payment goes'} on '
            '${weekdayShort(_when.date)} ${dayMonth(_when.date)} at ${_when.time}.'
            '${f.biller!.isCard ? ' Credit card bills go by BEFTN, so it reaches the card the next working day.' : ''}',
          ),
        ],
        if (f.currentField?.kind == FieldKind.latestFetch) ...[const SizedBox(height: 16), _latestContent()],
        if (f.currentField?.kind == FieldKind.fetch) ...[
          const SizedBox(height: 16),
          switch (f.fetchState) {
            FetchState.found => FetchedBillCard(bill: f.bill!),
            FetchState.notFound => const _FetchError(),
            _ => const _FetchSkeleton(),
          },
        ],
      ],
    );
  }

  /// The latest-bill step under the question: skeleton, bill, all paid up,
  /// the year grid, a paid month, or not found.
  Widget _latestContent() {
    final f = _flow;
    final bill = f.bill;
    Widget link(String label, VoidCallback onTap) => _TextLink(label: label, onTap: onTap);
    return switch (f.latestView) {
      LatestView.loading || LatestView.monthLoading => const _FetchSkeleton(label: false),
      LatestView.latest => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FetchedBillCard(bill: bill!),
          link('Pay a different month', f.openGrid),
        ],
      ),
      LatestView.allPaid => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _AllPaidCard(lastPaid: f.latest?.lastPaid),
          link('Pay a different month', f.openGrid),
        ],
      ),
      LatestView.grid => _YearGrid(flow: f),
      LatestView.monthBill when bill!.paid => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PaidCard(bill: bill),
          link('Pick another month', f.openGrid),
        ],
      ),
      LatestView.monthBill => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FetchedBillCard(bill: bill!),
          link('Pick another month', f.openGrid),
        ],
      ),
      LatestView.notFound => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _FetchError(),
          if (f.latest != null || !f.supportsLatest) link('Pick another month', f.openGrid),
        ],
      ),
    };
  }

  (String, String?) _latestQuestion() {
    final f = _flow;
    final brand = f.biller!.brand;
    final latest = f.latest;
    return switch (f.latestView) {
      LatestView.loading => ('Fetching your bill…', 'Checking $brand for the latest unpaid bill.'),
      LatestView.monthLoading => ('Fetching your bill…', 'Checking $brand for ${monthLabel(f.values['month']!)}.'),
      LatestView.latest when (latest?.unpaid.length ?? 0) > 1 => (
        'Your ${monthName(f.bill!.month)} bill',
        'Your oldest unpaid bill. ${_andList(latest!.unpaid.skip(1).map(monthName).toList())} '
            '${latest.unpaid.length > 2 ? 'are' : 'is'} also unpaid.',
      ),
      LatestView.latest => ('Your ${monthName(f.bill!.month)} bill', 'Latest unpaid bill, fetched automatically.'),
      LatestView.allPaid => ('You’re all paid up', 'No unpaid $brand bill on this account.'),
      LatestView.grid => (
        'Which month?',
        f.history != null ? 'Dots show what’s paid and what’s due.' : 'Pick the bill month.',
      ),
      LatestView.monthBill when f.bill!.paid => ('Already paid', null),
      LatestView.monthBill => ('Is this your bill?', null),
      LatestView.notFound => ('No bill found', null),
    };
  }

  /// "September", "September and October", "August, September and October".
  String _andList(List<String> xs) =>
      xs.length <= 1 ? xs.join() : '${xs.sublist(0, xs.length - 1).join(', ')} and ${xs.last}';

  (String, String?) _question() {
    final f = _flow;
    final field = f.currentField;
    if (field != null) {
      return switch (field.kind) {
        FieldKind.number || FieldKind.text => (field.label, null),
        FieldKind.latestFetch => _latestQuestion(),
        FieldKind.cardPick => ('Which card?', null),
        FieldKind.fetch => ('Is this your bill?', null),
        FieldKind.bank => ('Which bank?', null),
        FieldKind.branch => ('Which branch?', null),
      };
    }
    return switch (f.step) {
      BillSteps.amount => ('How much?', null),
      BillSteps.note => ('Add a note?', null),
      _ => ('Ready to pay', 'Check everything above. Tap any card to change it.'),
    };
  }

  // ── Bottom panel: the current question's controls ──

  Widget _panel(BuildContext context) {
    final f = _flow;
    final field = f.currentField;
    if (field != null) {
      return switch (field.kind) {
        FieldKind.number || FieldKind.text => _FieldPanel(
          key: ValueKey('field-${field.key}'),
          field: field,
          initial: f.drafts[field.key] ?? f.values[field.key],
          onDone: (v) => f.answer(field.key, v),
        ),
        FieldKind.latestFetch => _LatestPanel(
          key: ValueKey(('latest', f.latestView, f.bill?.paid, f.gridMonth)),
          flow: f,
          amount: f.bill == null ? '' : _taka(f.bill!.amount),
          onDone: () => Navigator.of(context).maybePop(),
          onReceipt: () => showPNToast(context, 'Receipt for ${monthLabel(f.bill!.month)} · ${f.bill!.customer}'),
        ),
        FieldKind.cardPick => _CardPickPanel(key: const ValueKey('cards'), onPick: f.chooseCard),
        FieldKind.fetch => _FetchPanel(
          key: ValueKey('fetch-${f.fetchState}'),
          flow: f,
          amount: f.bill == null ? '' : _taka(f.bill!.amount),
        ),
        FieldKind.bank || FieldKind.branch => const SizedBox.shrink(), // their own layouts
      };
    }
    return switch (f.step) {
      BillSteps.amount => AmountEntry(
        key: const ValueKey('amount'),
        balance: f.balance,
        initial: f.amount,
        // A card payment is an exact figure off the statement: no round-number chips.
        quick: f.biller!.isCard ? const [] : const [('৳500', 500), ('৳1,000', 1000), ('৳2,000', 2000)],
        issue: (v) =>
            v > f.balance ? (message: 'That’s more than your available balance.', action: null, onAction: null) : null,
        onContinue: f.setAmount,
      ),
      BillSteps.note => const SizedBox.shrink(), // under the question
      _ when _scheduling => SlideToSend(
        key: const ValueKey('schedule'),
        label: 'Slide to schedule',
        onComplete: _schedule,
      ),
      _ => _ReviewPanel(key: const ValueKey('review'), flow: f, total: _taka(f.total), onPay: _pay),
    };
  }

  /// "When should it go?": Date, Time, Repeats (and Ends), then Continue.
  Widget _whenPanel() => Column(
    key: const ValueKey('when'),
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      WhenRows(draft: _when, today: _book.today, onChanged: (w) => setState(() => _when = w), inSheet: false),
      const SizedBox(height: 12),
      PNButton(label: 'Continue', expand: true, onPressed: _whenContinue),
    ],
  );

  /// Scheduled: what was set up. Done goes back to Upcoming Payments with it ringed.
  Widget _scheduledPage() {
    final p = _scheduled!;
    final w = _when;
    return SuccessPage(
      title: 'Payment scheduled',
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

  // ── Done ──

  Widget _success(BuildContext context) {
    final f = _flow;
    final b = f.biller!;
    final v = f.values;
    final token = f.token;
    final note = f.note ?? '';
    // Who was paid. A card: the card, its holder and issuing bank. Any other
    // biller: its name and type (after the nickname, when saved) and the
    // number that identifies the customer.
    final cardLabel = f.card?.label ?? 'Card •• ${f.cardLast4}';
    final number = f.fields
        .where((x) => x.kind == FieldKind.number && x.key != 'cardNumber' && v[x.key] != null)
        .firstOrNull;
    final type = '${b.type.label[0]}${b.type.label.substring(1).toLowerCase()}';
    final String title;
    final String detail;
    if (b.isCard) {
      title = cardLabel;
      detail = '${f.card?.holder ?? v['holder'] ?? ''} · ${f.card?.bank ?? v['bank'] ?? ''} credit card';
    } else {
      title = f.saved != null ? '${f.saved!.nickname} · ${b.name} $type' : '${b.name} · $type';
      detail = number == null
          ? b.category.label
          : '${number.lineLabel} ${number.prefix == null ? group4(v[number.key]!) : '${number.prefix} ${_mobile(v[number.key]!)}'}';
    }
    return SuccessPage(
      key: ValueKey(f.reference),
      title: 'Payment successful',
      feedbackFeature: 'Bill pay',
      amount: f.total,
      status: b.isCard ? 'Reaches the card next working day · BEFTN' : 'Paid just now',
      fromName: widget.fromName,
      fromAccount: widget.fromAccount,
      toAvatar: BillerLogo(f.card?.network.toUpperCase() ?? b.monogram, size: 40),
      toTitle: title,
      toDetail: detail,
      details: [
        // First: it's what a prepaid customer needs most.
        if (token != null)
          successDetail(
            'Token',
            [for (var i = 0; i < token.length; i += 4) token.substring(i, i + 4)].join(' '),
            copy: true,
            accent: true,
          ),
        if (f.bill != null) successDetail('Customer', f.bill!.customer),
        if (f.bill != null) successDetail('Bill month', monthLabel(f.bill!.month)),
        successDetail('Transaction ID', f.reference ?? '', copy: true),
        if (note.isNotEmpty) successDetail('Notes', note),
        successDetail('Date & time', receiptDateTime(f.paidAt ?? DateTime.now())),
      ],
      inFavorites: f.saved != null || _savedNow,
      saveBill: !(f.biller?.isCard ?? false),
      // Your own card is yours already (the You page): nothing to save. Cards aren't saved bills.
      onFavorite: (f.biller?.isCard ?? false) && !f.oneTimeCard ? null : _saveBiller,
      onSchedule: _scheduleThis,
      scheduled: _scheduledFromSuccess != null,
      onDone: () => Navigator.of(context).maybePop(),
      shareName: '${Brand.app} bill ${f.reference}',
      shareText: '${Brand.app} bill payment · Transaction ID ${f.reference}',
    );
  }

  /// Save this bill (or Add to favorites for someone's card): asks for a
  /// nickname, then saves the biller with its answers. A second tap removes
  /// what was just saved; a biller that was saved before stays.
  Future<void> _saveBiller() async {
    final f = _flow;
    if (f.saved != null) {
      showPNToast(context, 'Already in Saved bills');
      return;
    }
    if (_savedNow) {
      // Undo: remove what was just saved.
      setState(() {
        _saved.removeWhere((s) => s.billerId == f.biller!.id && mapEquals(s.values, _savable()));
        _savedNow = false;
      });
      return;
    }
    // Someone's card: whose is it? A new one asks; one a Benny has says so,
    // with Undo. (Other bills are saved to Pay Bills with a name.)
    final v = f.values;
    if (f.biller!.isCard && f.oneTimeCard && (v['cardNumber']?.length ?? 0) == 16) {
      final card = ContactAccount(
        kind: AccountKind.card,
        title: '${v['bank'] ?? 'Credit'} credit card',
        number: v['cardNumber']!,
        branch: v['branch'],
        holder: v['holder'],
      );
      final who = await favoriteFromReceipt(
        context,
        (account: card, name: v['holder']),
        paid: f.total.round(),
        onUndo: () {
          if (mounted && _savedNow) _saveBiller(); // takes it back
        },
      );
      if (who == null || !mounted) return;
      setState(() {
        _saved.add(SavedBiller(nickname: '${who.firstName}’s card', billerId: f.biller!.id, values: _savable()));
        _savedNow = true;
      });
      return;
    }
    final name = await showGlassSheet<String>(
      context,
      builder: (_) =>
          _NicknameSheet(initial: f.biller!.isCard ? (f.card?.label ?? 'Card •• ${f.cardLast4}') : f.biller!.brand),
    );
    if (name == null || !mounted) return;
    HapticFeedback.selectionClick();
    setState(() {
      _saved.add(SavedBiller(nickname: name, billerId: f.biller!.id, values: _savable()));
      _savedNow = true;
    });
    showPNToast(context, 'Saved as “$name”');
  }

  /// What a saved biller stores: the identifying answers (not the month).
  Map<String, String> _savable() => {
    for (final e in _flow.values.entries)
      if (e.key != 'month') e.key: e.value,
  };
}

// ───────────────────────────── Field steps ─────────────────────────────

/// A number or text answer: a native glass field (number pad for digits,
/// grouped by 4; caps for names), the +880 prefix and a contacts button for
/// mobiles, and Continue once it's long enough.
class _FieldPanel extends StatefulWidget {
  const _FieldPanel({super.key, required this.field, required this.onDone, this.initial});
  final BillField field;
  final String? initial;
  final ValueChanged<String> onDone;

  @override
  State<_FieldPanel> createState() => _FieldPanelState();
}

class _FieldPanelState extends State<_FieldPanel> {
  late final _text = TextEditingController(
    text: widget.initial == null ? '' : (_isNumber ? _Group4Formatter.format(widget.initial!) : widget.initial),
  );

  bool get _isNumber => widget.field.kind == FieldKind.number;
  String get _value => _isNumber ? _text.text.replaceAll(RegExp(r'\D'), '') : _text.text.trim();
  bool get _valid => _value.length >= widget.field.min && _value.length <= widget.field.max;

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

  void _submit() {
    if (!_valid) return;
    HapticFeedback.selectionClick();
    widget.onDone(_value);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final f = widget.field;
    final hint = _isNumber && _value.isNotEmpty && !_valid
        ? (f.min == f.max ? '${f.max} digits (${_value.length}/${f.max})' : '${f.min}–${f.max} digits')
        : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: PNNativeGlass(
                height: 52,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      if (f.prefix != null) ...[
                        Text(f.prefix!, style: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 17)),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: TextField(
                          controller: _text,
                          autofocus: true,
                          keyboardType: _isNumber ? TextInputType.number : TextInputType.name,
                          textCapitalization: _isNumber ? TextCapitalization.none : TextCapitalization.characters,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.done,
                          style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17, letterSpacing: .5),
                          cursorColor: transferMatch,
                          inputFormatters: _isNumber
                              ? [_Group4Formatter(f.max)]
                              : [_UpperCaseFormatter(), LengthLimitingTextInputFormatter(f.max)],
                          // Native iOS edit menu: Paste and Scan Text (Live Text).
                          contextMenuBuilder: (context, state) => SystemContextMenu.isSupportedByField(state)
                              ? SystemContextMenu.editableText(editableTextState: state)
                              : AdaptiveTextSelectionToolbar.editableText(editableTextState: state),
                          decoration: InputDecoration.collapsed(
                            hintText: f.label,
                            hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 16),
                          ),
                          onSubmitted: (_) => _submit(),
                        ),
                      ),
                      if (_text.text.isNotEmpty)
                        PNPressable(
                          onTap: _text.clear,
                          scale: .9,
                          semanticLabel: 'Clear',
                          child: Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: PNIcon(PNGlyph.close, size: 16, color: c.textSecondary),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (f.prefix != null) ...[
              const SizedBox(width: 8),
              GlassCircleButton(
                icon: PNGlyph.phone,
                label: 'Pick from contacts',
                size: 52,
                onTap: () => showPNToast(context, 'Contacts access is coming soon'),
              ),
            ],
          ],
        ),
        if (hint != null) ...[
          const SizedBox(height: 8),
          Text(hint, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
        ],
        const SizedBox(height: 10),
        PNButton(label: 'Continue', expand: true, onPressed: _valid ? _submit : null),
      ],
    );
  }
}

/// Digits only, grouped by 4 ("1023 4471"), at most [max] digits.
class _Group4Formatter extends TextInputFormatter {
  _Group4Formatter([this.max = 16]);
  final int max;

  static String format(String digits) =>
      [for (var i = 0; i < digits.length; i += 4) digits.substring(i, (i + 4).clamp(0, digits.length))].join(' ');

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue value) {
    var d = value.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > max) d = d.substring(0, max);
    final text = format(d);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue value) =>
      value.copyWith(text: value.text.toUpperCase());
}

/// Saved cards, then a dashed "Pay another card · One time · not saved".
class _CardPickPanel extends StatelessWidget {
  const _CardPickPanel({super.key, required this.onPick});
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final card in savedCards)
          PNPressable(
            onTap: () => onPick(card.last4),
            scale: .98,
            semanticLabel: '${card.label}, ${card.holder}, ${card.bank}',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  BillerLogo(card.network.toUpperCase(), size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(card.label, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                        Text(
                          '${card.holder} · ${card.bank}',
                          style: PNTypography.caption2.copyWith(color: c.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        PNPressable(
          onTap: () => onPick('new'),
          scale: .98,
          semanticLabel: 'Pay another card, one time, not saved',
          child: CustomPaint(
            painter: _Dashed(c.textSecondary.withValues(alpha: .6)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  PNIcon(PNGlyph.plus, size: 18, color: c.textPrimary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Pay another card', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                  ),
                  Text('One time · not saved', style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Dashed extends CustomPainter {
  _Dashed(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, d + 6), p);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashed old) => old.color != color;
}

// ───────────────────────────── Fetch ─────────────────────────────

/// The bill the biller returned: customer, month, due date, any late fee,
/// and the amount due, large.
class FetchedBillCard extends StatelessWidget {
  const FetchedBillCard({super.key, required this.bill});
  final FetchedBill bill;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final label = PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13);
    final value = PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13, letterSpacing: 0);
    Widget row(String l, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(l, style: label),
          const Spacer(),
          Text(v, style: value),
        ],
      ),
    );
    return SpringIn(
      child: PNGlass(
        radius: BorderRadius.circular(22),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            row('Customer', bill.customer),
            row('Bill month', monthLabel(bill.month)),
            row('Due date', '${bill.due.day} ${monthLabel(monthKey(bill.due))}'),
            if (bill.lateFee > 0) ...[
              const SizedBox(height: 8),
              FlowWarning(
                'Includes a ${pnTaka(bill.lateFee, decimals: false).replaceFirst(' ', '')} late fee (paid after the due date).',
              ),
            ],
            const SizedBox(height: 10),
            Text('Amount due', style: label),
            Text(
              pnTaka(bill.amount, decimals: false).replaceFirst(' ', ''),
              style: PNTypography.amountXL.copyWith(color: c.textPrimary, fontSize: 34),
            ),
          ],
        ),
      ),
    );
  }
}

class _FetchSkeleton extends StatelessWidget {
  const _FetchSkeleton({this.label = true});

  /// "Fetching your bill…" inside the card (off when the title already says it).
  final bool label;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    Widget bar(double w) => Container(
      width: w,
      height: 12,
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(color: c.textSecondary.withValues(alpha: .18), borderRadius: BorderRadius.circular(6)),
    );
    return PNGlass(
      radius: BorderRadius.circular(22),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label) ...[
            Text('Fetching your bill…', style: PNTypography.caption1Semi.copyWith(color: c.textSecondary)),
            const SizedBox(height: 6),
          ],
          bar(220),
          bar(160),
          bar(190),
          const SizedBox(height: 8),
          bar(120),
        ],
      ),
    );
  }
}

class _FetchError extends StatelessWidget {
  const _FetchError();

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Text(
      'We couldn’t find a bill for this account and month.',
      style: PNTypography.body.copyWith(color: c.textSecondary, height: 1.4),
    );
  }
}

class _FetchPanel extends StatelessWidget {
  const _FetchPanel({super.key, required this.flow, required this.amount});
  final BillFlow flow;
  final String amount;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return switch (flow.fetchState) {
      FetchState.found => Row(
        children: [
          Expanded(
            child: FlowChip(label: 'Yes, pay $amount', primary: true, height: 48, onTap: flow.confirmBill),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FlowChip(label: 'No, change account', height: 48, onTap: flow.changeAccount),
          ),
        ],
      ),
      FetchState.notFound => FlowChip(label: 'Change account', height: 48, onTap: flow.changeAccount),
      _ => SizedBox(
        height: 48,
        child: Center(
          child: Text('Asking ${flow.biller!.brand}…', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        ),
      ),
    };
  }
}

// ───────────────────────────── Amount, review ─────────────────────────────

class _ReviewPanel extends StatelessWidget {
  const _ReviewPanel({super.key, required this.flow, required this.total, required this.onPay});
  final BillFlow flow;
  final String total;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (flow.paidVia != null) ...[
          Row(
            children: [
              Expanded(
                child: Text('Paid via', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
              ),
              Text(flow.paidVia!, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Row(
          children: [
            Expanded(
              child: Text('Total · no fee', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            ),
            Text(total, style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24)),
          ],
        ),
        const SizedBox(height: 12),
        SlideToSend(label: 'Slide to pay', onComplete: onPay),
      ],
    );
  }
}

class _NicknameSheet extends StatefulWidget {
  const _NicknameSheet({required this.initial});
  final String initial;

  @override
  State<_NicknameSheet> createState() => _NicknameSheetState();
}

class _NicknameSheetState extends State<_NicknameSheet> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final v = _text.text.trim();
    Navigator.of(context).pop(v.isEmpty ? widget.initial : v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('What should we call it?', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 4),
        Text('So you can find it next month.', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in const ['Electricity Home', 'Office', 'Mom’s house'])
              FlowChip(
                label: s,
                height: 34,
                onTap: () => _text.value = TextEditingValue(
                  text: s,
                  selection: TextSelection.collapsed(offset: s.length),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        PNNativeGlass(
          height: 50,
          overlay: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              child: TextField(
                controller: _text,
                autofocus: true,
                maxLength: 24,
                textCapitalization: TextCapitalization.words,
                style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17),
                decoration: const InputDecoration.collapsed(hintText: 'Or type a name').copyWith(counterText: ''),
                onSubmitted: (_) => _save(),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        FlowChip(label: 'Save', primary: true, height: 48, onTap: _save),
      ],
    );
  }
}

// ───────────────────────────── Latest bill, year grid ─────────────────────────────

/// A centred, underlined text link ("Pay a different month").
class _TextLink extends StatelessWidget {
  const _TextLink({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Center(
      child: PNPressable(
        onTap: onTap,
        scale: .96,
        semanticLabel: label,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Text(
            label,
            style: PNTypography.caption1Semi.copyWith(
              color: c.textPrimary,
              decoration: TextDecoration.underline,
              decorationColor: c.textPrimary.withValues(alpha: .6),
            ),
          ),
        ),
      ),
    );
  }
}

const _paidGreen = Color(0xFFA6E88A);
const _dueAmber = Color(0xFFFFD36B);

/// Nothing unpaid: a green ✓ and the last bill paid.
class _AllPaidCard extends StatelessWidget {
  const _AllPaidCard({required this.lastPaid});
  final FetchedBill? lastPaid;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final last = lastPaid;
    return SpringIn(
      child: PNGlass(
        radius: BorderRadius.circular(22),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFB9E894)),
              child: const Center(child: PNIcon(PNGlyph.check, size: 20, color: PNPalette.ink, stroke: 3)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                last == null
                    ? 'Every bill on this account is paid.'
                    : '${monthName(last.month)} paid on ${dayMonth(last.paidOn!)}',
                style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A month that's already paid: when, and how much.
class _PaidCard extends StatelessWidget {
  const _PaidCard({required this.bill});
  final FetchedBill bill;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final label = PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13);
    final value = PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13, letterSpacing: 0);
    Widget row(String l, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Text(l, style: label),
          const Spacer(),
          Text(v, style: value),
        ],
      ),
    );
    return SpringIn(
      child: PNGlass(
        radius: BorderRadius.circular(22),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFB9E894)),
                  child: const Center(child: PNIcon(PNGlyph.check, size: 12, color: PNPalette.ink, stroke: 3)),
                ),
                const SizedBox(width: 8),
                Text('Paid on ${dayMonth(bill.paidOn!)}', style: PNTypography.bodySemi.copyWith(color: _paidGreen)),
              ],
            ),
            const SizedBox(height: 8),
            row('Customer', bill.customer),
            row('Bill month', monthLabel(bill.month)),
            const SizedBox(height: 6),
            Text('Amount paid', style: label),
            Text(
              pnTaka(bill.amount, decimals: false).replaceFirst(' ', ''),
              style: PNTypography.amountXL.copyWith(color: c.textPrimary, fontSize: 30),
            ),
          ],
        ),
      ),
    );
  }
}

/// "‹ 2026 ›" over a 4×3 grid of months: the selected one purple, future
/// months dimmed and off, a dot under each (amber due, green paid) when the
/// biller shares its history.
class _YearGrid extends StatelessWidget {
  const _YearGrid({required this.flow});
  final BillFlow flow;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final f = flow;
    final history = f.history;
    Widget arrow(PNGlyph glyph, String label, bool enabled, VoidCallback onTap) => Opacity(
      opacity: enabled ? 1 : .3,
      child: GlassCircleButton(icon: glyph, label: label, size: 40, onTap: enabled ? onTap : null),
    );
    Widget cell(int month) {
      final key = monthKey(DateTime(f.gridYear, month));
      final future = f.isFuture(f.gridYear, month);
      final selected = key == f.gridMonth;
      final status = history?[key];
      return Expanded(
        child: Opacity(
          opacity: future ? .25 : 1,
          child: PNPressable(
            onTap: future ? null : () => f.selectMonth(month),
            scale: .95,
            semanticLabel: [
              '${monthNames[month - 1]} ${f.gridYear}',
              if (status == MonthStatus.due) 'due',
              if (status == MonthStatus.paid) 'paid',
              if (selected) 'selected',
            ].join(', '),
            child: AnimatedContainer(
              duration: PNMotion.fast,
              height: 62,
              margin: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: selected
                    ? context.pn.colors.accent.withAlpha(0xD9)
                    : Colors.white.withValues(alpha: c.isDark ? .08 : .55),
                border: Border.all(
                  color: selected
                      ? Colors.white.withValues(alpha: .35)
                      : Colors.white.withValues(alpha: c.isDark ? .16 : .7),
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    monthShort(month),
                    style: PNTypography.bodySemi.copyWith(color: selected ? Colors.white : c.textPrimary),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: switch (status) {
                        MonthStatus.due => _dueAmber,
                        MonthStatus.paid => _paidGreen,
                        null => Colors.transparent,
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget legend(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 6),
        Text(label, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
      ],
    );

    return SpringIn(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              arrow(PNGlyph.chevronLeft, 'Previous year', f.canYearBack, f.yearBack),
              SizedBox(
                width: 96,
                child: Text(
                  '${f.gridYear}',
                  textAlign: TextAlign.center,
                  style: PNTypography.titleL.copyWith(color: c.textPrimary),
                ),
              ),
              arrow(PNGlyph.chevronRight, 'Next year', f.canYearForward, f.yearForward),
            ],
          ),
          const SizedBox(height: 10),
          for (var r = 0; r < 3; r++) Row(children: [for (var i = 1; i <= 4; i++) cell(r * 4 + i)]),
          if (history != null) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [legend(_dueAmber, 'Due'), const SizedBox(width: 18), legend(_paidGreen, 'Paid')],
            ),
          ],
        ],
      ),
    );
  }
}

/// The latest-bill step's actions.
class _LatestPanel extends StatelessWidget {
  const _LatestPanel({
    super.key,
    required this.flow,
    required this.amount,
    required this.onDone,
    required this.onReceipt,
  });
  final BillFlow flow;
  final String amount;
  final VoidCallback onDone;
  final VoidCallback onReceipt;

  @override
  Widget build(BuildContext context) {
    final f = flow;
    Widget primary(String label, VoidCallback? onTap) => Opacity(
      opacity: onTap == null ? .5 : 1,
      child: FlowChip(label: label, primary: true, height: 48, onTap: onTap),
    );
    Widget secondary(String label, VoidCallback onTap) => FlowChip(label: label, height: 48, onTap: onTap);
    Widget pair(Widget a, Widget b) => Row(
      children: [
        Expanded(child: a),
        const SizedBox(width: 8),
        Expanded(child: b),
      ],
    );
    final month = f.gridMonth;
    return switch (f.latestView) {
      LatestView.loading ||
      LatestView.monthLoading => SizedBox(width: double.infinity, child: primary('Yes, pay', null)),
      LatestView.latest => pair(
        primary('Yes, pay $amount', f.confirmBill),
        secondary('No, change account', f.changeAccount),
      ),
      LatestView.allPaid => SizedBox(width: double.infinity, child: primary('Done', onDone)),
      LatestView.grid when f.latest != null => pair(
        primary(month == null ? 'Get bill' : 'Get ${monthLabel(month)} bill', month == null ? null : f.getMonth),
        secondary('Back to latest bill', f.backToLatest),
      ),
      LatestView.grid => Row(
        children: [
          Expanded(
            child: primary(
              month == null ? 'Get bill' : 'Get ${monthLabel(month)} bill',
              month == null ? null : f.getMonth,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: secondary('Change account', f.changeAccount)),
        ],
      ),
      LatestView.monthBill when f.bill!.paid => SizedBox(
        width: double.infinity,
        child: primary('View receipt', onReceipt),
      ),
      LatestView.monthBill => SizedBox(width: double.infinity, child: primary('Yes, pay $amount', f.confirmBill)),
      LatestView.notFound => secondary('Change account', f.changeAccount),
    };
  }
}

/// Demo only: which bills this customer has paid before (hold "Pay Bill").
enum BillHistory {
  none('No bills yet', 'First time: nothing saved, nothing paid'),
  recentOnly('Recent bills, nothing saved', 'Paid a few bills, saved none'),
  favoritesOnly('Saved bills, no recent bills', 'Saved bills, nothing paid yet'),
  full('Saved bills and recent', 'What Pay Bill shows today');

  const BillHistory(this.label, this.line);
  final String label;
  final String line;
}

/// The demo's choice, for the rest of the session; null follows Home.
BillHistory? billHistoryDemo;
