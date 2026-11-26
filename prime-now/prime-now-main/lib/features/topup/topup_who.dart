import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show GlassCircleButton, showGlassSheet;
import '../transfer/bank_data.dart' show BankInfo;
import '../transfer/bank_step.dart' show BankLogo;
import '../transfer/who_step.dart' show MatchHighlight, NewEntryRow, TransferLabel, transferMatch;
import '../contacts/benny_pickers.dart';
import '../contacts/bennys_ui.dart' show BennyPickRow, StarMark;
import '../contacts/contacts_data.dart';
import '../transfer/flow_ui.dart' show FlowEmptyLine;
import 'topup_data.dart';

/// A Benny's top-up number as Top Up's person.
TopUpPerson bennyTopUp(Contact c, ContactAccount a) => TopUpPerson(
  name: c.name,
  number: a.number,
  color: c.color,
  operator: Operator.values.where((o) => o.label == a.title).firstOrNull,
  type: ConnType.values.where((t) => t.label == a.type).firstOrNull,
);

/// An operator's logo: content on a white plate (monogram for now).
class OperatorLogo extends StatelessWidget {
  const OperatorLogo(this.operator, {super.key, required this.size});
  final Operator operator;
  final double size;

  @override
  Widget build(BuildContext context) => BankLogo(
    bank: BankInfo(operator.mark, short: operator.mark),
    size: size,
  );
}

/// A person's pastel initials (or "ME").
class PersonAvatar extends StatelessWidget {
  const PersonAvatar(this.person, {super.key, required this.size});
  final TopUpPerson person;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: person.color,
      border: Border.all(color: Colors.white.withValues(alpha: .55), width: 2),
    ),
    child: Text(
      person.initials,
      style: PNTypography.bodySemi.copyWith(color: PNPalette.ink, fontSize: size * .3),
    ),
  );
}

/// "Who are you topping up?": your number and favourites, recent numbers,
/// contacts, over one field docked at the bottom. Letters search people;
/// digits are a mobile number (a counter until 11, then "Top up this number"
/// with the operator detected from its prefix).
class TopUpWho extends StatefulWidget {
  const TopUpWho({
    super.key,
    required this.favorites,
    required this.recent,
    required this.onPick,
    required this.onNumber,
    this.contacts = const MockContacts(),
    this.autofocus = false,
    this.newMode = false,
    this.onNewMode,
  });

  /// "+": the New number page (its own header ‹, field and options).
  final bool newMode;
  final ValueChanged<bool>? onNewMode;

  /// The field focused (the widget's "Any number").
  final bool autofocus;
  final List<TopUpPerson> favorites;
  final List<TopUpPerson> recent;
  final ValueChanged<TopUpPerson> onPick;
  final ValueChanged<String> onNumber;
  final ContactsSource contacts;

  @override
  State<TopUpWho> createState() => _TopUpWhoState();
}

class _TopUpWhoState extends State<TopUpWho> {
  final _text = TextEditingController();
  List<TopUpPerson>? _contacts; // null until allowed

  bool get _newMode => widget.newMode;

  Future<void> _topUpBenny(Contact c) async {
    final a = await pickBennyWay(context, c, BennyUse.topup);
    if (a == null || !mounted) return;
    _pick(bennyTopUp(c, a));
  }

  @override
  void didUpdateWidget(TopUpWho old) {
    super.didUpdateWidget(old);
    if (!old.newMode && widget.newMode && !_digits) _text.clear();
  }

  Future<void> _allBennys() async {
    final p = await showAllBennys(context, BennyUse.topup);
    if (p != null && mounted) await _topUpBenny(p);
  }

  /// The round +: a complete number goes on; otherwise the field is for a new number.
  void _newNumber() {
    HapticFeedback.selectionClick();
    if (_digits && detectOperator(_number) != null) return widget.onNumber(_number);
    if (!_digits) _text.clear();
    widget.onNewMode?.call(true);
  }

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String get _q => _text.text.trim();
  bool get _digits => _q.isNotEmpty && RegExp(r'^[\d\s+-]+$').hasMatch(_q);
  String get _number => normalizeMobile(_q);

