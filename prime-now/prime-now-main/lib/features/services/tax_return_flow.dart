import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../onboarding/onboarding_ui.dart';
import '../transfer/flow_ui.dart';
import '../upgrade/upgrade_data.dart' show ProofFile;
import '../upgrade/upgrade_screen.dart' show ProofFileRow, ProofPicker, UploadButton, pickProof;
import 'services_data.dart';
import 'services_ui.dart';
import '../../brand/brand_config.dart';

/// Opens Upload Tax Return full screen (from Account Services, or Savings'
/// "Upload tax return"); ✕ goes back.
Future<void> openTaxReturn(BuildContext context, {required AccountServices services, ProofPicker? pick}) =>
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        transitionDuration: PNMotion.sheetIn,
        reverseTransitionDuration: PNMotion.base,
        pageBuilder: (_, a, _) => SlideTransition(
          position: Tween(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
          child: ObPage(
            child: TaxReturnFlow(services: services, pick: pick),
          ),
        ),
      ),
    );

enum _Q { tin, year, slip, done }

/// The TIN first (locked from the bank's record, or asked), then which
/// income year, then the acknowledgement slip, Submit, and "Return
/// submitted".
class TaxReturnFlow extends StatefulWidget {
  const TaxReturnFlow({super.key, required this.services, this.pick});
  final AccountServices services;

  /// Null: the phone's pickers.
  final ProofPicker? pick;

  @override
  State<TaxReturnFlow> createState() => _TaxReturnFlowState();
}

class _TaxReturnFlowState extends State<TaxReturnFlow> {
  AccountServices get _s => widget.services;

  /// Typed in when the bank has no TIN.
  String? _tin;
  String? _year;
  ProofFile? _file;
  bool _submitted = false;
  String? _landed;

  _Q get _next {
    if (_submitted) return _Q.done;
    if (!_s.tinOnFile && _tin == null) return _Q.tin;
    if (_year == null) return _Q.year;
    return _Q.slip;
  }

  String _spaced(String d) => d.replaceAllMapped(RegExp(r'(\d{4})(?=\d)'), (m) => '${m[1]} ');

  void _answer(String pin, VoidCallback f) => setState(() {
    f();
    _landed = pin;
  });

  Future<void> _upload() async {
    final f = await pickProof(context, photoName: 'Acknowledgement slip photo', pick: widget.pick);
    if (f == null || !mounted) return;
    HapticFeedback.lightImpact();
    setState(() => _file = f);
  }

  void _submit() {
    _s.submitReturn(_year!, typedTin: _tin);
    HapticFeedback.mediumImpact();
    setState(() => _submitted = true);
  }

  List<Widget> _pins() {
    Widget pin(String id, PNGlyph g, String label, String value, {String? detail, VoidCallback? onEdit}) => Padding(
      key: ValueKey(('pin', id)),
      padding: const EdgeInsets.only(bottom: 6),
      child: LandingPin(
        landed: _landed == id,
        child: PinnedCard(
          label: label,
          leading: pinGlyph(g),
          value: value,
          detail: detail,
          locked: onEdit == null,
          onEdit: onEdit,
        ),
      ),
    );
    return [
      if (_s.tinOnFile)
        pin('tin', PNGlyph.fileText, 'TIN', _s.tinLabel, detail: 'From your ${Brand.bank} record')
      else if (_tin != null)
        pin('tin', PNGlyph.fileText, 'TIN', _spaced(_tin!), onEdit: () => setState(() => _tin = null)),
      if (_year != null)
        pin(
          'year',
          PNGlyph.calendar,
          'Income year',
          _year!,
          detail: returnYears.firstWhere((y) => y.$1 == _year).$2,
          onEdit: () => setState(() {
            _year = null;
            _landed = null;
          }),
        ),
    ];
  }

  List<Widget> _question() => switch (_next) {
    _Q.tin => const [
      FlowQuestion(
        key: ValueKey('q-tin'),
        title: 'What’s your TIN?',
        subtitle: 'The 12-digit number on your e-TIN certificate.',
      ),
    ],
    _Q.year => [
      PickQuestion<String>(
        key: const ValueKey('q-year'),
        title: 'Which year’s return is it?',
        subtitle: 'The income year runs July to June. Returns are due by 30 November.',
        items: [for (final (y, line) in returnYears) (value: y, title: y, line: line, tag: null)],
        onPick: (y) => _answer('year', () => _year = y),
      ),
    ],
    _Q.slip => [
      const FlowQuestion(
        key: ValueKey('q-slip'),
        title: 'Add your acknowledgement slip',
        subtitle: 'The receipt you got after filing. It’s also called the PSR.',
      ),
      const SizedBox(height: 14),
      _SlipCard(file: _file, onUpload: _upload, onRemove: () => setState(() => _file = null)),
      const ServiceNote('Filed online? Download it from etaxnbr.gov.bd under “My returns”.', glyph: PNGlyph.globe),
    ],
    _Q.done => const [],
  };

  Widget? get _dock => switch (_next) {
    _Q.tin => ObField(
      key: const ValueKey('tin-field'),
      hint: '12-digit TIN',
      initial: '',
      keyboard: TextInputType.number,
      formatters: const [DigitsFormatter(12)],
      valid: (v) => v.length == 12,
      onSubmit: (v) => _answer('tin', () => _tin = v),
    ),
    _Q.slip => ObDock(primary: 'Submit', onPrimary: _file == null ? null : _submit),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    if (_next == _Q.done) {
      return ObMoment(
        top: const ObCheck(),
        title: 'Return',
        accent: 'submitted',
        text: 'We’ll check your $_year slip within 2 working days and let you know.',
        button: 'Done',
        onButton: () => Navigator.of(context).maybePop(),
      );
    }
    return Column(
      children: [
        FlowHeader(title: 'Upload', accent: ' Tax Return', onClose: () => Navigator.of(context).maybePop()),
        Expanded(
          child: ObConversation(
            stepKey: _next,
            dock: _dock,
            children: [..._pins(), const SizedBox(height: 8), ..._question()],
          ),
        ),
      ],
    );
  }
}

/// "Acknowledgement slip": what it shows, then the dashed upload button, or
/// the file with ✕ to remove it.
class _SlipCard extends StatelessWidget {
  const _SlipCard({required this.file, required this.onUpload, required this.onRemove});
  final ProofFile? file;
  final VoidCallback onUpload;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return SpringIn(
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: c.isDark
                ? const [Color(0x2EFFFFFF), Color(0x268E6CF5)]
                : const [Color(0xD9FFFFFF), Color(0xB3EEE8FD)],
          ),
          border: Border.all(color: c.isDark ? const Color(0x3DFFFFFF) : context.pn.colors.accent.withAlpha(0x29)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Acknowledgement slip', style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
            const SizedBox(height: 2),
            Text(
              'Shows your name, TIN, the year and the return’s serial number.',
              style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            if (file == null) ...[
              UploadButton(label: 'Upload the slip', onTap: onUpload),
              const SizedBox(height: 8),
              Text('PDF, JPG or PNG, up to 5 MB.', style: PNTypography.caption2.copyWith(color: c.textSecondary)),
            ] else
              ProofFileRow(file: file!, onRemove: onRemove),
          ],
        ),
      ),
    );
  }
}
