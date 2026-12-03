import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../design_system/design_system.dart';
import '../transfer/frost/frost_flow_shell.dart';
import '../transfer/frost/frost_form.dart';
import '../transfer/frost/frost_send_from_sheet.dart';
import '../transfer/frost/frost_transfer_money.dart';
import 'frost_history_data.dart';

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
      child: SlideTransition(position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(c), child: child),
    );
  },
);

const _sheetFill = Color(0xFF0E1533);
const _glass = Color(0x14FFFFFF);
const _rim = Color(0x1FFFFFFF);
const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// Transaction history: one page for every transfer, bill, recharge, top-up
/// and card spend. Account box, dropdown filters, search, then the list.
class FrostHistoryPage extends StatefulWidget {
  const FrostHistoryPage({super.key, this.type, this.method, this.period = HPeriod.d90, this.history});

  final HType? type;
  final HMethod? method;
  final HPeriod period;

  /// Test hook; the demo history when null.
  final List<FrostTxn>? history;

  static Future<void> open(
    BuildContext context, {
    HType? type,
    HMethod? method,
    HPeriod period = HPeriod.d90,
  }) {
    return Navigator.of(context, rootNavigator: true).push(
      _fadeSlide(FrostHistoryPage(type: type, method: method, period: period)),
    );
  }

  @override
  State<FrostHistoryPage> createState() => _FrostHistoryPageState();
}

class _FrostHistoryPageState extends State<FrostHistoryPage> {
  late final List<FrostTxn> _all = widget.history ?? demoHistory();
  late FrostAccount _acct = frostAccounts.first;
  late HFilter _f = HFilter(type: widget.type, method: widget.method, period: widget.period);
  final _q = TextEditingController();
  final _focus = FocusNode();
  bool _searching = false;

  @override
  void dispose() {
    _q.dispose();
    _focus.dispose();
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

  Future<void> _pick<T>(String title, List<T> values, T? current, String Function(T) label, void Function(T?) set,
      {String? allLabel}) async {
    final r = await showModalBottomSheet<_Pick<T>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _sheetFill,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: PNFrost.style(18, FontWeight.w700)),
              const SizedBox(height: 12),
              if (allLabel != null) ...[
                _opt(allLabel, current == null, () => Navigator.pop(c, _Pick<T>(null))),
                const SizedBox(height: 8),
              ],
              for (final v in values) ...[
                _opt(label(v), v == current, () => Navigator.pop(c, _Pick<T>(v))),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
    if (r != null) set(r.value);
  }

  void _openSearch() {
    setState(() => _searching = true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  void _closeSearch() {
    _q.clear();
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = false;
      _f = _f.copy(query: '');
    });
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
      center: _searching ? _HeaderSearch(controller: _q, focus: _focus, onChanged: (v) => setState(() => _f = _f.copy(query: v))) : null,
      trailing: FrostHeaderButton(
        icon: _searching ? HugeIcons.strokeRoundedCancel01 : HugeIcons.strokeRoundedSearch01,
        label: _searching ? 'Close search' : 'Search',
        onTap: _searching ? _closeSearch : _openSearch,
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: _AccountBox(account: _acct, onTap: _pickAccount),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _Drop(
                  label: _f.type?.label ?? 'Type',
                  active: _f.type != null,
                  onTap: () => _pick<HType>('Type', HType.values, _f.type, (v) => v.label,
                      (v) => setState(() => _f = _f.copy(type: v)), allLabel: 'All types'),
                ),
                const SizedBox(width: 8),
                _Drop(
                  label: _f.method?.label ?? 'Method',
                  active: _f.method != null,
                  onTap: () => _pick<HMethod>('Method', HMethod.values, _f.method, (v) => v.label,
                      (v) => setState(() => _f = _f.copy(method: v)), allLabel: 'All methods'),
                ),
                const SizedBox(width: 8),
                _Drop(
                  label: _f.direction == HDirection.all ? 'In / Out' : _f.direction.label,
                  active: _f.direction != HDirection.all,
                  onTap: () => _pick<HDirection>('Money in / out', HDirection.values, _f.direction, (v) => v.label,
                      (v) => setState(() => _f = _f.copy(direction: v ?? HDirection.all))),
                ),
                const SizedBox(width: 8),
                _Drop(
                  label: _f.period.label,
                  active: _f.period != HPeriod.d90,
                  icon: HugeIcons.strokeRoundedCalendar03,
                  onTap: () => _pick<HPeriod>('Period', HPeriod.values, _f.period, (v) => v.label,
                      (v) => setState(() => _f = _f.copy(period: v ?? HPeriod.d90))),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(child: rows.isEmpty ? _Empty(onClear: _clear, filtered: _f.active > 0 || _f.query.isNotEmpty) : _List(rows: rows, account: _acct)),
        ],
      ),
    );
  }
}

