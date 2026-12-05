import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../brand/brand_config.dart';
import '../../../design_system/design_system.dart';
import '../../beneficiary/frost_bene_add_page.dart' show FrostAccountFound;
import '../../beneficiary/frost_bene_page.dart';
import '../qr_scanner.dart';
import 'frost_amount_step.dart' show FrostDashedChip, showFrostNoteSheet;
import 'frost_form.dart' show FrostWarn;
import 'frost_save_bene_sheet.dart';
import 'frost_transfer_data.dart';

/// Step 1 · "Whom are you sending to?" (Figma 07 / 08).
///
/// A search field (name or account number) with a QR button, Recent faces and
/// Saved beneficiaries. No match offers to add a new beneficiary (Figma 488:4517).
///
/// With [lookup] (NCC Bank accounts), a whole account number typed or scanned
/// is looked up instead: the holder's name comes back in the "Account found"
/// card, with the OPTIONAL Add note and Save beneficiary chips under it; the
/// page's Continue takes [found] on to How much?.
class FrostWhoStep extends StatefulWidget {
  const FrostWhoStep({
    super.key,
    required this.onPick,
    required this.onAdd,
    this.saved,
    this.recent,
    this.recentLabel = 'Recent',
    this.otherBanks = false,
    this.mobile = false,
    this.onManage,
    this.lookup = false,
    this.initialQuery = '',
    this.found,
    this.onFound,
    this.note = '',
    this.onNote,
    this.saveAs,
    this.onSaveAs,
  });

  /// "Manage" beneficiaries; the flow decides which tab and what happens after.
  final Future<void> Function()? onManage;

  final ValueChanged<FrostPerson> onPick;

  /// Other banks: their people, longer numbers, any bank's.
  final List<FrostPerson>? saved, recent;

  /// The faces row's heading ("Recent", or "Favourites" for NCC Bank accounts).
  final String recentLabel;

  List<FrostPerson> get savedList => saved ?? frostSaved;
  List<FrostPerson> get recentList => recent ?? frostRecent;
  final bool otherBanks;

  /// MFS: wallet (mobile) numbers, 11 digits.
  final bool mobile;

  /// "Add" a new beneficiary, with what was typed.
  final ValueChanged<String> onAdd;

  /// Look a whole own-bank number up (name auto-filled) instead of offering Add.
  final bool lookup;

  /// What the field starts with (coming back to this step).
  final String initialQuery;

  /// The account the typed number resolved to, if any; [onFound] reports it
  /// (null once the number no longer matches).
  final FrostPerson? found;
  final ValueChanged<FrostPerson?>? onFound;

  /// The optional note set on this step; [onNote] gets the new one.
  final String note;
  final ValueChanged<String>? onNote;

  /// Saving [found] as a beneficiary; [onSaveAs] gets null when it's undone.
  final FrostSaveAs? saveAs;
  final ValueChanged<FrostSaveAs?>? onSaveAs;

  @override
  State<FrostWhoStep> createState() => _FrostWhoStepState();
}

class _FrostWhoStepState extends State<FrostWhoStep> {
  late final _field = TextEditingController(text: _grouped(widget.initialQuery));
  late String _q = _field.text;

  /// A lookup is on its way (mocked until the account lookup API).
  bool _looking = false;

  /// The whole number matched no account at our bank.
  bool _missing = false;
  Timer? _wait;

  static String _grouped(String s) => RegExp(r'^\d+$').hasMatch(s) ? groupDigits(s) : s;

  @override
  void dispose() {
    _wait?.cancel();
    _field.dispose();
    super.dispose();
  }

  void _changed(String v) {
    setState(() {
      _q = v;
      _missing = false;
      _looking = false;
    });
    _wait?.cancel();
    if (!widget.lookup) return;
    final d = v.replaceAll(' ', '');
    if (widget.found != null && widget.found!.account != d) widget.onFound?.call(null);
    if (!_wholeNumber(d) || _savedMatch(d)) return;
    setState(() => _looking = true);
    _wait = Timer(const Duration(milliseconds: 600), () => _resolve(d));
  }

  /// A complete own-bank account number (not a name).
  bool _wholeNumber(String d) => RegExp(r'^\d+$').hasMatch(d) && d.length >= 10 && d.length <= kOwnAccountMaxDigits;

  /// Already saved: the Results list shows them instead.
  bool _savedMatch(String d) => widget.savedList.any((p) => p.account == d);

