import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../brand/brand_config.dart';
import '../../design_system/design_system.dart';
import '../topup/frost/frost_operator.dart';
import '../transfer/frost/frost_bank_directory.dart';
import '../transfer/frost/frost_flow_shell.dart';
import '../transfer/frost/frost_form.dart';
import '../transfer/frost/frost_other_steps.dart';
import '../transfer/frost/frost_transfer_data.dart';
import '../transfer/frost/frost_verify_sheet.dart';
import '../transfer/frost/frost_who_step.dart';
import 'frost_bene_data.dart';
import 'frost_bene_detail.dart';
import 'frost_bene_page.dart';
import 'frost_bene_widgets.dart';

enum _Step { kind, bank, wallet, details, review }

const _sheetFill = Color(0xFF0E1533);
const _green = Color(0xFF4FD18B);

/// Add a beneficiary, in the same trail-of-answers frame as Fund Transfer.
///
/// Ours: Kind → Account (the name comes back by itself) → Review → OTP.
/// Other bank: Kind → Bank → Account, branch, name → Review → OTP.
/// Wallet: Kind → Wallet → Number, name → Review → OTP.
/// Card: Kind → Card number, type, issuing bank, name → Review → OTP.
///
/// Opened from a tab, the kind is pre-selected, but the type is still the first
/// question: pick one to go on.
class FrostBeneAddPage extends StatefulWidget {
  const FrostBeneAddPage({super.key, required this.kind, this.fav = false});

  /// "Add to favourites" starts on (the Hub's Recharge "+ Add").
  final bool fav;

  final BeneKind kind;

  /// The saved beneficiary, or null if the user backed out.
  static Future<FrostBene?> open(BuildContext context, {required BeneKind kind, bool fav = false}) =>
      Navigator.of(context, rootNavigator: true).push<FrostBene>(beneRoute(FrostBeneAddPage(kind: kind, fav: fav)));

  @override
  State<FrostBeneAddPage> createState() => _FrostBeneAddPageState();
}

class _FrostBeneAddPageState extends State<FrostBeneAddPage> {
  late BeneKind _kind = widget.kind;
  _Step _step = _Step.kind; // always ask the type first; the tab's kind is just pre-selected
  FrostInst? _bank, _wallet;

  /// Cards: the issuing bank; null is ours.
  FrostInst? _issuer;
  FrostBranch? _branch;
  final _acctFocus = FocusNode();
  String _cardType = 'Debit';
  late bool _fav = widget.fav;

  /// Mobile numbers: a postpaid connection.
  bool _postpaid = false;
  FrostBene? _saved;
  final _num = TextEditingController(), _name = TextEditingController(), _nick = TextEditingController();

  List<_Step> get _path => switch (_kind) {
    BeneKind.own || BeneKind.card || BeneKind.otherBank || BeneKind.mobile => const [_Step.kind, _Step.details, _Step.review],
    BeneKind.wallet => const [_Step.kind, _Step.wallet, _Step.details, _Step.review],
  };

  String get _digits => _num.text;

  /// Our bank answers with the holder's name (mocked lookup).
  FrostPerson? get _found => _kind == BeneKind.own ? lookupAccount(_digits) : null;

  FrostBene? get _dupe => frostBenes.find(_kind, _digits);

  bool get _numberOk => switch (_kind) {
    BeneKind.own => _found != null,
    BeneKind.otherBank => _digits.length >= 10,
    BeneKind.wallet => RegExp(r'^01[3-9]\d{8}$').hasMatch(_digits),
    BeneKind.card => _digits.length == 16,
    BeneKind.mobile => frostMobileOk(_digits),
  };

  bool get _detailsOk =>
      _numberOk &&
      _dupe == null &&
      (_kind != BeneKind.otherBank || (_bank != null && _branch != null)) &&
      (_kind == BeneKind.own || _name.text.trim().length >= (_kind == BeneKind.mobile ? 1 : 3)); // a mobile number's name is its nickname

