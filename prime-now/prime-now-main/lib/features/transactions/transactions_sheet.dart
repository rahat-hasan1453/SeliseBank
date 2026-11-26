import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../transfer/done_step.dart' show ResultBrandRow;
import 'data/transactions.dart';
import '../dashboard/data/latest_release.dart' show inLatest, latestAccountNo, latestName;

/// Transactions sheet: specs/transactions-sheet.md (approved 7 Oct 2026).
///
/// Opened from Money Flow (tap, See all) and the Transactions app. Same inset
/// Liquid Glass sheet as the Account sheet. Three views in one sheet:
/// List → Details and List → Account Statement. Dark mode only for now.
///
/// [only] narrows it to one kind (Business's "Collections today": today's
/// Merchant QR payments, the same rows and details), with its own [title],
/// no search, filters or statement, and [onShowQr] in the statement
/// button's place.
Future<void> showTransactionsSheet(
  BuildContext context, {
  DateTime? now,
  Future<List<Txn>> Function()? load,
  Duration reloadDelay = const Duration(milliseconds: 550),
  bool Function(Txn t)? only,
  String title = 'Transactions',
  VoidCallback? onShowQr,
  TxnPeriod period = TxnPeriod.days30,
}) {
  final today = now ?? DateTime.now();
  return pushInsetSheet<void>(
    context,
    (a) => _TxnSheet(
      animation: a,
      now: today,
      reloadDelay: reloadDelay,
      only: only,
      title: title,
      onShowQr: onShowQr,
      period: period,
      load:
          load ??
          () async {
            await Future<void>.delayed(reloadDelay);
            return mockTransactions(today);
          },
    ),
  );
}

// Colours from the spec with no semantic token.
const _in = Color(0xFF7BE05A);
const _out = Color(0xFF8B6CFF);
const _lilac = Color(0xFFB399FB);
const _lilacText = Color(0xFFD9CCFF);
const _transferType = Color(0xFFF856AA);
const _billType = Color(0xFF9D7BFF);
const _failText = Color(0xFFFF9A9D);
const _failBg = Color(0xFFFF6B6F);

enum _View { list, details, statement }

enum _StmtPeriod {
  days10('Last 10\nDays', '10'),
  days30('Last 30\nDays', '30'),
  months3('Last 3\nMonths', '3'),
  custom('Custom\nRange', null);

  const _StmtPeriod(this.label, this.badge);
  final String label;
  final String? badge;
}

class _TxnSheet extends StatefulWidget {
  const _TxnSheet({
    required this.animation,
    required this.now,
    required this.load,
    required this.reloadDelay,
    this.only,
    this.title = 'Transactions',
    this.onShowQr,
    this.period = TxnPeriod.days30,
  });

  /// The date range it opens on (Statement: this month).
  final TxnPeriod period;

  final bool Function(Txn t)? only;
  final String title;
  final VoidCallback? onShowQr;
  final Animation<double> animation;
  final DateTime now;
  final Future<List<Txn>> Function() load;
  final Duration reloadDelay;

  static const large = .92;

  @override
  State<_TxnSheet> createState() => _TxnSheetState();
}

class _TxnSheetState extends State<_TxnSheet> with TickerProviderStateMixin {
  final _search = TextEditingController();
  final _stackKey = GlobalKey();
  final _dateChipKey = GlobalKey();
  final _chipScroll = ScrollController();
  final _chipKeys = {for (final c in TxnChip.values) c: GlobalKey()};

