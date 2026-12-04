import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../design_system/design_system.dart';
import '../transfer/frost/frost_flow_shell.dart';
import '../transfer/frost/frost_form.dart';
import '../transfer/frost/frost_send_from_sheet.dart';
import '../transfer/frost/frost_transfer_money.dart';
import 'frost_history_data.dart';
import 'frost_ledger.dart';

/// The same fade-and-slide every frost flow opens with.
Route<void> _fadeSlide(Widget page) => PageRouteBuilder<void>(
  opaque: true,
  transitionDuration: const Duration(milliseconds: 380),
  reverseTransitionDuration: const Duration(milliseconds: 260),
  pageBuilder: (_, _, _) => page,
  transitionsBuilder: (_, a, _, child) {
    final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: c,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(c),
        child: child,
      ),
    );
  },
);

const _sheetFill = Color(0xFF0E1533);
const _glass = Color(0x14FFFFFF);
const _rim = Color(0x1FFFFFFF);
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Transaction history: one page for every transfer, bill, recharge, top-up
/// and card spend. Account box, dropdown filters, search, then the list.
class FrostHistoryPage extends StatefulWidget {
  const FrostHistoryPage({
    super.key,
    this.type,
    this.method,
    this.direction = HDirection.all,
    this.period = HPeriod.d90,
    this.account,
    this.history,
  });

  final HType? type;
  final HMethod? method;
  final HDirection direction;
  final HPeriod period;

  /// The account to show first (Account details); the first account when null.
  final FrostAccount? account;

  /// Test hook; the demo history when null.
  final List<FrostTxn>? history;

  static Future<void> open(
    BuildContext context, {
    HType? type,
    HMethod? method,
    HDirection direction = HDirection.all,
    HPeriod period = HPeriod.d90,
    FrostAccount? account,
  }) {
    return Navigator.of(context, rootNavigator: true).push(
      _fadeSlide(FrostHistoryPage(type: type, method: method, direction: direction, period: period, account: account)),
    );
  }

  /// One row's receipt, from anywhere that lists transactions.
  static Future<void> openTxn(BuildContext context, FrostTxn txn, {FrostAccount? account}) {
    account ??= [
      ...frostAccounts,
      ...frostCards,
    ].firstWhere((a) => a.no == txn.accountNo, orElse: () => frostAccounts.first);
    return Navigator.of(context, rootNavigator: true).push(_fadeSlide(FrostTxnDetail(txn: txn, account: account)));
  }

  @override
  State<FrostHistoryPage> createState() => _FrostHistoryPageState();
}

class _FrostHistoryPageState extends State<FrostHistoryPage> {
  late final List<FrostTxn> _all = widget.history ?? allHistory();
  late FrostAccount _acct = widget.account ?? frostAccounts.first;
  late HFilter _f = HFilter(
    type: widget.type,
    method: widget.method,
    direction: widget.direction,
    period: widget.period,
  );
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _pickAccount() async {
    final a = await showSendFromSheet(
      context,
      need: 0,
      current: _acct,
      title: 'Select account',
      hint: 'Choose which account or card to view.',
      cardsNote: '',
    );
    if (a != null) setState(() => _acct = a);
  }

  Future<void> _openFilters() async {
    final r = await showModalBottomSheet<HFilter>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _sheetFill,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _FilterSheet(initial: _f),
    );
    if (r != null) setState(() => _f = r);
  }

  void _clear() {
    _q.clear();
    setState(() => _f = HFilter(period: _f.period));
  }

  @override
  Widget build(BuildContext context) {
    final rows = applyFilter(_all, _f, accountNo: _acct.no);
    return FrostFlowShell(
      title: 'Transaction history',
      closes: false,
      onLeading: () => Navigator.of(context).pop(),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: _AccountBox(account: _acct, onTap: _pickAccount),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: _SearchField(
                    controller: _q,
                    onChanged: (v) => setState(() => _f = _f.copy(query: v)),
                  ),
                ),
                const SizedBox(width: 10),
                _FilterButton(count: _f.active + (_f.period != HPeriod.d90 ? 1 : 0), onTap: _openFilters),
              ],
            ),
          ),
          _ActiveChips(
            filter: _f,
            onType: () => setState(() => _f = _f.copy(type: null)),
            onMethod: () => setState(() => _f = _f.copy(method: null)),
            onDirection: () => setState(() => _f = _f.copy(direction: HDirection.all)),
            onPeriod: () => setState(() => _f = _f.copy(period: HPeriod.d90)),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: rows.isEmpty
                ? _Empty(onClear: _clear, filtered: _f.active > 0 || _f.query.isNotEmpty)
                : _List(rows: rows, account: _acct),
          ),
        ],
      ),
    );
  }
}