  /// The contacts button: pick someone from the phone book.
  Future<void> _pickContact() async {
    final all = _contacts ?? (await widget.contacts.requestAccess() ? await widget.contacts.all() : null);
    if (all == null || !mounted) return;
    setState(() => _contacts = all);
    final picked = await showGlassSheet<TopUpPerson>(
      context,
      tall: true,
      builder: (ctx) {
        final c = ctx.pn.colors;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Phone contacts', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [for (final p in all) _PersonRow(person: p, onTap: () => Navigator.of(ctx).pop(p))],
              ),
            ),
          ],
        );
      },
    );
    if (picked != null) widget.onPick(picked);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final searching = _q.isNotEmpty;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(PNSpace.edge, 8, PNSpace.edge, 16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              AnimatedSize(
                duration: PNMotion.base,
                curve: PNMotion.press,
                alignment: Alignment.topLeft,
                child: searching
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 18),
                        child: Text(
                          _newMode ? 'New number' : 'Who are you topping up?',
                          style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24, height: 1.2),
                        ),
                      ),
              ),
              if (_newMode && !searching)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    'Type the 11-digit mobile number below. We find the operator.',
                    style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13.5),
                  ),
                ),
              ...searching ? _results(context) : _idle(context),
            ],
          ),
        ),
        _field(context),
      ],
    );
  }

  List<Widget> _idle(BuildContext context) {
    if (_newMode) {
      return [
        NewEntryRow(
          glyph: PNGlyph.phone,
          title: 'Pick from phone contacts',
          line: 'Anyone in your phone book',
          onTap: _pickContact,
        ),
        NewEntryRow(
          glyph: PNGlyph.users,
          title: 'Pick from your Bennys',
          line: 'Already saved? Their numbers are ready',
          onTap: _allBennys,
        ),
      ];
    }
    final favs = favouritesFor(BennyUse.topup);
    return [
      const TransferLabel('Favorites'),
      BennyStrip(you: () => _pick(myNumber), people: favs, onPick: _topUpBenny),
      if (favs.isEmpty)
        const FlowEmptyLine(glyph: PNGlyph.star, text: 'Star Bennys you top up often to keep them here.'),
      const SizedBox(height: 8),
      SeeAllBennysRow(
        count: allFor(BennyUse.topup).length,
        onTap: _allBennys,
        label: 'All Bennys with a top-up number',
      ),
      const SizedBox(height: 16),
      const TransferLabel('Recent'),
      // Nobody topped up yet: say what will show here, as Transfer and Pay Bill do.
      if (widget.recent.isEmpty)
        const FlowEmptyLine(glyph: PNGlyph.phone, text: 'Numbers you top up will show up here.')
      else
        for (final p in widget.recent) _PersonRow(person: p, onTap: () => _pick(p)),
    ];
  }

  void _pick(TopUpPerson p) {
    HapticFeedback.selectionClick();
    widget.onPick(p);
  }

  List<Widget> _results(BuildContext context) {
    final c = context.pn.colors;
    final everyone = [myNumber, ...widget.recent, ...?_contacts];
    final people = _newMode ? <TopUpPerson>[] : matchPeople(everyone, _q);
    final bennys = _newMode || _digits ? <Contact>[] : matchContacts(allFor(BennyUse.topup), _q);
    final n = _number;
    final op = detectOperator(n);
    Widget note(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Text(text, style: PNTypography.caption1.copyWith(color: c.textSecondary)),
    );
    return [
      if (_digits && n.length < TopUpConfig.mobileLength) note('${n.length}/${TopUpConfig.mobileLength} digits'),
      if (_digits && n.length == TopUpConfig.mobileLength && op != null)
        _NumberCard(
          key: ValueKey(n),
          number: n,
          operator: op,
          onTap: () {
            HapticFeedback.selectionClick();
            widget.onNumber(n);
          },
        ),
      if (_digits && n.length >= TopUpConfig.mobileLength && op == null)
        note('That doesn’t look like a Bangladeshi mobile number.'),
      if (bennys.isNotEmpty) ...[
        const TransferLabel('Bennys'),
        for (final b in bennys)
          BennyPickRow(
            contact: b,
            line: usableLine(b, BennyUse.topup),
            onTap: () => _topUpBenny(b),
            trailing: b.favourite ? StarMark(on: true, size: 15) : null,
          ),
        const SizedBox(height: 14),
      ],
      if (people.isNotEmpty) ...[
        const TransferLabel('People'),
        for (final p in people) _PersonRow(person: p, query: _q, onTap: () => _pick(p)),
      ] else if (!_digits && bennys.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Text(
            'No one matches “$_q”.',
            textAlign: TextAlign.center,
            style: PNTypography.body.copyWith(color: c.textSecondary),
          ),
        ),
    ];
  }

  Widget _field(BuildContext context) {
    final c = context.pn.colors;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(10, 6, 10, keyboard ? 8 : MediaQuery.paddingOf(context).bottom + 6),
      child: Row(
        children: [
          Expanded(
            child: PNNativeGlass(
              height: 56,
              child: Row(
                children: [
                  const SizedBox(width: 16),
                  PNIcon(_newMode ? PNGlyph.phone : PNGlyph.search, size: 18, color: c.textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _text,
                      autofocus: widget.autofocus,
                      // iOS namePhonePad: letters, the phone pad one key away.
                      keyboardType: _newMode ? TextInputType.phone : TextInputType.name,
                      textInputAction: TextInputAction.search,
                      autocorrect: false,
                      enableSuggestions: false,
                      textCapitalization: TextCapitalization.none,
                      style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 17),
                      cursorColor: transferMatch,
                      // Native iOS edit menu: Paste and Scan Text (Live Text).
                      contextMenuBuilder: (context, state) => SystemContextMenu.isSupportedByField(state)
                          ? SystemContextMenu.editableText(editableTextState: state)
                          : AdaptiveTextSelectionToolbar.editableText(editableTextState: state),
                      decoration: InputDecoration.collapsed(
                        hintText: _newMode ? 'Mobile number' : 'Name or mobile number',
                        hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 16),
                      ),
                      onSubmitted: (_) {
                        if (detectOperator(_number) != null) widget.onNumber(_number);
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
                    // New number: one way forward, once it's a real mobile number.
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: PNPrimaryCircle(
                        icon: PNGlyph.arrowRight,
                        label: 'Continue',
                        onTap: _digits && detectOperator(_number) != null ? () => widget.onNumber(_number) : null,
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      // The phone book: asks the phone's permission the first time.
                      child: GlassCircleButton(
                        icon: PNGlyph.phone,
                        label: 'Phone contacts',
                        size: 40,
                        onTap: _pickContact,
                      ),
                    ),
                ],
              ),
            ),
          ),
          // New number: beside the search, not in it.
          if (!_newMode && widget.onNewMode != null) ...[
            const SizedBox(width: 8),
            PNPrimaryCircle(icon: PNGlyph.plus, label: 'New number', size: 52, onTap: _newNumber),
          ],
        ],
      ),
    );
  }
}