  FrostBene get _draft => FrostBene(
    id: 'draft',
    kind: _kind,
    name: _kind == BeneKind.own ? _found!.name : _titleCase(_name.text.trim()),
    number: _digits,
    nickname: _nick.text.trim().isEmpty ? null : _nick.text.trim(),
    inst: switch (_kind) {
      BeneKind.own => null,
      BeneKind.otherBank => _bank,
      BeneKind.wallet => _wallet,
      BeneKind.card => _issuer,
      BeneKind.mobile => null,
    },
    branch: _kind == BeneKind.otherBank ? _branch?.text : null,
    cardType: _kind == BeneKind.card ? _cardType : null,
    photo: _kind == BeneKind.own ? _found!.photo : null,
    postpaid: _kind == BeneKind.mobile && _postpaid,
    fav: _fav,
  );

  static String _titleCase(String s) =>
      s.split(RegExp(r'\s+')).map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');

  @override
  void dispose() {
    _num.dispose();
    _name.dispose();
    _nick.dispose();
    _acctFocus.dispose();
    super.dispose();
  }

  void _go(_Step s) {
    FocusScope.of(context).unfocus();
    setState(() => _step = s);
  }

  void _back() {
    final i = _path.indexOf(_step);
    if (i <= 0) {
      Navigator.of(context).pop();
    } else {
      _go(_path[i - 1]);
    }
  }

  void _pickKind(BeneKind k) {
    if (k != _kind) {
      _num.clear();
      _name.clear();
      _nick.clear();
    }
    setState(() => _kind = k);
    _go(_path[1]);
  }

  Future<void> _confirm() async {
    final ok = await showFrostVerifySheet(context, verb: 'save');
    if (ok != true || !mounted) return;
    setState(() => _saved = frostBenes.add(_draft));
  }

  FrostTrailChip _doneChip(_Step s) => switch (s) {
    _Step.kind => FrostTrailChip(label: _kind.tab, onTap: () => _go(s)),
    _Step.bank => FrostTrailChip(label: _bank?.label ?? 'Bank', onTap: () => _go(s)),
    _Step.wallet => FrostTrailChip(
      label: _wallet!.name,
      leading: FrostBankMark(_wallet!, size: 22),
      onTap: () => _go(s),
    ),
    _ => FrostTrailChip(label: '··${_digits.substring(_digits.length - 4)}', onTap: () => _go(s)),
  };

  static String _label(_Step s) => switch (s) {
    _Step.kind => 'Type',
    _Step.bank => 'Bank',
    _Step.wallet => 'Wallet',
    _Step.details => 'Details',
    _Step.review => 'Review',
  };

  @override
  Widget build(BuildContext context) {
    final saved = _saved;
    if (saved != null) return _Done(bene: saved);
    final path = _path, i = path.indexOf(_step);
    return PopScope(
      canPop: i == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: FrostFlowShell(
        title: 'Add beneficiary',
        closes: i == 0,
        onLeading: _back,
        trail: [
          for (final s in path.take(i)) _doneChip(s),
          FrostTrailChip.now(label: _label(_step)),
          for (final s in path.skip(i + 1)) FrostTrailChip.next(label: _label(s)),
          const FrostTrailChip.next(label: 'Verify'),
        ],
        cta: switch (_step) {
          _Step.details => FrostCta(label: 'Continue', enabled: _detailsOk, onTap: () => _go(_Step.review)),
          _Step.review => FrostCta(label: 'Confirm & verify', onTap: _confirm),
          _ => null,
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: switch (_step) {
            _Step.kind => _KindStep(key: const ValueKey('kind'), current: _kind, onPick: _pickKind),
            _Step.bank => FrostBankPickStep(
              key: const ValueKey('bank'),
              onPick: (b) {
                if (b != _bank) {
                  _branch = null;
                  _num.clear();
                }
                _bank = b;
                _go(_Step.details);
              },
            ),
            _Step.wallet => FrostWalletPickStep(
              key: const ValueKey('wallet'),
              onPick: (w) {
                _wallet = w;
                _go(_Step.details);
              },
              onBank: () => _pickKind(BeneKind.otherBank),
            ),
            _Step.details => KeyedSubtree(key: ValueKey('details-$_kind'), child: _details()),
            _Step.review => _Review(
              key: const ValueKey('review'),
              bene: _draft,
              fav: _fav,
              onFav: (v) => setState(() => _fav = v),
            ),
          },
        ),
      ),
    );
  }

