import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import '../../transfer/frost/frost_send_from_sheet.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import '../../transfer/frost/frost_verify_sheet.dart';
import '../../history/frost_history_data.dart';
import '../../history/frost_ledger.dart';

/// Which hub key opened Recharge.
enum FrostRechargeStart { myNumber, newNumber, contacts }

enum _Step { who, number, amount, review, done }

/// A number to recharge (demo data until the contacts / operator APIs).
class FrostMobile {
  const FrostMobile(this.name, this.number, {this.postpaid = false});

  final String name;
  final String number;
  final bool postpaid;

  String get operator => frostOperator(number) ?? 'Unknown';
  String get label => '${number.substring(0, 5)} ${number.substring(5)}';
  String get type => postpaid ? 'Postpaid' : 'Prepaid';
  /// A saved contact, not "My number" / "New number".
  bool get named => name != 'My number' && name != 'New number';
  String get initials => !named ? '#' : name.split(' ').take(2).map((p) => p[0]).join().toUpperCase();
}

/// The operator from the first three digits; null when unknown.
String? frostOperator(String n) {
  if (n.length < 3) return null;
  return switch (n.substring(0, 3)) {
    '017' || '013' => 'Grameenphone',
    '019' || '014' => 'Banglalink',
    '018' => 'Robi',
    '016' => 'Airtel',
    '015' => 'Teletalk',
    _ => null,
  };
}

/// An operator's logo on a white disc.
class FrostOperatorMark extends StatelessWidget {
  const FrostOperatorMark(this.operator, {super.key, this.size = 38});

  final String operator;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * 0.18),
    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
    child: Image.asset(
      'assets/topup_frost/operators/${operator.toLowerCase().replaceAll('grameenphone', 'gp')}.png',
      fit: BoxFit.contain,
      semanticLabel: operator,
    ),
  );
}

const frostMyNumber = FrostMobile('My number', '01795942968');
const frostRecentNumbers = [
  FrostMobile('Sonia Khan', '01821445190'),
  FrostMobile('Minhaz Chowdhury', '01711302876', postpaid: true),
  FrostMobile('Sarah Thompson', '01915778043'),
  FrostMobile('Emily Zhang', '01632519907'),
];

const _min = 20, _max = 1000;

/// Mobile recharge in the frost look: who (or a new number) → amount →
/// review → verify → done.
class FrostRechargePage extends StatefulWidget {
  const FrostRechargePage({super.key, this.start = FrostRechargeStart.contacts});

  final FrostRechargeStart start;

  static Future<void> open(BuildContext context, {FrostRechargeStart start = FrostRechargeStart.contacts}) {
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) => FrostRechargePage(start: start),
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
  late final _Step _first = switch (widget.start) {
    FrostRechargeStart.myNumber => _Step.amount,
    FrostRechargeStart.newNumber => _Step.number,
    FrostRechargeStart.contacts => _Step.who,
  };
  late _Step _step = _first;
  late FrostMobile? _to = widget.start == FrostRechargeStart.myNumber ? frostMyNumber : null;
  final _num = TextEditingController();
  String? _opOverride;
  bool _postpaid = false, _save = true;
  int _amount = 0;
  FrostAccount _from = frostAccounts.first;
  String _ref = '';
  DateTime _when = DateTime.now();

  List<_Step> get _path => [_first, if (_first != _Step.amount) _Step.amount, _Step.review];

  String? get _op => _opOverride ?? frostOperator(_num.text);
  bool get _numberOk => RegExp(r'^01[3-9]\d{8}$').hasMatch(_num.text) && _op != null;
  bool get _amountOk => _amount >= _min && _amount <= _max && _amount <= _from.balance;

  @override
  void dispose() {
    _num.dispose();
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
    _go(_Step.amount);
  }

