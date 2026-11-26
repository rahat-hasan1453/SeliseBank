import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../business/business_mode.dart' show businessName, businessRoles, inBusiness;
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../onboarding/onboarding_ui.dart' show ChoiceList;
import '../transfer/flow_ui.dart';
import '../transfer/transfer_data.dart' show isMobileNumber, numberDigits, phoneGroup;
import '../transfer/who_step.dart' show TransferLabel, transferMatch;
import 'benny_book.dart';
import 'benny_search_field.dart';
import 'bennys_ui.dart';
import 'contacts_data.dart';

/// Whether [a] is saved to a Benny already (the same number, account or card).
bool savedToBenny(List<Contact> all, ContactAccount a) => all.any((c) => c.accounts.any(a.sameAs));

/// What a payment's success screen offers to save: the account paid, and the
/// name the payment knew them by (a new Benny's name starts from it).
typedef BennyItem = ({ContactAccount account, String? name});

/// Saving from the heart also stars the Benny. False keeps saving and
/// favouriting separate (the heart would only save).
const saveStarsBenny = true;

/// The Benny who has [a] saved already.
Contact? bennyOwner(List<Contact> all, ContactAccount a) => all.where((c) => c.accounts.any(a.sameAs)).firstOrNull;

/// Add to favorites on a success screen (Transfer, Top up, a card bill).
///
/// Something no Benny has yet: "Who does it belong to?". Picking the Benny is
/// the confirmation, so the sheet ends on what was saved. Something a Benny has already: a toast
/// with Undo ([onUndo] takes the favourite back). Returns the Benny, or null
/// when nobody was picked. [paid] is the receipt's amount, for the Benny page
/// ("Last paid ৳… · just now").
Future<Contact?> favoriteFromReceipt(
  BuildContext context,
  BennyItem item, {
  required VoidCallback onUndo,
  int? paid,
  BennyBook? book,
}) async {
  final b = book ?? bennyBook;
  if (bennyOwner(b.contacts, item.account) case final owner?) {
    final was = owner.favourite;
    if (saveStarsBenny) owner.favourite = true;
    b.changed();
    HapticFeedback.selectionClick();
    showPNToast(
      context,
      'Saved to ${owner.name}',
      duration: const Duration(seconds: 4),
      action: (
        label: 'Undo',
        onTap: () {
          owner.favourite = was;
          b.changed();
          onUndo();
        },
      ),
    );
    return owner;
  }
  final nav = Navigator.of(context);
  final who = await nav.push<Contact>(
    PageRouteBuilder(
      transitionDuration: PNMotion.sheetIn,
      reverseTransitionDuration: PNMotion.base,
      pageBuilder: (_, a, _) => SlideTransition(
        position: Tween(
          begin: const Offset(0, 1),
          end: Offset.zero,
        ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
        child: SaveToBennysScreen(item: item, all: b.contacts),
      ),
    ),
  );
  if (who == null) return null;
  // Opened soon after from My Bennys, their page says what was just added.
  b.noteSaved(item.account, paid: paid);
  b.changed();
  return who;
}

/// "Who does it belong to?": the item pinned, then search, Someone new,
/// favourites and Bennys (anyone who has this number first, "add bKash").
/// Picking a Benny saves it to them; Someone new asks a name. Then the same
/// screen shows what was saved, with OK (it closes by itself after 3 s
/// unless touched). Pops the Benny.
class SaveToBennysScreen extends StatefulWidget {
  const SaveToBennysScreen({super.key, required this.item, required this.all});
  final BennyItem item;
  final List<Contact> all;

  @override
  State<SaveToBennysScreen> createState() => _SaveToBennysScreenState();
}

class _SaveToBennysScreenState extends State<SaveToBennysScreen> {
  final _search = TextEditingController();
  late final _name = TextEditingController(text: _titleName(widget.item.name ?? ''));
  bool _new = false;
  bool _favourite = false;

  /// Someone new: the name once given (then "What's their mobile number?").
  String? _named;

  /// A wallet's number is offered as theirs; a bank account asks for it.
  // A wallet or top-up number is a mobile number already: filled in, to change if it isn't theirs.
  late final _phone = TextEditingController(text: _mobile ? phoneGroup(_a.number) : '');

  /// Saved: the result state, and whether it was a new Benny.
  Contact? _done;
  bool _doneNew = false;
  Timer? _auto;
  bool _held = false;

  ContactAccount get _a => widget.item.account;
  bool get _mobile => _a.kind == AccountKind.wallet || _a.kind == AccountKind.topup;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    _name.addListener(() => setState(() {}));
    _phone.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _auto?.cancel();
    _search.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  /// "DEEPTO SARKAR" → "Deepto Sarkar"; mixed case is kept.
  static String _titleName(String s) {
    final t = s.trim();
    if (t != t.toUpperCase()) return t;
    return t
        .split(RegExp(r'\s+'))
        .map((w) => w.isEmpty ? w : '${w[0]}${w.substring(1).toLowerCase()}')
        .join(' ');
  }

  /// Has this number already (for a wallet or top-up).
  bool _hasNumber(Contact p) => _mobile && p.numbers.contains(_a.number);

  void _saveTo(Contact p) {
    if (!p.accounts.any(_a.sameAs)) p.accounts.add(_a);
    if (saveStarsBenny) p.favourite = true;
    _finish(p, isNew: false);
  }

  /// The result: what was saved, to whom. No second question.
  void _finish(Contact p, {required bool isNew}) {
    HapticFeedback.mediumImpact();
    FocusScope.of(context).unfocus();
    setState(() {
      _done = p;
      _doneNew = isNew;
    });
    _auto = Timer(const Duration(seconds: 3), _close);
  }

  void _close() {
    _auto?.cancel();
    if (mounted) Navigator.of(context).pop<Contact>(_done);
  }

  /// Touched: it stays until OK or View Benny.
  void _hold() {
    if (_held || _done == null) return;
    _auto?.cancel();
    setState(() => _held = true);
  }

  /// The name, then the mobile number: a Benny always has both.
  void _nameDone() {
    final name = _name.text.trim();
    if (name.length < 2) return;
    setState(() => _named = name);
  }

  Future<void> _create() async {
    final name = _named;
    final phone = numberDigits(_phone.text);
    if (name == null || !isMobileNumber(phone)) return;
    // A business Benny is saved with its role (Supplier, Salary…).
    String? role;
    if (inBusiness) {
      role = await _askRole(name);
      if (role == null || !mounted) return;
    }
    final p = Contact(
      id: nextContactId(widget.all),
      name: name,
      phone: phone,
      color: contactPastels[widget.all.length % contactPastels.length],
      favourite: _favourite || saveStarsBenny,
      accounts: [_a],
      role: role,
    );
    widget.all.add(p);
    _finish(p, isNew: true);
  }

  /// Business: what the new Benny is to the business. Null: closed.
  Future<String?> _askRole(String name) => showGlassSheet<String>(
    context,
    builder: (ctx) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Who is ${name.split(' ').first} to $businessName?',
          style: PNTypography.titleL.copyWith(color: ctx.pn.colors.textPrimary),
        ),
        const SizedBox(height: 12),
        ChoiceList<String>(
          items: [for (final r in businessRoles) (value: r, title: r, line: null, tag: null)],
          onPick: (r) => Navigator.of(ctx).pop(r),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    if (_done != null) return _result(context, _done!);
    return PopScope(
      canPop: !_new,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _named == null ? _new = false : _named = null);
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
                  FlowHeader(
                    title: 'Save',
                    accent: ' to Bennys',
                    onClose: () => Navigator.of(context).pop(),
                    onBack: _new ? () => setState(() => _named == null ? _new = false : _named = null) : null,
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [
                        PinnedCard(
                          key: const ValueKey('item'),
                          label: 'Saving',
                          leading: accountLogo(_a, 38),
                          value: wayLine(_a),
                          onEdit: null,
                        ),
                        const SizedBox(height: 14),
                        ...(_new ? _someoneNew(context) : _who(context)),
                      ],
                    ),
                  ),
                  if (_new) _namePanel(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _who(BuildContext context) {
    final c = context.pn.colors;
    final q = _search.text.trim();
    final found = matchContacts(widget.all, q);
    // Anyone with this number already comes first in their section.
    List<Contact> first(List<Contact> xs) => [...xs.where(_hasNumber), ...xs.where((p) => !_hasNumber(p))];
    final groups = byFavourite(found);
    Widget row(Contact p) => BennyPickRow(
      contact: p,
      line: _hasNumber(p) ? 'Has this number · add ${wayName(_a)}' : bennySummary(p),
      lineColor: _hasNumber(p) ? transferMatch : null,
      onTap: () => _saveTo(p),
      trailing: PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
    );
    return [
      const FlowQuestion(title: 'Who does it belong to?'),
      const SizedBox(height: 16),
      BennySearchField(controller: _search, hint: 'Search Bennys'),
      const SizedBox(height: 10),
      PNPressable(
        onTap: () => setState(() => _new = true),
        scale: .98,
        semanticLabel: 'Someone new, create a Benny',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              const PNGlassIcon(size: 42, child: PNIcon(PNGlyph.plus, size: 20, color: Colors.white)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Someone new', style: PNTypography.bodySemi.copyWith(color: c.textPrimary)),
                    Text('Create a Benny', style: PNTypography.caption2.copyWith(color: c.textSecondary)),
                  ],
                ),
              ),
              PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
            ],
          ),
        ),
      ),
      for (final (label, list) in [('Favourites', groups.favourites), ('Bennys', groups.rest)])
        if (list.isNotEmpty) ...[
          const SizedBox(height: 14),
          TransferLabel(label),
          for (final p in first(list)) row(p),
        ],
    ];
  }

  List<Widget> _someoneNew(BuildContext context) {
    final c = context.pn.colors;
    if (_named case final name?) {
      final first = name.split(' ').first;
      return [
        PinnedCard(
          key: const ValueKey('name'),
          label: 'Name',
          leading: PNGlassIcon(size: 38, child: PNIcon(PNGlyph.user, size: 18, color: c.textPrimary)),
          value: name,
          onEdit: () => setState(() => _named = null),
        ),
        const SizedBox(height: 14),
        FlowQuestion(
          title: 'What’s $first’s mobile number?',
          subtitle: switch (_a.kind) {
            AccountKind.wallet => 'We filled in their ${_a.title} number. Change it if it isn’t their own.',
            AccountKind.topup => 'We filled in the number you topped up. Change it if it isn’t their own.',
            _ => 'Every Benny has one: it’s how you find them, and top them up.',
          },
        ),
      ];
    }
    return [
      const FlowQuestion(title: 'What’s their name?', subtitle: 'As you know them.'),
      // From the heart they're a favourite anyway.
      if (!saveStarsBenny) ...[
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: Colors.white.withValues(alpha: c.isDark ? .11 : .55),
          border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
        ),
        child: Row(
          children: [
            StarMark(on: _favourite, size: 20),
            const SizedBox(width: 12),
            Expanded(
              child: Text('Add to favourites', style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
            ),
            CupertinoSwitch(
              value: _favourite,
              activeTrackColor: c.accentWord,
              onChanged: (v) => setState(() => _favourite = v),
            ),
          ],
        ),
      ),
      ],
    ];
  }

  // ── Saved ──

  /// The result: ✓, "Saved to {name}", a card with them and the item added,
  /// View Benny and OK. Closes by itself after 3 s unless touched.
  Widget _result(BuildContext context, Contact p) {
    final c = context.pn.colors;
    final glass = BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      color: Colors.white.withValues(alpha: c.isDark ? .11 : .55),
      border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
    );
    final glyph = switch (_a.kind) {
      AccountKind.wallet || AccountKind.topup => PNGlyph.phone,
      AccountKind.card => PNGlyph.card,
      _ => PNGlyph.bank,
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Listener(
        onPointerDown: (_) => _hold(),
        child: Scaffold(
          backgroundColor: c.canvas,
          body: Stack(
            children: [
              const Positioned(left: 0, right: 0, top: -40, child: PNHeroBackground(flow: true)),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Spacer(),
                      Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFB9E894)),
                          child: const Center(
                            child: PNIcon(PNGlyph.check, size: 32, color: PNPalette.ink, stroke: 3),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Saved to ${p.name}',
                        textAlign: TextAlign.center,
                        style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 22),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        p.favourite ? 'Now in your Favorites' : 'Now in My Bennys',
                        textAlign: TextAlign.center,
                        style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        decoration: glass,
                        child: Column(
                          children: [
                            Row(
                              children: [
                                BennyAvatar(p, size: 42),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              p.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          StarMark(on: p.favourite, size: 15, color: c.textSecondary),
                                        ],
                                      ),
                                      Text(
                                        _doneNew
                                            ? 'New Benny'
                                            : '${p.ways.length} way${p.ways.length == 1 ? '' : 's'} to pay',
                                        style: PNTypography.caption2.copyWith(color: c.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Divider(height: 1, color: c.textPrimary.withValues(alpha: .12)),
                            ),
                            Row(
                              children: [
                                PNGlassIcon(size: 34, child: PNIcon(glyph, size: 16, color: c.textPrimary)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          _a.numberLine,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 14),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      WayBadge(_a),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text('Added', style: PNTypography.caption1Semi.copyWith(color: transferMatch)),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const Spacer(flex: 2),
                      PNButton(label: 'OK', expand: true, onPressed: _close),
                      const SizedBox(height: 10),
                      AnimatedOpacity(
                        opacity: _held ? 0 : 1,
                        duration: PNMotion.base,
                        child: Text(
                          'Closes by itself in 3 s',
                          textAlign: TextAlign.center,
                          style: PNTypography.caption2.copyWith(color: c.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The smart bottom field: the name, and the round send button.
  Widget _namePanel(BuildContext context) {
    if (_named != null) return _phonePanel(context);
    final c = context.pn.colors;
    final ok = _name.text.trim().length >= 2;
    return FlowPanel(
      child: PNNativeGlass(
        height: 56,
        child: Row(
          children: [
            const SizedBox(width: 16),
            Expanded(
              child: TextField(
                controller: _name,
                autofocus: true,
                keyboardType: TextInputType.name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                enableSuggestions: false,
                style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17),
                cursorColor: transferMatch,
                decoration: InputDecoration.collapsed(
                  hintText: 'Name',
                  hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 16),
                ),
                onSubmitted: (_) => _nameDone(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: PNPrimaryCircle(icon: PNGlyph.arrowUp, label: 'Next', onTap: ok ? _nameDone : null),
            ),
          ],
        ),
      ),
    );
  }

  /// The mobile number: 11 digits, then Create.
  Widget _phonePanel(BuildContext context) {
    final c = context.pn.colors;
    final d = numberDigits(_phone.text);
    final ok = isMobileNumber(d);
    return FlowPanel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PNNativeGlass(
            height: 56,
            child: Row(
              children: [
                const SizedBox(width: 16),
                Expanded(
                  child: TextField(
                    key: const ValueKey('phone'),
                    controller: _phone,
                    autofocus: true,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.done,
                    style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17),
                    cursorColor: transferMatch,
                    decoration: InputDecoration.collapsed(
                      hintText: 'Mobile number',
                      hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 16),
                    ),
                    onSubmitted: (_) => _create(),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: PNPrimaryCircle(icon: PNGlyph.arrowUp, label: 'Create Benny', onTap: ok ? _create : null),
                ),
              ],
            ),
          ),
          if (d.isNotEmpty && !ok)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Mobile numbers are 11 digits (${d.length.clamp(0, 11)}/11)',
                style: PNTypography.caption2.copyWith(color: c.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}