  late final _nav = AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: 1);
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  bool _closing = false;

  // Navigation
  _View _view = _View.list;
  _View? _from;
  bool _forward = true;
  double _fromOffset = 0;
  Txn? _selected;

  // List
  List<Txn>? _all;
  bool _loading = true;
  bool _error = false;
  int _loadToken = 0;
  TxnChip _chip = TxnChip.all;
  late TxnPeriod _period = widget.period;
  bool _menuOpen = false;
  bool _chipFade = true;

  // Statement
  _StmtPeriod _stmt = _StmtPeriod.days30;
  late DateTime _customFrom = _day(widget.now).subtract(const Duration(days: 36));
  late DateTime _customTo = _day(widget.now);

  // In-sheet toast
  String? _toast;
  Timer? _toastTimer;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _chipScroll.addListener(_syncChipFade);
    _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    _chipScroll.dispose();
    _nav.dispose();
    _pulse.dispose();
    _toastTimer?.cancel();
    super.dispose();
  }

  /// A drag down, the scrim or ✕ closes the whole sheet, from any view. A
  /// straight pop: maybePop would be refused in Details or a Statement (the
  /// PopScope sends Back to the list) and leave an empty scrim, every later
  /// close ignored. Only while it's on top, and marked closing only once it is.
  void _close() {
    if (_closing || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  void _showToast(String message) {
    _toastTimer?.cancel();
    setState(() => _toast = message);
    _toastTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  // ─────────────── Data ───────────────

  /// Chip or date change: skeleton until the data arrives. The first load
  /// fetches; later changes keep the fetched list (deleted schedules stay gone).
  Future<void> _reload() async {
    final token = ++_loadToken;
    setState(() {
      _loading = true;
      _error = false;
    });
    _pulse.repeat(reverse: true);
    try {
      final List<Txn> data;
      if (_all == null) {
        final loaded = await widget.load();
        data = widget.only == null ? loaded : loaded.where(widget.only!).toList();
      } else {
        await Future<void>.delayed(widget.reloadDelay);
        data = _all!;
      }
      if (!mounted || token != _loadToken) return;
      setState(() {
        _all = data;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || token != _loadToken) return;
      setState(() {
        _loading = false;
        _error = true;
      });
    }
    if (mounted && token == _loadToken) _pulse.stop();
  }

  List<Txn> get _visible =>
      filterTransactions(_all ?? const [], now: widget.now, period: _period, chip: _chip, query: _search.text);

  void _selectChip(TxnChip chip) {
    final ctx = _chipKeys[chip]!.currentContext;
    if (ctx != null) {
      // Nearest: only scroll when the chip is cut off at either edge.
      Scrollable.ensureVisible(ctx, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
      Scrollable.ensureVisible(ctx, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
    }
    if (chip == _chip) return;
    _chip = chip;
    _reload();
  }

  void _selectPeriod(TxnPeriod p) {
    setState(() => _menuOpen = false);
    if (p == _period) return;
    _period = p;
    _reload();
  }

  void _clearFilters() {
    _search.clear();
    _chip = TxnChip.all;
    _period = widget.period;
    _reload();
  }

  void _syncChipFade() {
    final p = _chipScroll.position;
    final fade = p.pixels < p.maxScrollExtent - 1;
    if (fade != _chipFade) setState(() => _chipFade = fade);
  }

  // ─────────────── Navigation ───────────────

  void _go(_View next, {Txn? txn}) {
    if (next == _view) return;
    final scroll = _sheetScroll;
    setState(() {
      _fromOffset = scroll != null && scroll.hasClients ? scroll.offset : 0;
      _from = _view;
      _forward = next != _View.list;
      _view = next;
      _menuOpen = false;
      if (txn != null) _selected = txn;
    });
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) {
      _nav.value = 1;
    } else {
      _nav.forward(from: 0);
    }
  }

  ScrollController? _sheetScroll;

  Future<void> _confirmDelete(Txn t) async {
    final ok = await showPNAlert(
      context,
      title: 'Delete this schedule?',
      message: '৳ ${pnTaka(t.amount, symbol: false)} to ${t.name} on ${_dm(t.at)} won’t be paid.',
      cancelLabel: 'Keep',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (ok != true || !mounted) return;
    setState(() => _all = [...?_all]..remove(t));
    if (_view == _View.details) _go(_View.list);
    _showToast('Schedule deleted');
  }

  void _editSchedule(Txn t) => _showToast('Edit schedule — flow not designed yet');

  // ─────────────── Build ───────────────

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _view == _View.list,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _go(_View.list);
    },
    child: PNInsetSheet(
      animation: widget.animation,
      onClose: _close,
      size: _TxnSheet.large,
      stackKey: _stackKey,
      builder: (context, scroll) {
        _sheetScroll = scroll;
        return _views(scroll);
      },
      overlays: [
        if (_menuOpen) ..._dateMenu(context),
        Positioned(top: 28, left: 0, right: 0, child: _toastView(context)),
      ],
    ),
  );

  /// Current view on the sheet's scroll controller; while sliding, the previous
  /// view stays on screen with its own controller at its last offset.
  Widget _views(ScrollController scroll) {
    Widget view(_View v, ScrollController s) => switch (v) {
      _View.list => _list(context, s),
      _View.details => _details(context, s, _selected!),
      _View.statement => _statement(context, s),
    };
    return AnimatedBuilder(
      animation: _nav,
      builder: (context, _) {
        final t = PNMotion.sheet.transform(_nav.value);
        final current = view(_view, scroll);
        if (_from == null || _nav.value >= 1) return current;
        final old = IgnorePointer(child: view(_from!, ScrollController(initialScrollOffset: _fromOffset)));
        return Stack(
          children: _forward
              ? [
                  FractionalTranslation(
                    translation: Offset(-.3 * t, 0),
                    child: Opacity(opacity: 1 - t, child: old),
                  ),
                  FractionalTranslation(translation: Offset(1 - t, 0), child: current),
                ]
              : [
                  FractionalTranslation(
                    translation: Offset(-.3 * (1 - t), 0),
                    child: Opacity(opacity: t, child: current),
                  ),
                  FractionalTranslation(translation: Offset(t, 0), child: old),
                ],
        );
      },
    );
  }

  Widget _header(BuildContext context, String title, {bool back = false, Widget? action}) {
    final c = context.pn.colors;
    return SizedBox(
      height: 32,
      child: Row(
        children: [
          if (back) ...[
            _GlassIconButton(icon: PNGlyph.chevronLeft, label: 'Back', size: 32, onTap: () => _go(_View.list)),
            const SizedBox(width: PNSpace.x2),
          ],
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: PNTypography.title.copyWith(color: c.textPrimary),
            ),
          ),
          if (action != null) ...[action, const SizedBox(width: PNSpace.x2)],
          _GlassIconButton(icon: PNGlyph.close, label: 'Close', size: 32, onTap: _close),
        ],
      ),
    );
  }

  Widget _toastView(BuildContext context) {
    final c = context.pn.colors;
    return IgnorePointer(
      child: Center(
        child: AnimatedSwitcher(
          duration: PNMotion.fast,
          child: _toast == null
              ? const SizedBox.shrink()
              : PNNativeGlass(
                  key: ValueKey(_toast),
                  height: 36,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Center(
                      widthFactor: 1,
                      child: Text(_toast!, style: PNTypography.caption1Semi.copyWith(color: c.textPrimary)),
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  // ─────────────── List ───────────────

  Widget _list(BuildContext context, ScrollController scroll) {
    final c = context.pn.colors;
    Widget pad(Widget w) => Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: w);
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(0, 10, 0, 24),
      children: [
        const PNGrabber(),
        pad(
          _header(
            context,
            widget.title,
            action: widget.only != null
                ? _GlassIconButton(icon: PNGlyph.qrCode, label: 'Show QR', size: 32, onTap: _showQr)
                : _GlassIconButton(
                    icon: PNGlyph.download,
                    label: 'Account Statement',
                    size: 32,
                    onTap: () => _go(_View.statement),
                  ),
          ),
        ),
        const SizedBox(height: 20),
        if (widget.only == null) ...[
          pad(
            PNTextField(
              controller: _search,
              hint: 'Search by name, account or channel',
              prefix: PNIcon(PNGlyph.search, size: 18, color: c.textSecondary),
              suffix: _search.text.isEmpty
                  ? null
                  : PNPressable(
                      onTap: _search.clear,
                      scale: .9,
                      semanticLabel: 'Clear search',
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: PNIcon(PNGlyph.close, size: 16, color: c.textSecondary),
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          _chipRow(context),
        ],
        pad(_body(context)),
      ],
    );
  }

  /// Collections: the sheet closes, then the QR opens (popped at once:
  /// maybePop would wait, see the QR on top and leave the sheet under it).
  void _showQr() {
    _close();
    widget.onShowQr?.call();
  }

  Widget _chipRow(BuildContext context) {
    return SizedBox(
      height: 30,
      child: LayoutBuilder(
        builder: (context, box) {
          // All chips are built (not lazy) so a tapped chip can scroll into view.
          final row = SingleChildScrollView(
            controller: _chipScroll,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                _Chip(
                  key: _dateChipKey,
                  label: _period.label,
                  leading: PNGlyph.calendar,
                  trailing: PNGlyph.chevronDown,
                  semanticLabel: 'Date range, ${_period.label}',
                  onTap: () => setState(() => _menuOpen = !_menuOpen),
                ),
                for (final chip in TxnChip.values) ...[
                  const SizedBox(width: 8),
                  _Chip(
                    key: _chipKeys[chip],
                    label: chip.label,
                    selected: chip == _chip,
                    onTap: () => _selectChip(chip),
                  ),
                ],
              ],
            ),
          );
          // Keep the ShaderMask in the tree either way: swapping it out would
          // rebuild the row and reset its scroll to the start.
          final stop = (1 - 36 / box.maxWidth).clamp(0.0, 1.0);
          return ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => LinearGradient(
              colors: [Colors.white, Colors.white, _chipFade ? Colors.transparent : Colors.white],
              stops: [0, stop, 1],
            ).createShader(r),
            child: row,
          );
        },
      ),
    );
  }

  /// Date menu anchored under the date chip; tapping outside closes it.
  List<Widget> _dateMenu(BuildContext context) {
    final c = context.pn.colors;
    final stack = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final chip = _dateChipKey.currentContext?.findRenderObject() as RenderBox?;
    if (stack == null || chip == null) return const [];
    final o = chip.localToGlobal(Offset.zero, ancestor: stack);
    final left = o.dx.clamp(8.0, stack.size.width - 258 - 8);
    return [
      Positioned.fill(
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => setState(() => _menuOpen = false)),
      ),
      Positioned(
        left: left,
        top: o.dy + chip.size.height + 8,
        child: PNMenu(
          children: [
            for (final p in TxnPeriod.values)
              PNPressable(
                onTap: () => _selectPeriod(p),
                scale: .98,
                semanticLabel: p.label,
                child: Container(
                  constraints: const BoxConstraints(minHeight: PNSize.menuRow),
                  padding: const EdgeInsets.symmetric(horizontal: PNSpace.x4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          p.label,
                          style: PNTypography.bodyMedium.copyWith(color: c.textPrimary, fontSize: 15),
                        ),
                      ),
                      if (p == _period) PNIcon(PNGlyph.check, size: 18, color: c.textPrimary),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  Widget _body(BuildContext context) {
    if (_loading) return _Skeleton(pulse: _pulse);
    if (_error) {
      return _State(
        icon: PNGlyph.alertCircle,
        title: 'Couldn’t load transactions',
        body: 'Check your connection and try again.',
        action: 'Try again',
        onAction: _reload,
      );
    }
    final items = _visible;
    // Collections: nothing came in yet today; there are no filters to clear.
    if (items.isEmpty && widget.only != null) {
      return _State(
        icon: PNGlyph.qrCode,
        title: 'No collections yet',
        body: 'Share your Merchant QR to get paid.',
        action: 'Show QR',
        onAction: _showQr,
      );
    }
    if (items.isEmpty) {
      return _State(
        icon: PNGlyph.search,
        title: 'No transactions found',
        body: 'Try a different date range or filter.',
        action: 'Clear filters',
        onAction: _clearFilters,
      );
    }
    final upcoming = items.where((t) => t.upcoming).toList()..sort((a, b) => a.at.compareTo(b.at));
    if (_chip == TxnChip.scheduled) {
      final past = items.where((t) => !t.upcoming).toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (upcoming.isNotEmpty) ...[
            _SectionHeader('Upcoming', trailing: '${upcoming.length} scheduled'),
            for (var i = 0; i < upcoming.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _UpcomingCard(
                txn: upcoming[i],
                onOpen: () => _go(_View.details, txn: upcoming[i]),
                onDelete: () => _confirmDelete(upcoming[i]),
                onEdit: () => _editSchedule(upcoming[i]),
              ),
            ],
          ],
          if (past.isNotEmpty) ...[
            const _SectionHeader('Past'),
            for (var i = 0; i < past.length; i++) ...[
              if (i > 0) const SizedBox(height: 10),
              _PastCard(
                txn: past[i],
                onOpen: () => _go(_View.details, txn: past[i]),
              ),
            ],
          ],
        ],
      );
    }
    final today = _day(widget.now);
    final todays = items.where((t) => !t.upcoming && _day(t.at) == today).toList();
    final earlier = items.where((t) => !t.upcoming && _day(t.at) != today).toList();
    Widget section(String title, List<Txn> list, {bool total = true}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionHeader(title, trailing: total ? _net(list) : null),
        _SheetCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < list.length; i++)
                _LedgerRow(
                  txn: list[i],
                  now: widget.now,
                  last: i == list.length - 1,
                  onTap: () => _go(_View.details, txn: list[i]),
                ),
            ],
          ),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (upcoming.isNotEmpty) section('Upcoming', upcoming),
        if (todays.isNotEmpty) section('Today', todays),
        if (earlier.isNotEmpty) section('Earlier', earlier, total: false),
      ],
    );
  }

  /// In minus out, excluding failed: "+৳ 1,22,800" / "−৳ 14,640".
  String _net(List<Txn> list) {
    final n = list.where((t) => !t.failed).fold<double>(0, (s, t) => s + (t.credit ? t.amount : -t.amount));
    return '${n >= 0 ? '+' : '−'}৳ ${pnTaka(n.abs(), decimals: false, symbol: false)}';
  }

  // ─────────────── Details ───────────────

  Widget _details(BuildContext context, ScrollController scroll, Txn t) {
    final c = context.pn.colors;
    final amountStyle = PNTypography.amountXL.copyWith(
      color: t.upcoming
          ? c.textPrimary
          : t.failed
          ? Colors.white.withValues(alpha: .55)
          : (t.credit ? _in : _out),
      decoration: t.failed ? TextDecoration.lineThrough : null,
      decorationColor: Colors.white.withValues(alpha: .55),
    );
    final status = t.failed
        ? _Tag('Failed', fg: _failText, bg: _failBg.withValues(alpha: .16))
        : t.upcoming
        ? _Tag('Scheduled', fg: Colors.white.withValues(alpha: .86), bg: Colors.white.withValues(alpha: .10))
        : t.scheduledPayment
        ? const _Tag('Paid', fg: _in, bg: Color(0x247BE05A))
        : null;
    final me = (
      name: inLatest ? latestName.toUpperCase() : meName,
      number: inLatest ? latestAccountNo.replaceAll(' ', '') : meAccount,
      me: true,
    );
    final them = (name: t.partyName, number: t.fullId, me: false);
    final (from, to) = t.credit ? (them, me) : (me, them);

    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
      children: [
        const PNGrabber(),
        _header(context, 'Transaction details', back: true),
        const SizedBox(height: 28),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('৳', style: PNTypography.currency.copyWith(color: c.textPrimary)),
            const SizedBox(width: 8),
            Text('${t.credit ? '' : '−'}${pnTaka(t.amount, symbol: false)}', style: amountStyle),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'AMOUNT',
          textAlign: TextAlign.center,
          style: PNTypography.caption1Semi.copyWith(color: c.textSecondary, letterSpacing: .48),
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: c.tintFill, borderRadius: BorderRadius.circular(PNRadius.full)),
              child: Center(
                widthFactor: 1,
                child: Text(
                  '${t.upcoming ? 'Scheduled for' : 'Date of Transfer'}: ${_dm(t.at)}, ${_hm(t.at)}',
                  style: PNTypography.caption1Semi.copyWith(color: c.textPrimary),
                ),
              ),
            ),
            ?status,
          ],
        ),
        const SizedBox(height: 24),
        _SheetCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _PartyRow(label: 'From', name: from.name, number: from.number, me: from.me, logo: t.logo),
              Divider(height: 1, thickness: 1, color: c.divider),
              _PartyRow(label: 'To', name: to.name, number: to.number, me: to.me, logo: t.logo),
            ],
          ),
        ),
        const SizedBox(height: 10),
        _SheetCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              // The receipt header, as on every result; the rows' 16pt inset.
              const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: ResultBrandRow()),
              _KvRow(label: 'Transfer Type', value: t.channel),
              if (!t.upcoming)
                _KvRow(
                  label: 'Transaction Ref',
                  value: t.ref,
                  trailing: _GlassIconButton(
                    icon: PNGlyph.copy,
                    label: 'Copy reference',
                    size: 34,
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: t.ref));
                      HapticFeedback.lightImpact();
                      _showToast('Reference copied');
                    },
                  ),
                ),
              const _KvRow(label: 'Currency', value: 'BDT'),
              _KvRow(label: 'Remarks', value: t.remarks, last: true),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (t.upcoming)
          Row(
            children: [
              Expanded(
                child: _DangerPill(label: 'Delete', icon: PNGlyph.trash, onTap: () => _confirmDelete(t)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _GlassPill(label: 'Edit', icon: PNGlyph.edit, tinted: true, onTap: () => _editSchedule(t)),
              ),
            ],
          )
        else
          _GlassPill(
            label: 'Share',
            icon: PNGlyph.share,
            tinted: true,
            onTap: () => _showToast('Receipt ready to share'),
          ),
      ],
    );
  }

  // ─────────────── Statement ───────────────

  Widget _statement(BuildContext context, ScrollController scroll) {
    final c = context.pn.colors;
    final now = _day(widget.now);
    final from = switch (_stmt) {
      _StmtPeriod.days10 => now.subtract(const Duration(days: 9)),
      _StmtPeriod.days30 => now.subtract(const Duration(days: 29)),
      _StmtPeriod.months3 => DateTime(now.year, now.month - 3, now.day + 1),
      _StmtPeriod.custom => _customFrom,
    };
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            children: [
              const PNGrabber(),
              _header(context, 'Account Statement', back: true),
              const SizedBox(height: 24),
              const _SectionTitle('Time'),
              Row(
                children: [
                  for (final p in _StmtPeriod.values) ...[
                    if (p != _StmtPeriod.days10) const SizedBox(width: 8),
                    Expanded(
                      child: _PeriodTile(period: p, selected: _stmt == p, onTap: () => setState(() => _stmt = p)),
                    ),
                  ],
                ],
              ),
              if (_stmt != _StmtPeriod.custom)
                Padding(
                  padding: const EdgeInsets.only(left: 4, top: 8),
                  child: Text(
                    '${_dmy(from)} – ${_dmy(now)}',
                    style: PNTypography.caption2.copyWith(color: c.textSecondary),
                  ),
                )
              else ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _DateField(
                        label: 'From',
                        value: _customFrom,
                        onTap: () => _pickDate(_customFrom, (d) => _customFrom = d),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DateField(
                        label: 'To',
                        value: _customTo,
                        onTap: () => _pickDate(_customTo, (d) => _customTo = d),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              const _SectionTitle('Select File Format'),
              const Align(alignment: Alignment.centerLeft, child: _PdfOption()),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
          child: Row(
            children: [
              Expanded(
                child: _GlassPill(
                  label: 'Share',
                  icon: PNGlyph.share,
                  onTap: () => _showToast('Statement ready to share · PDF'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _GlassPill(
                  label: 'Download',
                  icon: PNGlyph.download,
                  tinted: true,
                  onTap: () => _showToast('Statement downloaded · PDF'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Platform date picker; neither date can be later than today.
  Future<void> _pickDate(DateTime initial, void Function(DateTime) apply) async {
    final today = _day(widget.now);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(today) ? today : initial,
      firstDate: DateTime(today.year - 5),
      lastDate: today,
    );
    if (picked != null && mounted) setState(() => apply(picked));
  }
}

// ───────────────────────────── Formatting ─────────────────────────────

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
String _hm(DateTime d) => '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
String _dm(DateTime d) => '${d.day} ${_months[d.month - 1]}';
String _dmy(DateTime d) => '${_dm(d)} ${d.year}';

String _amount(Txn t) => '${t.credit ? '+' : '−'} ৳ ${pnTaka(t.amount, symbol: false)}';

// ───────────────────────────── Account sheet building blocks ─────────────────────────────
// Same look as lib/features/account/account_sheet.dart (spec: "reuse its building blocks").

class _SheetCard extends StatelessWidget {
  const _SheetCard({required this.child, this.padding = const EdgeInsets.all(PNSpace.x4)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final dark = context.pn.isDark;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: .07) : Colors.white.withValues(alpha: .7),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: dark ? Colors.white.withValues(alpha: .1) : Colors.black.withValues(alpha: .06)),
      ),
      child: child,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: PNSpace.x2_5),
    child: Text(title, style: PNTypography.title.copyWith(color: context.pn.colors.textPrimary)),
  );
}

/// List section header: title left, total right. 24 above, 10 below.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title, {this.trailing});
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(title, style: PNTypography.title.copyWith(color: c.textPrimary)),
          ),
          if (trailing != null) Text(trailing!, style: PNTypography.label.copyWith(color: c.textSecondary)),
        ],
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({required this.icon, required this.label, required this.size, required this.onTap});

  final PNGlyph icon;
  final String label;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .9,
      semanticLabel: label,
      child: PNNativeGlass(
        width: size,
        height: size,
        interactive: true,
        child: Center(
          child: PNIcon(icon, size: size * .46, color: c.textPrimary),
        ),
      ),
    );
  }
}

class _GlassPill extends StatelessWidget {
  const _GlassPill({required this.label, required this.icon, required this.onTap, this.tinted = false});

  final String label;
  final PNGlyph icon;
  final VoidCallback onTap;
  final bool tinted;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final fg = tinted ? Colors.white : c.textPrimary;
    return PNPressable(
      onTap: onTap,
      semanticLabel: label,
      child: PNNativeGlass(
        height: 46,
        tint: tinted ? context.pn.colors.accent.withAlpha(0x66) : null,
        interactive: true,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PNIcon(icon, size: 18, color: fg),
            const SizedBox(width: 8),
            Text(label, style: PNTypography.button.copyWith(color: fg)),
          ],
        ),
      ),
    );
  }
}

