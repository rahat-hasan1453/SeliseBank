import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../onboarding/nominee_list.dart';
import '../onboarding/nominee_sheet.dart';
import '../onboarding/onboarding_data.dart' show Nominee, firstName, isMinor, showDate;
import '../onboarding/onboarding_ui.dart';
import '../savings/savings_data.dart';
import '../services/services_data.dart' show ServiceAccount;
import '../services/services_ui.dart' show ServiceNote;
import '../settings/settings_screen.dart' show SettingsInnerPage;
import '../transfer/flow_ui.dart';
import 'nominee_data.dart';

/// Opens Nominee Management (App Settings → Nominees, or a savings' Nominee
/// row with [accountId] selected). Only once the account is open: reached
/// without one ([hasAccount] false), it closes back.
Future<void> openNomineeManagement(
  BuildContext context, {
  String? accountId,
  bool hasAccount = true,
  NomineeBook? nominees,
  SavingsBook? savings,
}) => Navigator.of(context).push(
  CupertinoPageRoute<void>(
    builder: (_) => ObPage(
      child: NomineeManagementPage(
        accountId: accountId,
        hasAccount: hasAccount,
        nominees: nominees,
        savings: savings,
      ),
    ),
  ),
);

DateTime _today() => DateTime.now();

/// "Nominee Management": the accounts' nominees, one account at a time.
class NomineeManagementPage extends StatefulWidget {
  const NomineeManagementPage({super.key, this.accountId, this.hasAccount = true, this.nominees, this.savings});

  /// The account to show first; null: the Transaction Account.
  final String? accountId;
  final bool hasAccount;

  /// Null: the app's [nomineeBook] and [savingsBook] (tests give their own).
  final NomineeBook? nominees;
  final SavingsBook? savings;

  @override
  State<NomineeManagementPage> createState() => _NomineeManagementPageState();
}

class _NomineeManagementPageState extends State<NomineeManagementPage> {
  NomineeBook get _book => widget.nominees ?? nomineeBook;
  SavingsBook get _savings => widget.savings ?? savingsBook;
  List<ServiceAccount> get _accounts => _book.accounts(_savings);

  late String _accountId = widget.accountId ?? 'txn';

