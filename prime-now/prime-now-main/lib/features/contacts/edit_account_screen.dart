part of 'contacts_screen.dart';

/// What's being changed on "Edit account".
enum _EditField { bank, branch, number, name, wallet, type }

/// "Edit account": every detail of one saved account as a pinned card; tap
/// one to change it with the same picker or field used when adding, and back
/// here with the new value (its card edged green). "Save changes" only once
/// something really changed, everything it needs is there, and it isn't the
/// same as another of their accounts. Pops with the edited account.
class EditAccountScreen extends StatefulWidget {
  const EditAccountScreen({super.key, required this.contact, required this.account});
  final Contact contact;
  final ContactAccount account;

  @override
  State<EditAccountScreen> createState() => _EditAccountScreenState();
}

class _EditAccountScreenState extends State<EditAccountScreen> {
  ContactAccount get _orig => widget.account;
  Contact get _p => widget.contact;

  late String _bank = switch (_orig.kind) {
    AccountKind.card => _orig.cardBank,
    _ => _orig.title,
  };
  late String _number = _orig.number;
  late String? _branch = _orig.branch;
  /// The name on it; for any bank account or card, the person's own when none was saved.
  late String? _holder =
      _orig.holder ??
      (_orig.kind == AccountKind.wallet || _orig.kind == AccountKind.topup ? null : _p.name.toUpperCase());
  late String? _type = _orig.type;

  /// The open picker or field, or null for the cards.
  _EditField? _editing;

  /// A Prime Bank name being looked up for a new number or bank.
  bool _lookingUp = false;

  /// The bank has no account with the new number: it can't be saved.
  bool _notFound = false;

  bool get _bankKind => _orig.kind == AccountKind.prime || _orig.kind == AccountKind.bank;
  bool get _prime => _bankKind && isOwnBank(_bank);

  /// The account as it would be saved.
  ContactAccount get _draft => switch (_orig.kind) {
    AccountKind.wallet => ContactAccount(kind: AccountKind.wallet, title: _bank, number: _number),
    AccountKind.topup => ContactAccount(
      kind: AccountKind.topup,
      title: detectOperator(_number)?.label ?? 'Operator',
      number: _number,
      type: _type,
    ),
    AccountKind.card => ContactAccount(
      kind: AccountKind.card,
      title: '$_bank credit card',
      number: _number,
      // A card's branch belongs to its bank: another bank, and Pay Bill asks again.
      branch: _bank == _orig.cardBank ? _orig.branch : null,
      holder: _holder == _p.name.toUpperCase() ? null : _holder,
    ),
    _ when _prime => ContactAccount(kind: AccountKind.prime, title: _bank, number: _number, holder: _holder),
    _ => ContactAccount(
      kind: AccountKind.bank,
      title: _bank,
      number: _number,
      branch: _branch,
      holder: _holder == _p.name.toUpperCase() ? null : _holder,
    ),
  };

  bool _same(ContactAccount a, ContactAccount b) =>
      a.kind == b.kind &&
      a.title == b.title &&
      a.number == b.number &&
      a.branch == b.branch &&
      (a.holder ?? _p.name.toUpperCase()) == (b.holder ?? _p.name.toUpperCase()) &&
      a.type == b.type;

  bool get _changed => !_same(_draft, _orig);

  /// Another of their accounts this edit would duplicate.
  bool get _duplicate => _p.accounts.any((x) => !identical(x, _orig) && x.sameAs(_draft));

  bool get _complete => !_lookingUp && !(_prime && _notFound) && (!_bankKind || _prime || _branch != null);

  bool get _canSave => _changed && _complete && !_duplicate;

  /// Under the cards: what to know, or why Save is off.
  String? get _hint {
    if (_duplicate) return '${_p.firstName} already has this account saved.';
    if (_bankKind && !_prime && _branch == null) return 'A new bank needs its branch too.';
    return switch (_orig.kind) {
      _ when _prime =>
        'A new number shows its name from ${Brand.bank} before you can save. The name itself can’t be typed.',
      AccountKind.bank => 'Save only when something changed.',
      AccountKind.wallet => 'A number already saved for that wallet can’t be saved twice.',
      AccountKind.topup => 'The operator follows the number by itself.',
      _ => null,
    };
  }

