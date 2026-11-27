import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../bills/biller_picker.dart' show BillerLogo;
import '../bills/otp_sheet.dart';
import '../dashboard/overlays/home_menu.dart' show GlassMenuRow, showAnchoredMenu;
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton, showGlassSheet;
import '../transfer/bank_data.dart' show bankNamed;
import '../transfer/bank_step.dart' show BankLogo;
import '../transfer/done_step.dart';
import '../transfer/flow_ui.dart';
import '../transfer/transfer_data.dart' show ownBank, primeNow;
import '../transfer/transfer_flow.dart' show receiptDateTime;
import '../transfer/transfer_keypad.dart';
import '../transfer/who_step.dart' show TransferLabel;
import 'add_money_data.dart';
import '../business/business_mode.dart' show inBusiness;
import '../../brand/brand_config.dart';

/// The sample customer's saved sources and history, kept for the session.
final personalAddMoneyBook = AddMoneyBook.sample();

/// The business's saved sources: none yet (never the personal ones).
final businessAddMoneyBook = AddMoneyBook();

/// The saved sources of the mode the app is in.
AddMoneyBook get sampleAddMoneyBook => inBusiness ? businessAddMoneyBook : personalAddMoneyBook;

/// Business mode's first source: your own personal account.
const personalSource = MoneySource(
  kind: SourceKind.account,
  name: 'MARIAH KHATUN',
  number: '290122309621',
  type: 'Personal',
  own: true,
);

/// Where Add Money opens.
enum AddMoneyStart {
  /// "Where's it coming from?".
  sources,

  /// A new Prime Bank source (the account sheet's "From card").
  primeNumber,

  /// Another bank, card or wallet already chosen (the account sheet's "bKash / Nagad").
  other,

  /// Only saving one of the customer's own accounts or cards (My Bennys'
  /// "Add your account or card"): account or card, number, name check, card
  /// details, then saved, with no money moved.
  saveSource,
}

enum _View { flow, done, history }

enum _Step { source, where, kind, number, confirm, cardSec, amount, note, review }

/// Where a new source is.
enum _Where { prime, other }

/// How long a tapped answer stays lit, with the others faded, before the next turn.
const _settleTime = Duration(milliseconds: 170);

/// Add Money, as one conversation like Transfer's: where the money is coming
/// from (a saved account or card, or a new source), then each answer pinned
/// beneath the last (Prime Bank, account or card, the number, the holder's
/// name, a new card's expiry and CVV), the amount, a note, the review, then a
/// code or the payment partner's page, and the result. A pinned answer never
/// changes once it appears; tapping it reopens its question. History sits
/// behind the clock on the first page. The source is always the customer's own.
class AddMoneyScreen extends StatefulWidget {
  const AddMoneyScreen({
    super.key,
    this.book,
    this.bank,
    this.start = AddMoneyStart.sources,
    this.from,
    this.amount,
    this.toName = 'Mariah Khatun',
    this.toAccount = '290122309621',
    this.today,
  });

  /// Saved sources and history. Defaults to the sample customer's.
  final AddMoneyBook? book;

  /// Defaults to the mock bank, which finds every number in [toName].
  final AddMoneyBank? bank;
  final AddMoneyStart start;

  /// Opens on "How much?" with this saved source as From (My Bennys' "Add
  /// money from this account").
  final MoneySource? from;

  /// With [from]: the amount too, so it opens on the review (the Add Money
  /// widget's quick amounts). The code check still runs on adding. Without
  /// [from] it's filled in on the keypad (a loan's shortfall).
  final int? amount;

  /// The customer: holder of every source, and of the account the money goes to.
  final String toName;
  final String toAccount;

  /// For checking a card's expiry. Defaults to now.
  final DateTime? today;

  @override
  State<AddMoneyScreen> createState() => _AddMoneyScreenState();
}

class _AddMoneyScreenState extends State<AddMoneyScreen> {
  late final AddMoneyBook _book = widget.book ?? sampleAddMoneyBook;
  late final AddMoneyBank _bank = widget.bank ?? MockAddMoneyBank(holder: widget.toName.toUpperCase());
  final _scroll = ScrollController();
  _View _view = _View.flow;
  _Step _step = _Step.source;

  // The answers so far, each its own pinned card.
  /// A saved source picked on the first page: the only card for the source.
  MoneySource? _saved;
  _Where? _where;
  SourceKind? _kind;
  String _entry = '';
  MoneySource? _lookup;
  String? _notFound;

  /// Confirmed as the customer's ("Yes, that's mine"), or another bank's.
  MoneySource? _src;

  /// The confirmed number is already saved: no expiry and CVV.
  bool _known = false;
  String _expiry = '';
  bool _cvvGiven = false;
  int _amount = 0;
  bool _amountDone = false;
  String _note = '';
  bool _noteDone = false;

  /// The answer lit for a moment before the next turn ("saved:5267", "where:prime").
  String? _tapped;

  /// The result on show, whether it was opened from history, and whether its
  /// source was saved before this payment.
  AddRecord? _record;
  bool _fromHistory = false;
  bool _wasSaved = false;

  String get _toLast4 => widget.toAccount.substring(widget.toAccount.length - 4);
  String _taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');

