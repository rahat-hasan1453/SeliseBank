import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';
import '../../beneficiary/frost_bene_data.dart';
import '../../beneficiary/frost_bene_page.dart';
import '../../beneficiary/frost_bene_widgets.dart';
import '../../transfer/frost/frost_amount_step.dart' show FrostDashedChip;
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import '../../transfer/frost/frost_save_bene_sheet.dart';
import '../../transfer/frost/frost_send_from_sheet.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import '../../transfer/frost/frost_verify_sheet.dart';
import '../../history/frost_history_data.dart';
import '../../history/frost_ledger.dart';
import 'frost_operator.dart';

export 'frost_operator.dart';

/// Which hub key opened Recharge.
enum FrostRechargeStart { myNumber, newNumber, contacts }

enum _Step { who, amount, review, done }

/// A number to recharge (demo data until the contacts / operator APIs).
class FrostMobile {
  const FrostMobile(this.name, this.number, {this.postpaid = false});

  final String name;
  final String number;
  final bool postpaid;

  String get operator => frostOperator(number) ?? 'Unknown';
  String get label => frostMobileLabel(number);
  String get type => postpaid ? 'Postpaid' : 'Prepaid';
  /// A saved contact, not "My number" / "New number".
  bool get named => name != 'My number' && name != 'New number';
  String get initials => !named ? '#' : name.split(' ').take(2).map((p) => p[0]).join().toUpperCase();
}

const frostMyNumber = FrostMobile('My number', '01795942968');

const _min = 20, _max = 1000;

/// Mobile recharge in the frost look: who → amount → review → verify → done.
///
/// Who: one search for a name or number, Favourites (starred saved numbers),
/// My number and Saved numbers (Manage opens Beneficiaries › Mobile). A whole
/// new number shows its operator, Prepaid / Postpaid and an optional Save
/// number (nickname, favourite), saved by the same code as the recharge.
class FrostRechargePage extends StatefulWidget {
  const FrostRechargePage({super.key, this.start = FrostRechargeStart.contacts, this.to});

  final FrostRechargeStart start;

  /// A saved number, already chosen: opens on the amount.
  final FrostMobile? to;

  static Future<void> open(BuildContext context, {FrostRechargeStart start = FrostRechargeStart.contacts, FrostMobile? to}) {
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => FrostRechargePage(start: start, to: to),
        transitionsBuilder: (_, a, _, child) {
          final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
          return FadeTransition(
            opacity: c,
            child: SlideTransition(position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(c), child: child),
          );
        },
      ),
    );
  }

  @override
  State<FrostRechargePage> createState() => _FrostRechargePageState();
}

class _FrostRechargePageState extends State<FrostRechargePage> {
  late final _Step _first =
      widget.to != null || widget.start == FrostRechargeStart.myNumber ? _Step.amount : _Step.who;
  late _Step _step = _first;
  late FrostMobile? _to = widget.to ?? (widget.start == FrostRechargeStart.myNumber ? frostMyNumber : null);

  /// Who's search: a name, nickname or number.
  final _q = TextEditingController();
  String? _opOverride;
  bool _postpaid = false;

  /// A typed number to save after the code, and whether [_to] is that number.
  FrostSaveAs? _saveAs;
  bool _newNumber = false;

  /// Saved on this recharge: shown on Done.
  FrostSaveAs? _savedAs;
  int _amount = 0;
  FrostAccount _from = frostAccounts.first;
  String _ref = '';
  DateTime _when = DateTime.now();

  List<_Step> get _path => [_first, if (_first != _Step.amount) _Step.amount, _Step.review];

  String get _digits => _q.text.replaceAll(RegExp(r'\D'), '');
  String? get _op => _opOverride ?? frostOperator(_digits);

  /// The search holds a whole number that isn't saved (or mine).
  bool get _newOk =>
      _q.text.trim().replaceAll(' ', '') == _digits &&
      frostMobileOk(_digits) &&
      _digits != frostMyNumber.number &&
      frostBenes.find(BeneKind.mobile, _digits) == null;