  bool _fieldChanged(_EditField f) => switch (f) {
    _EditField.bank || _EditField.wallet => _bank != (_orig.kind == AccountKind.card ? _orig.cardBank : _orig.title),
    _EditField.branch => _branch != _orig.branch,
    _EditField.number => _number != _orig.number,
    _EditField.name => _holder != (_orig.holder ?? _p.name.toUpperCase()),
    _EditField.type => _type != _orig.type,
  };

  void _lookUp() {
    final (number, bank) = (_number, _bank);
    setState(() {
      _lookingUp = true;
      _notFound = false;
    });
    lookupName(number, bank).then((name) {
      if (!mounted || number != _number || bank != _bank) return;
      setState(() {
        _holder = name;
        _notFound = name == null;
        _lookingUp = false;
      });
    });
  }

  void _pickBank(String bank, String? branch) {
    HapticFeedback.selectionClick();
    final wasPrime = _prime;
    setState(() {
      _editing = null;
      if (bank == _bank) return;
      _bank = bank;
      // A new bank's branch must be picked again (unless its routing number gave it).
      _branch = branch;
    });
    if (_prime && (!wasPrime || bank != _orig.title)) _lookUp();
  }

  void _setNumber(String digits) {
    setState(() {
      _number = digits;
      _editing = null;
    });
    if (_prime) _lookUp();
  }

