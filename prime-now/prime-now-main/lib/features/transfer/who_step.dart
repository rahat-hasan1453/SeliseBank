import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../design_system/design_system.dart';
import '../contacts/benny_book.dart' show bennyBook;
import '../contacts/benny_pickers.dart';
import '../contacts/bennys_ui.dart' show BennyAvatar, BennyPickRow, StarMark, accountLogo;
import '../contacts/contacts_data.dart';
import '../dashboard/overlays/home_menu.dart' show GlassMenuRow, showAnchoredMenu;
import '../business/business_mode.dart'
    show businessLast4, businessName, businessTarget, inBusiness, openBusiness, personalTarget;
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton, showGlassSheet;
import 'bank_data.dart' show bankNamed;
import 'bank_step.dart' show BankLogo;
import 'flow_ui.dart' show FlowEmptyLine, WalletAvatar;
import 'transfer_data.dart';
import 'transfer_flow.dart';
import '../../brand/brand_config.dart';

const transferMatch = Color(0xFFA6E88A);

/// "Whom are you sending to?": favourites and recent people above one smart
/// field docked at the bottom. What's typed decides what it means: letters
/// search people by name or bank, a few digits match their last 4, and
/// 10–16 digits offer "Send to account number". A mobile number (01…, 8801…
/// or +8801…) offers "Send to wallet number" and asks "Which wallet?" next.
/// No mode switch. Opened for a wallet (bKash / Nagad shortcut), a mobile
/// number offers "Send to bKash number" and goes straight on with that wallet.
class WhoStep extends StatefulWidget {
  const WhoStep({
    super.key,
    required this.flow,
    required this.favorites,
    required this.recent,
    required this.onScan,
    this.wallet,
    this.banksOnly = false,
    this.walletsOnly = false,
    this.focusOnOpen = false,
    this.onOpenFocused,
    this.newMode = false,
    this.onNewMode,
  });

  /// "+": the New transfer page (its own header ‹, field and options).
  final bool newMode;
  final ValueChanged<bool>? onNewMode;

  final TransferFlow flow;

  /// Opened from the Bank shortcut: the field doesn't advertise wallets.
  final bool banksOnly;

  /// Focus the field once the screen has slid in (opened from a search bar).
  final bool focusOnOpen;
  final VoidCallback? onOpenFocused;

  /// Opened from the Wallet chip: wallet people only, whichever wallet. The
  /// field still takes anything (a mobile number asks "Which wallet?").
  final bool walletsOnly;

  /// bKash or Nagad when opened from that shortcut.
  final String? wallet;
  final List<Favorite> favorites;
  final List<Favorite> recent;
  final VoidCallback onScan;

  @override
  State<WhoStep> createState() => _WhoStepState();
}

class _WhoStepState extends State<WhoStep> {
  late final _text = TextEditingController(text: widget.flow.draft);
  final _focus = FocusNode();
  bool _pasted = false;

  bool get _newMode => widget.newMode;
  String? _pastedBank;

  @override
  void initState() {
    super.initState();
    _text.addListener(() {
      if (_text.text.isEmpty) {
        _pasted = false;
        _pastedBank = null;
      }
      setState(() {});
    });
    // No one to pick from: straight into typing the account number.
    if (_noHistory || _text.text.isNotEmpty || widget.flow.wantsAccountNumber) {
      widget.flow.wantsAccountNumber = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
    }
  }

  @override
  void didUpdateWidget(WhoStep old) {
    super.didUpdateWidget(old);
    if (!old.newMode && widget.newMode) {
      if (_kind == QueryKind.name) _text.clear();
      _focus.requestFocus();
    }
  }

