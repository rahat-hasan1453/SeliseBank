import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../transfer/flow_ui.dart';
import 'address_sheet.dart' show SheetInput, sheetMaxHeight;
import 'onboarding_data.dart';
import 'onboarding_ui.dart';

/// "Nominee n": one question at a time, each answer pinning inside the sheet.
/// Full name, relationship, date of birth, NID (or birth certificate under
/// 18), a photo; under 18, the guardian's name, relationship and NID; then
/// "Add `Name` as your nominee?". Closing midway adds no one.
///
/// With [editing], the same sheet holds an added nominee's details: tap one to
/// ask it again, then Save changes, or Remove nominee (after a confirm).
/// [others] is how many nominees there are besides this one.
///
/// Nominee Management also uses it: [title] in place of "Nominee n";
/// [canRemove] false hides Remove; [needsOne] for an account's nominees (the
/// last one can't be removed); [candidates], people already on other
/// accounts, asked first ("Who's your nominee?").
Future<NomineeResult?> showNomineeSheet(
  BuildContext context, {
  required int number,
  required DateTime today,
  Nominee? editing,
  int others = 0,
  String? title,
  bool canRemove = true,
  bool needsOne = false,
  List<NomineeCandidate> candidates = const [],
}) => showGlassSheet<NomineeResult>(
  context,
  builder: (_) => NomineeSheet(
    number: number,
    today: today,
    editing: editing,
    others: others,
    title: title,
    canRemove: canRemove,
    needsOne: needsOne,
    candidates: candidates,
  ),
);

/// What the sheet ended with: the nominee as added or changed, or removed.
/// [existing]: the index of the candidate picked (their details as they are).
typedef NomineeResult = ({Nominee? nominee, bool removed, int? existing});

/// Someone already a nominee elsewhere, and where ("Fixed DPS and Flexi DPS").
typedef NomineeCandidate = ({Nominee person, String accounts});

enum _Q { who, name, relation, dob, id, photo, gName, gRelation, gNid, save }

class NomineeSheet extends StatefulWidget {
  const NomineeSheet({
    super.key,
    required this.number,
    required this.today,
    this.editing,
    this.others = 0,
    this.title,
    this.canRemove = true,
    this.needsOne = false,
    this.candidates = const [],
  });
  final int number;
  final DateTime today;
  final Nominee? editing;
  final int others;
  final String? title;
  final bool canRemove;
  final bool needsOne;
  final List<NomineeCandidate> candidates;

  @override
  State<NomineeSheet> createState() => _NomineeSheetState();
}

class _NomineeSheetState extends State<NomineeSheet> {
  String? _name, _relation, _id, _gName, _gRelation, _gNid;
  DateTime? _dob;
  bool _photo = false;

  /// What's typed for the question being asked, kept per question.
  final _drafts = <_Q, String>{};
  final _text = TextEditingController();

  /// Under 18 before the date of birth was reopened.
  bool _wasMinor = false;

  /// "Who's your nominee?": a candidate picked, or someone new.
  int? _picked;
  bool _someoneNew = false;

  bool get _asksWho => widget.candidates.isNotEmpty && widget.editing == null;