/// Danger pill: dangerFill, 1px dangerBorder, dangerText.
class _DangerPill extends StatelessWidget {
  const _DangerPill({required this.label, required this.icon, required this.onTap});

  final String label;
  final PNGlyph icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          color: c.dangerFill,
          borderRadius: BorderRadius.circular(PNRadius.full),
          border: Border.all(color: c.dangerBorder),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PNIcon(icon, size: 18, color: c.dangerText),
            const SizedBox(width: 8),
            Text(label, style: PNTypography.button.copyWith(color: c.dangerText)),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────────── List pieces ─────────────────────────────

/// Filter chip (tier-chip style). Selected: lilac 16% fill, lilac border.
class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.leading,
    this.trailing,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback onTap;
  final bool selected;
  final PNGlyph? leading;
  final PNGlyph? trailing;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final fg = selected ? _lilacText : c.textPrimary;
    return PNPressable(
      onTap: onTap,
      scale: .96,
      semanticLabel: semanticLabel ?? label,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? _lilac.withValues(alpha: .16) : c.tintFill,
          borderRadius: BorderRadius.circular(PNRadius.full),
          border: Border.all(color: selected ? _lilac : Colors.transparent),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[PNIcon(leading!, size: 14, color: fg), const SizedBox(width: 6)],
            Text(label, style: PNTypography.caption1Semi.copyWith(color: fg, letterSpacing: 0)),
            if (trailing != null) ...[const SizedBox(width: 4), PNIcon(trailing!, size: 14, color: fg)],
          ],
        ),
      ),
    );
  }
}