  Future<void> _pickOperator() async {
    const ops = ['Grameenphone', 'Banglalink', 'Robi', 'Airtel', 'Teletalk'];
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
              for (final x in ops) ...[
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
        sub: 'Prepaid recharge',
        amount: _amount,
        type: HType.topUp,
        method: HMethod.wallet,
        when: _when,
        id: _ref,
      );
      _step = _Step.done;
    });
  }

  @override
  Widget build(BuildContext context) {
    final to = _to;
    if (_step == _Step.done) {
      return FrostDoneScreen(
        title: '৳${fmtTaka(_amount)} recharged to ${to!.name}',
        sub: '${frostStamp(_when)} · Ref $_ref',
        rows: [
          ('Pay from', '${_from.name} ··${_from.no}'),
          ('Mobile', to.label),
          ('Operator', '${_opOverride ?? to.operator} · ${to.type}'),
          ('Fees', 'No charge'),
        ],
        actions: [
          (Icons.ios_share_rounded, 'Share', () => showPNToast(context, 'Receipt shared')),
          (Icons.event_repeat_rounded, 'Schedule monthly', () => showPNToast(context, 'Monthly recharge set')),
        ],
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
              _Step.who || _Step.number => 'Number',
              _Step.amount => 'Amount',
              _ => 'Review',
            },
          ),
          for (final s in path.skip(i + 1)) FrostTrailChip.next(label: s == _Step.amount ? 'Amount' : 'Review'),
          const FrostTrailChip.next(label: 'Verify'),
        ],
        cta: switch (_step) {
          _Step.number => FrostCta(
            label: 'Continue',
            enabled: _numberOk,
            onTap: () => _pick(FrostMobile('New number', _num.text, postpaid: _postpaid)),
          ),
          _Step.amount => FrostCta(label: 'Review', enabled: _amountOk, onTap: () => _go(_Step.review)),
          _Step.review => FrostCta(label: 'Confirm & verify', onTap: _confirm),
          _ => null,
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: switch (_step) {
            _Step.who => _Who(key: const ValueKey('who'), onPick: _pick),
            _Step.number => _NewNumber(
              key: const ValueKey('number'),
              number: _num,
              op: _op,
              postpaid: _postpaid,
              save: _save,
              onChanged: () => setState(() => _opOverride = null),
              onOperator: _pickOperator,
              onPostpaid: (v) => setState(() => _postpaid = v),
              onSave: (v) => setState(() => _save = v),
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
                  title: to!.name,
                  sub: 'To · ${to.label} · ${_opOverride ?? to.operator} ${to.type}',
                  leading: FrostMono(to.initials, const Color(0xFFFFB3C7), size: 38),
                  trailing: const SizedBox(),
                ),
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

class _Who extends StatelessWidget {
  const _Who({super.key, required this.onPick});

  final ValueChanged<FrostMobile> onPick;

  Widget _row(FrostMobile m) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: FrostOption(
      title: m.name == 'My number' ? m.label : m.name,
      sub: m.name == 'My number' ? '${m.operator} · ${m.type}' : '${m.label} · ${m.operator} ${m.type}',
      leading: FrostMono(m.name == 'My number' ? 'MA' : m.initials, const Color(0xFF2B3563), size: 40),
      onTap: () => onPick(m),
    ),
  );

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
    children: [
      const FrostH1('Who are you recharging?'),
      const SizedBox(height: 18),
      const FrostLabel('My number'),
      const SizedBox(height: 10),
      _row(frostMyNumber),
      const SizedBox(height: 12),
      const FrostLabel('Recent numbers'),
      const SizedBox(height: 10),
      for (final m in frostRecentNumbers) _row(m),
    ],
  );
}

class _NewNumber extends StatelessWidget {
  const _NewNumber({
    super.key,
    required this.number,
    required this.op,
    required this.postpaid,
    required this.save,
    required this.onChanged,
    required this.onOperator,
    required this.onPostpaid,
    required this.onSave,
  });

  final TextEditingController number;
  final String? op;
  final bool postpaid, save;
  final VoidCallback onChanged, onOperator;
  final ValueChanged<bool> onPostpaid, onSave;

  @override
  Widget build(BuildContext context) {
    final n = number.text.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        const FrostH1('Enter a new number', sub: 'We’ll find the operator from the first digits.'),
        const SizedBox(height: 16),
        FrostField(
          label: 'Mobile number',
          controller: number,
          digits: true,
          maxLength: 11,
          hint: '01XXX XXXXXX',
          autofocus: true,
          onChanged: (_) => onChanged(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
          child: Text(
            '11 digits, starts with 01 ($n/11)',
            style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
          ),
        ),
        if (op != null) ...[
          const SizedBox(height: 14),
          FrostOption(
            title: op!,
            sub: n >= 3 ? 'Found from ${number.text.substring(0, 3)}' : 'Operator',
            leading: FrostOperatorMark(op!),
            trailing: Text('Change', style: PNFrost.style(13.5, FontWeight.w600, color: const Color(0xFF9DB8FF))),
            onTap: onOperator,
          ),
        ],
        const SizedBox(height: 18),
        const FrostLabel('Connection'),
        const SizedBox(height: 10),
        FrostChoice(
          options: const ['Prepaid', 'Postpaid'],
          value: postpaid ? 'Postpaid' : 'Prepaid',
          onPick: (v) => onPostpaid(v == 'Postpaid'),
        ),
        const SizedBox(height: 18),
        FrostToggleRow(title: 'Save to recent numbers', sub: 'Add a name later', value: save, onChanged: onSave),
      ],
    );
  }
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