  @override
  void initState() {
    super.initState();
    if (widget.editing case final n?) {
      _name = n.name;
      _relation = n.relation;
      _dob = n.dob;
      _id = n.idNumber;
      _photo = n.photo;
      _gName = n.guardianName;
      _gRelation = n.guardianRelation;
      _gNid = n.guardianNid;
    }
    _text.addListener(() => setState(() => _drafts[_q] = _text.text));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _minor => _dob != null && isMinor(_dob!, widget.today);
  String get _first => _name == null ? '' : firstName(_name!);

  _Q get _q => _asksWho && _picked == null && !_someoneNew
      ? _Q.who
      : _name == null
      ? _Q.name
      : _relation == null
      ? _Q.relation
      : _dob == null
      ? _Q.dob
      : _id == null
      ? _Q.id
      : !_photo
      ? _Q.photo
      : _minor && _gName == null
      ? _Q.gName
      : _minor && _gRelation == null
      ? _Q.gRelation
      : _minor && _gNid == null
      ? _Q.gNid
      : _Q.save;

  void _show() {
    final q = _q;
    _text.value = TextEditingValue(text: _drafts[q] ?? '');
  }

  void _set(VoidCallback f) {
    setState(f);
    _show();
  }

  String get _digits => _text.text.replaceAll(RegExp(r'\D'), '');

  bool get _ok => switch (_q) {
    _Q.name || _Q.gName => _text.text.trim().length > 2,
    _Q.dob => parseDob(_digits, widget.today) != null,
    _Q.id || _Q.gNid => _digits.length >= 10,
    _ => false,
  };

  void _submit() {
    if (!_ok) return;
    final v = _text.text.trim();
    _set(() {
      switch (_q) {
        case _Q.name:
          _name = v;
        case _Q.dob:
          _dob = parseDob(_digits, widget.today);
          // Crossing 18 changes the document and whether there's a guardian.
          if (_minor != _wasMinor) {
            _id = null;
            _drafts.remove(_Q.id);
            _gName = _gRelation = _gNid = null;
          }
        case _Q.id:
          _id = v;
        case _Q.gName:
          _gName = v;
        case _Q.gNid:
          _gNid = v;
        default:
      }
    });
  }

  /// "Who's your nominee?" answered: someone already a nominee (their details
  /// as they are) or someone new (every question).
  void _pickWho(int i) => _set(() {
    if (i < 0) {
      _someoneNew = true;
      return;
    }
    final p = widget.candidates[i].person;
    _picked = i;
    _name = p.name;
    _relation = p.relation;
    _dob = p.dob;
    _id = p.idNumber;
    _photo = p.photo;
    _gName = p.guardianName;
    _gRelation = p.guardianRelation;
    _gNid = p.guardianNid;
  });

  /// Reopen a pinned answer. A date of birth that crosses 18 asks the
  /// document again, and adds or drops the guardian.
  void _reopen(_Q q) => _set(() {
    switch (q) {
      case _Q.name:
        _drafts[q] = _name!;
        _name = null;
      case _Q.relation:
        _relation = null;
      case _Q.dob:
        _drafts[q] = _dobDigits(_dob!);
        _wasMinor = _minor;
        _dob = null;
      case _Q.id:
        _drafts[q] = _id!;
        _id = null;
      case _Q.photo:
        _photo = false;
      case _Q.gName:
        _drafts[q] = _gName!;
        _gName = null;
      case _Q.gRelation:
        _gRelation = null;
      case _Q.gNid:
        _drafts[q] = _gNid!;
        _gNid = null;
      case _Q.save || _Q.who:
    }
  });

  static String _dobDigits(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')} ${d.month.toString().padLeft(2, '0')} ${d.year}';

  void _save() {
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop((
      removed: false,
      existing: _picked,
      nominee: Nominee(
        name: _name!,
        relation: _relation!,
        dob: _dob!,
        idNumber: _id!,
        guardianName: _minor ? _gName : null,
        guardianRelation: _minor ? _gRelation : null,
        guardianNid: _minor ? _gNid : null,
      ),
    ));
  }

  String get _removeMessage => !widget.needsOne
      ? (widget.others >= 2
            ? 'The other nominees’ shares will be reset to equal. You can change them after.'
            : 'You can add them again later.')
      : widget.others >= 2
      ? 'The other nominees’ shares will be reset to equal. You can change them after.'
      : widget.others == 1
      ? 'The other nominee will get 100%.'
      : 'This account needs at least one nominee.';

  Future<void> _remove() async {
    // An account's last nominee stays: Cancel only.
    final last = widget.needsOne && widget.others == 0;
    final yes = await showPNAlert(
      context,
      title: 'Remove $_first?',
      message: _removeMessage,
      confirmLabel: last ? null : 'Remove',
      destructive: true,
    );
    if (yes == true && mounted) Navigator.of(context).pop((nominee: null, removed: true, existing: null));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final q = _q;
    final initials = _name == null
        ? ''
        : _name!.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join();
    final picked = _picked == null ? null : widget.candidates[_picked!];
    final pins = <Widget>[
      if (picked != null)
        PinnedCard(
          key: const ValueKey('n-picked'),
          label: 'Nominee',
          leading: _Initials(initials),
          value: _name!,
          detail: '$_relation · already on your ${picked.accounts}',
          locked: true,
          onEdit: null,
        )
      else if (_name != null)
        PinnedCard(
          key: const ValueKey('n-name'),
          label: 'Name',
          leading: pinGlyph(PNGlyph.user),
          value: _name!,
          onEdit: () => _reopen(_Q.name),
        ),
      if (_relation != null)
        PinnedCard(
          key: const ValueKey('n-rel'),
          label: 'Relationship',
          leading: pinGlyph(PNGlyph.users),
          value: _relation!,
          onEdit: () => _reopen(_Q.relation),
        ),
      if (_dob != null)
        PinnedCard(
          key: const ValueKey('n-dob'),
          label: 'Date of birth',
          leading: pinGlyph(PNGlyph.calendar),
          value: showDate(_dob!),
          detail: _minor ? 'Under 18 · needs a guardian' : null,
          onEdit: () => _reopen(_Q.dob),
        ),
      if (_id != null)
        PinnedCard(
          key: const ValueKey('n-id'),
          label: _minor ? 'Birth certificate' : 'NID number',
          leading: pinGlyph(PNGlyph.idCard),
          value: _id!,
          onEdit: () => _reopen(_Q.id),
        ),
      if (_photo)
        PinnedCard(
          key: const ValueKey('n-photo'),
          label: 'Photo',
          leading: _Initials(initials),
          value: 'Added',
          onEdit: () => _reopen(_Q.photo),
        ),
    ];
    final guardian = <Widget>[
      if (_gName != null)
        PinnedCard(
          key: const ValueKey('g-name'),
          label: 'Name',
          leading: pinGlyph(PNGlyph.user),
          value: _gName!,
          onEdit: () => _reopen(_Q.gName),
        ),
      if (_gRelation != null)
        PinnedCard(
          key: const ValueKey('g-rel'),
          label: 'Relationship to $_first',
          leading: pinGlyph(PNGlyph.users),
          value: _gRelation!,
          onEdit: () => _reopen(_Q.gRelation),
        ),
      if (_gNid != null)
        PinnedCard(
          key: const ValueKey('g-nid'),
          label: 'NID number',
          leading: pinGlyph(PNGlyph.hash),
          value: _gNid!,
          onEdit: () => _reopen(_Q.gNid),
        ),
    ];
    // A picked candidate is one locked pin, guardian and all.
    final inGuardian = _minor && _photo && picked == null;
    final question = switch (q) {
      _Q.who => 'Who’s your nominee?',
      _Q.name => 'What’s their full name?',
      _Q.relation => 'How is $_first related to you?',
      _Q.dob => '$_first’s date of birth?',
      _Q.id => _minor ? '$_first’s birth certificate number?' : '$_first’s NID number?',
      _Q.photo => 'A photo of $_first',
      _Q.gName => '$_first is under 18. Who’s their guardian?',
      _Q.gRelation => 'How is the guardian related to $_first?',
      _Q.gNid => 'The guardian’s NID number?',
      _Q.save => widget.editing != null ? '$_first’s details' : 'Add $_first as your nominee?',
    };
    Widget field(String hint, {TextInputType keyboard = TextInputType.text, List<TextInputFormatter> f = const []}) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetInput(
              key: ValueKey('nq-$q'),
              fieldKey: const ValueKey('nominee-field'),
              controller: _text,
              hint: hint,
              autofocus: true,
              keyboard: keyboard,
              formatters: f,
              onSubmitted: _submit,
            ),
            const SizedBox(height: 10),
            PNButton(label: 'Continue', onPressed: _ok ? _submit : null, expand: true),
          ],
        );
    final control = switch (q) {
      _Q.who => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Someone who’s already a nominee on another account, or someone new.',
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 12),
          ChoiceList<int>(
            key: const ValueKey('n-who-q'),
            items: [
              for (final (i, x) in widget.candidates.indexed)
                (
                  value: i,
                  title: x.person.name,
                  line: '${x.person.relation} · on your ${x.accounts}',
                  tag: null,
                ),
              (value: -1, title: 'Someone new', line: 'Name, relationship, date of birth, NID and a photo', tag: null),
            ],
            onPick: _pickWho,
          ),
        ],
      ),
      _Q.name => field('As on their NID'),
      _Q.relation => ChoiceList<String>(
        key: const ValueKey('n-rel-q'),
        items: [for (final r in nomineeRelations) choice(r)],
        onPick: (v) => _set(() => _relation = v),
      ),
      _Q.dob => field('DD MM YYYY', keyboard: TextInputType.number, f: const [DobFormatter()]),
      _Q.id => field(
        _minor ? 'Birth certificate number' : 'NID number',
        keyboard: TextInputType.number,
        f: const [DigitsFormatter(17)],
      ),
      _Q.photo => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('A clear photo of their face.', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: PNButton(
                  label: 'Take a photo',
                  icon: PNGlyph.camera,
                  expand: true,
                  onPressed: () => _set(() => _photo = true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FlowChip(
                  label: 'Choose a photo',
                  icon: PNGlyph.image,
                  height: 46,
                  onTap: () => _set(() => _photo = true),
                ),
              ),
            ],
          ),
        ],
      ),
      _Q.gName => field('Guardian’s full name'),
      _Q.gRelation => ChoiceList<String>(
        key: const ValueKey('g-rel-q'),
        items: [for (final r in guardianRelations) choice(r)],
        onPick: (v) => _set(() => _gRelation = v),
      ),
      _Q.gNid => field('NID number', keyboard: TextInputType.number, f: const [DigitsFormatter(17)]),
      _Q.save when widget.editing != null => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Tap any detail to change it.', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
          const SizedBox(height: 12),
          ObPrimaryButton(label: 'Save changes', onTap: _save),
          if (widget.canRemove) PNTextButton(label: 'Remove nominee', color: c.danger, onTap: _remove),
        ],
      ),
      _Q.save when picked != null => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Their details are already with us, so there’s nothing to fill in.',
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 12),
          ObPrimaryButton(label: 'Add nominee', onTap: _save),
        ],
      ),
      _Q.save => ObPrimaryButton(label: 'Add nominee', onTap: _save),
    };
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: sheetMaxHeight(context)),
      child: SingleChildScrollView(
        reverse: true,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.title ?? 'Nominee ${widget.number}',
              style: PNTypography.titleL.copyWith(color: c.textPrimary),
            ),
            const SizedBox(height: 10),
            for (final p in pins) Padding(padding: const EdgeInsets.only(bottom: 6), child: p),
            if (inGuardian) ...[
              ObLabel('$_first’s guardian'),
              for (final p in guardian) Padding(padding: const EdgeInsets.only(bottom: 6), child: p),
            ],
            const SizedBox(height: 8),
            SpringIn(
              key: ValueKey('nq-title-$q'),
              child: Text(
                question,
                style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 20, height: 1.25),
              ),
            ),
            const SizedBox(height: 12),
            KeyedSubtree(key: ValueKey('nq-control-$q'), child: control),
          ],
        ),
      ),
    );
  }
}

/// The photo's stand-in: initials on a lilac tile.
class _Initials extends StatelessWidget {
  const _Initials(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(color: const Color(0xFFB9A7FF), borderRadius: BorderRadius.circular(9)),
      child: Center(
        child: Text(text, style: PNTypography.caption3Semi.copyWith(color: PNPalette.ink, fontSize: 10)),
      ),
    ),
  );
}