  Widget _details() {
    final dupe = _numberOk ? _dupe : null;
    final n = _digits.length;
    void changed(String _) => setState(() {});
    final nick = FrostField(
      label: 'Nickname (optional)',
      controller: _nick,
      hint: 'e.g. Ammu, Landlord',
      maxLength: 24,
      caps: TextCapitalization.words,
      onChanged: changed,
    );
    final name = FrostField(
      label: _kind == BeneKind.card ? 'Name on card' : 'Account holder name',
      controller: _name,
      hint: 'Full name',
      caps: TextCapitalization.words,
      onChanged: changed,
    );
    final warnDupe = dupe == null
        ? const <Widget>[]
        : [const SizedBox(height: 10), FrostWarn('Already saved as ${dupe.title}.')];
    final children = switch (_kind) {
      BeneKind.own => [
        FrostH1('Their ${Brand.bank} account', sub: 'We’ll fill in the name from the account.'),
        const SizedBox(height: 16),
        FrostField(
          label: 'Account number',
          controller: _num,
          digits: true,
          maxLength: 16,
          hint: 'e.g. 1021 4467 0912',
          autofocus: true,
          onChanged: changed,
        ),
        if (_found != null) ...[
          const SizedBox(height: 10),
          FrostAccountFound(person: _found!),
        ] else if (n >= 10) ...[
          const SizedBox(height: 10),
          FrostWarn('No ${Brand.bank} account with that number.'),
        ] else
          _Hint(n > 0 ? '${10 - n} more digits' : '10–16 digits'),
        ...warnDupe,
        const SizedBox(height: 10),
        nick,
      ],
      BeneKind.otherBank => [
        const FrostH1('Their account details', sub: 'As it appears on their bank account.'),
        const SizedBox(height: 16),
        // The bank is an input here, not a step of its own: tap to search and pick.
        FrostOption(
          title: _bank?.name ?? 'Select bank',
          sub: _bank == null ? 'Search by name or code' : 'Bank · tap to change',
          leading: _bank == null
              ? const _OwnBank()
              : FrostBankMark(_bank!, size: 36),
          trailing: const Icon(Icons.expand_more_rounded, size: 20, color: PNFrost.textMuted),
          onTap: _pickBank,
        ),
        const SizedBox(height: 10),
        if (_bank != null)
          FrostBranchField(
            key: ValueKey(_bank!.name),
            bank: _bank!,
            value: _branch,
            onChanged: (b) {
              setState(() => _branch = b);
              if (b != null && _num.text.isEmpty) frostFocusNext(_acctFocus);
            },
          )
        else
          const Opacity(
            opacity: .4,
            child: FrostOption(title: 'Branch', sub: 'Pick a bank first', trailing: SizedBox()),
          ),
        const SizedBox(height: 10),
        FrostAccountField(
          controller: _num,
          focusNode: _acctFocus,
          enabled: _bank != null && _branch != null,
          onChanged: () => setState(() {}),
        ),
        ...warnDupe,
        const SizedBox(height: 10),
        name,
        const SizedBox(height: 10),
        nick,
        const SizedBox(height: 12),
        const FrostWarn('Check the name with them. Other banks can’t confirm it before you save.'),
      ],
      BeneKind.wallet => [
        FrostH1('Their ${_wallet!.name} number'),
        const SizedBox(height: 16),
        FrostField(
          label: '${_wallet!.name} number',
          controller: _num,
          digits: true,
          maxLength: 11,
          hint: '01XXX XXXXXX',
          autofocus: true,
          prefix: FrostBankMark(_wallet!, size: 32),
          onChanged: changed,
        ),
        _Hint(n == 11 && !_numberOk ? 'That isn’t a Bangladesh mobile number' : '11 digits, starting 01'),
        ...warnDupe,
        const SizedBox(height: 10),
        name,
        const SizedBox(height: 10),
        nick,
      ],
      BeneKind.card => [
        const FrostH1('Card details', sub: 'Visa or Mastercard, debit or credit.'),
        const SizedBox(height: 16),
        FrostField(
          label: 'Card number',
          controller: _num,
          digits: true,
          maxLength: 16,
          hint: '16 digits on the front',
          autofocus: true,
          trailing: n == 0 ? null : BeneCardChip(network: _digits.startsWith('4') ? 'visa' : 'mastercard', width: 34),
          onChanged: changed,
        ),
        _Hint(n > 0 && n < 16 ? '${16 - n} more digits' : 'We only keep the last 4 digits on screen'),
        ...warnDupe,
        const SizedBox(height: 14),
        FrostChoice(options: const ['Debit', 'Credit'], value: _cardType, onPick: (v) => setState(() => _cardType = v)),
        const SizedBox(height: 14),
        FrostOption(
          title: _issuer?.name ?? Brand.bank,
          sub: 'Issued by · tap to change',
          leading: _issuer == null ? const _OwnBank() : FrostBankMark(_issuer!, size: 36),
          trailing: const Icon(Icons.expand_more_rounded, size: 20, color: PNFrost.textMuted),
          onTap: _pickIssuer,
        ),
        const SizedBox(height: 10),
        name,
        const SizedBox(height: 10),
        nick,
      ],
      BeneKind.mobile => [
        const FrostH1('Their mobile number', sub: 'We’ll find the operator from the first digits.'),
        const SizedBox(height: 16),
        FrostField(
          label: 'Mobile number',
          controller: _num,
          digits: true,
          maxLength: 11,
          hint: '01XXX XXXXXX',
          autofocus: true,
          prefix: frostOperator(_digits) == null ? null : FrostOperatorMark(frostOperator(_digits)!, size: 32),
          onChanged: changed,
        ),
        _Hint(
          n == 11 && !_numberOk
              ? 'That isn’t a Bangladesh mobile number'
              : frostOperator(_digits) != null
              ? '${frostOperator(_digits)} · 11 digits, starting 01 ($n/11)'
              : '11 digits, starting 01 ($n/11)',
        ),
        ...warnDupe,
        const SizedBox(height: 14),
        FrostChoice(
          options: const ['Prepaid', 'Postpaid'],
          value: _postpaid ? 'Postpaid' : 'Prepaid',
          onPick: (v) => setState(() => _postpaid = v == 'Postpaid'),
        ),
        const SizedBox(height: 14),
        FrostField(
          label: 'Nickname',
          controller: _name,
          hint: 'e.g. Ammu, Office phone',
          maxLength: 24,
          caps: TextCapitalization.words,
          onChanged: changed,
        ),
      ],
    };
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: children,
    );
  }

  /// The bank input: the same search-and-A–Z list, in a sheet.
  Future<void> _pickBank() async {
    final b = await showModalBottomSheet<FrostInst>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _sheetFill,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SizedBox(
        height: MediaQuery.sizeOf(c).height * .88,
        child: FrostBankPickStep(onPick: (x) => Navigator.pop(c, x)),
      ),
    );
    if (b == null) return;
    setState(() {
      if (b != _bank) {
        _branch = null;
        _num.clear();
      }
      _bank = b;
    });
  }

  Future<void> _pickIssuer() async {
    // A sentinel for "ours", since null means the sheet was dismissed.
    const ours = FrostInst('', '', Color(0xFF3B5BDB));
    final b = await showModalBottomSheet<FrostInst>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _sheetFill,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) {
        final all = [...frostAllBanks]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.92,
          builder: (_, scroll) => ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
            children: [
              Text('Which bank issued the card?', style: PNFrost.style(18, FontWeight.w700)),
              const SizedBox(height: 12),
              FrostOption(
                title: Brand.bank,
                sub: 'Our own card · instant',
                leading: const _OwnBank(),
                selected: _issuer == null,
                onTap: () => Navigator.pop(c, ours),
              ),
              const SizedBox(height: 16),
              const FrostLabel('Other banks · NPSB'),
              const SizedBox(height: 10),
              for (final x in all) ...[
                FrostOption(
                  title: x.name,
                  leading: FrostBankMark(x, size: 36),
                  selected: x.name == _issuer?.name,
                  onTap: () => Navigator.pop(c, x),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        );
      },
    );
    if (b != null) setState(() => _issuer = identical(b, ours) ? null : b);
  }
}

