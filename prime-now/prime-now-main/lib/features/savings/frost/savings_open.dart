import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import '../../transfer/frost/frost_verify_sheet.dart';
import '../savings_data.dart';
import '../savings_products.dart';
import 'savings_calc.dart';
import 'savings_copy.dart';
import 'savings_detail.dart';
import 'savings_home.dart';
import 'savings_widgets.dart';
import '../../history/frost_history_data.dart';
import '../../history/frost_ledger.dart';

enum _Step { amount, choices, nominees }

/// Opens a Fixed Deposit or a DPS: amount and duration, a few choices
/// (interest for FD, the pay date for DPS), nominees, a review sheet, then
/// the result. Matches the Fund Transfer flow's frame and trail.
class FrostSavingsOpenPage extends StatefulWidget {
  const FrostSavingsOpenPage({super.key, required this.product, this.book});

  final SavingsProduct product;
  final SavingsBook? book;

  @override
  State<FrostSavingsOpenPage> createState() => _FrostSavingsOpenPageState();
}

class _FrostSavingsOpenPageState extends State<FrostSavingsOpenPage> {
  _Step _step = _Step.amount;
  final _amountCtl = TextEditingController();
  int _amount = 0; // FD deposit, or DPS goal
  int _months = 36;
  late FrostAccount _account = frostAccounts.first;

  // FD
  bool _atEnd = true;
  bool _renew = false;
  bool _tax = false;

  // DPS
  late int _day = DateTime.now().day.clamp(1, 28);

  // Nominees
  final _shares = <String, int>{};
  final _extra = <Nominee>[];

  SavingsHolding? _created;
  bool _paidNow = true;

  bool get _fd => widget.product == SavingsProduct.fd;
  SavingsBook get _book => widget.book ?? savingsBook;
  DateTime get _today => _book.today;
  DateTime get _end => addMonths(DateTime(_today.year, _today.month, _today.day), _months);
  int get _inst => _fd || _amount == 0 ? 0 : SvCalc.dpsInstalment(_amount, _months);
  int get _need => _fd ? _amount : _inst;
  int get _sum => _shares.values.fold(0, (a, b) => a + b);
  List<Nominee> get _all => [...accountNominees, ..._extra];

  @override
  void dispose() {
    _amountCtl.dispose();
    super.dispose();
  }

  String? get _amountError {
    if (_amount == 0) return null;
    final lo = _fd ? SvCalc.fdMin : SvCalc.dpsMinGoal;
    final hi = _fd ? SvCalc.fdMax : SvCalc.dpsMaxGoal;
    if (_amount < lo) return 'The minimum is ${tk(lo)}.';
    if (_amount > hi) return 'The maximum is ${tk(hi)}.';
    if (_need > _account.balance) return SvCopy.lowBalance;
    return null;
  }

  bool get _amountOk => _amount > 0 && _amountError == null;

  void _setAmount(int v) {
    final t = fmtTaka(v);
    _amountCtl.value = TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
    setState(() => _amount = v);
  }

  void _back() {
    FocusScope.of(context).unfocus();
    switch (_step) {
      case _Step.amount:
        Navigator.of(context).pop();
      case _Step.choices:
        setState(() => _step = _Step.amount);
      case _Step.nominees:
        setState(() => _step = _Step.choices);
    }
  }

  void _next() {
    FocusScope.of(context).unfocus();
    switch (_step) {
      case _Step.amount:
        setState(() => _step = _Step.choices);
      case _Step.choices:
        setState(() => _step = _Step.nominees);
      case _Step.nominees:
        _review();
    }
  }

  List<FrostTrailChip> get _trail {
    final i = _step.index;
    return [
      if (i >= 1)
        FrostTrailChip(
          label: '${tk(_amount)} · ${monthsLabel(_months)}',
          onTap: () => setState(() => _step = _Step.amount),
        ),
      if (i >= 2)
        FrostTrailChip(
          label: _fd ? (_atEnd ? 'Interest at the end' : 'Interest each quarter') : 'On the ${ordinal(_day)}',
          onTap: () => setState(() => _step = _Step.choices),
        ),
      switch (_step) {
        _Step.amount => FrostTrailChip.now(label: _fd ? 'How much?' : 'Your goal'),
        _Step.choices => FrostTrailChip.now(label: _fd ? 'Interest' : 'Pay date'),
        _Step.nominees => const FrostTrailChip.now(label: 'Nominees'),
      },
      if (i < 1) FrostTrailChip.next(label: _fd ? 'Interest' : 'Pay date'),
      if (i < 2) const FrostTrailChip.next(label: 'Nominees'),
    ];
  }