/// Channel or counterparty logo. Brand assets are pending (spec open question
/// 3), so wallets, operators and billers use the prototype's fallback discs.
class _Logo extends StatelessWidget {
  const _Logo(this.logo, {this.size = 40});
  final TxnLogo logo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final small = size < 30;
    final (Color bg, Widget child) = switch (logo) {
      TxnLogo.bank => (
        Colors.white,
        PNIcon(PNGlyph.bank, size: small ? 11 : 20, color: const Color(0xFF595959), stroke: 1.8),
      ),
      TxnLogo.bkash => (const Color(0xFFE2136E), _letters('b', Colors.white, small)),
      TxnLogo.nagad => (const Color(0xFFF7941D), _letters('N', Colors.white, small)),
      TxnLogo.prime => (Colors.white.withValues(alpha: .10), PNLogoMark(width: small ? 13 : 26)),
      _ => (Colors.white, _letters(logo.initials!, PNPalette.ink, small)),
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Center(child: child),
    );
  }

  static Widget _letters(String s, Color color, bool small) => Text(
    s,
    style: PNTypography.caption1Semi.copyWith(color: color, fontSize: small ? 7 : 12, letterSpacing: 0),
  );
}

/// Approved row layout "A": logo · name / channel · ID · amount / time.
class _LedgerRow extends StatelessWidget {
  const _LedgerRow({required this.txn, required this.now, required this.onTap, this.last = false});