/// Our own bank, where other banks show their initials badge.
class _OwnBank extends StatelessWidget {
  const _OwnBank();

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(11)),
    child: const Center(
      child: HugeIcon(icon: HugeIcons.strokeRoundedBank, size: 19, color: PNFrost.text),
    ),
  );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
    child: Text(text, style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
  );
}

/// The number resolved to someone at our bank (the Fund Transfer card, no arrow).
/// Also shown on Fund Transfer's To whom? step once a typed number is found.
class FrostAccountFound extends StatelessWidget {
  const FrostAccountFound({super.key, required this.person});

  final FrostPerson person;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
    decoration: BoxDecoration(
      color: const Color(0x1A4FD18B),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0x664FD18B)),
    ),
    child: Row(
      children: [
        FrostAvatar(person: person, size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(person.name, style: PNFrost.style(15, FontWeight.w700)),
              const SizedBox(height: 3),
              Row(
                children: [
                  const Icon(Icons.check_circle_rounded, size: 13, color: _green),
                  const SizedBox(width: 5),
                  Text('Account found · ${Brand.bank}', style: PNFrost.style(12, FontWeight.w500, color: _green)),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// "What are you adding?": the four kinds.
class _KindStep extends StatelessWidget {
  const _KindStep({super.key, required this.current, required this.onPick});

  final BeneKind current;
  final ValueChanged<BeneKind> onPick;

  static const _icons = {
    BeneKind.own: HugeIcons.strokeRoundedBank,
    BeneKind.otherBank: HugeIcons.strokeRoundedBuilding03,
    BeneKind.wallet: HugeIcons.strokeRoundedWallet01,
    BeneKind.card: HugeIcons.strokeRoundedCreditCard,
    BeneKind.mobile: HugeIcons.strokeRoundedSmartPhone01,
  };

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
    children: [
      const FrostH1('What are you adding?'),
      const SizedBox(height: 16),
      for (final k in BeneKind.values) ...[
        FrostOption(
          title: k.noun,
          sub: k.sub,
          selected: k == current,
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(12)),
            child: Center(
              child: HugeIcon(icon: _icons[k]!, size: 20, color: PNFrost.text),
            ),
          ),
          onTap: () => onPick(k),
        ),
        const SizedBox(height: 8),
      ],
    ],
  );
}

class _Review extends StatelessWidget {
  const _Review({super.key, required this.bene, required this.fav, required this.onFav});

  final FrostBene bene;
  final bool fav;
  final ValueChanged<bool> onFav;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
    children: [
      const FrostH1('Check and save', sub: 'You can send to them in a tap afterwards.'),
      const SizedBox(height: 18),
      Center(child: BeneAvatar(bene: bene, size: 64)),
      const SizedBox(height: 10),
      Text(bene.title, textAlign: TextAlign.center, style: PNFrost.style(20, FontWeight.w700)),
      const SizedBox(height: 3),
      Text(
        bene.line,
        textAlign: TextAlign.center,
        style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted),
      ),
      const SizedBox(height: 18),
      BeneRows(beneRows(bene)),
      const SizedBox(height: 10),
      FrostToggleRow(
        title: 'Add to favourites',
        sub: bene.kind == BeneKind.mobile ? 'Show at the top and in Mobile recharge' : 'Show at the top and in Fund Transfer',
        value: fav,
        onChanged: onFav,
      ),
      const BeneLockNote('We’ll text a code to your registered number to confirm it’s you.'),
    ],
  );
}

class _Done extends StatelessWidget {
  const _Done({required this.bene});

  final FrostBene bene;

  @override
  Widget build(BuildContext context) => FrostDoneScreen(
    title: 'Beneficiary saved',
    sub: '${bene.title} is in your ${bene.kind.tab} beneficiaries.',
    rows: [
      for (final r in beneRows(bene))
        if (r.$1 != 'Routing') r,
    ],
    actions: [
      (
        Icons.north_east_rounded,
        beneSendLabel(bene),
        () => openBeneTransfer(context, bene, replace: true),
      ),
    ],
    onDone: () => Navigator.of(context).pop(bene),
  );
}