  void _close() {
    if (_editing != null) {
      setState(() => _editing = null);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  // ── The cards ──

  Widget _card(_EditField f, PinnedCard card, {bool dashed = false}) {
    final edge = _fieldChanged(f) && !dashed;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: dashed
          ? CustomPaint(foregroundPainter: _DashedRRect(flowAmber.withValues(alpha: .8)), child: card)
          : DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: edge ? Border.all(color: transferMatch.withValues(alpha: .75), width: 1.2) : null,
              ),
              child: card,
            ),
    );
  }

  List<Widget> _cards() {
    void open(_EditField f) => setState(() => _editing = f);
    final number = PinnedCard(
      key: const ValueKey('number'),
      label: switch (_orig.kind) {
        AccountKind.card => 'Card number',
        AccountKind.wallet || AccountKind.topup => 'Mobile number',
        _ => 'Account number',
      },
      leading: const GlyphAvatar(PNGlyph.hash),
      value: _orig.kind == AccountKind.wallet || _orig.kind == AccountKind.topup
          ? phoneGroup(_number)
          : group4(_number),
      detail: _orig.kind == AccountKind.topup ? '${detectOperator(_number)?.label ?? 'Operator'} · detected' : null,
      onEdit: () => open(_EditField.number),
    );
    PinnedCard bank() => PinnedCard(
      key: const ValueKey('bank'),
      label: 'Bank',
      leading: BankLogo(bank: bankNamed(_bank) ?? BankInfo(_bank), size: 38),
      value: _bank,
      onEdit: () => open(_EditField.bank),
    );
    PinnedCard name(String label) => PinnedCard(
      key: const ValueKey('name'),
      label: label,
      leading: const GlyphAvatar(PNGlyph.edit),
      value: _holder ?? _p.name.toUpperCase(),
      onEdit: () => open(_EditField.name),
    );
    return switch (_orig.kind) {
      AccountKind.wallet => [
        _card(
          _EditField.wallet,
          PinnedCard(
            key: const ValueKey('wallet'),
            label: 'Wallet',
            leading: WalletAvatar(_bank),
            value: _bank,
            onEdit: () => open(_EditField.wallet),
          ),
        ),
        _card(_EditField.number, number),
      ],
      AccountKind.topup => [
        _card(_EditField.number, number),
        _card(
          _EditField.type,
          PinnedCard(
            key: const ValueKey('type'),
            label: 'Prepaid or postpaid',
            leading: const GlyphAvatar(PNGlyph.zap),
            value: _type ?? 'Prepaid',
            onEdit: () => open(_EditField.type),
          ),
        ),
      ],
      AccountKind.card => [
        _card(_EditField.number, number),
        _card(_EditField.bank, bank()),
        _card(_EditField.name, name('Name on card')),
      ],
      _ when _prime => [
        _card(_EditField.bank, bank()),
        _card(_EditField.number, number),
        // The bank's own record: locked, never typed. None: say so, in its place.
        if (_notFound && !_lookingUp)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: PNGlass(
              radius: BorderRadius.circular(20),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: NotFoundPanel(
                bank: _bank,
                number: _number,
                line: 'Check the number with ${_p.firstName}.',
                onEditNumber: () => open(_EditField.number),
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: _fieldChanged(_EditField.name) && !_lookingUp
                    ? Border.all(color: transferMatch.withValues(alpha: .75), width: 1.2)
                    : null,
              ),
              child: PinnedCard(
                key: const ValueKey('name'),
                label: 'Name',
                leading: const GlyphAvatar(PNGlyph.check),
                value: _lookingUp ? 'Looking it up…' : '✓ Verified · ${_holder ?? ''}',
                detail: 'From ${Brand.bank}',
                verified: !_lookingUp,
                onEdit: null,
              ),
            ),
          ),
      ],
      _ => [
        _card(_EditField.bank, bank()),
        _card(
          _EditField.branch,
          PinnedCard(
            key: const ValueKey('branch'),
            label: 'Branch',
            leading: const GlyphAvatar(PNGlyph.bank),
            value: _branch ?? 'Pick a branch',
            onEdit: () => open(_EditField.branch),
          ),
          dashed: _branch == null,
        ),
        _card(_EditField.number, number),
        _card(_EditField.name, name('Name')),
      ],
    };
  }

  // ── Changing one detail ──

  Widget _change(BuildContext context, _EditField f) {
    final c = context.pn.colors;
    Widget page(String q, String? sub, List<Widget> options, {Widget? panel}) => Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 14),
                FlowQuestion(key: ValueKey(f), title: q, subtitle: sub),
                if (options.isNotEmpty) ...[const SizedBox(height: 16), ...options],
              ],
            ),
          ),
        ),
        if (panel != null) FlowPanel(child: panel),
      ],
    );
    final others = _p.accounts.where((x) => !identical(x, _orig));
    switch (f) {
      case _EditField.bank:
        return BankStep(
          onPick: _pickBank,
          toCard: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              _orig.kind == AccountKind.card ? 'The card’s bank' : 'The account’s bank',
              style: PNTypography.caption1.copyWith(color: c.textSecondary),
            ),
          ),
        );
      case _EditField.branch:
        return BranchStep(
          bank: _bank,
          current: _bank == _orig.title ? _orig.branch : null,
          toCard: PinnedCard(
            key: const ValueKey('bank'),
            label: 'Bank',
            leading: BankLogo(bank: bankNamed(_bank) ?? BankInfo(_bank), size: 38),
            value: _bank,
            onEdit: null,
          ),
          onPick: (b) {
            HapticFeedback.selectionClick();
            setState(() {
              _branch = b;
              _editing = null;
            });
          },
        );
      case _EditField.wallet:
        return page('Which wallet?', null, [
          for (final w in wallets)
            _Pill(
              leading: WalletMark(w, size: 26),
              title: w,
              // Already saved for this number: faded, as when adding.
              added:
                  w != _bank &&
                  others.any((x) => x.kind == AccountKind.wallet && x.title == w && x.number == _number),
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _bank = w;
                  _editing = null;
                });
              },
            ),
        ]);
      case _EditField.type:
        return page('Prepaid or postpaid?', null, [
          for (final (type, about) in [('Prepaid', 'Recharge as you go'), ('Postpaid', 'Pay the monthly bill')])
            _Pill(
              title: type,
              subtitle: about,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _type = type;
                  _editing = null;
                });
              },
            ),
        ]);
      case _EditField.name:
        final card = _orig.kind == AccountKind.card;
        return page(
          card ? 'What’s the name on the card?' : 'What’s the name on it?',
          card ? 'As it’s printed on the card.' : 'As it appears on their $_bank account.',
          const [],
          panel: _InputPanel(
            key: const ValueKey('edit-name'),
            hint: card ? 'Card holder’s name' : 'Account holder’s name',
            keyboard: TextInputType.name,
            caps: true,
            autofocus: true,
            initial: _holder ?? _p.name.toUpperCase(),
            valid: (v) => v.trim().length >= 2,
            onDone: (v) => setState(() {
              _holder = v.trim().toUpperCase();
              _editing = null;
            }),
          ),
        );
      case _EditField.number:
        return switch (_orig.kind) {
          AccountKind.wallet || AccountKind.topup => page(
            'Which number?',
            _orig.kind == AccountKind.wallet ? 'A wallet is a mobile number.' : 'The number to recharge.',
            const [],
            panel: _InputPanel(
              key: const ValueKey('edit-mobile'),
              hint: 'Mobile number',
              keyboard: TextInputType.phone,
              autofocus: true,
              initial: _number,
              valid: (v) => contactMobile(v) != null,
              problem: _ContactsScreenState._mobileHint,
              onDone: (v) => _setNumber(contactMobile(v)!),
            ),
          ),
          AccountKind.card => page(
            'What’s the card number?',
            '16 digits.',
            const [],
            panel: _InputPanel(
              key: const ValueKey('edit-card'),
              hint: 'Card number',
              keyboard: TextInputType.number,
              autofocus: true,
              group: true,
              initial: group4(_number),
              valid: (v) => digitsOf(v).length == 16,
              problem: (v) => digitsOf(v).isEmpty || digitsOf(v).length == 16
                  ? null
                  : 'Card numbers are 16 digits (${digitsOf(v).length}/16)',
              onDone: (v) => _setNumber(digitsOf(v)),
            ),
          ),
          _ => page(
            'What’s the account number?',
            '10 to 16 digits.',
            const [],
            panel: _InputPanel(
              key: const ValueKey('edit-account'),
              hint: 'Account number',
              keyboard: TextInputType.number,
              autofocus: true,
              group: true,
              initial: group4(_number),
              valid: (v) => digitsOf(v).length >= 10 && digitsOf(v).length <= 16,
              problem: (v) => digitsOf(v).isEmpty || (digitsOf(v).length >= 10 && digitsOf(v).length <= 16)
                  ? null
                  : 'Account numbers are 10–16 digits',
              onDone: (v) => _setNumber(digitsOf(v)),
            ),
          ),
        };
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final hint = _hint;
    return PopScope(
      canPop: _editing == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: c.canvas,
        resizeToAvoidBottomInset: true,
        body: Stack(
          children: [
            const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
            SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 8),
                    child: SizedBox(
                      height: 44,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: GlassCircleButton(icon: PNGlyph.close, label: 'Close', size: 44, onTap: _close),
                          ),
                          const PNAccentTitle('Edit', ' account', large: true, onHero: true),
                        ],
                      ),
                    ),
                  ),
                  if (_editing case final f?)
                    Expanded(child: _change(context, f))
                  else ...[
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(PNSpace.edge, 4, PNSpace.edge, 16),
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              children: [
                                BennyAvatar(_p, size: 38),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Editing ${_p.firstName}’s account',
                                        style: PNTypography.caption2.copyWith(color: c.textSecondary),
                                      ),
                                      Text(
                                        'Tap anything to change it',
                                        style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ..._cards(),
                          if (hint != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                              child: Text(
                                hint,
                                style: PNTypography.caption1.copyWith(
                                  color: _duplicate ? c.danger : c.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(10, 6, 10, MediaQuery.paddingOf(context).bottom + 6),
                      child: PNButton(
                        label: 'Save changes',
                        expand: true,
                        onPressed: _canSave ? () => Navigator.of(context).pop(_draft) : null,
                      ),
                    ),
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