/// Avatar, name, operator badge + "01795 942968 · Prepaid", last amount.
class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.person, required this.onTap, this.query = ''});
  final TopUpPerson person;
  final VoidCallback onTap;
  final String query;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final p = person;
    final digits = RegExp(r'^[\d\s+-]+$').hasMatch(query);
    final small = PNTypography.caption2.copyWith(color: c.textSecondary);
    final op = p.operator ?? detectOperator(p.number);
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '${p.name}, ${formatMobile(p.number)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            PersonAvatar(p, size: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MatchHighlight(
                    p.name,
                    digits ? '' : query,
                    style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      if (op != null) ...[OperatorLogo(op, size: 16), const SizedBox(width: 6)],
                      Flexible(
                        child: MatchHighlight(
                          '${formatMobile(p.number)}${p.type == null ? '' : ' · ${p.type!.label}'}',
                          digits ? formatMobile(normalizeMobile(query)).replaceFirst(RegExp(r'^0'), '') : '',
                          style: small,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (p.lastAmount != null) Text('৳${p.lastAmount} · ${p.when}', style: small),
          ],
        ),
      ),
    );
  }
}

/// "Top up this number · 01845 223190 · [logo] Robi · detected ›". Purple glass.
class _NumberCard extends StatelessWidget {
  const _NumberCard({super.key, required this.number, required this.operator, required this.onTap});
  final String number;
  final Operator operator;
  final VoidCallback onTap;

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
        semanticLabel: 'Top up this number ${formatMobile(number)}, ${operator.label}',
        child: PNNativeGlass(
          radius: 20,
          tint: context.pn.colors.accent.withAlpha(0x59),
          interactive: true,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const PNGlassIcon(size: 42, child: PNIcon(PNGlyph.phone, size: 20, color: Colors.white)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Top up this number',
                        style: PNTypography.caption2Medium.copyWith(color: Colors.white.withValues(alpha: .8)),
                      ),
                      Text(
                        formatMobile(number),
                        style: PNTypography.bodySemi.copyWith(color: Colors.white, fontSize: 17, letterSpacing: .5),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          OperatorLogo(operator, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            operator.label,
                            style: PNTypography.caption2.copyWith(color: Colors.white.withValues(alpha: .85)),
                          ),
                          Text(' · detected', style: PNTypography.caption2Medium.copyWith(color: transferMatch)),
                        ],
                      ),
                    ],
                  ),
                ),
                Text('›', style: PNTypography.titleL.copyWith(color: transferMatch)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