  void _resolve(String d, {FrostPerson? fallback}) {
    if (!mounted) return;
    final p = lookupAccount(d) ?? fallback;
    setState(() {
      _looking = false;
      _missing = p == null;
    });
    widget.onFound?.call(p);
  }

  Future<void> _scan() async {
    final q = await showQrScanner(context);
    if (q == null || !mounted) return;
    final fromQr = FrostPerson(name: q.name ?? q.account, short: q.name?.split(' ').first ?? '', account: q.account);
    if (widget.lookup) {
      final d = q.account.replaceAll(RegExp(r'\D'), '');
      _wait?.cancel();
      _field.text = groupDigits(d);
      setState(() => _q = _field.text);
      final saved = widget.savedList.where((p) => p.account == d).firstOrNull;
      if (saved != null) return widget.onPick(saved);
      return _resolve(d, fallback: q.name == null ? null : fromQr);
    }
    widget.onPick(lookupAccount(q.account) ?? fromQr);
  }

  Future<void> _editNote() async {
    final n = await showFrostNoteSheet(context, initial: widget.note);
    if (n != null) widget.onNote?.call(n);
  }

  Future<void> _editSave() async {
    final s = await showFrostSaveBeneSheet(
      context,
      nickname: widget.saveAs?.nickname ?? '',
      fav: widget.saveAs?.fav ?? false,
    );
    if (s != null) widget.onSaveAs?.call(s.nickname.isEmpty ? null : s);
  }

  /// NCC Bank accounts, searching: what shows under the field when no saved
  /// person matches.
  List<Widget> _lookupResult() {
    final found = widget.found;
    if (_looking) {
      return [
        Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF9DB8FF)),
            ),
            const SizedBox(width: 10),
            Text('Finding account…', style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted)),
          ],
        ),
      ];
    }
    if (found != null) {
      final save = widget.saveAs;
      return [
        FrostAccountFound(person: found),
        const SizedBox(height: 22),
        const _Label('Optional'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: FrostDashedChip(
                icon: HugeIcons.strokeRoundedStickyNote01,
                label: widget.note.isEmpty ? 'Add note' : widget.note,
                filled: widget.note.isNotEmpty,
                onTap: _editNote,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FrostDashedChip(
                icon: HugeIcons.strokeRoundedUserAdd01,
                label: save == null ? 'Save beneficiary' : '${save.nickname}${save.fav ? ' ★' : ''}',
                filled: save != null,
                onTap: _editSave,
              ),
            ),
          ],
        ),
      ];
    }
    if (_missing) return [FrostWarn('No ${Brand.bank} account with that number.')];
    return [
      Text(
        'No beneficiaries found. To send to someone new, enter their full account number.',
        textAlign: TextAlign.center,
        style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft, height: 1.4),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final digits = _q.replaceAll(RegExp(r'\D'), '');
    // While searching, only the results show; no match offers to add them.
    final searching = _q.trim().isNotEmpty;
    final saved = filterSaved(_q, widget.savedList);
    final maxDigits = widget.mobile ? 11 : widget.otherBanks ? kOtherAccountMaxDigits : kOwnAccountMaxDigits;
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
      children: [
        Text('Whom are you sending to?', style: PNFrost.style(24, FontWeight.w700)),
        const SizedBox(height: 18),
        _SearchField(
          controller: _field,
          onChanged: _changed,
          // Other banks: no QR (it can't name another bank's account).
          onScan: widget.otherBanks ? null : _scan,
          maxDigits: maxDigits,
          mobile: widget.mobile,
        ),
        if (searching) ...[
          if (digits.isNotEmpty && digits.length < (widget.mobile ? 11 : 10)) ...[
            const SizedBox(height: 14),
            _DigitsHint(
              count: digits.length,
              max: maxDigits,
              bank: widget.otherBanks ? null : kBrandBankShort,
              mobile: widget.mobile,
            ),
          ],
          const SizedBox(height: 22),
          if (saved.isNotEmpty) ...[
            const _Label('Results'),
            const SizedBox(height: 10),
            _SavedList(people: saved, onPick: widget.onPick),
          ] else if (widget.lookup)
            ..._lookupResult()
          else if (widget.otherBanks)
            _SomeoneNew(
              query: digits,
              valid: _q.trim().replaceAll(' ', '') == digits && digits.length >= 10 && digits.length <= maxDigits,
              onContinue: () => widget.onAdd(_q.trim()),
            )
          else
            _AddBeneficiary(
              query: _q.trim(),
              // Add opens only for a whole, valid number: a mobile number, or an account number of 10 to max digits.
              valid: _q.trim().replaceAll(' ', '') == digits &&
                  (widget.mobile ? RegExp(r'^01[3-9]\d{8}$').hasMatch(digits) : digits.length >= 10 && digits.length <= maxDigits),
              mobile: widget.mobile,
              onAdd: () => widget.onAdd(_q.trim()),
            ),
        ],
        if (!searching) ...[
        if (widget.recentList.isNotEmpty) ...[
        const SizedBox(height: 22),
        _Label(widget.recentLabel),
        const SizedBox(height: 10),
        SizedBox(
          height: 82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: widget.recentList.length,
            separatorBuilder: (_, _) => const SizedBox(width: 18),
            itemBuilder: (_, i) => _RecentFace(person: widget.recentList[i], onTap: () => widget.onPick(widget.recentList[i])),
          ),
        ),
        ],
        const SizedBox(height: 18),
        Row(
          children: [
            const _Label('Saved beneficiaries'),
            const Spacer(),
            PNPressable(
              onTap: () async {
                await (widget.onManage?.call() ?? FrostBenePage.open(context));
                if (mounted) setState(() {});
              },
              semanticLabel: 'Manage beneficiaries',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text('Manage', style: PNFrost.style(12.5, FontWeight.w600, color: const Color(0xFF9DB8FF))),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _SavedList(people: widget.savedList, onPick: widget.onPick),
        ],
      ],
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: PNFrost.style(11, FontWeight.w500, color: PNFrost.textMuted, tracking: 0.6));
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onScan,
    required this.maxDigits,
    this.mobile = false,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback? onScan;
  final int maxDigits;
  final bool mobile;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          height: 52,
          padding: const EdgeInsets.only(left: 16, right: 8),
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
                  inputFormatters: [_AccountNumberFormatter(maxDigits, mobile: mobile)],
                  cursorColor: PNFrost.text,
                  keyboardType: TextInputType.text,
                  style: PNFrost.style(15, FontWeight.w500),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: mobile ? 'Name or mobile number' : 'Name or account number',
                    hintStyle: PNFrost.style(15, FontWeight.w400, color: const Color(0x66FFFFFF)),
                  ),
                ),
              ),
              if (onScan != null)
              PNPressable(
                onTap: onScan,
                semanticLabel: 'Scan a QR code',
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF9DB8FF)),
                  child: const Center(
                    child: HugeIcon(icon: HugeIcons.strokeRoundedQrCode, size: 20, color: Color(0xFF0B1A5C)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The face: a photo, or initials on a muted circle.
class FrostAvatar extends StatelessWidget {
  const FrostAvatar({super.key, required this.person, this.size = 52});

  final FrostPerson person;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF2B3563)),
      child: person.photo != null
          ? Image.asset(person.photo!, fit: BoxFit.cover, filterQuality: FilterQuality.high)
          : Center(
              child: Text(
                person.initials,
                style: PNFrost.style(size * 0.3, FontWeight.w600, color: const Color(0xFFDCE4FF)),
              ),
            ),
    );
  }
}