  bool get _amountOk => _amount >= _min && _amount <= _max && _amount <= _from.balance;

  /// The pending save goes with this recharge only while it's to the typed number.
  FrostSaveAs? get _pendingSave => _newNumber ? _saveAs : null;

  /// Who it's to, as the screens show it.
  String get _toName {
    final to = _to!;
    final nick = (_savedAs ?? _pendingSave)?.nickname;
    return nick ?? (to.named ? to.name : to.label);
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _go(_Step s) {
    FocusScope.of(context).unfocus();
    setState(() => _step = s);
  }

  void _back() {
    final i = _path.indexOf(_step);
    i <= 0 || _step == _Step.done ? Navigator.of(context).pop() : _go(_path[i - 1]);
  }

  void _pick(FrostMobile m) {
    _to = m;
    _newNumber = false;
    _opOverride = null;
    _go(_Step.amount);
  }

  void _pickBene(FrostBene b) => _pick(FrostMobile(b.title, b.number, postpaid: b.postpaid));

  void _pickNew() {
    _to = FrostMobile('New number', _digits, postpaid: _postpaid);
    _newNumber = true;
    _go(_Step.amount);
  }

  void _search(String _) => setState(() {
    _opOverride = null;
    _saveAs = null; // a different number now
  });

  /// "Manage": Beneficiaries on the Mobile tab; one added there is picked.
  Future<void> _manage() async {
    final b = await FrostBenePage.open(context, kind: BeneKind.mobile, forFlow: true);
    if (!mounted) return;
    if (b == null || b.kind != BeneKind.mobile) return setState(() {});
    _pickBene(b);
  }

  Future<void> _editSave() async {
    final s = await showFrostSaveBeneSheet(
      context,
      title: 'Save number',
      nickname: _saveAs?.nickname ?? '',
      fav: _saveAs?.fav ?? false,
    );
    if (s != null) setState(() => _saveAs = s.nickname.isEmpty ? null : s);
  }

  Future<void> _pickOperator() async {
    final o = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF0E1533),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Operator', style: PNFrost.style(18, FontWeight.w700)),
              const SizedBox(height: 12),
              for (final x in frostOperators) ...[
                FrostOption(
                  title: x,
                  leading: FrostOperatorMark(x, size: 34),
                  selected: x == _op,
                  onTap: () => Navigator.pop(c, x),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
    if (o != null) setState(() => _opOverride = o);
  }

  Future<void> _pickFrom() async {
    final a = await showSendFromSheet(context, need: _amount, current: _from);
    if (a != null && mounted) setState(() => _from = a);
  }

  Future<void> _confirm() async {
    final ok = await showFrostVerifySheet(context, verb: 'pay');
    if (ok != true || !mounted) return;
    setState(() {
      _when = DateTime.now();
      _ref = 'TOP${_when.millisecondsSinceEpoch % 100000000}';
      FrostLedger.instance.pay(
        account: _from.no,
        title: '${_opOverride ?? _to!.operator} ${_to!.label}',
        sub: '${_to!.type} recharge',
        amount: _amount,
        type: HType.topUp,
        method: HMethod.wallet,
        when: _when,
        id: _ref,
      );
      _saveNumber();
      _step = _Step.done;
    });
  }

  /// The one code also saves the typed number, under its nickname.
  void _saveNumber() {
    final s = _pendingSave, to = _to;
    if (s == null || to == null) return;
    if (frostBenes.find(BeneKind.mobile, to.number) == null) {
      frostBenes.add(
        FrostBene(id: 'new', kind: BeneKind.mobile, name: s.nickname, number: to.number, postpaid: to.postpaid, fav: s.fav),
      );
    }
    _savedAs = s;
    _saveAs = null;
  }

  /// Done › "Save number": a nickname (and favourite), then the code.
  Future<void> _saveFromDone() async {
    final s = await showFrostSaveBeneSheet(context, title: 'Save number');
    if (s == null || s.nickname.isEmpty || !mounted) return;
    final ok = await showFrostVerifySheet(context, verb: 'save');
    if (ok != true || !mounted) return;
    final to = _to!;
    frostBenes.add(
      FrostBene(id: 'new', kind: BeneKind.mobile, name: s.nickname, number: to.number, postpaid: to.postpaid, fav: s.fav),
    );
    setState(() => _savedAs = s);
    showPNToast(context, '${s.nickname} saved');
  }

  /// Done › "Add to favourites" for a saved number that isn't starred.
  void _favFromDone(FrostBene b) {
    frostBenes.update(b.copyWith(fav: true));
    setState(() {});
    showPNToast(context, '${b.title} added to favourites');
  }

  @override
  Widget build(BuildContext context) {
    final to = _to;
    if (_step == _Step.done) {
      final saved = _savedAs;
      final bene = to!.number == frostMyNumber.number ? null : frostBenes.find(BeneKind.mobile, to.number);
      final canSave = bene == null && saved == null && to.number != frostMyNumber.number;
      return FrostDoneScreen(
        title: '৳${fmtTaka(_amount)} recharged to $_toName',
        sub: '${frostStamp(_when)} · Ref $_ref',
        rows: [
          ('Pay from', '${_from.name} ··${_from.no}'),
          ('Mobile', to.label),
          ('Operator', '${_opOverride ?? to.operator} · ${to.type}'),
          ('Fees', 'No charge'),
          if (saved != null) ('Saved as', '${saved.nickname}${saved.fav ? ' ★' : ''}'),
        ],
        actions: [
          (Icons.ios_share_rounded, 'Share', () => showPNToast(context, 'Receipt shared')),
          (Icons.event_repeat_rounded, 'Schedule monthly', () => showPNToast(context, 'Monthly recharge set')),
        ],
        // Not saved yet: save it; saved but not starred: add to favourites.
        extra: canSave
            ? FrostOption(
                title: 'Save number',
                sub: 'Recharge ${to.label} in a tap next time',
                leading: const HugeIcon(icon: HugeIcons.strokeRoundedUserAdd01, size: 20, color: PNFrost.textSoft),
                trailing: Text('Save', style: PNFrost.style(13.5, FontWeight.w600, color: const Color(0xFF9DB8FF))),
                onTap: _saveFromDone,
              )
            : bene != null && !bene.fav
            ? FrostOption(
                title: 'Add to favourites',
                sub: 'Show ${bene.title} at the top of Recharge',
                leading: const Icon(Icons.star_outline_rounded, size: 22, color: Color(0xFFF2C14E)),
                trailing: Text('Add', style: PNFrost.style(13.5, FontWeight.w600, color: const Color(0xFF9DB8FF))),
                onTap: () => _favFromDone(bene),
              )
            : null,
        onDone: () => Navigator.of(context).pop(),
      );
    }
    final path = _path, i = path.indexOf(_step);
    return PopScope(
      canPop: i == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: FrostFlowShell(
        title: 'Recharge',
        closes: i == 0,
        onLeading: _back,
        trail: [
          for (final s in path.take(i))
            s == _Step.amount
                ? FrostTrailChip(label: '৳${fmtTaka(_amount)}', onTap: () => _go(s))
                : FrostTrailChip(
                    label: to!.named ? to.name.split(' ').first : to.label,
                    leading: FrostMono(to.initials, const Color(0xFFFFB3C7), size: 22),
                    onTap: () => _go(s),
                  ),
          FrostTrailChip.now(
            label: switch (_step) {
              _Step.who => 'Number',
              _Step.amount => 'Amount',
              _ => 'Review',
            },
          ),
          for (final s in path.skip(i + 1)) FrostTrailChip.next(label: s == _Step.amount ? 'Amount' : 'Review'),
          const FrostTrailChip.next(label: 'Verify'),
        ],
        cta: switch (_step) {
          _Step.who when _newOk => FrostCta(label: 'Continue', onTap: _pickNew),
          _Step.amount => FrostCta(label: 'Review', enabled: _amountOk, onTap: () => _go(_Step.review)),
          _Step.review => FrostCta(label: 'Confirm & verify', onTap: _confirm),
          _ => null,
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: switch (_step) {
            _Step.who => ListenableBuilder(
              key: const ValueKey('who'),
              listenable: frostBenes,
              builder: (_, _) => _Who(
                query: _q,
                autofocus: widget.start == FrostRechargeStart.newNumber,
                onSearch: _search,
                onPick: _pick,
                onPickBene: _pickBene,
                onManage: _manage,
                newOk: _newOk,
                op: _op,
                postpaid: _postpaid,
                onOperator: _pickOperator,
                onPostpaid: (v) => setState(() => _postpaid = v),
                saveAs: _saveAs,
                onSave: _editSave,
              ),
            ),
            _Step.amount => _Amount(
              key: const ValueKey('amount'),
              to: to!,
              op: _opOverride ?? to.operator,
              from: _from,
              amount: _amount,
              onFrom: _pickFrom,
              onAmount: (v) => setState(() => _amount = v),
            ),
            _ => ListView(
              key: const ValueKey('review'),
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
              children: [
                const FrostH1('Review'),
                const SizedBox(height: 16),
                FrostOption(
                  title: '${_from.name} ··${_from.no}',
                  sub: 'From · ${Brand.bank}',
                  leading: const Icon(Icons.account_balance_outlined, color: PNFrost.textSoft),
                  trailing: const SizedBox(),
                ),
                const SizedBox(height: 8),
                FrostOption(
                  title: _toName,
                  sub: 'To · ${to!.label} · ${_opOverride ?? to.operator} ${to.type}',
                  leading: FrostMono(to.initials, const Color(0xFFFFB3C7), size: 38),
                  trailing: const SizedBox(),
                ),
                if (_pendingSave != null) ...[
                  const SizedBox(height: 8),
                  FrostOption(
                    title: _pendingSave!.nickname,
                    sub: 'Will be saved as',
                    leading: const HugeIcon(icon: HugeIcons.strokeRoundedUserAdd01, size: 20, color: PNFrost.textSoft),
                    trailing: _pendingSave!.fav
                        ? const Icon(Icons.star_rounded, size: 20, color: Color(0xFFF2C14E))
                        : const SizedBox(),
                  ),
                ],
                const SizedBox(height: 12),
                FrostCard(
                  child: Column(
                    children: [
                      _Line('Total amount', '৳${fmtTaka(_amount)}', big: true),
                      const SizedBox(height: 10),
                      const _Line('Fees', 'No charge'),
                    ],
                  ),
                ),
              ],
            ),
          },
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.big = false});

  final String label, value;
  final bool big;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(label, style: PNFrost.style(13.5, FontWeight.w400, color: PNFrost.textSoft)),
      Text(value, style: PNFrost.style(big ? 18 : 13.5, big ? FontWeight.w700 : FontWeight.w500)),
    ],
  );
}

/// "Who are you recharging?": the search, then (empty) Favourites, My number
/// and Saved numbers, or (searching) the matches, or a new number's details.
class _Who extends StatelessWidget {
  const _Who({
    required this.query,
    required this.autofocus,
    required this.onSearch,
    required this.onPick,
    required this.onPickBene,
    required this.onManage,
    required this.newOk,
    required this.op,
    required this.postpaid,
    required this.onOperator,
    required this.onPostpaid,
    required this.saveAs,
    required this.onSave,
  });

  final TextEditingController query;
  final bool autofocus, newOk, postpaid;
  final ValueChanged<String> onSearch;
  final ValueChanged<FrostMobile> onPick;
  final ValueChanged<FrostBene> onPickBene;
  final VoidCallback onManage, onOperator, onSave;
  final String? op;
  final ValueChanged<bool> onPostpaid;
  final FrostSaveAs? saveAs;

  static final _soft = PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft, height: 1.4);

  Widget _mine() => FrostOption(
    title: frostMyNumber.label,
    sub: '${frostMyNumber.operator} · ${frostMyNumber.type}',
    leading: FrostMono('MA', const Color(0xFF2B3563), size: 40),
    onTap: () => onPick(frostMyNumber),
  );

  Widget _saved(FrostBene b) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: FrostOption(
      title: b.title,
      sub: b.line,
      leading: BeneAvatar(bene: b, size: 40),
      trailing: b.fav ? const Icon(Icons.star_rounded, size: 18, color: Color(0xFFF2C14E)) : null,
      onTap: () => onPickBene(b),
    ),
  );