  final Txn txn;
  final DateTime now;
  final VoidCallback onTap;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final t = txn;
    final dim = Colors.white.withValues(alpha: .55);
    final amountStyle = PNTypography.bodySemi.copyWith(
      color: t.failed ? dim : (t.credit ? _in : _out),
      decoration: t.failed ? TextDecoration.lineThrough : null,
      decorationColor: dim,
    );
    final sub = PNTypography.caption2.copyWith(color: c.textSecondary);
    final Widget under = t.failed
        ? Text(
            'Failed',
            style: sub.copyWith(color: c.dangerText, fontWeight: FontWeight.w600),
          )
        : Text(!t.upcoming && _day(t.at) == _day(now) ? _hm(t.at) : '${_dm(t.at)}, ${_hm(t.at)}', style: sub);
    return PNPressable(
      onTap: onTap,
      scale: .99,
      semanticLabel: '${t.name}, ${t.channel}, ${_amount(t)}${t.failed ? ', failed' : ''}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: c.divider)),
        ),
        child: Row(
          children: [
            _Logo(t.logo),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text('${t.channel} · ${t.shortId}', maxLines: 1, overflow: TextOverflow.ellipsis, style: sub),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(_amount(t), style: amountStyle),
                const SizedBox(height: 2),
                under,
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Italic tag (h22): type, Paid, Failed, Scheduled.
class _Tag extends StatelessWidget {
  const _Tag(this.label, {required this.fg, required this.bg});
  final String label;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
    height: 22,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(PNRadius.full)),
    child: Center(
      widthFactor: 1,
      child: Text(label, style: PNTypography.chip.copyWith(color: fg, letterSpacing: 0)),
    ),
  );
}

Color _typeColor(Txn t) => t.category == TxnCategory.bills ? _billType : _transferType;

_Tag _typeTag(Txn t) => _Tag(
  t.channel,
  fg: _typeColor(t),
  bg: _typeColor(t).withValues(alpha: t.category == TxnCategory.bills ? .18 : .16),
);

/// "[logo 20] To : NAME • ID"
class _ToLine extends StatelessWidget {
  const _ToLine(this.txn);
  final Txn txn;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Row(
      children: [
        _Logo(txn.logo, size: 20),
        const SizedBox(width: 6),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'To : '),
                TextSpan(
                  text: txn.name,
                  style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w600),
                ),
                TextSpan(text: ' • ${txn.shortId}'),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PNTypography.caption1.copyWith(color: c.textSecondary, letterSpacing: .24, height: 1.3),
          ),
        ),
      ],
    );
  }
}