class _AccountBox extends StatelessWidget {
  const _AccountBox({required this.account, required this.onTap});
  final FrostAccount account;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: 'Account ${account.label}. Change account',
    child: FrostCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: _glass),
            child: Center(
              child: HugeIcon(icon: account.icon, size: 16, color: PNFrost.text),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(account.label, style: PNFrost.style(14, FontWeight.w700)),
                const SizedBox(height: 1),
                Text(
                  '${account.type.replaceAll('*', '')} · ৳${fmtTaka(account.balance)}',
                  style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textMuted),
                ),
              ],
            ),
          ),
          const HugeIcon(icon: HugeIcons.strokeRoundedArrowDown01, size: 18, color: PNFrost.text),
        ],
      ),
    ),
  );
}

/// The search box: a magnifier and a hint, like Transfer's "To who" search.
class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(26),
    child: BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
      child: Container(
        height: 42,
        padding: const EdgeInsets.only(left: 16, right: 12),
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0x26FFFFFF)),
        ),
        child: Row(
          children: [
            const HugeIcon(icon: HugeIcons.strokeRoundedSearch01, size: 18, color: PNFrost.textMuted),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                autocorrect: false,
                enableSuggestions: false,
                style: PNFrost.style(15, FontWeight.w500),
                cursorColor: PNFrost.text,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: 'Search',
                  hintStyle: PNFrost.style(15, FontWeight.w400, color: const Color(0x66FFFFFF)),
                ),
              ),
            ),
            if (controller.text.isNotEmpty)
              PNPressable(
                onTap: () {
                  controller.clear();
                  onChanged('');
                },
                semanticLabel: 'Clear search',
                child: const Icon(Icons.close_rounded, size: 18, color: PNFrost.textMuted),
              ),
          ],
        ),
      ),
    ),
  );
}

/// "Filter ≡": opens the filters sheet; a dot count shows how many are set.
class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: count > 0 ? 'Filter, $count set' : 'Filter',
    child: Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: count > 0 ? const Color(0x33FFFFFF) : PNFrost.cardBase,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: count > 0 ? const Color(0x80FFFFFF) : const Color(0x26FFFFFF)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Filter', style: PNFrost.style(15, FontWeight.w600)),
          const SizedBox(width: 8),
          const HugeIcon(icon: HugeIcons.strokeRoundedFilterHorizontal, size: 18, color: PNFrost.text),
          if (count > 0) ...[
            const SizedBox(width: 8),
            Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: PNFrost.text),
              child: Text('$count', style: PNFrost.style(11.5, FontWeight.w700, color: const Color(0xFF0B1230))),
            ),
          ],
        ],
      ),
    ),
  );
}

/// What is switched on, one tap to remove: "Fund transfer ✕".
class _ActiveChips extends StatelessWidget {
  const _ActiveChips({
    required this.filter,
    required this.onType,
    required this.onMethod,
    required this.onDirection,
    required this.onPeriod,
  });
  final HFilter filter;
  final VoidCallback onType, onMethod, onDirection, onPeriod;

  @override
  Widget build(BuildContext context) {
    final chips = <(String, VoidCallback)>[
      if (filter.type != null) (filter.type!.label, onType),
      if (filter.method != null) (filter.method!.label, onMethod),
      if (filter.direction != HDirection.all) (filter.direction.label, onDirection),
      if (filter.period != HPeriod.d90) (filter.period.label, onPeriod),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SizedBox(
        height: 32,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            for (final (label, remove) in chips) ...[
              PNPressable(
                onTap: remove,
                semanticLabel: 'Remove $label',
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.only(left: 12, right: 8),
                  decoration: BoxDecoration(
                    color: _glass,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _rim),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(label, style: PNFrost.style(12.5, FontWeight.w600)),
                      const SizedBox(width: 6),
                      const Icon(Icons.close_rounded, size: 14, color: PNFrost.textMuted),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
          ],
        ),
      ),
    );
  }
}