  List<FrostBene> _matches(List<FrostBene> all) {
    final s = query.text.trim().toLowerCase(), d = s.replaceAll(RegExp(r'\D'), '');
    return [
      for (final b in all)
        if (b.title.toLowerCase().contains(s) || b.name.toLowerCase().contains(s) || (d.isNotEmpty && b.number.contains(d))) b,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final all = frostBenes.ofKind(BeneKind.mobile);
    final favs = [for (final b in all) if (b.fav) b];
    final searching = query.text.trim().isNotEmpty;
    final digits = query.text.replaceAll(RegExp(r'\D'), '');
    final hits = searching ? _matches(all) : const <FrostBene>[];
    final mineHit = digits.isNotEmpty && frostMyNumber.number.contains(digits);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
      children: [
        const FrostH1('Who are you recharging?'),
        const SizedBox(height: 18),
        FrostSearch(controller: query, hint: 'Name or mobile number', autofocus: autofocus, onChanged: onSearch),
        if (searching) ...[
          const SizedBox(height: 22),
          if (hits.isNotEmpty || mineHit) ...[
            const FrostLabel('Results'),
            const SizedBox(height: 10),
            if (mineHit) ...[_mine(), const SizedBox(height: 8)],
            for (final b in hits) _saved(b),
          ] else if (digits.isEmpty)
            Text(
              'No saved number matches. To recharge someone new, enter their mobile number.',
              textAlign: TextAlign.center,
              style: _soft,
            )
          else if (digits.length < 11)
            Text('11 digits, starts with 01 (${digits.length}/11)', textAlign: TextAlign.center, style: _soft)
          else if (!newOk)
            const FrostWarn('That isn’t a Bangladesh mobile number.')
          else ...[
            const FrostLabel('New number'),
            const SizedBox(height: 10),
            FrostOption(
              title: op!,
              sub: 'Found from ${digits.substring(0, 3)}',
              leading: FrostOperatorMark(op!),
              trailing: Text('Change', style: PNFrost.style(13.5, FontWeight.w600, color: const Color(0xFF9DB8FF))),
              onTap: onOperator,
            ),
            const SizedBox(height: 10),
            FrostChoice(
              options: const ['Prepaid', 'Postpaid'],
              value: postpaid ? 'Postpaid' : 'Prepaid',
              onPick: (v) => onPostpaid(v == 'Postpaid'),
            ),
            const SizedBox(height: 22),
            const FrostLabel('Optional'),
            const SizedBox(height: 8),
            FrostDashedChip(
              icon: HugeIcons.strokeRoundedUserAdd01,
              label: saveAs == null ? 'Save number' : '${saveAs!.nickname}${saveAs!.fav ? ' ★' : ''}',
              filled: saveAs != null,
              onTap: onSave,
            ),
          ],
        ] else ...[
          if (favs.isNotEmpty) ...[
            const SizedBox(height: 22),
            const FrostLabel('Favourites'),
            const SizedBox(height: 10),
            SizedBox(
              height: 82,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: favs.length,
                separatorBuilder: (_, _) => const SizedBox(width: 18),
                itemBuilder: (_, i) => _Face(bene: favs[i], onTap: () => onPickBene(favs[i])),
              ),
            ),
          ],
          const SizedBox(height: 18),
          const FrostLabel('My number'),
          const SizedBox(height: 10),
          _mine(),
          const SizedBox(height: 18),
          Row(
            children: [
              const FrostLabel('Saved numbers'),
              const Spacer(),
              PNPressable(
                onTap: onManage,
                semanticLabel: 'Manage saved numbers',
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text('Manage', style: PNFrost.style(12.5, FontWeight.w600, color: const Color(0xFF9DB8FF))),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (all.isEmpty)
            Text('Save a number once, then recharge it in a tap.', style: _soft)
          else
            for (final b in all) _saved(b),
        ],
      ],
    );
  }
}

/// A favourite: the face with its operator on the corner, the name under it.
class _Face extends StatelessWidget {
  const _Face({required this.bene, required this.onTap});

  final FrostBene bene;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: 'Recharge ${bene.title}',
    child: SizedBox(
      width: 60,
      child: Column(
        children: [
          BeneAvatar(bene: bene, size: 52),
          const SizedBox(height: 6),
          Text(
            bene.title.split(' ').first,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textSoft),
          ),
        ],
      ),
    ),
  );
}