class _RecentFace extends StatelessWidget {
  const _RecentFace({required this.person, required this.onTap});

  final FrostPerson person;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PNPressable(
      onTap: onTap,
      semanticLabel: 'Send to ${person.name}',
      child: SizedBox(
        width: 58,
        child: Column(
          children: [
            FrostAvatar(person: person, size: 56),
            const SizedBox(height: 8),
            Text(person.short, maxLines: 1, style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textSoft)),
          ],
        ),
      ),
    );
  }
}

class _SavedList extends StatelessWidget {
  const _SavedList({required this.people, required this.onPick});

  final List<FrostPerson> people;
  final ValueChanged<FrostPerson> onPick;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: PNFrost.cardBase,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < people.length; i++) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: Color(0x14FFFFFF)),
            PNPressable(
              onTap: () => onPick(people[i]),
              semanticLabel: 'Send to ${people[i].name}',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    FrostAvatar(person: people[i], size: 44),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(people[i].name, style: PNFrost.style(15, FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(
                            '${people[i].wallet ? '' : 'A/C '}${people[i].accountLabel} · ${people[i].bankName}',
                            style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted),
                          ),
                        ],
                      ),
                    ),
                    if (people[i].starred) const Icon(Icons.star_rounded, size: 20, color: Color(0xFFF2C14E)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Typing a number: how long it should be, and how far along it is.
class _DigitsHint extends StatelessWidget {
  const _DigitsHint({required this.count, required this.max, this.bank, this.mobile = false});

  final int count, max;
  final bool mobile;

  /// Null for any bank.
  final String? bank;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.info_outline_rounded, size: 16, color: PNFrost.textMuted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            mobile
                ? 'Mobile numbers have $max digits'
                : '${bank == null ? 'Account' : '$bank account'} numbers have 10 to $max digits',
            style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted),
          ),
        ),
        Text('$count/$max', style: PNFrost.style(12.5, FontWeight.w600, color: PNFrost.textSoft)),
      ],
    );
  }
}