/// The Filters sheet: type, method, money in/out and period, then "Show results".
class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial});
  final HFilter initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late HFilter _d = widget.initial;

  Widget _group<T>(
    String title,
    List<T> values,
    T? current,
    String Function(T) label,
    ValueChanged<T> pick, {
    String? all,
    VoidCallback? onAll,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 10),
          child: Text(title, style: PNFrost.style(13, FontWeight.w600, color: PNFrost.textMuted)),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (all != null) _choice(all, current == null, onAll!),
            for (final v in values) _choice(label(v), v == current, () => pick(v)),
          ],
        ),
      ],
    );
  }

  Widget _choice(String label, bool on, VoidCallback onTap) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: on ? const Color(0x33FFFFFF) : PNFrost.cardBase,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: on ? const Color(0x80FFFFFF) : _rim),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(label, style: PNFrost.style(13.5, on ? FontWeight.w700 : FontWeight.w500)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Filter', style: PNFrost.style(18, FontWeight.w700))),
              PNPressable(
                onTap: () => setState(() => _d = HFilter(period: HPeriod.d90, query: _d.query)),
                semanticLabel: 'Reset filters',
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Text('Reset', style: PNFrost.style(14, FontWeight.w600, color: const Color(0xFF9DB8FF))),
                ),
              ),
            ],
          ),
          // The groups scroll on a small screen; the button stays in reach.
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _group<HType>(
                    'Type',
                    HType.values,
                    _d.type,
                    (v) => v.label,
                    (v) => setState(() => _d = _d.copy(type: v)),
                    all: 'All',
                    onAll: () => setState(() => _d = _d.copy(type: null)),
                  ),
                  _group<HMethod>(
                    'Method',
                    HMethod.values,
                    _d.method,
                    (v) => v.label,
                    (v) => setState(() => _d = _d.copy(method: v)),
                    all: 'All',
                    onAll: () => setState(() => _d = _d.copy(method: null)),
                  ),
                  _group<HDirection>(
                    'Money',
                    HDirection.values,
                    _d.direction,
                    (v) => v.label,
                    (v) => setState(() => _d = _d.copy(direction: v)),
                  ),
                  _group<HPeriod>(
                    'Period',
                    HPeriod.values,
                    _d.period,
                    (v) => v.label,
                    (v) => setState(() => _d = _d.copy(period: v)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FrostCta(label: 'Show results', onTap: () => Navigator.of(context).pop(_d)),
        ],
      ),
    ),
  );
}

String _money(int v) => '${v < 0 ? '−' : '+'}৳${fmtTaka(v.abs())}';

List<List<dynamic>> _iconFor(HType t) => switch (t) {
  HType.transfer => HugeIcons.strokeRoundedArrowDataTransferHorizontal,
  HType.payment => HugeIcons.strokeRoundedInvoice03,
  HType.addMoney => HugeIcons.strokeRoundedWallet01,
  HType.topUp => HugeIcons.strokeRoundedSmartPhone01,
  HType.card => HugeIcons.strokeRoundedCreditCard,
  HType.fdr => HugeIcons.strokeRoundedMoneyBag02,
  HType.dps => HugeIcons.strokeRoundedPiggyBank,
};