  @override
  void initState() {
    super.initState();
    if (widget.from case final s?) {
      _saved = _book.savedFor(s) ?? s;
      if (widget.amount case final a? when a > 0) {
        _amount = a;
        _amountDone = true;
        _noteDone = true;
      }
      _step = _next;
      return;
    }
    // An amount without a source (a loan's shortfall): filled in on the keypad.
    if (widget.amount case final a? when a > 0) _amount = a;
    switch (widget.start) {
      case AddMoneyStart.sources:
        break;
      case AddMoneyStart.primeNumber || AddMoneyStart.saveSource:
        _where = _Where.prime;
        _step = _Step.kind;
      case AddMoneyStart.other:
        _pickWhere(_Where.other, now: true);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// The source being added from, whichever way it was given.
  MoneySource? get _source => _saved ?? _src;

  /// A card asks for its expiry and CVV unless it is saved.
  bool get _needsSecurity => _source != null && _source!.isCard && _saved == null && !_known && !_cvvGiven;

  /// The next unanswered question. After an edit, straight back to the
  /// review once nothing is missing.
  _Step get _next => _source == null
      ? (_where == null
            ? _Step.source
            : _kind == null
            ? _Step.kind
            : _lookup != null
            ? _Step.confirm
            : _Step.number)
      : _needsSecurity
      ? _Step.cardSec
      : !_amountDone
      ? _Step.amount
      : !_noteDone
      ? _Step.note
      : _Step.review;

  void _go(_Step s) {
    setState(() => _step = s);
    _follow = true;
    _glide();
  }

  /// Keep the newest question in view while the page settles (the keyboard
  /// rising, the panel growing), until the customer scrolls themselves.
  bool _follow = false;

  bool get _savingOnly => widget.start == AddMoneyStart.saveSource;

  void _advance() {
    // Saving only: once the source is complete, it's saved and that's all.
    if (_savingOnly && _source != null && !_needsSecurity) return _saveAndClose();
    _go(_next);
  }

  void _saveAndClose() {
    final s = _src!;
    final saved = _book.save(_cvvGiven ? s.withExpiry(_expiry) : s);
    HapticFeedback.mediumImpact();
    showPNToast(context, saved ? 'Saved to your accounts' : 'It’s already one of your saved ${s.noun}s');
    Navigator.of(context).maybePop();
  }

  /// The conversation glides down to the new question instead of jumping,
  /// so the answers above visibly stay put.
  void _glide() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || !_scroll.hasClients) return;
    _scroll.animateTo(_scroll.position.maxScrollExtent, duration: PNMotion.base, curve: Curves.easeOutCubic);
  });

  /// A tapped answer lights up and the others fade, then the next turn.
  void _settle(String key, VoidCallback then) {
    if (_tapped != null) return;
    HapticFeedback.selectionClick();
    setState(() => _tapped = key);
    Future<void>.delayed(_settleTime, () {
      if (!mounted) return;
      setState(() => _tapped = null);
      then();
    });
  }

  /// Everything about the source, cleared; amount and note stay.
  void _clearSource() {
    _saved = null;
    _where = null;
    _kind = null;
    _entry = '';
    _lookup = null;
    _notFound = null;
    _src = null;
    _known = false;
    _expiry = '';
    _cvvGiven = false;
  }

  void _pickSaved(MoneySource s) {
    _clearSource();
    _saved = s;
    _advance();
  }

  void _pickWhere(_Where w, {bool now = false}) {
    _clearSource();
    _where = w;
    if (w == _Where.other) _src = const MoneySource.other();
    if (now) {
      _step = _next;
    } else {
      _advance();
    }
  }

  void _pickKind(SourceKind k) {
    final where = _where;
    _clearSource();
    _where = where;
    _kind = k;
    _advance();
  }

  Future<void> _lookUp(String digits) async {
    _entry = digits;
    final found = await _bank.lookup(digits, _kind!);
    if (!mounted) return;
    if (found == null) {
      setState(() => _notFound = 'No ${Brand.bank} ${_kind!.noun} has this number. Check it and try again.');
      return;
    }
    _notFound = null;
    _lookup = _book.savedFor(found) ?? found;
    _advance();
  }

  void _confirm() {
    final l = _lookup!;
    _src = l;
    _known = _book.isSaved(l);
    _advance();
  }

  /// "No, edit number": back to the number, still in the field.
  void _editNumber() {
    _lookup = null;
    _src = null;
    _known = false;
    _expiry = '';
    _cvvGiven = false;
    _go(_Step.number);
  }

  void _removeSaved(MoneySource s, Rect at) {
    HapticFeedback.mediumImpact();
    showAnchoredMenu(
      context,
      anchor: at,
      rows: (close) => [
        GlassMenuRow(
          label: 'Remove saved source',
          icon: PNGlyph.minusCircle,
          destructive: true,
          onTap: () {
            close();
            _book.remove(s);
            showPNToast(context, 'Removed from your saved sources');
          },
        ),
      ],
    );
  }

  // ── Paying ──

  String _reference() => 'AM${26286000 + math.Random().nextInt(999)}';

  void _finish(AddOutcome outcome, MoneySource source, {String? reason}) {
    HapticFeedback.heavyImpact();
    // A new card keeps its expiry, for saving it afterwards.
    if (source.isCard && _cvvGiven) source = source.withExpiry(_expiry);
    final r = AddRecord(
      outcome: outcome,
      source: source,
      amount: _amount,
      note: _note,
      reference: _reference(),
      at: DateTime.now(),
      reason: reason,
    );
    _wasSaved = _book.isSaved(source);
    _book.record(r);
    setState(() {
      _record = r;
      _fromHistory = false;
      _view = _View.done;
    });
  }

  Future<void> _pay() async {
    final src = _source!;
    if (src.isOther) {
      final result = await showPaymentPage(context, amount: _amount);
      if (!mounted) return;
      switch (result) {
        case GatewayResult.paid:
          _finish(AddOutcome.added, const MoneySource.other(method: 'Visa card •• 1881'));
        case GatewayResult.declined:
          _finish(AddOutcome.failed, const MoneySource.other(), reason: 'Declined by your bank');
        case GatewayResult.noAnswer:
          _finish(AddOutcome.confirming, const MoneySource.other());
        case null:
          // Closed by the customer: nothing is recorded.
          showPNToast(context, 'Payment cancelled. Nothing was added.');
      }
      return;
    }
    final ok = await showOtpSheet(context, to: 'your registered number,\n${_bank.codeSentTo}');
    if (ok != true || !mounted) return;
    final reason = await _bank.debit(src, _amount);
    if (!mounted) return;
    _finish(reason == null ? AddOutcome.added : AddOutcome.failed, src, reason: reason);
  }

  /// "Try again" and "Add again": the review with the same source, amount
  /// and note. A new card asks for its CVV again.
  void _again(AddRecord r) {
    _clearSource();
    final s = r.source;
    final saved = _book.savedFor(s);
    if (saved != null) {
      _saved = saved;
    } else if (s.isOther) {
      _where = _Where.other;
      _src = const MoneySource.other();
    } else {
      _where = _Where.prime;
      _kind = s.kind;
      _entry = s.number;
      _lookup = s;
      _src = s;
    }
    _amount = r.amount;
    _amountDone = true;
    _note = r.note;
    _noteDone = true;
    _record = null;
    _view = _View.flow;
    _advance();
  }

  /// One tap saves the source, a second undoes it.
  void _toggleSaved() {
    final s = _record!.source;
    if (_wasSaved) return showPNToast(context, 'Already saved');
    HapticFeedback.selectionClick();
    _book.isSaved(s) ? _book.remove(s) : _book.save(s);
  }

  // ── Layout ──

  /// Back where there is somewhere inside Add Money to go back to.
  bool get _canGoBack =>
      _view == _View.history || (_view == _View.done && _fromHistory) || (_view == _View.flow && _step == _Step.where);

  void _leave() {
    if (!_canGoBack) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      if (_view == _View.history) {
        _view = _View.flow;
      } else if (_view == _View.done) {
        _view = _View.history;
        _record = null;
      } else {
        _step = _Step.source;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PopScope(
      canPop: !_canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: c.canvas,
        resizeToAvoidBottomInset: true,
        body: Stack(
          children: [
            const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
            SafeArea(
              bottom: false,
              child: ListenableBuilder(
                listenable: _book,
                builder: (context, _) => Column(
                  children: [
                    _Header(
                      title: _savingOnly ? ('My', ' Bennys') : ('Add', ' Money'),
                      back: _canGoBack,
                      onLeft: _leave,
                      // History is reached from the first page only.
                      onHistory: _view == _View.flow && _step == _Step.source
                          ? () => setState(() => _view = _View.history)
                          : null,
                    ),
                    Expanded(
                      child: switch (_view) {
                        _View.history => _history(context),
                        _View.done => _result(context),
                        _View.flow => _flow(context),
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _pad = EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16);

  Widget _flow(BuildContext context) {
    final step = _step;
    // The first page and "Where's the new source?" stand on their own: no pinned answers.
    if (step == _Step.source && !_book.nothingSaved) return _savedPage(context);
    final standalone = step == _Step.source || step == _Step.where;
    final panel = _panel(context);
    return Column(
      children: [
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n is UserScrollNotification) _follow = false;
              return false;
            },
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: (n) {
                if (_follow && n.metrics.extentAfter > 0) _glide();
                return false;
              },
              child: SingleChildScrollView(
                controller: _scroll,
                padding: _pad,
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!standalone)
                      for (final card in _pins()) Padding(padding: const EdgeInsets.only(bottom: 8), child: card),
                    ..._question(context),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (step == _Step.note)
          NoteStep(
            onDone: (v) {
              _note = v.trim();
              _noteDone = true;
              _advance();
            },
          )
        else if (step == _Step.number)
          _NumberField(
            key: ValueKey(('number', _kind)),
            kind: _kind!,
            initial: _entry,
            error: _notFound,
            onChanged: (d) {
              _entry = d;
              if (_notFound != null) setState(() => _notFound = null);
            },
            onContinue: _lookUp,
          )
        else if (panel != null)
          FlowPanel(child: panel),
      ],
    );
  }

  // ── The first page: the customer's saved accounts and cards ──

  Widget _savedPage(BuildContext context) {
    final busy = _tapped != null;
    Widget group(String label, List<MoneySource> items) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 22),
        TransferLabel(label),
        for (final s in items)
          _SavedRow(
            source: s,
            state: _tapState('saved:${s.number}'),
            onTap: () => _settle('saved:${s.number}', () => _pickSaved(s)),
            onLongPress: (r) => _removeSaved(s, r),
          ),
      ],
    );
    final (accounts, cards) = (_book.accounts, _book.cards);
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: _pad,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 14),
                _firstQuestion(),
                if (accounts.isNotEmpty) group('Your ${Brand.bank} accounts', accounts),
                if (cards.isNotEmpty) group('Your ${Brand.bank} cards', cards),
              ],
            ),
          ),
        ),
        AnimatedOpacity(
          duration: _settleTime,
          opacity: busy ? .35 : 1,
          child: _NewSourceBar(onTap: () => _go(_Step.where)),
        ),
      ],
    );
  }

  FlowQuestion _firstQuestion() => FlowQuestion(
    key: const ValueKey('source'),
    title: 'Where’s it coming from?',
    subtitle: inBusiness
        ? 'It goes into your business account •• $_toLast4.'
        : 'It goes into your ${Brand.app} account •• $_toLast4.',
  );

  /// Lit while it is the tapped answer, faded while another is.
  _TapState _tapState(String key) => _tapped == null
      ? _TapState.idle
      : _tapped == key
      ? _TapState.picked
      : _TapState.faded;

  /// Prime Bank, or another bank, card or wallet.
  List<Widget> _whereAnswers() => [
    // Business: money from your own personal account first.
    if (inBusiness)
      _Pill(
        leading: BankLogo(bank: bankNamed(primeNow)!, size: 34),
        title: personalSource.title,
        line: personalSource.line,
        state: _tapState('where:own'),
        onTap: () => _settle('where:own', () => _pickSaved(personalSource)),
      ),
    _Pill(
      leading: BankLogo(bank: bankNamed(ownBank)!, size: 34),
      title: '${Brand.bank}',
      line: 'An account or a card',
      state: _tapState('where:prime'),
      onTap: () => _settle('where:prime', () => _pickWhere(_Where.prime)),
    ),
    _Pill(
      // A generic payment mark: bKash is only one of the things it can be.
      leading: const SourceAvatar(MoneySource.other(), size: 34),
      title: 'Another bank, card or wallet',
      line: 'bKash, Nagad, any card or net banking',
      state: _tapState('where:other'),
      onTap: () => _settle('where:other', () => _pickWhere(_Where.other)),
    ),
  ];

  // ── The conversation: each answer its own card, oldest first ──

  /// The answers so far. The card for the question being asked is left out,
  /// as in Transfer; the rest never change once they appear.
  List<Widget> _pins() {
    final step = _step;
    final s = _source;
    final kind = _kind;
    return [
      if (_saved case final saved?)
        PinnedCard(
          key: const ValueKey('from'),
          label: 'From',
          leading: SourceAvatar(saved, size: 38),
          value: saved.title,
          detail: saved.line,
          onEdit: () => _go(_Step.source),
        )
      else if (_where case final where?) ...[
        PinnedCard(
          key: const ValueKey('from'),
          label: 'From',
          leading: where == _Where.prime
              ? BankLogo(bank: bankNamed(ownBank)!, size: 38)
              : const SourceAvatar(MoneySource.other(), size: 38),
          value: where == _Where.prime ? '${Brand.bank}' : 'Another bank, card or wallet',
          detail: where == _Where.other ? 'You’ll choose on the secure payment page' : null,
          // With nothing saved, "Where's it coming from?" is the question that asks it.
          // Saving one of your own: it's Prime Bank, nothing to change.
          onEdit: _savingOnly ? null : () => _go(_book.nothingSaved ? _Step.source : _Step.where),
        ),
        if (where == _Where.prime && kind != null && step != _Step.kind)
          PinnedCard(
            key: const ValueKey('kind'),
            label: 'Account or card',
            leading: GlyphAvatar(kind == SourceKind.card ? PNGlyph.card : PNGlyph.bank),
            value: kind == SourceKind.card ? 'Card' : 'Account',
            onEdit: () => _go(_Step.kind),
          ),
        if (kind != null && _entry.isNotEmpty && step != _Step.number && step != _Step.kind)
          PinnedCard(
            key: const ValueKey('number'),
            label: kind == SourceKind.card ? 'Card number' : 'Account number',
            leading: const GlyphAvatar(PNGlyph.hash),
            value: groupNumber(_entry),
            onEdit: _editNumber,
          ),
        if (kind != null && _src != null && step != _Step.kind)
          PinnedCard(
            key: const ValueKey('name'),
            label: kind == SourceKind.card ? 'Name on card' : 'Account name',
            leading: const GlyphAvatar(PNGlyph.checkCircle),
            value: '✓ Verified · ${_src!.name}',
            verified: true,
            // The bank's answer, not the customer's: nothing to change here.
            onEdit: null,
          ),
      ],
      if (s != null && s.isCard && _cvvGiven && step != _Step.cardSec)
        PinnedCard(
          key: const ValueKey('security'),
          label: 'Expiry and CVV',
          leading: const GlyphAvatar(PNGlyph.lock),
          value: '$_expiry · •••',
          onEdit: () {
            _cvvGiven = false;
            _go(_Step.cardSec);
          },
        ),
      if (_amountDone && step != _Step.amount)
        PinnedCard(
          key: const ValueKey('amount'),
          label: 'Amount',
          leading: const GlyphAvatar(PNGlyph.send),
          value: _taka(_amount),
          onEdit: () => _go(_Step.amount),
        ),
      if (_noteDone && step != _Step.note)
        PinnedCard(
          key: const ValueKey('note'),
          label: 'Note',
          leading: const GlyphAvatar(PNGlyph.edit),
          value: _note.isEmpty ? 'No note' : _note,
          onEdit: () => _go(_Step.note),
        ),
    ];
  }

  List<Widget> _question(BuildContext context) {
    final step = _step;
    final kind = _kind;
    final lookup = _lookup;
    final (String, String?)? q = switch (step) {
      _Step.source => null, // the first page, nothing saved: built below
      _Step.where => ('Where’s the new source?', null),
      _Step.kind => ('Account or card?', null),
      _Step.number =>
        kind == SourceKind.card
            ? ('What’s the card number?', '16 digits, on the front of the card.')
            : ('What’s the account number?', '13 digits.'),
      _Step.confirm => (
        'Is this the right ${kind!.noun}?',
        _book.isSaved(lookup!) ? 'It’s already one of your saved ${kind.noun}s.' : null,
      ),
      _Step.cardSec => (
        'Expiry and CVV?',
        'Both are on the card. Save the card afterwards and you won’t be asked again.',
      ),
      _Step.amount => ('How much?', widget.from != null ? 'Into your ${Brand.app} account •• $_toLast4.' : null),
      _Step.review => ('Ready to add', 'Check everything above. Tap any card to change it.'),
      // The note question sits at the bottom with its options (NoteStep).
      _Step.note => null,
    };
    return [
      if (step == _Step.source) ...[const SizedBox(height: 14), _firstQuestion()],
      if (q != null) ...[
        const SizedBox(height: 14),
        FlowQuestion(key: ValueKey(step), title: q.$1, subtitle: q.$2),
      ],
      if (step == _Step.source || step == _Step.where) ...[const SizedBox(height: 16), ..._whereAnswers()],
      if (step == _Step.kind) ...[
        const SizedBox(height: 16),
        _Pill(
          leading: const GlyphAvatar(PNGlyph.bank),
          title: 'Account',
          line: 'A ${Brand.bank} account number',
          state: _tapState('kind:account'),
          onTap: () => _settle('kind:account', () => _pickKind(SourceKind.account)),
        ),
        _Pill(
          leading: const GlyphAvatar(PNGlyph.card),
          title: 'Card',
          line: 'A ${Brand.bank} debit or credit card',
          state: _tapState('kind:card'),
          onTap: () => _settle('kind:card', () => _pickKind(SourceKind.card)),
        ),
      ],
    ];
  }

  // ── Bottom panel ──

  Widget? _panel(BuildContext context) {
    final c = context.pn.colors;
    switch (_step) {
      case _Step.confirm:
        // As in Transfer: the name the bank holds waits here, under the question.
        final l = _lookup!;
        return Column(
          key: const ValueKey('confirm'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.name, style: PNTypography.titleL.copyWith(color: c.textPrimary)),
            Text('${l.kindLabel} •• ${l.last4}', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FlowChip(label: 'Yes, that’s mine', primary: true, height: 46, onTap: _confirm),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FlowChip(label: 'No, edit number', height: 46, onTap: _editNumber),
                ),
              ],
            ),
          ],
        );
      case _Step.cardSec:
        return _CardSecurity(
          key: const ValueKey('security'),
          today: widget.today ?? DateTime.now(),
          initialExpiry: _expiry,
          // The CVV is used for this payment only and never shown or kept.
          onContinue: (expiry) {
            _expiry = expiry;
            _cvvGiven = true;
            _advance();
          },
        );
      case _Step.amount:
        return AmountEntry(
          key: const ValueKey('amount-entry'),
          balance: 0,
          initial: _amount == 0 ? null : _amount,
          quick: const [],
          line: (v) => v > AddMoneyConfig.maxAmount
              ? (text: 'That’s more than the ${_taka(AddMoneyConfig.maxAmount)} you can add at once', warn: true)
              : (text: '', warn: false),
          onContinue: (v) {
            _amount = v;
            _amountDone = true;
            _advance();
          },
        );
      case _Step.review:
        final src = _source!;
        final muted = PNTypography.caption1.copyWith(color: c.textSecondary);
        return Column(
          key: const ValueKey('review'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('You’re adding', style: muted)),
                Text(_taka(_amount), style: PNTypography.amountL.copyWith(color: c.textPrimary, fontSize: 24)),
              ],
            ),
            const SizedBox(height: 4),
            // Always the customer's own account: a line, not a card to change.
            Row(
              children: [
                Expanded(child: Text('To', style: muted)),
                Text(
                  '${Brand.app} account •• $_toLast4',
                  style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, letterSpacing: 0),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              src.isOther
                  ? 'Next, you pay on our payment partner’s secure page. It opens here, inside the app.'
                  : 'Next, we text a code to your registered number.',
              style: muted.copyWith(height: 1.4),
            ),
            const SizedBox(height: 12),
            SlideToSend(label: src.isOther ? 'Slide to pay securely' : 'Slide to add', onComplete: _pay),
          ],
        );
      default:
        return null;
    }
  }

  // ── Result ──

  Widget _result(BuildContext context) {
    final r = _record!;
    final s = r.source;
    final SuccessParty from = (
      avatar: SourceAvatar(s, size: 40),
      title: s.title,
      detail: s.isOther && s.method == null ? 'On the secure payment page' : s.line,
    );
    final to = SuccessPage.account(name: widget.toName, number: widget.toAccount);
    void close() => Navigator.of(context).maybePop();
    final when = successDetail('Date & time', receiptDateTime(r.at));
    switch (r.outcome) {
      case AddOutcome.added:
        final saved = _book.isSaved(s);
        return SuccessPage(
          key: ValueKey(r.reference),
          title: 'Money added',
          feedbackFeature: 'Add Money',
          amount: r.amount,
          status: _fromHistory ? 'Added to your account' : 'In your account now',
          from: from,
          toAvatar: to.avatar,
          toTitle: to.title,
          toDetail: to.detail,
          details: [
            if (r.note.isNotEmpty) successDetail('Note', r.note),
            successDetail('Transaction ID', r.reference, copy: true),
            when,
          ],
          // No Schedule: every add needs a fresh code, so it can't run
          // unattended. Other-bank payments leave nothing to save.
          actions: [
            if (_fromHistory)
              (icon: PNGlyph.plus, label: 'Add again', onTap: () => _again(r))
            else if (!s.isOther)
              (
                icon: saved ? PNGlyph.check : PNGlyph.plus,
                label: saved ? 'Source saved' : 'Save source',
                onTap: _toggleSaved,
              ),
          ],
          onDone: _fromHistory ? null : close,
          shareName: '${Brand.app} add money ${r.reference}',
          shareText: '${Brand.app} · Money added · Transaction ID ${r.reference}',
        );
      case AddOutcome.failed:
        return SuccessPage(
          key: ValueKey(r.reference),
          mark: ResultMark.failure,
          title: 'Couldn’t add money',
          amount: r.amount,
          status: 'Nothing was added to your account',
          from: from,
          toAvatar: to.avatar,
          toTitle: to.title,
          toDetail: to.detail,
          details: [
            successDetail('What happened', r.reason ?? 'It didn’t go through'),
            successDetail('Reference', r.reference, copy: true),
            when,
          ],
          footnote: s.isOther ? 'If the money left your bank or wallet, it is returned to you automatically.' : null,
          share: false,
          doneLabel: 'Try again',
          onDone: () => _again(r),
          secondary: _fromHistory ? null : (label: 'Close', onTap: close),
          shareName: '',
          shareText: '',
        );
      case AddOutcome.confirming:
        return SuccessPage(
          key: ValueKey(r.reference),
          mark: ResultMark.pending,
          title: 'Confirming your payment',
          amount: r.amount,
          status: 'We haven’t heard back from the payment page yet',
          from: from,
          toAvatar: to.avatar,
          toTitle: to.title,
          toDetail: to.detail,
          details: [successDetail('Reference', r.reference, copy: true), when],
          footnote:
              'Please don’t pay again. We’ll notify you and update your history as soon as we know. '
              'If it didn’t go through, any money taken is returned to you automatically.',
          share: false,
          // Deliberately no "Try again": the first payment may still land.
          onDone: _fromHistory ? null : close,
          shareName: '',
          shareText: '',
        );
    }
  }

  // ── History ──

  Widget _history(BuildContext context) {
    final c = context.pn.colors;
    final history = _book.history;
    if (history.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(40, 90, 40, 0),
        child: Column(
          children: [
            Text('Nothing added yet', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
            const SizedBox(height: 6),
            Text(
              'Money you add to your account will be listed here.',
              textAlign: TextAlign.center,
              style: PNTypography.caption1.copyWith(color: c.textSecondary),
            ),
          ],
        ),
      );
    }
    String? month;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, MediaQuery.paddingOf(context).bottom + 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 14),
          const FlowQuestion(title: 'History', subtitle: 'Every time you’ve added money, newest first.'),
          for (final r in history) ...[
            if (monthLabel(r.at) != month)
              Padding(
                padding: const EdgeInsets.only(top: 22),
                child: TransferLabel(month = monthLabel(r.at)),
              ),
            _HistoryRow(
              record: r,
              amount: _taka(r.amount),
              onTap: () => setState(() {
                _record = r;
                _fromHistory = true;
                _view = _View.done;
              }),
            ),
          ],
        ],
      ),
    );
  }
}