  ServiceAccount get _account => _accounts.firstWhere((a) => a.id == _accountId, orElse: () => _accounts.first);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Stage guard: nominees exist only once the account is open.
      if (!widget.hasAccount) {
        Navigator.of(context).maybePop();
        return;
      }
      _maybeActionRequired();
    });
  }

  /// Photos missing: Action required, once per visit.
  void _maybeActionRequired() {
    if (_book.actionSeen || _book.missingPhotos(_accounts).isEmpty) return;
    _book.actionSeen = true;
    _actionRequired();
  }

  Future<void> _actionRequired() => showGlassSheet<void>(
    context,
    dismissible: false,
    builder: (_) => _ActionRequired(book: _book, accounts: _accounts),
  );

  Future<void> _pickAccount() async {
    final id = await showGlassSheet<String>(
      context,
      builder: (ctx) {
        final c = ctx.pn.colors;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Which account?', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
            const SizedBox(height: 4),
            Text('Each one has its own nominees.', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
            const SizedBox(height: 12),
            ChoiceList<String>(
              items: [
                for (final a in _accounts)
                  (value: a.id, title: a.label, line: _book.split(a), tag: null),
              ],
              current: _accountId,
              onPick: (id) => Navigator.of(ctx).pop(id),
            ),
          ],
        );
      },
    );
    if (id != null && mounted) setState(() => _accountId = id);
  }

  Future<void> _person(String id) =>
      showPersonSheet(context, book: _book, person: id, accounts: _accounts, account: _account);

  Future<void> _manage() async {
    final saved = await openManageNominees(context, book: _book, account: _account, accounts: _accounts);
    if (saved == true && mounted) showPNToast(context, 'Nominees saved');
  }

  Future<void> _demo() async {
    await showGlassSheet<void>(
      context,
      builder: (ctx) {
        final c = ctx.pn.colors;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('Demo', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0x80F5A524)),
                  ),
                  child: Text(
                    'Demo only',
                    style: PNTypography.caption3Semi.copyWith(color: const Color(0xFFF5C26B), fontSize: 10),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ChoiceList<NomineeCase>(
              items: [for (final k in NomineeCase.values) (value: k, title: k.label, line: k.line, tag: null)],
              current: _book.kase,
              onPick: (k) {
                _book.setCase(k);
                Navigator.of(ctx).pop();
              },
            ),
          ],
        );
      },
    );
    if (mounted) _maybeActionRequired();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_book, _savings]),
    builder: (context, _) {
      final c = context.pn.colors;
      final account = _account;
      final set = _book.setFor(account);
      final missing = _book.missingPhotos(_accounts);
      return SettingsInnerPage(
        title: 'Nominee',
        accent: ' Management',
        onTitleHold: _demo,
        children: [
          const SizedBox(height: 8),
          if (missing.isNotEmpty) ...[
            _MissingBar(count: missing.length, onTap: _actionRequired),
            const SizedBox(height: 12),
          ],
          // The account whose nominees show below.
          PNPressable(
            onTap: _pickAccount,
            scale: .98,
            semanticLabel: 'Account, ${account.label}. Change',
            child: _Glass(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  SizedBox.square(dimension: 38, child: pinGlyph(PNGlyph.bank)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Account', style: PNTypography.caption2Medium.copyWith(color: c.textSecondary)),
                        Text(
                          account.label,
                          style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                        ),
                      ],
                    ),
                  ),
                  PNIcon(PNGlyph.chevronDown, size: 18, color: c.textSecondary),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _Glass(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                // The header strip: first in the box, so Manage stays at the
                // top however many nominees there are.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${set.length} nominee${set.length == 1 ? '' : 's'}',
                              style: PNTypography.bodySemi.copyWith(color: c.textPrimary),
                            ),
                            Text(
                              'Shares add up to 100%',
                              style: PNTypography.caption2.copyWith(color: c.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      _ManagePill(onTap: _manage),
                    ],
                  ),
                ),
                for (final (i, s) in set.indexed) ...[
                  Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
                  _NomineeRow(
                    person: _book.people[s.person]!,
                    index: i,
                    share: s.share,
                    onTap: () => _person(s.person),
                  ),
                ],
              ],
            ),
          ),
          const ServiceNote('Each account has its own nominees and shares. Tap a person to see or edit their details.'),
        ],
      );
    },
  );
}

/// Clear glass, r20.
class _Glass extends StatelessWidget {
  const _Glass({required this.child, required this.padding});
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: Colors.white.withValues(alpha: c.isDark ? .11 : .55),
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
      ),
      child: child,
    );
  }
}

/// "Manage": the design system's violet button (its fabric and sheen), small.
class _ManagePill extends StatelessWidget {
  const _ManagePill({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) =>
      PNButton(label: 'Manage', icon: PNGlyph.edit, size: PNButtonSize.sm, onPressed: onTap);
}

/// A small red tag ("Photo needed", "2 photos needed").
class PhotoNeededTag extends StatelessWidget {
  const PhotoNeededTag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final danger = context.pn.colors.danger;
    return Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: danger.withValues(alpha: .14),
        border: Border.all(color: danger.withValues(alpha: .5)),
      ),
      child: Text(text, style: PNTypography.caption3Semi.copyWith(color: danger, fontSize: 10.5)),
    );
  }
}

/// One nominee on the page: avatar, name, relationship (under 18), the
/// share and a chevron. No photo: "Photo needed".
class _NomineeRow extends StatelessWidget {
  const _NomineeRow({required this.person, required this.index, required this.share, required this.onTap});
  final Nominee person;
  final int index;
  final int share;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final minor = isMinor(person.dob, _today());
    return PNPressable(
      onTap: onTap,
      scale: .99,
      semanticLabel: '${person.name}, ${person.relation}, $share%${person.photo ? '' : ', photo needed'}',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            NomineeAvatar(person: person, index: index, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(person.name, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                  Text(
                    minor ? '${person.relation} · under 18' : person.relation,
                    style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                  ),
                  if (!person.photo) const PhotoNeededTag('Photo needed'),
                ],
              ),
            ),
            Text('$share%', style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 15)),
            const SizedBox(width: 6),
            PNIcon(PNGlyph.chevronRight, size: 16, color: c.textSecondary),
          ],
        ),
      ),
    );
  }
}

