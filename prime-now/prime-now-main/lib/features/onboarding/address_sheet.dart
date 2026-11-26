import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import 'onboarding_data.dart';

/// Picks an address step by step, never as one typed field: division,
/// district, upazila or thana, post office (with its code), then road or
/// village and house or holding, typed. Each list has a search; the choices
/// so far show as green chips, and tapping one goes back to that level.
/// Returns null when closed before "Save address": nothing is answered.
/// [reject] can refuse the finished address (it says why, in red, on the
/// last step): My Profile's "That's already your communication address."
Future<BdAddress?> showAddressSheet(
  BuildContext context, {
  required String title,
  String? Function(BdAddress)? reject,
}) => showGlassSheet<BdAddress>(
  context,
  builder: (_) => AddressPicker(title: title, reject: reject),
);

class AddressPicker extends StatefulWidget {
  const AddressPicker({super.key, required this.title, this.reject});
  final String title;
  final String? Function(BdAddress)? reject;

  @override
  State<AddressPicker> createState() => _AddressPickerState();
}

class _AddressPickerState extends State<AddressPicker> {
  int _level = 0;
  String? _division, _district, _thana;
  (String, String)? _po;
  String _road = '', _house = '';

  /// Why [AddressPicker.reject] refused the address, until it's edited.
  String? _refused;
  final _query = TextEditingController();
  late final _typed = TextEditingController();

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
    _typed.addListener(() => setState(() => _refused = null));
  }

  @override
  void dispose() {
    _query.dispose();
    _typed.dispose();
    super.dispose();
  }

  List<String> get _options => switch (_level) {
    0 => divisions,
    1 => districtsOf(_division!),
    2 => thanasOf(_district!),
    3 => [for (final (n, code) in postOfficesOf(_thana!)) '$n · $code'],
    _ => const [],
  };

  void _pick(String v) {
    setState(() {
      switch (_level) {
        case 0:
          _division = v;
        case 1:
          _district = v;
        case 2:
          _thana = v;
        case 3:
          final parts = v.split(' · ');
          _po = (parts.first, parts.last);
      }
      _level++;
      _query.clear();
      if (_level == 4) _typed.text = _road;
    });
  }

  /// Back to a level: it and everything after it are cleared.
  void _back(int level) {
    setState(() {
      _refused = null;
      _level = level;
      if (level <= 0) _division = null;
      if (level <= 1) _district = null;
      if (level <= 2) _thana = null;
      if (level <= 3) _po = null;
      _query.clear();
    });
  }

  void _next() {
    final v = _typed.text.trim();
    if (v.length < 2) return;
    if (_level == 4) {
      setState(() {
        _road = v;
        _level = 5;
        _typed.text = _house;
      });
      return;
    }
    _house = v;
    final address = BdAddress(
      division: _division!,
      district: _district!,
      thana: _thana!,
      postOffice: _po!.$1,
      postCode: _po!.$2,
      road: _road,
      house: _house,
    );
    final why = widget.reject?.call(address);
    if (why != null) {
      HapticFeedback.heavyImpact();
      setState(() => _refused = why);
      return;
    }
    Navigator.of(context).pop(address);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final typed = _level >= 4;
    final crumbs = [_division, _district, _thana, if (_po case (final n, final code)) '$n · $code'];
    final q = _query.text.trim().toLowerCase();
    final opts = _options.where((o) => q.isEmpty || o.toLowerCase().contains(q)).toList();
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: sheetMaxHeight(context)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: PNTypography.titleL.copyWith(color: c.textPrimary)),
          const SizedBox(height: 2),
          Text(
            '${addressLevels[_level]} · ${_level + 1} of ${addressLevels.length}',
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
          if (crumbs.any((x) => x != null)) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final (k, v) in crumbs.indexed)
                  if (v != null) _Crumb(label: v, onTap: () => _back(k)),
              ],
            ),
          ],
          const SizedBox(height: 10),
          if (typed) ...[
            _Input(
              key: ValueKey('addr-typed-$_level'),
              controller: _typed,
              label: addressLevels[_level],
              hint: _level == 4 ? 'e.g. Road 5, Block C' : 'e.g. House 12/A',
              autofocus: true,
              onSubmitted: _next,
              edge: _refused == null ? null : c.danger,
            ),
            if (_refused != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
                child: Text(_refused!, style: PNTypography.caption1.copyWith(color: c.danger, fontSize: 12.5)),
              ),
            const SizedBox(height: 10),
            PNButton(
              label: _level == 5 ? 'Save address' : 'Continue',
              onPressed: _typed.text.trim().length > 1 ? _next : null,
              expand: true,
            ),
          ] else ...[
            _Input(
              key: ValueKey('addr-search-$_level'),
              controller: _query,
              hint: 'Search ${addressLevels[_level].toLowerCase()}',
              search: true,
            ),
            const SizedBox(height: 6),
            Flexible(
              child: opts.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'No match',
                        textAlign: TextAlign.center,
                        style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                      ),
                    )
                  : ListView(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      children: [
                        for (final o in opts)
                          PNPressable(
                            onTap: () => _pick(o),
                            scale: .99,
                            semanticLabel: o,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                              decoration: BoxDecoration(
                                border: Border(bottom: BorderSide(color: c.textPrimary.withValues(alpha: .08))),
                              ),
                              child: Text(o, style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 15)),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Crumb extends StatelessWidget {
  const _Crumb({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = context.pn.colors.accentWord;
    return PNPressable(
      onTap: onTap,
      scale: .95,
      semanticLabel: '$label, change',
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(15),
          color: g.withValues(alpha: .14),
          border: Border.all(color: g.withValues(alpha: .45)),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(label, style: PNTypography.caption1Semi.copyWith(color: g)),
        ),
      ),
    );
  }
}

/// A glass pill field inside a sheet: a small label or a search glyph first.
class _Input extends StatelessWidget {
  const _Input({
    super.key,
    required this.controller,
    required this.hint,
    this.label,
    this.search = false,
    this.autofocus = false,
    this.onSubmitted,
    this.edge,
  });
  final TextEditingController controller;
  final String hint;
  final String? label;
  final bool search;
  final bool autofocus;
  final VoidCallback? onSubmitted;
  final Color? edge;

  @override
  Widget build(BuildContext context) => SheetInput(
    controller: controller,
    hint: hint,
    label: label,
    leading: search ? PNGlyph.search : null,
    autofocus: autofocus,
    onSubmitted: onSubmitted,
    edge: edge,
  );
}

/// The most a glass sheet's content can take: the screen less the keyboard,
/// the safe areas and the sheet's own grabber and padding.
double sheetMaxHeight(BuildContext context) {
  final mq = MediaQuery.of(context);
  return (mq.size.height - mq.viewInsets.bottom - mq.padding.top - mq.padding.bottom - 110).clamp(260, 900);
}

/// A 54pt glass pill field for use inside sheets.
class SheetInput extends StatelessWidget {
  const SheetInput({
    super.key,
    required this.controller,
    required this.hint,
    this.label,
    this.leading,
    this.autofocus = false,
    this.onSubmitted,
    this.keyboard = TextInputType.text,
    this.formatters = const [],
    this.fieldKey,
    this.edge,
    this.autofill,
  });
  final TextEditingController controller;
  final String hint;
  final String? label;
  final PNGlyph? leading;
  final bool autofocus;
  final VoidCallback? onSubmitted;
  final TextInputType keyboard;
  final List<TextInputFormatter> formatters;
  final Key? fieldKey;

  /// The edge's colour in place of the glass rim: green for a new value
  /// (My Profile's change cards), red for one that's wrong.
  final Color? edge;
  final Iterable<String>? autofill;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return AnimatedContainer(
      duration: PNMotion.fast,
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(27),
        color: Colors.white.withValues(alpha: c.isDark ? .1 : .55),
        border: Border.all(
          color: edge?.withValues(alpha: .6) ?? Colors.white.withValues(alpha: c.isDark ? .22 : .7),
          width: edge == null ? 1 : 1.4,
        ),
      ),
      child: Row(
        children: [
          if (leading != null) ...[PNIcon(leading!, size: 17, color: c.textSecondary), const SizedBox(width: 10)],
          if (label != null) ...[
            Text(label!, style: PNTypography.caption2.copyWith(color: c.textSecondary)),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: TextField(
              key: fieldKey,
              controller: controller,
              autofocus: autofocus,
              keyboardType: keyboard,
              inputFormatters: formatters,
              autofillHints: autofill,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.done,
              style: PNTypography.body.copyWith(color: c.textPrimary, fontSize: 16),
              decoration: InputDecoration.collapsed(
                hintText: hint,
                hintStyle: PNTypography.body.copyWith(color: c.textSecondary, fontSize: 15),
              ),
              onSubmitted: (_) => onSubmitted?.call(),
            ),
          ),
        ],
      ),
    );
  }
}