/// The search field that takes the title's place in the header.
class _HeaderSearch extends StatelessWidget {
  const _HeaderSearch({required this.controller, required this.focus, required this.onChanged});
  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: 36,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: const Color(0x14FFFFFF),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0x26FFFFFF)),
    ),
    alignment: Alignment.centerLeft,
    child: TextField(
      controller: controller,
      focusNode: focus,
      autocorrect: false,
      enableSuggestions: false,
      onChanged: onChanged,
      style: PNFrost.style(14, FontWeight.w500),
      cursorColor: PNFrost.text,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        isCollapsed: true,
        border: InputBorder.none,
        hintText: 'Name, amount or reference',
        hintStyle: PNFrost.style(14, FontWeight.w400, color: const Color(0x66FFFFFF)),
      ),
    ),
  );
}

class _Pick<T> {
  const _Pick(this.value);
  final T? value;
}

Widget _opt(String title, bool on, VoidCallback onTap) => FrostOption(
  title: title,
  selected: on,
  trailing: on ? const Icon(Icons.check_rounded, size: 20, color: Color(0xFF7BE89A)) : const SizedBox.shrink(),
  onTap: onTap,
);

class _AccountBox extends StatelessWidget {
  const _AccountBox({required this.account, required this.onTap});
  final FrostAccount account;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: 'Account ${account.label}. Change account',
    child: FrostCard(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: _glass),
            child: Center(child: HugeIcon(icon: account.icon, size: 20, color: PNFrost.text)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(account.label, style: PNFrost.style(15, FontWeight.w700)),
                const SizedBox(height: 2),
                Text('${account.type.replaceAll('*', '')} · ৳${fmtTaka(account.balance)}', style: PNFrost.style(12.5, FontWeight.w500, color: PNFrost.textMuted)),
              ],
            ),
          ),
          const HugeIcon(icon: HugeIcons.strokeRoundedArrowDown01, size: 20, color: PNFrost.text),
        ],
      ),
    ),
  );
}

class _Drop extends StatelessWidget {
  const _Drop({required this.label, required this.active, required this.onTap, this.icon});
  final String label;
  final bool active;
  final VoidCallback onTap;
  final List<List<dynamic>>? icon;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: '$label filter',
    child: Container(
      height: 38,
      padding: const EdgeInsets.only(left: 14, right: 10),
      decoration: BoxDecoration(
        color: active ? const Color(0x33FFFFFF) : PNFrost.cardBase,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: active ? const Color(0x80FFFFFF) : _rim),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[HugeIcon(icon: icon!, size: 15, color: PNFrost.text), const SizedBox(width: 6)],
          Text(label, style: PNFrost.style(13, FontWeight.w600)),
          const SizedBox(width: 4),
          const HugeIcon(icon: HugeIcons.strokeRoundedArrowDown01, size: 16, color: PNFrost.text),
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
        items.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
          child: Text(key, style: PNFrost.style(13, FontWeight.w600, color: PNFrost.textMuted)),
        ));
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
      onTap: () => Navigator.of(context, rootNavigator: true).push(
        _fadeSlide(FrostTxnDetail(txn: txn, account: account)),
      ),
      semanticLabel: '${txn.title}, ${_money(txn.amount)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(shape: BoxShape.circle, color: _glass),
              child: Center(child: HugeIcon(icon: _iconFor(txn.type), size: 20, color: PNFrost.text)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(txn.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: PNFrost.style(15, FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text('${_mon[txn.date.month - 1]} ${txn.date.day} · ${txn.type.label} · ${txn.method.label}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textMuted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(_money(txn.amount),
                    style: PNFrost.style(15, FontWeight.w700,
                        color: failed ? PNFrost.textMuted : txn.incoming ? const Color(0xFF7BE89A) : PNFrost.text)),
                if (txn.status != HStatus.done) ...[
                  const SizedBox(height: 2),
                  Text(failed ? 'Failed' : 'Pending',
                      style: PNFrost.style(11.5, FontWeight.w600, color: failed ? const Color(0xFFFF8A8A) : const Color(0xFFFFD27A))),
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
          Text(filtered ? 'Try a different filter or search.' : 'Nothing here for this period yet.',
              textAlign: TextAlign.center, style: PNFrost.style(13, FontWeight.w500, color: PNFrost.textMuted)),
          if (filtered) ...[
            const SizedBox(height: 16),
            PNPressable(
              onTap: onClear,
              semanticLabel: 'Clear filters',
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: _glass, borderRadius: BorderRadius.circular(20), border: Border.all(color: _rim)),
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
    final status = switch (txn.status) { HStatus.done => 'Completed', HStatus.pending => 'Pending', HStatus.failed => 'Failed' };
    Widget line(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Text(k, style: PNFrost.style(14, FontWeight.w500, color: PNFrost.textMuted)),
          const SizedBox(width: 16),
          Expanded(child: Text(v, textAlign: TextAlign.right, style: PNFrost.style(14, FontWeight.w600))),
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
              child: Center(child: HugeIcon(icon: _iconFor(txn.type), size: 26, color: PNFrost.text)),
            ),
          ),
          const SizedBox(height: 12),
          Center(child: Text(txn.title, style: PNFrost.style(17, FontWeight.w700))),
          const SizedBox(height: 4),
          Center(child: Text(_money(txn.amount), style: PNFrost.style(30, FontWeight.w800, color: txn.incoming ? const Color(0xFF7BE89A) : PNFrost.text))),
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