  // ── Nominees ──
  void _toggle(Nominee n) {
    setState(() {
      if (_shares.containsKey(n.name)) {
        _shares.remove(n.name);
      } else if (_shares.length < 10) {
        _shares[n.name] = 0;
      }
      _split();
    });
  }

  void _split() {
    if (_shares.isEmpty) return;
    final each = 100 ~/ _shares.length;
    var rest = 100 - each * _shares.length;
    for (final k in _shares.keys.toList()) {
      _shares[k] = each + (rest > 0 ? 1 : 0);
      if (rest > 0) rest--;
    }
  }

  void _bump(String name, int by) => setState(() => _shares[name] = ((_shares[name] ?? 0) + by).clamp(0, 100));

  Future<void> _addNominee() async {
    final name = TextEditingController();
    String? rel;
    final n = await showSvSheet<Nominee>(
      context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(SvCopy.nomineeAdd, style: PNFrost.style(20, FontWeight.w700)),
              const SizedBox(height: 14),
              FrostField(label: SvCopy.nomineeNameHint, controller: name, caps: TextCapitalization.words, onChanged: (_) => set(() {})),
              const SizedBox(height: 14),
              const FrostLabel(SvCopy.nomineeRelationQ),
              const SizedBox(height: 8),
              FrostChoice(
                options: const ['Spouse', 'Mother', 'Father', 'Son', 'Daughter', 'Sister', 'Brother'],
                value: rel,
                onPick: (v) => set(() => rel = v),
              ),
              const SizedBox(height: 18),
              FrostCta(
                label: SvCopy.nomineeSave,
                enabled: name.text.trim().length > 1 && rel != null,
                onTap: () => Navigator.of(ctx).pop((name: name.text.trim(), relation: rel!, share: 100)),
              ),
            ],
          ),
        ),
      ),
    );
    name.dispose();
    if (n != null) {
      setState(() => _extra.add(n));
      _toggle(n);
    }
  }

  String? get _nomineeHint {
    if (_shares.isEmpty) return SvCopy.nomineeNone;
    if (_sum < 100) return SvCopy.nomineeLeft(100 - _sum);
    if (_sum > 100) return SvCopy.nomineeOver(_sum - 100);
    return null;
  }

  // ── Review → verify → create ──
  Future<void> _review() async {
    final pick = await showSvSheet<String>(context, builder: (_) => _ReviewSheet(page: this));
    if (pick == null || !mounted) return;
    final ok = await showFrostVerifySheet(context, verb: (pick == 'pay' && !_fd) ? 'pay' : 'confirm');
    if (ok != true || !mounted) return;
    _create(payNow: pick != 'later');
  }

  void _create({required bool payNow}) {
    final t = DateTime(_today.year, _today.month, _today.day);
    final names = _shares.keys.toList();
    final first = _all.firstWhere((n) => n.name == names.first);
    final nominee = (name: first.name, relation: first.relation, share: _shares[first.name]!);
    final id = newPlanId(widget.product, DateTime.now());
    SavingsHolding h;
    if (_fd) {
      h = SavingsHolding(
        id: id,
        product: SavingsProduct.fd,
        rate: SvCalc.rate,
        saved: _amount.toDouble(),
        opened: t,
        maturity: _end,
        days: _months * 30,
        payout: _atEnd ? Payout.cumulative : Payout.nonCumulative,
        renewal: !_renew ? Renewal.none : (_atEnd ? Renewal.withInterest : Renewal.principal),
        debitFrom: _account.no,
        nominee: nominee,
      );
    } else {
      final firstDay = DateTime(t.year, t.month, _day);
      final firstDue = firstDay.isBefore(t) ? DateTime(t.year, t.month + 1, _day) : firstDay;
      h = SavingsHolding(
        id: id,
        product: SavingsProduct.dps,
        rate: SvCalc.rate,
        saved: payNow ? _inst.toDouble() : 0,
        opened: t,
        maturity: _end,
        days: _months * 30,
        monthly: _inst,
        paid: payNow ? 1 : 0,
        total: _months,
        target: _amount,
        nextDue: payNow ? DateTime(t.year, t.month + 1, _day) : firstDue,
        debitFrom: _account.no,
        debitDay: _day,
        nominee: nominee,
      );
    }
    _book.add(h);
    // The money leaves the account it was taken from (a DPS paid later: nothing yet).
    final paid = _fd ? _amount : (payNow ? _inst : 0);
    if (paid > 0) {
      FrostLedger.instance.pay(
        account: _account.no,
        title: _fd ? 'FDR opened' : 'DPS instalment',
        sub: _fd ? 'FDR ${planTail(h)} · $_months months' : 'DPS ${planTail(h)} · first instalment',
        amount: paid,
        type: _fd ? HType.fdr : HType.dps,
      );
    }
    setState(() {
      _created = h;
      _paidNow = payNow;
    });
  }

  @override
  Widget build(BuildContext context) {
    final h = _created;
    if (h != null) return _done(h);
    return FrostFlowShell(
      title: _fd ? SvCopy.fdTitle : SvCopy.dpsTitle,
      closes: _step == _Step.amount,
      onLeading: _back,
      trail: _trail,
      cta: switch (_step) {
        _Step.amount => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _estimate(),
            const SizedBox(height: 10),
            FrostCta(label: 'Continue', enabled: _amountOk, onTap: _next),
          ],
        ),
        _Step.choices => FrostCta(label: 'Continue', onTap: _next),
        _Step.nominees => FrostCta(label: 'Review', enabled: _nomineeHint == null, onTap: _next),
      },
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: KeyedSubtree(
          key: ValueKey(_step),
          child: switch (_step) {
            _Step.amount => _amountStep(),
            _Step.choices => _fd ? _fdChoices() : _dpsSchedule(),
            _Step.nominees => _nomineeStep(),
          },
        ),
      ),
    );
  }

  // ── Step 1 ──
  Widget _estimate() {
    if (_fd) {
      final fdMat = SvCalc.fdMaturity(_amount, _months, atEnd: _atEnd);
      return SvEstimate(
        title: 'At maturity · ${shortDate(_end)}',
        value: _amountOk ? tk(fdMat) : '৳ -',
        sub: _amountOk ? '+${tk(fdMat - _amount)} interest at ${pct(SvCalc.rate)} p.a.' : '${pct(SvCalc.rate)} p.a.',
      );
    }
    return SvEstimate(
      title: "You'll pay about",
      value: _amountOk ? '${tk(_inst)} / month' : '৳ -',
      sub: '${pct(SvCalc.rate)} p.a. interest covers the rest of your goal',
    );
  }

  Widget _amountStep() {
    final quick = _fd ? SvCalc.fdQuick : SvCalc.dpsQuick;
    return ListView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      children: [
        FrostH1(
          _fd ? SvCopy.fdAmountQ : SvCopy.dpsGoalQ,
          sub: _fd
              ? 'From ${tk(SvCalc.fdMin)} to ${tk(SvCalc.fdMax)}, your transaction limit.'
              : SvCopy.dpsGoalHint,
        ),
        const SizedBox(height: 16),
        SvAmountField(controller: _amountCtl, onChanged: (v) => setState(() => _amount = v), error: _amountError),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final q in quick)
              SvPill(label: q >= 100000 ? '৳${q ~/ 100000}${q % 100000 == 0 ? '' : '.5'} lakh' : '৳${q ~/ 1000}k', on: _amount == q, onTap: () => _setAmount(q)),
          ],
        ),
        const SizedBox(height: 18),
        Text(_fd ? SvCopy.fdDurationQ : SvCopy.dpsDurationQ, style: PNFrost.style(18, FontWeight.w700)),
        const SizedBox(height: 10),
        SvTenure(months: _months, onChanged: (m) => setState(() => _months = m), endLabel: 'Ends ${shortDate(_end)}'),
        const SizedBox(height: 14),
        SvAccountRow(
          account: _account,
          need: _need,
          label: _fd ? 'From account' : 'Pay from',
          onPick: (a) => setState(() => _account = a),
        ),
        if (!_fd) ...[const SizedBox(height: 12), FrostWarn(SvCopy.dpsFixedNote)],
      ],
    );
  }

  // ── Step 2: FD ──
  Widget _fdChoices() => ListView(
    physics: const ClampingScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
    children: [
      const FrostH1(SvCopy.fdChoicesQ),
      const SizedBox(height: 22),
      Text(SvCopy.payoutQ, style: PNFrost.style(16, FontWeight.w700)),
      const SizedBox(height: 10),
      SvRadio(
        title: SvCopy.payoutEnd,
        sub: '${SvCopy.payoutEndSub} You get ${tk(SvCalc.fdMaturity(_amount, _months, atEnd: true))}.',
        on: _atEnd,
        onTap: () => setState(() => _atEnd = true),
      ),
      const SizedBox(height: 10),
      SvRadio(
        title: SvCopy.payoutQuarter,
        sub: '${SvCopy.payoutQuarterSub} About ${tk(SvCalc.fdQuarterly(_amount))} a quarter.',
        on: !_atEnd,
        onTap: () => setState(() => _atEnd = false),
      ),
      const SizedBox(height: 18),
      FrostToggleRow(title: SvCopy.renewTitle, sub: SvCopy.renewSub, value: _renew, onChanged: (v) => setState(() => _renew = v)),
      const SizedBox(height: 18),
      Text(SvCopy.taxTitle, style: PNFrost.style(16, FontWeight.w700)),
      const SizedBox(height: 4),
      Text(SvCopy.taxSub, style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted)),
      const SizedBox(height: 10),
      if (!_tax)
        FrostOption(
          title: SvCopy.taxUpload,
          sub: SvCopy.taxHint,
          trailing: const Icon(Icons.upload_file_rounded, size: 20, color: PNFrost.textMuted),
          onTap: () => setState(() => _tax = true),
        )
      else
        FrostOption(
          title: SvCopy.taxFile,
          sub: '1.2 MB · uploaded',
          leading: const Icon(Icons.description_outlined, color: svGood),
          trailing: PNPressable(
            onTap: () => setState(() => _tax = false),
            semanticLabel: SvCopy.taxRemove,
            child: Text(SvCopy.taxRemove, style: PNFrost.style(13, FontWeight.w600, color: svBad)),
          ),
        ),
    ],
  );

  // ── Step 2: DPS ──
  Widget _dpsSchedule() => ListView(
    physics: const ClampingScrollPhysics(),
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
    children: [
      const FrostH1(SvCopy.dpsScheduleQ),
      const SizedBox(height: 20),
      FrostCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Each instalment', style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textMuted)),
            const SizedBox(height: 2),
            Text(tk(_inst), style: PNFrost.style(30, FontWeight.w700)),
            const SizedBox(height: 2),
            Text('Worked out from your ${tk(_amount)} goal', style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textSoft)),
          ],
        ),
      ),
      const SizedBox(height: 12),
      FrostOption(
        title: SvCopy.dpsAutoTitle,
        sub: '${SvCopy.dpsAutoSub} ${_account.label}',
        trailing: const SizedBox.shrink(),
      ),
      const SizedBox(height: 20),
      Text(SvCopy.dpsDayQ, style: PNFrost.style(16, FontWeight.w700)),
      const SizedBox(height: 10),
      GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 7,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        childAspectRatio: 1.15,
        children: [
          for (var d = 1; d <= 28; d++)
            PNPressable(
              onTap: () => setState(() => _day = d),
              semanticLabel: 'Day $d',
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: d == _day ? PNFrost.text : const Color(0x0FFFFFFF),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: d == _day ? PNFrost.text : const Color(0x2EFFFFFF)),
                ),
                child: Text('$d', style: PNFrost.style(13, FontWeight.w600, color: d == _day ? const Color(0xFF0B1230) : PNFrost.textSoft)),
              ),
            ),
        ],
      ),
      const SizedBox(height: 16),
      SvEstimate(
        title: 'Monthly on the ${ordinal(_day)} · $_months payments',
        value: tk(SvCalc.dpsMaturity(_inst, _months)),
        sub: 'You get this on ${shortDate(_end)}',
      ),
    ],
  );

  // ── Step 3 ──
  Widget _nomineeStep() {
    final hint = _nomineeHint;
    return ListView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      children: [
        const FrostH1(SvCopy.nomineesQ, sub: SvCopy.nomineesSub),
        const SizedBox(height: 18),
        FrostCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('$_sum% shared', style: PNFrost.style(15, FontWeight.w700, color: _sum == 100 ? svGood : PNFrost.text)),
                  const SizedBox(width: 8),
                  Text('${(100 - _sum).clamp(0, 100)}% left · ${_shares.length} chosen', style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted)),
                  const Spacer(),
                  _textBtn(SvCopy.nomineeSplit, () => setState(_split)),
                  _textBtn(SvCopy.nomineeReset, () => setState(_shares.clear)),
                ],
              ),
              const SizedBox(height: 10),
              SvBar(_sum / 100, color: _sum == 100 ? svGood : (_sum > 100 ? svBad : svBlue)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final n in _all) ...[_nomineeRow(n), const SizedBox(height: 10)],
        FrostOption(
          title: SvCopy.nomineeAdd,
          leading: const Icon(Icons.add_rounded, color: PNFrost.text),
          trailing: const SizedBox.shrink(),
          onTap: _addNominee,
        ),
        if (hint != null) ...[
          const SizedBox(height: 14),
          Text(hint, textAlign: TextAlign.center, style: PNFrost.style(12.5, FontWeight.w600, color: svWarn)),
        ],
      ],
    );
  }

  Widget _textBtn(String t, VoidCallback f) => PNPressable(
    onTap: f,
    semanticLabel: t,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Text(t, style: PNFrost.style(12.5, FontWeight.w600, color: svBlue)),
    ),
  );

  Widget _nomineeRow(Nominee n) {
    final on = _shares.containsKey(n.name);
    final ini = n.name.split(' ').take(2).map((p) => p[0]).join();
    return PNPressable(
      onTap: () => _toggle(n),
      semanticLabel: '${n.name}, ${n.relation}',
      child: FrostCard(
        tint: on ? svBlue : null,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            FrostMono(ini, const Color(0x387FB2FF), size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(n.name, style: PNFrost.style(15, FontWeight.w600)),
                  Text(n.relation, style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
                ],
              ),
            ),
            if (on) ...[
              _step5(Icons.remove_rounded, () => _bump(n.name, -5), 'Less for ${n.name}'),
              SizedBox(
                width: 46,
                child: Text('${_shares[n.name]}%', textAlign: TextAlign.center, style: PNFrost.style(15, FontWeight.w700)),
              ),
              _step5(Icons.add_rounded, () => _bump(n.name, 5), 'More for ${n.name}'),
            ],
          ],
        ),
      ),
    );
  }

  Widget _step5(IconData i, VoidCallback f, String label) => PNPressable(
    onTap: f,
    semanticLabel: label,
    child: Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x1FFFFFFF), border: Border.all(color: const Color(0x33FFFFFF))),
      child: Icon(i, size: 16, color: PNFrost.text),
    ),
  );

  // ── Done ──
  Widget _done(SavingsHolding h) {
    final rows = _fd
        ? [
            ('Plan', 'Fixed Deposit ${planTail(h)}'),
            ('Deposited', tk(h.saved)),
            ('At maturity', tk(SvCalc.maturityOf(h))),
            ('Matures on', shortDate(h.maturity)),
          ]
        : [
            ('Plan', 'DPS ${planTail(h)}'),
            ('Monthly instalment', tk(h.monthly!)),
            ('Next payment', '${shortDate(h.nextDue!)} · auto'),
            ('At maturity', '${tk(SvCalc.maturityOf(h))} · ${shortDate(h.maturity)}'),
          ];
    return FrostDoneScreen(
      title: _fd ? SvCopy.fdDone : SvCopy.dpsDone,
      sub: _fd
          ? SvCopy.fdDoneSub(tk(h.saved), pct(h.rate))
          : (_paidNow ? SvCopy.dpsDoneSubPaid : SvCopy.dpsDoneSubLater),
      rows: rows,
      actions: [(Icons.ios_share_rounded, SvCopy.share, () => showPNToast(context, SvCopy.shared))],
      doneLabel: SvCopy.viewPlan,
      // The plan opens over the plans list, so Back lands on the list.
      onDone: () {
        final nav = Navigator.of(context, rootNavigator: true);
        nav.pushReplacement(
          PageRouteBuilder<void>(
            pageBuilder: (_, _, _) => FrostSavingsHome(product: widget.product, book: widget.book),
            transitionDuration: const Duration(milliseconds: 300),
            transitionsBuilder: (_, a, _, c) => FadeTransition(opacity: a, child: c),
          ),
        );
        svPush<void>(nav.context, FrostSavingsDetailPage(id: h.id, book: widget.book));
      },
      extra: PNPressable(
        onTap: () => Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst),
        semanticLabel: SvCopy.backHome,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(SvCopy.backHome, style: PNFrost.style(14, FontWeight.w600, color: svBlue)),
          ),
        ),
      ),
    );
  }
}