class _UpcomingCard extends StatelessWidget {
  const _UpcomingCard({required this.txn, required this.onOpen, required this.onDelete, required this.onEdit});

  final Txn txn;
  final VoidCallback onOpen;
  final VoidCallback onDelete;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    Widget action(PNGlyph g, String label, VoidCallback onTap) => PNPressable(
      onTap: onTap,
      scale: .9,
      semanticLabel: label,
      child: SizedBox.square(
        dimension: 32,
        child: Center(child: PNIcon(g, size: 18, color: c.textSecondary, stroke: 1.8)),
      ),
    );
    return PNPressable(
      onTap: onOpen,
      scale: .99,
      semanticLabel: 'Scheduled ${_amount(txn)} to ${txn.name} on ${_dm(txn.at)}',
      child: _SheetCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '৳ ${pnTaka(txn.amount, symbol: false)}',
                  style: PNTypography.title.copyWith(color: c.textPrimary),
                ),
                const SizedBox(width: 8),
                _typeTag(txn),
                const Spacer(),
                action(PNGlyph.trash, 'Delete schedule', onDelete),
                const SizedBox(width: 4),
                Container(width: 1, height: 16, color: Colors.white.withValues(alpha: .18)),
                const SizedBox(width: 4),
                action(PNGlyph.edit, 'Edit schedule', onEdit),
              ],
            ),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'From : A/C '),
                  TextSpan(
                    text: '▪▪${meAccount.substring(meAccount.length - 4)}',
                    style: TextStyle(color: c.textPrimary, fontWeight: FontWeight.w600, letterSpacing: 1.2),
                  ),
                ],
              ),
              style: PNTypography.caption1.copyWith(color: c.textSecondary, letterSpacing: .24, height: 1.3),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _ToLine(txn)),
                const SizedBox(width: 8),
                Text(
                  _dm(txn.at),
                  style: PNTypography.caption2.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PastCard extends StatelessWidget {
  const _PastCard({required this.txn, required this.onOpen});

  final Txn txn;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onOpen,
      scale: .99,
      semanticLabel: '${txn.failed ? 'Failed' : 'Paid'} ${_amount(txn)} to ${txn.name}',
      child: _SheetCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '৳ ${pnTaka(txn.amount, symbol: false)}',
                    style: PNTypography.title.copyWith(color: c.textPrimary),
                  ),
                ),
                txn.failed
                    ? _Tag('Failed', fg: _failText, bg: _failBg.withValues(alpha: .16))
                    : const _Tag('Paid', fg: _in, bg: Color(0x247BE05A)),
              ],
            ),
            const SizedBox(height: 6),
            _ToLine(txn),
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 10),
              child: Container(height: 1, color: c.divider),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    txn.channel,
                    style: PNTypography.caption1Semi.copyWith(color: _typeColor(txn), letterSpacing: .24),
                  ),
                ),
                Text(
                  '${_dm(txn.at)}, ${_hm(txn.at)}',
                  style: PNTypography.caption2.copyWith(color: c.textPrimary, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Loading: two sections of row-A skeletons pulsing 1 → .45 over 1.4 s.
class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.pulse});
  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    Widget bar(double w, double h, {bool circle = false}) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .10),
        borderRadius: circle ? null : BorderRadius.circular(6),
        shape: circle ? BoxShape.circle : BoxShape.rectangle,
      ),
    );
    Widget row(bool last) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: c.divider)),
      ),
      child: Row(
        children: [
          bar(40, 40, circle: true),
          const SizedBox(width: 12),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [bar(box.maxWidth * .6, 12), const SizedBox(height: 8), bar(box.maxWidth * .4, 10)],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [bar(72, 12), const SizedBox(height: 8), bar(36, 10)],
          ),
        ],
      ),
    );
    Widget section(int rows) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(padding: const EdgeInsets.fromLTRB(4, 24, 4, 10), child: bar(64, 14)),
        _SheetCard(
          padding: EdgeInsets.zero,
          child: Column(children: [for (var i = 0; i < rows; i++) row(i == rows - 1)]),
        ),
      ],
    );
    return FadeTransition(
      opacity: Tween<double>(begin: 1, end: .45).animate(CurvedAnimation(parent: pulse, curve: Curves.easeInOut)),
      child: Semantics(
        label: 'Loading transactions',
        child: Column(children: [section(3), section(4)]),
      ),
    );
  }
}