  Animation<double>? _opening;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.focusOnOpen || _opening != null) return;
    // After the slide-in, so the keyboard doesn't rise against it.
    final a = _opening = ModalRoute.of(context)?.animation ?? kAlwaysCompleteAnimation;
    if (a.isCompleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focusOpened(AnimationStatus.completed));
    } else {
      a.addStatusListener(_focusOpened);
    }
  }

  void _focusOpened(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _opening?.removeStatusListener(_focusOpened);
    if (!mounted) return;
    _focus.requestFocus();
    widget.onOpenFocused?.call();
  }

  @override
  void dispose() {
    _opening?.removeStatusListener(_focusOpened);
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Opened for bKash / Nagad, wallets or banks: Bennys' accounts of that kind only.
  WayFilter? get _only => widget.wallet != null
      ? (a) => a.kind == AccountKind.wallet && a.title == widget.wallet
      : widget.walletsOnly
      ? (a) => a.kind == AccountKind.wallet
      : widget.banksOnly
      ? (a) => a.kind != AccountKind.wallet
      : null;

  /// "Everyone with bKash" in the All Bennys sheet when narrowed.
  String? get _has =>
      widget.wallet ??
      (widget.walletsOnly
          ? 'a wallet'
          : widget.banksOnly
          ? 'a bank account'
          : null);

  List<Contact> get _favs => favouritesFor(BennyUse.transfer, only: _only);
  bool get _noHistory => allFor(BennyUse.transfer, only: _only).isEmpty && widget.recent.isEmpty;
  QueryKind get _kind => classifyQuery(_text.text);

  /// The number as it's sent: a mobile number without its country code.
  String get _digits => numberDigits(_text.text);

  /// A number to send to: an account, or a complete mobile number.
  bool get _sendable => _kind == QueryKind.account || _kind == QueryKind.mobile;

  /// The wallet this number goes to: the shortcut's wallet, for a mobile number.
  // New transfer ignores the filter: any account or wallet ("Which wallet?" is asked).
  String? get _walletFor => _kind == QueryKind.mobile && !_newMode ? widget.wallet : null;

  void _sendToAccount() {
    HapticFeedback.selectionClick();
    widget.flow.enterAccount(
      _digits,
      source: _pasted ? ToSource.paste : ToSource.typed,
      bank: _walletFor ?? _pastedBank,
      // No wallet known yet: "Which wallet?" is next.
      wallet: _kind == QueryKind.mobile,
    );
  }

  /// A Benny with this number, and their ways to send to it (wallets, banks).
  ({Contact who, List<ContactAccount> ways})? get _benny {
    final d = _digits;
    for (final c in bennyBook.contacts) {
      final ways = [
        for (final a in c.ways)
          if (a.number == d && a.kind != AccountKind.topup && a.kind != AccountKind.card) a,
      ];
      if (ways.isNotEmpty) return (who: c, ways: ways);
    }
    return null;
  }

  /// Straight to the Benny's flow: one way goes there, more ask "Pick how".
  Future<void> _sendToBenny(Contact c, [List<ContactAccount>? only]) async {
    final a = only != null && only.length == 1
        ? only.single
        : await pickBennyWay(context, c, BennyUse.transfer, only: _only);
    if (a == null || !mounted) return;
    HapticFeedback.selectionClick();
    widget.flow.pickFavorite(Favorite(name: c.name, account: a.number, bank: a.title, color: c.color, lastAmount: 0));
  }

  /// Your own Prime Bank account (personal "You" before a business).
  static const _ownPrimeBank = Favorite(
    name: 'Mariah Khatun',
    account: '2118214035267',
    bank: ownBank,
    color: Color(0xFFB9E894),
    lastAmount: 0,
  );

  /// You: your own other account. In business, the personal account; in
  /// personal once there's a business, a choice of your two.
  void _sendToYou() {
    if (inBusiness) return widget.flow.pickFavorite(personalTarget);
    if (openBusiness == null) return widget.flow.pickFavorite(_ownPrimeBank);
    _chooseOwn();
  }

  /// "Send to your own account": your Prime Bank account or the business's.
  void _chooseOwn() => showGlassSheet<void>(
    context,
    builder: (ctx) {
      final c = ctx.pn.colors;
      Widget row(Favorite f, String title, String line) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: PNPressable(
          onTap: () {
            Navigator.of(ctx).pop();
            widget.flow.pickFavorite(f);
          },
          scale: .98,
          semanticLabel: '$title, $line',
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white.withValues(alpha: .18)),
            ),
            child: Row(
              children: [
                BankLogo(bank: bankNamed(f.bank)!, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                      Text(line, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
                    ],
                  ),
                ),
                PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
              ],
            ),
          ),
        ),
      );
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Send to your own account', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
          const SizedBox(height: 12),
          row(_ownPrimeBank, _ownPrimeBank.name, '$ownBank •• ${_ownPrimeBank.last4}'),
          row(businessTarget, '$businessName · Business', '$primeNow •• $businessLast4'),
        ],
      );
    },
  );

  Future<void> _allBennys() async {
    final p = await showAllBennys(context, BennyUse.transfer, only: _only, has: _has);
    if (p != null && mounted) await _sendToBenny(p);
  }

  void _bennyMenu(Contact p, Rect at) {
    HapticFeedback.mediumImpact();
    showAnchoredMenu(
      context,
      anchor: at,
      rows: (close) => [
        GlassMenuRow(
          label: 'Remove from favorites',
          icon: PNGlyph.minusCircle,
          destructive: true,
          onTap: () {
            close();
            p.favourite = false;
            bennyBook.changed();
            setState(() {});
          },
        ),
      ],
    );
  }

  /// Continue on the New transfer page: a Benny's number goes to them, as Return does.
  void _continueNew() {
    final known = _walletFor == null && _pastedBank == null ? _benny : null;
    known == null ? _sendToAccount() : _sendToBenny(known.who, known.ways);
  }

  /// The round +: a complete number goes on; otherwise the field is for a new number.
  void _newTransfer() {
    HapticFeedback.selectionClick();
    if (_sendable) return _sendToAccount();
    if (_kind == QueryKind.name) _text.clear();
    widget.onNewMode?.call(true);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final kind = _kind;
    final searching = kind != QueryKind.empty;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              // The title gives the results room while there's text.
              AnimatedSize(
                duration: PNMotion.base,
                curve: PNMotion.press,
                alignment: Alignment.topLeft,
                child: searching
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: Text(
                          _newMode ? 'New transfer' : 'Whom are you sending to?',
                          style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24, height: 1.2),
                        ),
                      ),
              ),
              if (_newMode && !searching)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    'Type their account or mobile number below. A bank or wallet is asked next.',
                    style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13.5),
                  ),
                ),
              ...searching ? _results(context, kind) : _idle(context),
            ],
          ),
        ),
        _field(context, kind),
      ],
    );
  }

  // ── Idle: favourites, recent, or the first-time state ──

  List<Widget> _idle(BuildContext context) {
    // First time: the same shape as a filled list, each list saying what
    // will appear there (information, not targets). The field is focused.
    if (_noHistory) {
      return [
        const TransferLabel('Favorites'),
        // You stays: a new account's first move is often from your other one.
        if (widget.wallet == null && !widget.walletsOnly)
          BennyStrip(you: _sendToYou, people: const [], onPick: _sendToBenny),
        const FlowEmptyLine(glyph: PNGlyph.star, text: 'Star Bennys you pay often to keep them here.'),
        const SizedBox(height: 22),
        const TransferLabel('Recent'),
        const FlowEmptyLine(glyph: PNGlyph.user, text: 'People you pay will show up here.'),
      ];
    }
    if (_newMode) {
      return [
        _OptionRow(
          glyph: PNGlyph.qrCode,
          title: 'Scan their QR',
          line: '${Brand.app}, Bangla QR or a bank’s',
          onTap: widget.onScan,
        ),
        _OptionRow(
          glyph: PNGlyph.users,
          title: 'Pick from your Bennys',
          line: 'Already saved? Their accounts are ready',
          onTap: _allBennys,
        ),
      ];
    }
    final favs = _favs;
    return [
      const TransferLabel('Favorites'),
      // You: your own Prime Bank account, so not under a wallet filter.
      BennyStrip(
        you: widget.wallet == null && !widget.walletsOnly ? _sendToYou : null,
        people: favs,
        onPick: _sendToBenny,
        onLongPress: _bennyMenu,
      ),
      if (favs.isEmpty) const FlowEmptyLine(glyph: PNGlyph.star, text: 'Star Bennys you pay often to keep them here.'),
      // Under the strip, never under Recent (Recent can be long); hidden at 0.
      if (allFor(BennyUse.transfer, only: _only).isNotEmpty) ...[
        const SizedBox(height: 8),
        SeeAllBennysRow(
          count: allFor(BennyUse.transfer, only: _only).length,
          onTap: _allBennys,
          label: 'All Bennys with ${_has ?? 'a bank or wallet'}',
        ),
      ],
      if (widget.recent.isNotEmpty) ...[
        const SizedBox(height: 18),
        const TransferLabel('Recent'),
        for (final p in widget.recent) _row(p),
      ],
    ];
  }

  // ── Searching ──

  List<Widget> _results(BuildContext context, QueryKind kind) {
    final c = context.pn.colors;
    final q = _text.text;
    final bennys = _newMode || kind != QueryKind.name
        ? <Contact>[]
        : matchContacts(allFor(BennyUse.transfer, only: _only), q);
    final tail = digitsOf(q).length <= 4 ? digitsOf(q) : '';
    // A few digits: Bennys' accounts whose last 4 hold them (each account its own row,
    // a tap goes straight to it), then recents not already shown.
    final byDigits = _newMode || kind != QueryKind.last4
        ? <(Contact, ContactAccount)>[]
        : [
            for (final c in allFor(BennyUse.transfer, only: _only))
              for (final a in usableWays(c, BennyUse.transfer, only: _only))
                if (a.last4.contains(tail)) (c, a),
          ];
    final recent = [
      for (final p in _newMode ? <Favorite>[] : matchPeople(widget.recent, q))
        if (!byDigits.any((x) => x.$2.number == p.account)) p,
    ];
    final people = [
      if (byDigits.isNotEmpty) ...[
        const TransferLabel('Last 4 digits match'),
        for (final (c, a) in byDigits)
          BennyPickRow(
            contact: c,
            // Like a recent row: "Dutch-Bangla Bank •• 4455", the typed digits highlighted.
            line: '${a.title} •• ${a.last4}',
            highlight: tail,
            onTap: () => _sendToBenny(c, [a]),
            trailing: c.favourite ? StarMark(on: true, size: 15) : null,
          ),
      ],
      if (bennys.isNotEmpty) ...[
        const TransferLabel('Bennys'),
        for (final b in bennys)
          BennyPickRow(
            contact: b,
            line: usableLine(b, BennyUse.transfer, only: _only),
            onTap: () => _sendToBenny(b),
            trailing: b.favourite ? StarMark(on: true, size: 15) : null,
          ),
      ],
      if (recent.isNotEmpty) ...[
        if (bennys.isNotEmpty) const SizedBox(height: 14),
        // A few digits match the end of an account: say so, or it looks random.
        if (kind != QueryKind.last4 || byDigits.isEmpty)
          TransferLabel(kind == QueryKind.last4 ? 'Last 4 digits match' : 'Recent'),
        for (final p in recent) _row(p),
      ],
    ];
    return [
      // A wallet shortcut or a Prime NOW share knows the channel already.
      if (_sendable && (_walletFor != null || _pastedBank != null))
        _AccountCard(
          key: ValueKey(_digits),
          digits: _digits,
          wallet: _walletFor,
          mobile: kind == QueryKind.mobile && _pastedBank == null,
          onTap: _sendToAccount,
        )
      else if (_sendable)
        if (_benny case (:final who, :final ways))
          _BennyCard(key: ValueKey('benny-$_digits'), contact: who, ways: ways, onTap: () => _sendToBenny(who, ways))
        else ...[
          _SendToCard(key: ValueKey(_digits), digits: _digits, onTap: _sendToAccount),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
            child: Text(
              'No saved Benny has this number',
              style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
            ),
          ),
        ],
      ...people,
      if (people.isEmpty && kind == QueryKind.last4)
        Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Text(
            'No saved account has $tail in its last 4 digits.\nKeep typing the full account or mobile number.',
            textAlign: TextAlign.center,
            style: PNTypography.body.copyWith(color: c.textSecondary, height: 1.4),
          ),
        ),
      if (people.isEmpty && kind == QueryKind.name)
        Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Text(
            'No one matches “${q.trim()}”.',
            textAlign: TextAlign.center,
            style: PNTypography.body.copyWith(color: c.textSecondary),
          ),
        ),
    ];
  }

  // Recent rows have no star: a favourite is a starred Benny (My Bennys, or the receipt).
  Widget _row(Favorite p) => _PersonRow(person: p, query: _text.text, onTap: () => widget.flow.pickFavorite(p));

  // ── The smart field ──

  Widget _field(BuildContext context, QueryKind kind) {
    final c = context.pn.colors;
    final hint = switch (kind) {
      QueryKind.mobilePartial => 'Mobile numbers are 11 digits (${_digits.length}/11)',
      QueryKind.partial => 'Mobile numbers are 11 digits, account numbers 10–16',
      QueryKind.tooLong => 'Account numbers are 10–16 digits',
      _ => null,
    };
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 6, 10, keyboard ? 8 : MediaQuery.paddingOf(context).bottom + 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: PNNativeGlass(
                  height: 56,
                  child: Row(
                    children: [
                      const SizedBox(width: 14),
                      PNIcon(_newMode ? PNGlyph.hash : PNGlyph.search, size: 18, color: c.textSecondary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _text,
                          focusNode: _focus,
                          // iOS namePhonePad (letters; its 123 key opens the phone pad).
                          // With no one to pick, open on numbers and punctuation.
                          keyboardType: _noHistory || _newMode
                              ? const TextInputType.numberWithOptions(signed: true)
                              : TextInputType.name,
                          textInputAction: TextInputAction.search,
                          autocorrect: false,
                          enableSuggestions: false,
                          textCapitalization: TextCapitalization.none,
                          smartDashesType: SmartDashesType.disabled,
                          smartQuotesType: SmartQuotesType.disabled,
                          style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17),
                          cursorColor: transferMatch,
                          decoration: InputDecoration.collapsed(
                            hintText: _newMode
                                ? 'Account or mobile number'
                                : widget.wallet != null
                                ? 'Name or ${widget.wallet} number'
                                : widget.walletsOnly
                                ? 'Name or wallet number'
                                : widget.banksOnly
                                ? 'Name, bank or account number'
                                : 'Name, account or wallet number',
                            hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 14),
                          ),
                          inputFormatters: [
                            _QueryFormatter(onPaste: () => _pasted = true, onBank: (b) => _pastedBank = b),
                          ],
                          // Native iOS edit menu: Paste and Scan Text (Live Text).
                          contextMenuBuilder: (context, state) => SystemContextMenu.isSupportedByField(state)
                              ? SystemContextMenu.editableText(editableTextState: state)
                              : AdaptiveTextSelectionToolbar.editableText(editableTextState: state),
                          onSubmitted: (_) {
                            if (!_sendable) return;
                            // Return does what the top card does: a Benny's number goes to them.
                            final known = _walletFor == null && _pastedBank == null ? _benny : null;
                            known == null ? _sendToAccount() : _sendToBenny(known.who, known.ways);
                          },
                        ),
                      ),
                      if (_text.text.isNotEmpty)
                        PNPressable(
                          onTap: _text.clear,
                          scale: .9,
                          semanticLabel: 'Clear',
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                            child: PNIcon(PNGlyph.close, size: 16, color: c.textSecondary),
                          ),
                        ),
                      if (_newMode)
                        // New transfer: one way forward, once the number is complete.
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: PNPrimaryCircle(
                            icon: PNGlyph.arrowRight,
                            label: 'Continue',
                            onTap: _sendable ? _continueNew : null,
                          ),
                        )
                      else
                        // New sits outside the bar, so it never reads as "new bKash" under a filter.
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: GlassCircleButton(
                            icon: PNGlyph.qrCode,
                            label: 'Scan QR',
                            size: 34,
                            onTap: widget.onScan,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              // New transfer: beside the search, not in it, so a filtered search
              // ("Name or bKash number") never makes "new" look bKash-only.
              if (!_newMode && widget.onNewMode != null) ...[
                const SizedBox(width: 8),
                PNPrimaryCircle(icon: PNGlyph.plus, label: 'New transfer', size: 50, onTap: _newTransfer),
              ],
            ],
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(hint, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
            ),
        ],
      ),
    );
  }
}