/// The payment partner's page, inside the app as a full-height sheet with a
/// close button. It isn't ours to design; until the gateway is connected this
/// stand-in lets each ending be chosen. Null: the customer closed it.
Future<GatewayResult?> showPaymentPage(BuildContext context, {required int amount}) =>
    showGlassSheet<GatewayResult>(context, tall: true, builder: (_) => _PaymentPage(amount: amount));

// ───────────────────────────── Pieces ─────────────────────────────

/// Close or Back, the two-tone title, and the history clock on the first step.
class _Header extends StatelessWidget {
  const _Header({required this.title, required this.back, required this.onLeft, required this.onHistory});
  final (String, String) title;
  final bool back;
  final VoidCallback onLeft;
  final VoidCallback? onHistory;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 8),
    child: SizedBox(
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: GlassCircleButton(
              icon: back ? PNGlyph.chevronLeft : PNGlyph.close,
              label: back ? 'Back' : 'Close',
              size: 44,
              onTap: onLeft,
            ),
          ),
          PNAccentTitle(title.$1, title.$2, large: true, onHero: true),
          if (onHistory != null)
            Align(
              alignment: Alignment.centerRight,
              child: GlassCircleButton(icon: PNGlyph.history, label: 'Add Money history', size: 44, onTap: onHistory),
            ),
        ],
      ),
    ),
  );
}