/// Empty and error states.
class _State extends StatelessWidget {
  const _State({
    required this.icon,
    required this.title,
    required this.body,
    required this.action,
    required this.onAction,
  });

  final PNGlyph icon;
  final String title;
  final String body;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 64, 4, 0),
      child: Column(
        children: [
          PNNativeGlass(
            width: 56,
            height: 56,
            child: Center(child: PNIcon(icon, size: 26, color: c.textPrimary, stroke: 1.8)),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: PNTypography.title.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            textAlign: TextAlign.center,
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 16),
          PNButton.secondary(label: action, size: PNButtonSize.sm, onPressed: onAction),
        ],
      ),
    );
  }
}

// ───────────────────────────── Details pieces ─────────────────────────────

class _PartyRow extends StatelessWidget {
  const _PartyRow({
    required this.label,
    required this.name,
    required this.number,
    required this.me,
    required this.logo,
  });

  final String label;
  final String name;
  final String number;
  final bool me;
  final TxnLogo logo;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Text(label, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
          ),
          const SizedBox(width: 12),
          if (me)
            const _Logo(TxnLogo.prime)
          else
            PNAvatar(initials: name.trim().isEmpty ? '' : name.trim()[0].toUpperCase(), size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.bodySemi.copyWith(color: c.textPrimary, letterSpacing: .3),
                ),
                Text(number, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KvRow extends StatelessWidget {
  const _KvRow({required this.label, required this.value, this.trailing, this.last = false});

  final String label;
  final String value;
  final Widget? trailing;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: c.divider)),
      ),
      child: Row(
        children: [
          Text(label, style: PNTypography.label.copyWith(color: c.textSecondary)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

// ───────────────────────────── Statement pieces ─────────────────────────────

class _PeriodTile extends StatelessWidget {
  const _PeriodTile({required this.period, required this.selected, required this.onTap});

  final _StmtPeriod period;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return PNPressable(
      onTap: onTap,
      scale: .96,
      semanticLabel: period.label.replaceAll('\n', ' '),
      child: AnimatedContainer(
        duration: PNMotion.fast,
        height: 92,
        decoration: BoxDecoration(
          color: selected ? _lilac.withValues(alpha: .16) : c.groupFill,
          borderRadius: BorderRadius.circular(PNRadius.lg),
          border: Border.all(color: selected ? _lilac : c.groupBorder, width: selected ? 1.5 : 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox.square(
              dimension: 24,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  PNIcon(PNGlyph.calendarBlank, size: 24, color: c.textPrimary, stroke: 1.8),
                  if (period.badge != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 9),
                      child: Text(
                        period.badge!,
                        style: PNTypography.caption3Semi.copyWith(color: c.textPrimary, fontSize: 9, height: 1),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              period.label,
              textAlign: TextAlign.center,
              style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, letterSpacing: 0, height: 1.25),
            ),
          ],
        ),
      ),
    );
  }
}

/// Read-only date field in the PNTextField look; tap opens the date picker.
class _DateField extends StatelessWidget {
  const _DateField({required this.label, required this.value, required this.onTap});

  final String label;
  final DateTime value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: PNSpace.x1_5),
          child: Text(label, style: PNTypography.label.copyWith(color: c.textSecondary)),
        ),
        PNPressable(
          onTap: onTap,
          scale: .98,
          semanticLabel: '$label date, ${_dmy(value)}',
          child: Container(
            height: 52,
            padding: const EdgeInsets.only(left: 16, right: 12),
            decoration: BoxDecoration(
              color: c.groupFill,
              borderRadius: BorderRadius.circular(PNRadius.md),
              border: Border.all(color: c.groupBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _dmy(value),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                  ),
                ),
                PNIcon(PNGlyph.calendar, size: 18, color: c.textSecondary),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The single, selected PDF option.
class _PdfOption extends StatelessWidget {
  const _PdfOption();

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Semantics(
      label: 'PDF, selected',
      child: Container(
        height: 52,
        padding: const EdgeInsets.only(left: 12, right: 20),
        decoration: BoxDecoration(
          color: _lilac.withValues(alpha: .16),
          borderRadius: BorderRadius.circular(PNRadius.full),
          border: Border.all(color: _lilac, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .18),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  'PDF',
                  style: PNTypography.caption3Semi.copyWith(
                    color: c.textPrimary,
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .3,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text('PDF', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
          ],
        ),
      ),
    );
  }
}