class _List extends StatelessWidget {
  const _List({required this.rows, required this.account});
  final List<FrostTxn> rows;
  final FrostAccount account;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    String? last;
    for (final t in rows) {
      final key = '${_months[t.date.month - 1]} ${t.date.year}';
      if (key != last) {
        items.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
            child: Text(key, style: PNFrost.style(13, FontWeight.w600, color: PNFrost.textMuted)),
          ),
        );
        last = key;
      }
      items.add(_Tile(txn: t, account: account));
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + MediaQuery.of(context).padding.bottom),
      children: items,
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.txn, required this.account});
  final FrostTxn txn;
  final FrostAccount account;

  @override
  Widget build(BuildContext context) {
    final failed = txn.status == HStatus.failed;
    return PNPressable(
      onTap: () =>
          Navigator.of(context, rootNavigator: true).push(_fadeSlide(FrostTxnDetail(txn: txn, account: account))),
      semanticLabel: '${txn.title}, ${_money(txn.amount)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: _glass),
              child: Center(
                child: HugeIcon(icon: _iconFor(txn.type), size: 20, color: PNFrost.text),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    txn.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNFrost.style(15, FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_mon[txn.date.month - 1]} ${txn.date.day} · ${txn.type.label} · ${txn.method.label}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _money(txn.amount),
                  style: PNFrost.style(
                    15,
                    FontWeight.w700,
                    color: failed
                        ? PNFrost.textMuted
                        : txn.incoming
                        ? const Color(0xFF7BE89A)
                        : PNFrost.text,
                  ),
                ),
                if (txn.status != HStatus.done) ...[
                  const SizedBox(height: 2),
                  Text(
                    failed ? 'Failed' : 'Pending',
                    style: PNFrost.style(
                      11.5,
                      FontWeight.w600,
                      color: failed ? const Color(0xFFFF8A8A) : const Color(0xFFFFD27A),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onClear, required this.filtered});
  final VoidCallback onClear;
  final bool filtered;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const HugeIcon(icon: HugeIcons.strokeRoundedSearch01, size: 36, color: PNFrost.textMuted),
          const SizedBox(height: 12),
          Text('No transactions found', style: PNFrost.style(16, FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            filtered ? 'Try a different filter or search.' : 'Nothing here for this period yet.',
            textAlign: TextAlign.center,
            style: PNFrost.style(13, FontWeight.w500, color: PNFrost.textMuted),
          ),
          if (filtered) ...[
            const SizedBox(height: 16),
            PNPressable(
              onTap: onClear,
              semanticLabel: 'Clear filters',
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _glass,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _rim),
                ),
                child: Text('Clear filters', style: PNFrost.style(14, FontWeight.w600)),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// One transaction in full.
class FrostTxnDetail extends StatelessWidget {
  const FrostTxnDetail({super.key, required this.txn, required this.account});
  final FrostTxn txn;
  final FrostAccount account;

  String get _when {
    final d = txn.date, h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '${d.day} ${_mon[d.month - 1]} ${d.year}, $h:${d.minute.toString().padLeft(2, '0')} ${d.hour >= 12 ? 'PM' : 'AM'}';
  }

  @override
  Widget build(BuildContext context) {
    final status = switch (txn.status) {
      HStatus.done => 'Completed',
      HStatus.pending => 'Pending',
      HStatus.failed => 'Failed',
    };
    Widget line(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Text(k, style: PNFrost.style(14, FontWeight.w500, color: PNFrost.textMuted)),
          const SizedBox(width: 16),
          Expanded(
            child: Text(v, textAlign: TextAlign.right, style: PNFrost.style(14, FontWeight.w600)),
          ),
        ],
      ),
    );
    return FrostFlowShell(
      title: 'Transaction details',
      onLeading: () => Navigator.of(context).pop(),
      cta: FrostCta(label: 'Done', onTap: () => Navigator.of(context).pop()),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
        children: [
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: _glass),
              child: Center(
                child: HugeIcon(icon: _iconFor(txn.type), size: 26, color: PNFrost.text),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(child: Text(txn.title, style: PNFrost.style(17, FontWeight.w700))),
          const SizedBox(height: 4),
          Center(
            child: Text(
              _money(txn.amount),
              style: PNFrost.style(30, FontWeight.w800, color: txn.incoming ? const Color(0xFF7BE89A) : PNFrost.text),
            ),
          ),
          const SizedBox(height: 20),
          FrostCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                line('Status', status),
                line('Type', txn.type.label),
                line('Method', txn.method.label),
                line('Details', txn.sub),
                line('Account', account.label),
                line('Date', _when),
                if (txn.fee > 0) line('Fee', '৳${fmtTaka(txn.fee)}'),
                line('Reference', txn.id),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