/// "2 nominees need a photo · Add ›", red-tinted, at the top.
class _MissingBar extends StatelessWidget {
  const _MissingBar({required this.count, required this.onTap});
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final danger = c.danger;
    return PNPressable(
      onTap: onTap,
      scale: .98,
      semanticLabel: '${count == 1 ? '1 nominee needs' : '$count nominees need'} a photo. Add',
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: danger.withValues(alpha: .12),
          border: Border.all(color: danger.withValues(alpha: .4)),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), color: danger.withValues(alpha: .2)),
              child: Center(child: PNIcon(PNGlyph.alertCircle, size: 18, color: danger)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    count == 1 ? '1 nominee needs a photo' : '$count nominees need a photo',
                    style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14.5),
                  ),
                  Text(
                    'A nominee photo is now required',
                    style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            Text('Add ›', style: PNTypography.caption1Semi.copyWith(color: danger, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

/// The iOS options for a nominee's photo. True when one was set (mock: no
/// real camera or library yet, as in account opening).
Future<bool> pickNomineePhoto(BuildContext context) async {
  final picked = await showCupertinoModalPopup<bool>(
    context: context,
    builder: (ctx) => CupertinoTheme(
      data: const CupertinoThemeData(primaryColor: CupertinoColors.systemBlue),
      child: CupertinoActionSheet(
        actions: [
          CupertinoActionSheetAction(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Take a photo')),
          CupertinoActionSheetAction(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Choose a photo')),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
      ),
    ),
  );
  if (picked == true) HapticFeedback.lightImpact();
  return picked == true;
}

/// "Add your nominees' photos": everyone without one, each with Add photo.
/// It closes only from its own buttons.
class _ActionRequired extends StatelessWidget {
  const _ActionRequired({required this.book, required this.accounts});
  final NomineeBook book;
  final List<ServiceAccount> accounts;

  @override
  Widget build(BuildContext context) {
    // Everyone who was missing one when it opened: a row turns "Added".
    final people = book.missingPhotos(accounts);
    return ListenableBuilder(
      listenable: book,
      builder: (context, _) {
        final c = context.pn.colors;
        final left = people.where((id) => !book.people[id]!.photo).length;
        final added = people.length - left;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: c.danger.withValues(alpha: .18)),
                    child: Center(child: PNIcon(PNGlyph.alertCircle, size: 24, color: c.danger)),
                  ),
                ),
                const SizedBox(height: 12),
                Text('Add your nominees’ photos', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
                const SizedBox(height: 4),
                Text(
                  'A photo of every nominee is now required. '
                  '${people.length == 1 ? '1 of yours doesn’t' : '${people.length} of yours don’t'} have one yet.',
                  style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 14),
                for (final (i, id) in people.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        NomineeAvatar(person: book.people[id]!, index: i, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                book.people[id]!.name,
                                style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                              ),
                              Text(
                                '${book.people[id]!.relation} · on ${accountTitles(book.accountsOf(id, accounts))}',
                                style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _PhotoPill(
                          added: book.people[id]!.photo,
                          name: book.people[id]!.name,
                          onTap: () async {
                            if (await pickNomineePhoto(context)) book.addPhoto(id);
                          },
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
                if (left == 0)
                  ObPrimaryButton(label: 'Done', onTap: () => Navigator.of(context).pop())
                else
                  PNTextButton(
                    label: added == 0 ? 'I’ll do this later' : 'I’ll add the rest later',
                    onTap: () => Navigator.of(context).pop(),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// "Add photo" (the violet button), or "✓ Added" (green) once set.
class _PhotoPill extends StatelessWidget {
  const _PhotoPill({required this.added, required this.name, required this.onTap});
  final bool added;
  final String name;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    if (added) {
      return Semantics(
        label: '$name, photo added',
        excludeSemantics: true,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            color: c.accentWord.withValues(alpha: .16),
            border: Border.all(color: c.accentWord.withValues(alpha: .5)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PNIcon(PNGlyph.check, size: 14, color: c.accentWord),
              const SizedBox(width: 4),
              Text('Added', style: PNTypography.caption1Semi.copyWith(color: c.accentWord)),
            ],
          ),
        ),
      );
    }
    // The design system's violet button, small.
    return Semantics(
      label: 'Add photo of $name',
      button: true,
      excludeSemantics: true,
      child: PNButton(label: 'Add photo', icon: PNGlyph.camera, size: PNButtonSize.sm, onPressed: onTap),
    );
  }
}

// ── The person sheet ──

/// Tap a nominee: their details, a photo if missing, and Edit details (one
/// record: it changes on every account they're on). No share here.
Future<void> showPersonSheet(
  BuildContext context, {
  required NomineeBook book,
  required String person,
  required List<ServiceAccount> accounts,
  required ServiceAccount account,
}) async {
  final action = await showGlassSheet<String>(
    context,
    builder: (ctx) => ListenableBuilder(
      listenable: book,
      builder: (ctx, _) {
        final c = ctx.pn.colors;
        final p = book.people[person]!;
        final minor = isMinor(p.dob, _today());
        final others = book.accountsOf(person, accounts, except: account);
        final index = book.setFor(account).indexWhere((s) => s.person == person);
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * .82),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: NomineeAvatar(person: p, index: index < 0 ? 0 : index, size: 76)),
                const SizedBox(height: 10),
                Text(
                  p.name,
                  textAlign: TextAlign.center,
                  style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 20),
                ),
                Text(
                  p.relation,
                  textAlign: TextAlign.center,
                  style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                ),
                if (!p.photo) const Center(child: PhotoNeededTag('Photo needed')),
                const SizedBox(height: 14),
                ReadOut([
                  ('Relationship', p.relation),
                  ('Date of birth', '${showDate(p.dob)}${minor ? ' · under 18' : ''}'),
                  (minor ? 'Birth certificate' : 'NID number', p.idNumber),
                ]),
                if (minor && p.guardianName != null) ...[
                  const ObLabel('Guardian'),
                  ReadOut([
                    ('Name', p.guardianName!),
                    ('Relationship to ${firstName(p.name)}', p.guardianRelation ?? ''),
                    ('NID number', p.guardianNid ?? ''),
                  ]),
                ],
                if (others.isNotEmpty)
                  ServiceNote(
                    '${firstName(p.name)} is also a nominee on your ${accountTitles(others)}. '
                    'Changes to these details apply there too.',
                    glyph: PNGlyph.link,
                  ),
                const SizedBox(height: 16),
                if (!p.photo) ...[
                  PNButton(
                    label: 'Add photo',
                    icon: PNGlyph.camera,
                    size: PNButtonSize.lg,
                    expand: true,
                    onPressed: () async {
                      if (await pickNomineePhoto(ctx)) book.addPhoto(person);
                    },
                  ),
                  PNTextButton(label: 'Edit details', onTap: () => Navigator.of(ctx).pop('edit')),
                ] else
                  PNButton.secondary(
                    label: 'Edit details',
                    expand: true,
                    onPressed: () => Navigator.of(ctx).pop('edit'),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
  if (action != 'edit' || !context.mounted) return;
  final r = await showNomineeSheet(
    context,
    number: 1,
    today: _today(),
    editing: book.people[person],
    title: 'Edit details',
    canRemove: false,
  );
  if (r?.nominee case final n? when context.mounted) {
    final shared = book.accountsOf(person, accounts).length > 1;
    book.updatePerson(person, n);
    showPNToast(context, shared ? 'Saved on every account they’re on' : 'Saved');
  }
}

// ── Manage Nominees ──

/// Manage one account's nominees: shares, add, edit, remove; nothing is
/// saved until Save changes. True when saved.
Future<bool?> openManageNominees(
  BuildContext context, {
  required NomineeBook book,
  required ServiceAccount account,
  required List<ServiceAccount> accounts,
}) => Navigator.of(context).push<bool>(
  PageRouteBuilder<bool>(
    transitionDuration: PNMotion.sheetIn,
    reverseTransitionDuration: PNMotion.base,
    pageBuilder: (_, a, _) => SlideTransition(
      position: Tween(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
      child: ObPage(child: ManageNominees(book: book, account: account, accounts: accounts)),
    ),
  ),
);

class ManageNominees extends StatefulWidget {
  const ManageNominees({super.key, required this.book, required this.account, required this.accounts});
  final NomineeBook book;
  final ServiceAccount account;
  final List<ServiceAccount> accounts;

  @override
  State<ManageNominees> createState() => _ManageNomineesState();
}

class _ManageNomineesState extends State<ManageNominees> {
  NomineeBook get _book => widget.book;

  late final List<NomineeShare> _original = [for (final s in _book.setFor(widget.account)) s.copy()];
  late final List<NomineeShare> _set = [for (final s in _original) s.copy()];

  /// People edited or added here (saved with the set).
  final _changed = <String, Nominee>{};

  Nominee _person(String id) => _changed[id] ?? _book.people[id]!;

  int get _total => _set.fold(0, (t, s) => t + s.share);

  bool get _dirty {
    if (_changed.isNotEmpty || _set.length != _original.length) return true;
    for (final (i, s) in _set.indexed) {
      if (s.person != _original[i].person || s.share != _original[i].share) return true;
    }
    return false;
  }

  void _nudge(int i, int by) => setState(() => _set[i].share = (_set[i].share + by).clamp(5, 100));

  void _split() => setState(() => splitSet(_set));

  Future<void> _edit(int i) async {
    final id = _set[i].person;
    final first = firstName(_person(id).name);
    final r = await showNomineeSheet(
      context,
      number: i + 1,
      today: _today(),
      editing: _person(id),
      others: _set.length - 1,
      needsOne: true,
    );
    if (r == null || !mounted) return;
    if (r.removed) {
      setState(() {
        _set.removeAt(i);
        splitSet(_set);
      });
      showPNToast(context, '$first removed. Shares reset to equal.');
    } else if (r.nominee case final n?) {
      n.photo = n.photo || _person(id).photo;
      setState(() => _changed[id] = n);
    }
  }

  Future<void> _add() async {
    final here = {for (final s in _set) s.person};
    final candidates = [
      for (final id in _book.people.keys)
        if (!here.contains(id) && _book.accountsOf(id, widget.accounts, except: widget.account).isNotEmpty) id,
    ];
    final r = await showNomineeSheet(
      context,
      number: _set.length + 1,
      today: _today(),
      candidates: [
        for (final id in candidates)
          (
            person: _person(id),
            accounts: accountTitles(_book.accountsOf(id, widget.accounts, except: widget.account)),
          ),
      ],
    );
    final n = r?.nominee;
    if (n == null || !mounted) return;
    final String id;
    if (r!.existing case final e?) {
      id = candidates[e];
      // A photo added on the way in.
      if (n.photo && !_person(id).photo) _changed[id] = n;
    } else {
      var k = _book.newId();
      while (_changed.containsKey(k)) {
        k = '${k}x';
      }
      id = k;
      _changed[id] = n..photo = true;
    }
    setState(() {
      _set.add(NomineeShare(id, 0));
      splitSet(_set);
    });
    showPNToast(context, '${firstName(n.name)} added. Shares reset to equal.');
  }

  Future<void> _close() async {
    if (!_dirty) {
      Navigator.of(context).pop(false);
      return;
    }
    final discard = await showPNAlert(
      context,
      title: 'Discard your changes?',
      message: 'The nominees and shares stay as they were.',
      cancelLabel: 'Keep editing',
      confirmLabel: 'Discard',
      destructive: true,
    );
    if (discard == true && mounted) Navigator.of(context).pop(false);
  }

  void _save() {
    _book.saveSet(widget.account, _set, _changed);
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.account;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Column(
        children: [
          FlowHeader(title: 'Manage', accent: ' Nominees', onClose: _close),
          Expanded(
            child: ObConversation(
              stepKey: 'manage',
              dock: ObDock(
                primary: 'Save changes',
                onPrimary: _total == 100 && _dirty ? _save : null,
                secondary: _set.length < 10 ? '+ Add another nominee · ${_set.length} of 10' : null,
                onSecondary: _add,
              ),
              children: [
                PinnedCard(
                  label: 'Account',
                  leading: pinGlyph(PNGlyph.bank),
                  value: a.label,
                  locked: true,
                  onEdit: null,
                ),
                const SizedBox(height: 14),
                FlowQuestion(
                  title: 'Your nominees',
                  subtitle: _set.length == 1
                      ? '${firstName(_person(_set.first.person).name)} gets 100%. Add another to share it, or tap to '
                            'edit.'
                      : 'Shared equally unless you change it. It has to add up to 100%. Tap a nominee to edit or '
                            'remove.',
                ),
                const SizedBox(height: 16),
                NomineeShareList(
                  items: [for (final s in _set) (person: _person(s.person), share: s.share)],
                  onEdit: _edit,
                  onNudge: _nudge,
                  onSplit: _split,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