/// Free text, except that a digits-only entry is grouped in 4s. A paste
/// (several characters at once) is marked; Prime NOW's shared details become
/// their account digits and report the bank.
class _QueryFormatter extends TextInputFormatter {
  _QueryFormatter({required this.onPaste, required this.onBank});
  final VoidCallback onPaste;
  final ValueChanged<String> onBank;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue value) {
    var text = value.text;
    if (text.length - old.text.length > 1) {
      onPaste();
      final shared = parseSharedDetails(text);
      if (shared != null) {
        onBank(shared.bank);
        text = shared.account;
      }
    }
    if (text.isNotEmpty && !RegExp(r'[^\d\s-]').hasMatch(text)) {
      var digits = digitsOf(text);
      if (digits.length > 17) digits = digits.substring(0, 17);
      text = group4(digits);
    }
    if (text == value.text) return value;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Uppercase tracked section label ("FAVORITES", "POPULAR").
class TransferLabel extends StatelessWidget {
  const TransferLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text.toUpperCase(),
      style: PNTypography.caption2Medium.copyWith(
        color: context.pn.colors.textSecondary,
        fontSize: 11.5,
        letterSpacing: 1.2,
      ),
    ),
  );
}

Widget _avatar(Favorite p, double size) => Container(
  width: size,
  height: size,
  decoration: BoxDecoration(
    shape: BoxShape.circle,
    color: p.color,
    border: Border.all(color: Colors.white.withValues(alpha: .5), width: 1.5),
  ),
  alignment: Alignment.center,
  child: Text(
    p.initials,
    style: PNTypography.caption1Semi.copyWith(color: PNPalette.ink, fontSize: size * .32),
  ),
);