/// How a source looks: the Prime Bank mark for an account, the network for a
/// card, a card glyph for anything chosen on the payment page.
class SourceAvatar extends StatelessWidget {
  const SourceAvatar(this.source, {super.key, required this.size});
  final MoneySource source;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = source;
    if (s.isOther) return PNGlassIcon(size: size, child: PNGlyphMark(svgBody: PNGlyph.card.body, size: size * .47));
    // Your personal account is a Prime NOW one: the NOW mark.
    if (s.own) return BankLogo(bank: bankNamed(primeNow)!, size: size);
    return s.isCard
        ? BillerLogo(s.brand == 'Mastercard' ? 'MC' : 'VISA', size: size)
        : BankLogo(bank: bankNamed(ownBank)!, size: size);
  }
}

/// Whether an answer is the one just tapped, or one of the others then.
enum _TapState { idle, picked, faded }

/// A saved account or card: its mark, "Account •• 5267", and the holder.
/// Press and hold to remove it.
class _SavedRow extends StatelessWidget {
  const _SavedRow({required this.source, required this.state, required this.onTap, required this.onLongPress});
  final MoneySource source;
  final _TapState state;
  final VoidCallback onTap;
  final ValueChanged<Rect> onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final s = source;
    final picked = state == _TapState.picked;
    return AnimatedOpacity(
      duration: _settleTime,
      opacity: state == _TapState.faded ? .35 : 1,
      child: PNPressable(
        onTap: onTap,
        onLongPress: () {
          final box = context.findRenderObject()! as RenderBox;
          onLongPress(box.localToGlobal(Offset.zero) & box.size);
        },
        scale: .98,
        semanticLabel: '${s.shortLine}, ${titleCase(s.name)}',
        child: AnimatedContainer(
          duration: PNMotion.fast,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: picked ? context.pn.colors.accent.withAlpha(0xD9) : Colors.transparent,
          ),
          child: Row(
            children: [
              SourceAvatar(s, size: 42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.shortLine,
                      style: PNTypography.bodySemi.copyWith(color: picked ? Colors.white : c.textPrimary),
                    ),
                    Text(
                      titleCase(s.name),
                      style: PNTypography.caption2.copyWith(
                        color: picked ? Colors.white.withValues(alpha: .85) : c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              PNIcon(PNGlyph.chevronRight, size: 16, color: picked ? Colors.white : c.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

/// "+ New source", docked like My Bennys' "Add an account".
class _NewSourceBar extends StatelessWidget {
  const _NewSourceBar({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 6, 10, MediaQuery.paddingOf(context).bottom + 6),
      child: PNPressable(
        onTap: onTap,
        scale: .98,
        semanticLabel: 'New source',
        child: PNNativeGlass(
          height: 56,
          interactive: true,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              PNIcon(PNGlyph.plus, size: 18, color: c.textPrimary),
              const SizedBox(width: 8),
              Text('New source', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tap-to-choose answer: it lights up purple when tapped while the others
/// fade, then the next turn comes.
class _Pill extends StatelessWidget {
  const _Pill({
    required this.leading,
    required this.title,
    required this.line,
    required this.onTap,
    this.state = _TapState.idle,
  });
  final Widget leading;
  final String title;
  final String line;
  final VoidCallback onTap;
  final _TapState state;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final picked = state == _TapState.picked;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AnimatedOpacity(
        duration: _settleTime,
        opacity: state == _TapState.faded ? .35 : 1,
        child: PNPressable(
          onTap: onTap,
          scale: .97,
          semanticLabel: '$title, $line',
          child: AnimatedContainer(
            duration: PNMotion.fast,
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              color: picked ? context.pn.colors.accent.withAlpha(0xD9) : Colors.white.withValues(alpha: c.isDark ? .08 : .55),
              border: Border.all(
                color: Colors.white.withValues(alpha: picked ? .35 : (c.isDark ? .16 : .7)),
              ),
            ),
            child: Row(
              children: [
                SizedBox.square(dimension: 36, child: Center(child: leading)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: PNTypography.caption1Semi.copyWith(
                          color: picked ? Colors.white : c.textPrimary,
                          fontSize: 14,
                          letterSpacing: 0,
                        ),
                      ),
                      Text(
                        line,
                        style: PNTypography.caption2.copyWith(
                          color: picked ? Colors.white.withValues(alpha: .85) : c.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Digits only, grouped in fours, [max] at most.
class _NumberFormatter extends TextInputFormatter {
  const _NumberFormatter(this.max);
  final int max;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > max) d = d.substring(0, max);
    final text = groupNumber(d);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// The docked "Account number" or "Card number" field with Continue, and the
/// hint (or what went wrong) under it.
class _NumberField extends StatefulWidget {
  const _NumberField({
    super.key,
    required this.kind,
    required this.initial,
    required this.error,
    required this.onChanged,
    required this.onContinue,
  });
  final SourceKind kind;
  final String initial;
  final String? error;

  /// The digits so far, as they change.
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onContinue;

  @override
  State<_NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<_NumberField> {
  late final _text = TextEditingController(text: groupNumber(widget.initial));
  final _focus = FocusNode();

  String get _digits => _text.text.replaceAll(' ', '');
  bool get _complete => _digits.length == widget.kind.digits;

  @override
  void initState() {
    super.initState();
    _text.addListener(() {
      widget.onChanged(_digits);
      setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _go() {
    if (_complete) widget.onContinue(_digits);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final hint = widget.error ?? numberHint(widget.kind, _digits);
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 6, 10, keyboard ? 8 : MediaQuery.paddingOf(context).bottom + 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PNNativeGlass(
            height: 56,
            child: Row(
              children: [
                const SizedBox(width: 18),
                Expanded(
                  child: TextField(
                    key: const ValueKey('source-number'),
                    controller: _text,
                    focusNode: _focus,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.done,
                    autocorrect: false,
                    enableSuggestions: false,
                    style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17),
                    decoration: InputDecoration.collapsed(
                      hintText: widget.kind == SourceKind.card ? 'Card number' : 'Account number',
                      hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 16),
                    ),
                    inputFormatters: [_NumberFormatter(widget.kind.digits)],
                    onSubmitted: (_) => _go(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Opacity(
                    opacity: _complete ? 1 : .45,
                    child: FlowChip(label: 'Continue', primary: true, height: 44, onTap: _complete ? _go : null),
                  ),
                ),
              ],
            ),
          ),
          if (hint.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                hint,
                textAlign: TextAlign.center,
                style: PNTypography.caption2.copyWith(color: widget.error != null ? c.danger : c.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}

/// "MM/YY" as it's typed.
class _ExpiryFormatter extends TextInputFormatter {
  const _ExpiryFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var d = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > 4) d = d.substring(0, 4);
    final text = d.length > 2 ? '${d.substring(0, 2)}/${d.substring(2)}' : d;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Expiry and CVV side by side, and Continue. The expiry is only checked; the
/// CVV is handed on for this payment and kept nowhere.
class _CardSecurity extends StatefulWidget {
  const _CardSecurity({super.key, required this.today, required this.onContinue, this.initialExpiry = ''});
  final DateTime today;
  final String initialExpiry;

  /// The expiry, once both are in. The CVV itself goes nowhere in this prototype.
  final ValueChanged<String> onContinue;

  @override
  State<_CardSecurity> createState() => _CardSecurityState();
}

class _CardSecurityState extends State<_CardSecurity> {
  late final _expiry = TextEditingController(text: widget.initialExpiry);
  final _cvv = TextEditingController();
  final _expiryFocus = FocusNode();
  final _cvvFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _expiry.addListener(() {
      setState(() {});
      // On to the CVV once the expiry is whole and fine.
      if (expiryComplete(_expiry.text) && _issue == null && _expiryFocus.hasFocus) _cvvFocus.requestFocus();
    });
    _cvv.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _expiryFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _expiry.dispose();
    _cvv.dispose();
    _expiryFocus.dispose();
    _cvvFocus.dispose();
    super.dispose();
  }

  String? get _issue => expiryIssue(_expiry.text, widget.today);
  bool get _ready => expiryComplete(_expiry.text) && _issue == null && _cvv.text.length == 3;

  Widget _box(BuildContext context, {required String label, required Widget field}) {
    final c = context.pn.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: c.isDark ? .08 : .6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .18 : .7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
          field,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final style = PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17);
    final hintStyle = style.copyWith(color: c.textSecondary);
    final issue = _issue;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _box(
                context,
                label: 'Expiry',
                field: TextField(
                  key: const ValueKey('expiry'),
                  controller: _expiry,
                  focusNode: _expiryFocus,
                  keyboardType: TextInputType.number,
                  style: style,
                  decoration: InputDecoration.collapsed(hintText: 'MM/YY', hintStyle: hintStyle),
                  inputFormatters: const [_ExpiryFormatter()],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _box(
                context,
                label: 'CVV',
                field: TextField(
                  key: const ValueKey('cvv'),
                  controller: _cvv,
                  focusNode: _cvvFocus,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  enableSuggestions: false,
                  autocorrect: false,
                  style: style,
                  decoration: InputDecoration.collapsed(hintText: '•••', hintStyle: hintStyle),
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                ),
              ),
            ),
          ],
        ),
        if (issue != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              issue,
              textAlign: TextAlign.center,
              style: PNTypography.caption2.copyWith(color: c.danger),
            ),
          ),
        const SizedBox(height: 10),
        PNButton(label: 'Continue', expand: true, onPressed: _ready ? () => widget.onContinue(_expiry.text) : null),
      ],
    );
  }
}

/// One attempt in history: how it ended, the amount, the source and the day.
class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.record, required this.amount, required this.onTap});
  final AddRecord record;
  final String amount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final r = record;
    final bad = c.isDark ? const Color(0xFFFF9A9D) : c.danger;
    final (tint, glyph, tag) = switch (r.outcome) {
      AddOutcome.added => (c.accentWord, PNGlyph.check, null),
      AddOutcome.failed => (bad, PNGlyph.close, 'Didn’t go through'),
      AddOutcome.confirming => (flowAmber, PNGlyph.more, 'Confirming'),
    };
    final s = r.source;
    final from = s.isOther ? s.title : '${s.title} •• ${s.last4}';
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: [amount, from, dayLabel(r.at), ?tag].join(', '),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tint.withValues(alpha: .18),
                border: Border.all(color: tint.withValues(alpha: .5)),
              ),
              child: Center(child: PNIcon(glyph, size: 16, color: tint)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(amount, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                  Text(
                    from,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.caption2.copyWith(color: c.textSecondary),
                  ),
                  Text(dayLabel(r.at), style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                ],
              ),
            ),
            if (tag != null) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                decoration: BoxDecoration(
                  color: tint.withValues(alpha: .14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: tint.withValues(alpha: .55)),
                ),
                child: Text(tag, style: PNTypography.chip.copyWith(color: tint)),
              ),
            ],
            const SizedBox(width: 6),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// The stand-in for the payment partner's page.
class _PaymentPage extends StatelessWidget {
  const _PaymentPage({required this.amount});
  final int amount;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    void end(GatewayResult r) => Navigator.of(context).pop(r);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            GlassCircleButton(
              icon: PNGlyph.close,
              label: 'Close the payment page',
              size: 40,
              onTap: () => Navigator.of(context).pop(),
            ),
            const SizedBox(width: 12),
            PNIcon(PNGlyph.lock, size: 15, color: c.textSecondary),
            const SizedBox(width: 6),
            Text('Secure payment page', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
          ],
        ),
        const SizedBox(height: 28),
        Text(
          'Paying ${Brand.legal}',
          textAlign: TextAlign.center,
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 2),
        Text(
          'BDT ${pnTaka(amount, symbol: false)}',
          textAlign: TextAlign.center,
          style: PNTypography.amountL.copyWith(color: c.textPrimary),
        ),
        const Spacer(),
        Text('Stand-in for the payment page', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
        const SizedBox(height: 4),
        Text(
          'This page belongs to the payment partner, so it isn’t ours to design. '
          'Choose how it ends, or close it to cancel.',
          style: PNTypography.caption1.copyWith(color: c.textSecondary, height: 1.4),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FlowChip(
                label: 'It’s paid',
                primary: true,
                height: 46,
                onTap: () => end(GatewayResult.paid),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FlowChip(label: 'It’s declined', height: 46, onTap: () => end(GatewayResult.declined)),
            ),
          ],
        ),
        const SizedBox(height: 8),
        FlowChip(label: 'No answer comes back', height: 46, onTap: () => end(GatewayResult.noAnswer)),
        const SizedBox(height: 4),
      ],
    );
  }
}