class _Amount extends StatefulWidget {
  const _Amount({
    super.key,
    required this.to,
    required this.op,
    required this.from,
    required this.amount,
    required this.onFrom,
    required this.onAmount,
  });

  final FrostMobile to;
  final String op;
  final FrostAccount from;
  final int amount;
  final VoidCallback onFrom;
  final ValueChanged<int> onAmount;

  @override
  State<_Amount> createState() => _AmountState();
}

class _AmountState extends State<_Amount> {
  late final _c = TextEditingController(text: widget.amount == 0 ? '' : '${widget.amount}');

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _set(int v) {
    _c.text = '$v';
    widget.onAmount(v);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.amount;
    final bad = a > 0 && (a < _min || a > _max);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        FrostOption(
          title: widget.to.name,
          sub: '${widget.to.label} · ${widget.op} · ${widget.to.type}',
          leading: widget.op == 'Unknown'
              ? FrostMono(widget.to.initials, const Color(0xFFD7263D), size: 40)
              : FrostOperatorMark(widget.op, size: 40),
          trailing: const SizedBox(),
        ),
        const SizedBox(height: 8),
        FrostOption(
          title: '${widget.from.name} ··${widget.from.no}',
          sub: 'Pay from · ৳${fmtTaka(widget.from.balance)}',
          leading: const Icon(Icons.account_balance_outlined, color: PNFrost.textSoft),
          onTap: widget.onFrom,
        ),
        const SizedBox(height: 26),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('৳', style: PNFrost.style(30, FontWeight.w600, color: PNFrost.textSoft)),
            const SizedBox(width: 6),
            IntrinsicWidth(
              child: TextField(
                controller: _c,
                autofocus: a == 0,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
                cursorColor: PNFrost.text,
                style: PNFrost.style(48, FontWeight.w700),
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: '0',
                  hintStyle: PNFrost.style(48, FontWeight.w700, color: const Color(0x40FFFFFF)),
                ),
                onChanged: (v) => widget.onAmount(int.tryParse(v) ?? 0),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            bad ? '৳$_min – ৳${fmtTaka(_max)} per recharge' : (a == 0 ? '৳$_min – ৳${fmtTaka(_max)} per recharge' : takaInWords(a)),
            style: PNFrost.style(12.5, FontWeight.w400, color: bad ? const Color(0xFFFF8A80) : PNFrost.textMuted),
          ),
        ),
        const SizedBox(height: 22),
        Center(
          child: FrostChoice(
            options: const ['৳50', '৳100', '৳200', '৳500'],
            value: '৳$a',
            onPick: (v) => _set(int.parse(v.substring(1))),
          ),
        ),
      ],
    );
  }
}