/// A person row: avatar, name, "bank •• last4", last amount and when.
/// Matched text is highlighted.
class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.person, required this.query, required this.onTap});

  final Favorite person;
  final String query;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final kind = classifyQuery(query);
    final nameQ = kind == QueryKind.name ? query.trim() : '';
    final digits = digitsOf(query);
    final digitQ = kind == QueryKind.empty || kind == QueryKind.name
        ? ''
        : (digits.length <= 4 ? digits : digits.substring(digits.length - 4));
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '${person.name}, ${person.bank} •• ${person.last4}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            _avatar(person, 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MatchHighlight(person.name, nameQ, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                  Row(
                    children: [
                      // The bank name gives way at large text; the last 4 always show.
                      Flexible(
                        child: MatchHighlight(
                          '${person.bank} •• ',
                          nameQ,
                          style: PNTypography.caption2.copyWith(color: c.textSecondary),
                        ),
                      ),
                      MatchHighlight(
                        person.last4,
                        digitQ,
                        style: PNTypography.caption2.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Text(
              '${pnTaka(person.lastAmount, decimals: false).replaceFirst(' ', '')} · ${person.when}',
              style: PNTypography.caption2.copyWith(color: c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

/// The star glyph, filled (a starred person).
class FilledStar extends StatelessWidget {
  const FilledStar({super.key, this.size = 18});
  final double size;

  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg"><g fill="#000" stroke="#000" '
    'stroke-width="2" stroke-linejoin="round">${PNGlyph.star.body}</g></svg>',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(context.pn.colors.accentWord, BlendMode.srcIn),
  );
}

/// [text] with the first case-insensitive occurrence of [query] in green.
class MatchHighlight extends StatelessWidget {
  const MatchHighlight(this.text, this.query, {super.key, required this.style});
  final String text;
  final String query;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final i = query.isEmpty ? -1 : text.toLowerCase().indexOf(query.toLowerCase());
    if (i < 0) return Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text.substring(0, i)),
          TextSpan(
            text: text.substring(i, i + query.length),
            style: const TextStyle(color: transferMatch, fontWeight: FontWeight.w600),
          ),
          TextSpan(text: text.substring(i + query.length)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

/// "Send to" a typed number: which channel it goes by is asked next ("Choose
/// ›"). The phone glyph for a mobile number, # for anything else.
class _SendToCard extends StatelessWidget {
  const _SendToCard({super.key, required this.digits, required this.onTap});
  final String digits;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final mobile = isMobileNumber(digits);
    final number = mobile ? phoneGroup(digits) : group4(digits);
    return _PopIn(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: PNPressable(
          onTap: onTap,
          scale: .97,
          semanticLabel: 'Send to $number, choose how',
          child: PNNativeGlass(
            radius: 20,
            tint: context.pn.colors.accent.withAlpha(0x59),
            interactive: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  PNGlassIcon(
                    size: 42,
                    child: PNIcon(mobile ? PNGlyph.phone : PNGlyph.hash, size: 20, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Send to',
                          style: PNTypography.caption2Medium.copyWith(color: Colors.white.withValues(alpha: .8)),
                        ),
                        Text(
                          number,
                          style: PNTypography.bodySemi.copyWith(color: Colors.white, fontSize: 17, letterSpacing: .5),
                        ),
                      ],
                    ),
                  ),
                  Text('Choose ›', style: PNTypography.caption1Semi.copyWith(color: transferMatch)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A Benny already has the typed number: them instead ("Kamrul Hassan ·
/// bKash"), straight to that flow.
class _BennyCard extends StatelessWidget {
  const _BennyCard({super.key, required this.contact, required this.ways, required this.onTap});
  final Contact contact;
  final List<ContactAccount> ways;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final line = ways.map((w) => w.title).join(', ');
    return _PopIn(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: PNPressable(
          onTap: onTap,
          scale: .97,
          semanticLabel: '${contact.name} · $line',
          child: PNNativeGlass(
            radius: 20,
            tint: context.pn.colors.accent.withAlpha(0x59),
            interactive: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  BennyAvatar(contact, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'In your Bennys',
                          style: PNTypography.caption2Medium.copyWith(color: Colors.white.withValues(alpha: .8)),
                        ),
                        Text(
                          '${contact.name} · $line',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: PNTypography.bodySemi.copyWith(color: Colors.white, fontSize: 17),
                        ),
                      ],
                    ),
                  ),
                  if (ways.length == 1) ...[accountLogo(ways.single, 26), const SizedBox(width: 8)],
                  Text('Send ›', style: PNTypography.caption1Semi.copyWith(color: transferMatch)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pops in, like the top result should.
class _PopIn extends StatelessWidget {
  const _PopIn({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 320),
    curve: const Cubic(.34, 1.36, .64, 1),
    builder: (_, t, child) => Opacity(
      opacity: t.clamp(0, 1),
      child: Transform.scale(scale: .92 + .08 * t, alignment: Alignment.topCenter, child: child),
    ),
    child: child,
  );
}

/// "Send to account number": the top result for 10–16 digits, or "Send to
/// wallet number" for a mobile number. Purple glass, pops in.
class _AccountCard extends StatelessWidget {
  const _AccountCard({super.key, required this.digits, required this.onTap, this.wallet, this.mobile = false});
  final String digits;
  final VoidCallback onTap;

  /// Set for a mobile number from a wallet shortcut: "Send to bKash number".
  final String? wallet;

  /// A mobile number: a wallet number, whichever wallet it turns out to be.
  final bool mobile;

  String get _label => wallet != null
      ? 'Send to $wallet number'
      : mobile
      ? 'Send to wallet number'
      : 'Send to account number';
  String get _number => mobile ? phoneGroup(digits) : accountDisplay(digits, wallet);

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 320),
    curve: const Cubic(.34, 1.36, .64, 1),
    builder: (_, t, child) => Opacity(
      opacity: t.clamp(0, 1),
      child: Transform.scale(scale: .92 + .08 * t, alignment: Alignment.topCenter, child: child),
    ),
    child: Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: PNPressable(
        onTap: onTap,
        scale: .97,
        semanticLabel: '$_label $_number',
        child: PNNativeGlass(
          radius: 20,
          tint: context.pn.colors.accent.withAlpha(0x59),
          interactive: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                wallet != null
                    ? WalletAvatar(wallet!, size: 42)
                    : PNGlassIcon(
                        size: 42,
                        child: PNIcon(mobile ? PNGlyph.phone : PNGlyph.hash, size: 20, color: Colors.white),
                      ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _label,
                        style: PNTypography.caption2Medium.copyWith(color: Colors.white.withValues(alpha: .8)),
                      ),
                      Text(
                        _number,
                        style: PNTypography.bodySemi.copyWith(color: Colors.white, fontSize: 17, letterSpacing: .5),
                      ),
                    ],
                  ),
                ),
                Text('Continue ›', style: PNTypography.caption1Semi.copyWith(color: transferMatch)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// A way to start on the New transfer / New number page: glyph, title, line.
class _OptionRow extends StatelessWidget {
  const _OptionRow({super.key, required this.glyph, required this.title, required this.line, required this.onTap});
  final PNGlyph glyph;
  final String title;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: title,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            PNGlassIcon(size: 42, child: PNIcon(glyph, size: 19, color: c.textPrimary)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                  Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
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

/// The same row, for Top Up's New number page.
class NewEntryRow extends _OptionRow {
  const NewEntryRow({super.key, required super.glyph, required super.title, required super.line, required super.onTap});
}