/// The review sheet: what you put in, what you get, the details and the terms.
class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({required this.page});

  final _FrostSavingsOpenPageState page;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  bool _agree = false;

  @override
  Widget build(BuildContext context) {
    final p = widget.page;
    final fd = p._fd;
    final names = p._shares.entries.map((e) => '${e.key.split(' ').first} ${e.value}%').join(', ');
    final gets = fd ? SvCalc.fdMaturity(p._amount, p._months, atEnd: p._atEnd) : SvCalc.dpsMaturity(p._inst, p._months);
    final rows = fd
        ? [
            ('Plan', 'Fixed Deposit'),
            ('Duration', monthsLabel(p._months)),
            ('Interest', '${pct(SvCalc.rate)} p.a.'),
            ('From', p._account.label),
            ('Interest paid', p._atEnd ? 'At the end' : 'Every quarter'),
            ('Renew at maturity', p._renew ? 'Yes' : 'No'),
            ('Nominees', names),
          ]
        : [
            ('Goal · duration', '${tk(p._amount)} · ${monthsLabel(p._months)}'),
            ('Interest', '${pct(SvCalc.rate)} p.a.'),
            ('Pay on', 'The ${ordinal(p._day)} of each month'),
            ('Taken from', p._account.label),
            ('Nominees', names),
          ];
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(fd ? SvCopy.reviewFd : SvCopy.reviewDps, style: PNFrost.style(20, FontWeight.w700)),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _big(fd ? 'You deposit today' : 'You pay monthly', tk(fd ? p._amount : p._inst))),
              Expanded(child: _big('You get ${shortDate(p._end)}', tk(gets))),
            ],
          ),
          const SizedBox(height: 14),
          SvKv(rows),
          const SizedBox(height: 16),
          SvCheck(label: SvCopy.terms, on: _agree, onTap: () => setState(() => _agree = !_agree)),
          const SizedBox(height: 16),
          if (fd)
            FrostCta(label: SvCopy.confirm, enabled: _agree, onTap: () => Navigator.of(context).pop('pay'))
          else ...[
            FrostCta(label: SvCopy.confirmPay(tk(p._inst)), enabled: _agree, onTap: () => Navigator.of(context).pop('pay')),
            const SizedBox(height: 10),
            PNPressable(
              onTap: _agree ? () => Navigator.of(context).pop('later') : null,
              semanticLabel: SvCopy.payLater,
              child: Opacity(
                opacity: _agree ? 1 : 0.4,
                child: Container(
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(25),
                    border: Border.all(color: const Color(0x4DFFFFFF)),
                    color: const Color(0x0FFFFFFF),
                  ),
                  child: Text(SvCopy.payLater, style: PNFrost.style(15, FontWeight.w700)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                _payLateNote(p),
                textAlign: TextAlign.center,
                style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _big(String l, String v) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(l, style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textMuted)),
      const SizedBox(height: 2),
      Text(v, style: PNFrost.style(24, FontWeight.w700)),
    ],
  );
}

String _payLateNote(_FrostSavingsOpenPageState p) {
  final t = p._today;
  final d = DateTime(t.year, t.month, p._day);
  final due = d.isBefore(DateTime(t.year, t.month, t.day)) ? DateTime(t.year, t.month + 1, p._day) : d;
  return SvCopy.payLaterNote(shortDate(due));
}