/// A number groups in fours as it's typed ("2901 2230 0044 10") and stops at
/// the longest account number; a name passes through untouched.
class _AccountNumberFormatter extends TextInputFormatter {
  const _AccountNumberFormatter(this.max, {this.mobile = false});

  final int max;

  /// Mobile numbers group as "01766 527499".
  final bool mobile;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue value) {
    final raw = value.text.replaceAll(' ', '');
    if (raw.isEmpty || !RegExp(r'^\d+$').hasMatch(raw)) return value;
    final d = raw.length > max ? raw.substring(0, max) : raw;
    final text = mobile ? (d.length > 5 ? '${d.substring(0, 5)} ${d.substring(5)}' : d) : groupDigits(d);
    // shortcut: the cursor goes to the end; fine while numbers are typed left to right.
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

/// Other banks, no match: "Sending to someone new?" and Continue, on to
/// Which bank? with the number carried over.
class _SomeoneNew extends StatelessWidget {
  const _SomeoneNew({required this.query, required this.valid, required this.onContinue});

  final String query;
  final bool valid;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final soft = PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft, height: 1.4);
    if (!valid) {
      return Text(
        'No beneficiaries found. To send to someone new, enter their full account number.',
        style: soft,
        textAlign: TextAlign.center,
      );
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x26FFFFFF)),
      ),
      child: Column(
        children: [
          Text('Sending to someone new?', style: PNFrost.style(15.5, FontWeight.w700), textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              style: soft,
              children: [
                const TextSpan(text: 'Continue with '),
                TextSpan(text: groupDigits(query), style: soft.copyWith(fontWeight: FontWeight.w700, color: PNFrost.text)),
                const TextSpan(text: ' and add their bank details next.'),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          Semantics(
            container: true,
            child: PNPressable(
              onTap: onContinue,
              semanticLabel: 'Continue to their bank',
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(color: PNFrost.text, borderRadius: BorderRadius.circular(17)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Continue', style: PNFrost.style(14, FontWeight.w600, color: const Color(0xFF0B1230))),
                    const SizedBox(width: 6),
                    const Icon(Icons.arrow_forward_rounded, size: 16, color: Color(0xFF0B1230)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// No match: "Would you like to add "X" as a new beneficiary?" with an Add button.
class _AddBeneficiary extends StatelessWidget {
  const _AddBeneficiary({required this.query, required this.valid, required this.mobile, required this.onAdd});

  final String query;

  /// A complete, valid number: only then can it be added.
  final bool valid;
  final bool mobile;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final soft = PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft, height: 1.4);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0x26FFFFFF)),
      ),
      child: Column(
        children: [
          Text.rich(
            TextSpan(
              style: soft,
              children: valid
                  ? [
                      const TextSpan(text: 'No beneficiaries found. Would you like to add '),
                      TextSpan(text: '“$query”', style: soft.copyWith(fontWeight: FontWeight.w700, color: PNFrost.text)),
                      const TextSpan(text: ' as a new beneficiary?'),
                    ]
                  : [
                      TextSpan(
                        text: 'No beneficiaries found. To add a new one, enter a full ${mobile ? 'mobile' : 'account'} number.',
                      ),
                    ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          Semantics(
            container: true, // its own button, not merged into the message
            child: PNPressable(
            onTap: valid ? onAdd : null,
            semanticLabel: valid ? 'Add as a new beneficiary' : 'Add, enter a valid number first',
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: valid ? PNFrost.text : const Color(0x1FFFFFFF),
                borderRadius: BorderRadius.circular(17),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_rounded, size: 16, color: valid ? const Color(0xFF0B1230) : const Color(0x66FFFFFF)),
                  const SizedBox(width: 6),
                  Text('Add', style: PNFrost.style(14, FontWeight.w600, color: valid ? const Color(0xFF0B1230) : const Color(0x66FFFFFF))),
                ],
              ),
            ),
          ),
          ),
        ],
      ),
    );
  }
}
