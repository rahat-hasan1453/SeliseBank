import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../design_system/design_system.dart';
import '../bills/otp_sheet.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../dashboard/widgets/onboarding_header.dart' show OpeningSteps;
import '../onboarding/address_sheet.dart' show SheetInput, showAddressSheet;
import '../onboarding/onboarding_ui.dart';
import '../transfer/flow_ui.dart';
import '../upgrade/upgrade_data.dart';
import '../upgrade/upgrade_screen.dart' show ProofCard, ProofPicker, pickProof;
import 'change_cards.dart';
import 'security_screen.dart' show NameFormatter;
import 'settings_data.dart';
import 'settings_screen.dart' show SettingsGroup, SettingsInnerPage, SettingsRow;

/// Settings → My Profile: who you are (photo, name, customer ID), then your
/// personal and contact details and addresses. Name, email and the
/// communication address change here, each with the same current → new
/// cards; the photo is added, changed or removed from the hero.

/// Gets a profile photo from the camera or the library. Null: cancelled.
typedef PhotoPicker = Future<ImageProvider?> Function(ImageSource source);

/// The phone's own picker.
Future<ImageProvider?> pickProfilePhoto(ImageSource source) async {
  final x = await ImagePicker().pickImage(source: source, imageQuality: 85, maxWidth: 1200);
  if (x == null) return null;
  return MemoryImage(await x.readAsBytes());
}

/// Pushes My Profile from App Settings, sideways like the other inner pages.
Future<void> openMyProfile(
  BuildContext context, {
  required SettingsState settings,
  VoidCallback? onOpenAccount,
  VoidCallback? onResume,
}) => Navigator.of(context).push(
  CupertinoPageRoute<void>(
    builder: (_) => ObPage(
      child: MyProfilePage(settings: settings, onOpenAccount: onOpenAccount, onResume: onResume),
    ),
  ),
);

/// How long a sheet takes to slide away; the next thing waits for it.
Future<void> _sheetGone() => Future<void>.delayed(PNMotion.base);

/// The pink disc App Settings uses for initials.
const _initialsDisc = Color(0xFFF6B8CB);

/// The photo (or initials on the pink disc) in its green ring, with an even
/// [gap] between ring and photo all round.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.size,
    required this.photo,
    required this.initials,
    this.gap = 4,
    this.initialsSize = 24,
  });
  final double size;
  final ImageProvider? photo;
  final String initials;
  final double gap;
  final double initialsSize;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final disc = ColoredBox(
      color: _initialsDisc,
      child: Center(
        child: Text(
          initials,
          style: PNTypography.title.copyWith(color: PNPalette.ink, fontSize: initialsSize, fontWeight: FontWeight.w600),
        ),
      ),
    );
    return Container(
      width: size,
      height: size,
      // The border's width counts as padding, so the photo is inset by the
      // ring plus [gap] on every side: exactly centred.
      padding: EdgeInsets.all(gap),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: c.accentWord, width: 2.5),
      ),
      child: ClipOval(
        child: SizedBox.expand(
          child: photo == null
              ? disc
              : Image(image: photo!, fit: BoxFit.cover, errorBuilder: (_, _, _) => disc),
        ),
      ),
    );
  }
}

/// The photo alone as a clean circle, or the initials on the pink disc.
class ProfilePhoto extends StatelessWidget {
  const ProfilePhoto({super.key, required this.size, required this.photo, required this.initials, this.initialsSize});
  final double size;
  final ImageProvider? photo;
  final String initials;
  final double? initialsSize;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: SizedBox.square(
      dimension: size,
      child: photo == null
          ? ColoredBox(
              color: _initialsDisc,
              child: Center(
                child: Text(
                  initials,
                  style: PNTypography.title.copyWith(
                    color: PNPalette.ink,
                    fontSize: initialsSize ?? size * .34,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          : Image(image: photo!, fit: BoxFit.cover),
    ),
  );
}

class MyProfilePage extends StatefulWidget {
  const MyProfilePage({
    super.key,
    required this.settings,
    this.onOpenAccount,
    this.onResume,
    this.pickPhoto = pickProfilePhoto,
    this.pickProof,
  });
  final SettingsState settings;

  /// Before the account: open it (stage 0) or finish opening it (stage 0.x).
  final VoidCallback? onOpenAccount;
  final VoidCallback? onResume;
  final PhotoPicker pickPhoto;

  /// The address proof's picker; null: [proofPicker].
  final ProofPicker? pickProof;

  @override
  State<MyProfilePage> createState() => _MyProfilePageState();
}

enum _Row { name, email, address }

class _MyProfilePageState extends State<MyProfilePage> {
  SettingsState get _s => widget.settings;

  /// Date of birth shown; masked again when the page is left.
  bool _dob = false;

  /// Each changed row's glow: a new number replays it.
  final _glow = <_Row, int>{};
  final _addressRow = GlobalKey();

  /// A change landed: the row glows green and the toast says so.
  void _landed(_Row row, String toast) {
    HapticFeedback.mediumImpact();
    setState(() => _glow[row] = (_glow[row] ?? 0) + 1);
    showPNToast(context, toast);
  }

  // ── Photo ──

  Future<void> _photo() => changeProfilePhoto(context, _s, pick: widget.pickPhoto);

  // ── Name ──

  Future<void> _name() async {
    final full = _s.profile.hasAccount;
    final v = await showGlassSheet<String>(
      context,
      builder: (_) => _NameSheet(current: _s.displayName, full: full),
    );
    if (v == null || !mounted) return;
    await _sheetGone();
    // Saved even if they've left the page meanwhile (a swipe back).
    _s.setName(v);
    if (!mounted) return;
    _landed(_Row.name, 'Name updated');
  }

  // ── Email ──

  Future<void> _email() async {
    final current = _s.email;
    var typed = '';
    while (mounted) {
      final next = await showGlassSheet<String>(
        context,
        builder: (_) => _EmailSheet(current: current, initial: typed),
      );
      if (next == null || !mounted) return;
      typed = next;
      await _sheetGone();
      if (!mounted) return;
      // The app's own code sheet; "Change email" goes back to the email
      // sheet with what was typed.
      var change = false;
      final ok = await showOtpSheet(
        context,
        line: 'We sent it to $next',
        change: 'Change email',
        onChange: () => change = true,
        footnote: 'Not there? Check spam.',
      );
      if (!mounted) return;
      if (change) {
        await _sheetGone();
        if (!mounted) return;
        continue;
      }
      if (ok != true) return;
      await _sheetGone();
      _s.setEmail(next);
      if (!mounted) return;
      _landed(_Row.email, current == null ? 'Email added' : 'Email updated');
      return;
    }
  }

  // ── Communication address ──

  Future<void> _address() async {
    final line = await openAddressChange(context, settings: _s, pick: widget.pickProof);
    if (line == null || !mounted) return;
    // The flow slides away first.
    await Future<void>.delayed(PNMotion.sheetIn);
    _s.setAddress(line);
    if (!mounted) return;
    final row = _addressRow.currentContext;
    if (row != null && row.mounted) {
      unawaited(Scrollable.ensureVisible(row, duration: PNMotion.slow, curve: PNMotion.press, alignment: .5));
    }
    _landed(_Row.address, 'Communication address updated');
  }

  // ── Building ──

  void _copyId() {
    Clipboard.setData(ClipboardData(text: _s.profile.customerId));
    HapticFeedback.lightImpact();
    showPNToast(context, 'Customer ID copied');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _s,
    builder: (context, _) {
      final c = context.pn.colors;
      final p = _s.profile;
      final open = p.hasAccount;
      final muted = PNTypography.bodySemi.copyWith(color: c.textSecondary, fontWeight: FontWeight.w400);
      final email = _s.email;
      final rows = (
        name: _InfoRow(label: 'Name', value: _s.displayName, end: _End.edit, onTap: _name, glow: _glow[_Row.name] ?? 0),
        username: _InfoRow(label: 'Username', value: _s.username),
        mobile: _InfoRow(label: 'Mobile number', value: p.maskedPhone),
        email: _InfoRow(
          label: 'Email',
          value: email == null ? 'Not added yet' : maskedEmail(email),
          spoken: email == null ? 'not added yet' : maskedEmail(email),
          valueStyle: email == null ? muted : null,
          end: email == null ? _End.add : _End.edit,
          onTap: _email,
          glow: _glow[_Row.email] ?? 0,
        ),
      );
      return SettingsInnerPage(
        title: 'My',
        accent: ' Profile',
        onTitleHold: () => _showProfileDemo(context, _s),
        children: [
          const SizedBox(height: 14),
          _Hero(settings: _s, onPhoto: _photo, onCopy: _copyId),
          SettingsGroup(
            label: 'Personal details',
            rows: [
              rows.name,
              rows.username,
              if (open) ...[
                _InfoRow(
                  label: 'Date of birth',
                  value: _dob ? p.dob : maskedDob(p.dob),
                  spoken: _dob ? p.dob : 'hidden',
                  end: _End.eye,
                  eyeOpen: _dob,
                  onTap: () => setState(() => _dob = !_dob),
                ),
                _InfoRow(label: 'Marital status', value: p.marital),
                _InfoRow(
                  label: 'TFN number',
                  value: _s.tfn ?? 'Not available',
                  valueStyle: _s.tfn == null ? muted : null,
                ),
              ],
            ],
          ),
          SettingsGroup(label: 'Contact details', rows: [rows.mobile, rows.email]),
          if (open)
            SettingsGroup(
              label: 'Addresses',
              rows: [
                _InfoRow(label: 'Permanent address', value: p.permanentAddress, stacked: true),
                _InfoRow(
                  key: _addressRow,
                  label: 'Communication address',
                  value: _s.address,
                  stacked: true,
                  end: _End.edit,
                  onTap: _address,
                  glow: _glow[_Row.address] ?? 0,
                ),
              ],
            )
          else ...[
            SettingsGroup(
              rows: [
                if (p.stage == SettingsStage.noAccount)
                  SettingsRow(
                    glyph: PNGlyph.bank,
                    title: 'Open your account',
                    line: 'About 5 minutes · keep your NID card handy',
                    onTap: widget.onOpenAccount,
                  )
                else
                  SettingsRow(
                    glyph: PNGlyph.bank,
                    title: 'Finish opening your account',
                    middle: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: OpeningSteps(done: p.openingDone, total: 6, width: null),
                    ),
                    line: '${p.openingDone} of 6 done · Next: ${p.openingNext}',
                    onTap: widget.onResume,
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
              child: Text(
                'Your customer ID, addresses and date of birth come from your NID. '
                'They show here once your account is open.',
                style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
              ),
            ),
          ],
        ],
      );
    },
  );
}

/// The photo action sheet's choices.
enum _PhotoAction { camera, library, remove }

/// Adds, changes or removes the profile photo: the iOS action sheet (Take
/// Photo, Choose from Library, Remove Photo when there is one), then the
/// preview, then [SettingsState.setPhoto] and a toast. My Profile and Home's
/// Profile sheet both use it.
Future<void> changeProfilePhoto(
  BuildContext context,
  SettingsState s, {
  PhotoPicker pick = pickProfilePhoto,
}) async {
  final has = s.photo != null;
  final action = await showCupertinoModalPopup<_PhotoAction>(
    context: context,
    // The standard iOS look (system blue), as the proof's source sheet.
    builder: (ctx) => CupertinoTheme(
      data: const CupertinoThemeData(primaryColor: CupertinoColors.systemBlue),
      child: CupertinoActionSheet(
        actions: [
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop(_PhotoAction.camera),
            child: const Text('Take Photo'),
          ),
          CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop(_PhotoAction.library),
            child: const Text('Choose from Library'),
          ),
          if (has)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.of(ctx).pop(_PhotoAction.remove),
              child: const Text('Remove Photo'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  if (action == _PhotoAction.remove) {
    // As in iOS Contacts: straight away, no alert.
    s.setPhoto(null);
    showPNToast(context, 'Photo removed');
    return;
  }
  ImageProvider? picked;
  try {
    picked = await pick(action == _PhotoAction.camera ? ImageSource.camera : ImageSource.gallery);
  } on PlatformException {
    if (context.mounted) showPNToast(context, 'That isn’t available here. Try another option.');
    return;
  }
  if (picked == null || !context.mounted) return;
  final choice = await showGlassSheet<bool>(context, builder: (_) => _PhotoPreview(photo: picked!));
  if (choice == null || !context.mounted) return;
  await _sheetGone();
  if (!context.mounted) return;
  if (!choice) return changeProfilePhoto(context, s, pick: pick);
  s.setPhoto(picked);
  showPNToast(context, has ? 'Photo updated' : 'Photo added');
}

// ── The hero ──

/// Photo with its camera badge, the name, and the customer ID pill (or "No
/// account yet").
class _Hero extends StatelessWidget {
  const _Hero({required this.settings, required this.onPhoto, required this.onCopy});
  final SettingsState settings;
  final VoidCallback onPhoto;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final p = settings.profile;
    return Column(
      children: [
        PNPressable(
          onTap: onPhoto,
          scale: .97,
          semanticLabel: settings.photo == null ? 'Add a profile photo' : 'Change your profile photo',
          child: SizedBox.square(
            dimension: 104,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                ProfileAvatar(size: 104, photo: settings.photo, initials: settings.initials, initialsSize: 34),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.isDark ? const Color(0xE6332848) : const Color(0xF2FFFFFF),
                      border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .28 : .9)),
                    ),
                    child: Center(child: PNIcon(PNGlyph.camera, size: 15, color: c.textPrimary)),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          settings.displayName,
          textAlign: TextAlign.center,
          style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        if (p.hasAccount)
          PNPressable(
            onTap: onCopy,
            scale: .96,
            semanticLabel: 'Copy customer ID',
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                color: Colors.white.withValues(alpha: c.isDark ? .11 : .55),
                border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .22 : .7)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: 'Customer ID  '),
                        TextSpan(
                          text: p.customerId,
                          style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 12.5),
                        ),
                      ],
                    ),
                    style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
                  ),
                  const SizedBox(width: 6),
                  PNIcon(PNGlyph.copy, size: 13, color: c.textSecondary),
                ],
              ),
            ),
          )
        else
          Text('No account yet', style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13)),
        const SizedBox(height: 4),
      ],
    );
  }
}

// ── Rows ──

/// What a row's fixed end column holds.
enum _End { none, edit, add, eye }

/// Label on the left, value on the right, and a fixed 36pt end column (✎, +,
/// the eye, or nothing) so values line up. An address stacks: the label,
/// then the whole value under it. A row that can change is tapped anywhere.
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    super.key,
    required this.label,
    required this.value,
    this.spoken,
    this.valueStyle,
    this.end = _End.none,
    this.onTap,
    this.stacked = false,
    this.eyeOpen = false,
    this.glow = 0,
  });
  final String label;
  final String value;

  /// How the value is read out, when not as shown.
  final String? spoken;
  final TextStyle? valueStyle;
  final _End end;
  final VoidCallback? onTap;
  final bool stacked;
  final bool eyeOpen;

  /// Bumped after a change: the row glows green, then fades.
  final int glow;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final labelStyle = PNTypography.body.copyWith(color: c.textSecondary, fontSize: 13.5, height: 1.3);
    final valueText = valueStyle ?? PNTypography.bodySemi.copyWith(color: c.textPrimary);
    final endBox = SizedBox(
      width: 36,
      child: Align(
        alignment: Alignment.centerRight,
        child: switch (end) {
          _End.none => const SizedBox(height: 30),
          _End.edit => _EndCircle(
            glyph: PNGlyph.edit,
            fill: Colors.white.withValues(alpha: c.isDark ? .12 : .6),
          ),
          _End.add => _EndCircle(glyph: PNGlyph.plus, fill: context.pn.colors.accent, fg: Colors.white),
          _End.eye => PNPressable(
            onTap: onTap,
            scale: .9,
            semanticLabel: eyeOpen ? 'Hide date of birth' : 'Show date of birth',
            child: SizedBox.square(
              dimension: 36,
              child: Center(child: PNIcon(eyeOpen ? PNGlyph.eyeOff : PNGlyph.eye, size: 17, color: c.textSecondary)),
            ),
          ),
        },
      ),
    );
    final content = Padding(
      padding: EdgeInsets.fromLTRB(16, stacked ? 11 : 8, 10, stacked ? 11 : 8),
      child: stacked
          ? Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: labelStyle),
                      const SizedBox(height: 3),
                      Text(value, style: valueText.copyWith(height: 1.4)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                endBox,
              ],
            )
          : Row(
              children: [
                Text(label, style: labelStyle),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: valueText,
                  ),
                ),
                const SizedBox(width: 8),
                endBox,
              ],
            ),
    );
    final row = _Glow(token: glow, child: content);
    final said = '$label, ${spoken ?? value}';
    return switch (end) {
      _End.edit || _End.add => PNPressable(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap?.call();
        },
        scale: .99,
        semanticLabel: '$said, ${end == _End.add ? 'Add' : 'Update'}',
        child: ColoredBox(color: Colors.transparent, child: row),
      ),
      _End.eye => Semantics(container: true, label: said, child: row),
      _End.none => MergeSemantics(
        child: Semantics(label: said, excludeSemantics: true, child: row),
      ),
    };
  }
}

/// The 30pt circle in the end column: ✎ on glass, or a violet +.
class _EndCircle extends StatelessWidget {
  const _EndCircle({required this.glyph, required this.fill, this.fg});
  final PNGlyph glyph;
  final Color fill;
  final Color? fg;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: Border.all(color: Colors.white.withValues(alpha: c.isDark ? .24 : .8)),
      ),
      child: Center(child: PNIcon(glyph, size: 14, color: fg ?? c.textPrimary)),
    );
  }
}

/// A row's background after a change: green (~16%), held briefly, then
/// faded over ~1.5s. Token 0 is no glow.
class _Glow extends StatelessWidget {
  const _Glow({required this.token, required this.child});
  final int token;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (token == 0) return child;
    final g = context.pn.colors.accentWord;
    return TweenAnimationBuilder<double>(
      key: ValueKey(token),
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 1900),
      curve: const Interval(.2, 1, curve: Curves.easeOut),
      builder: (_, t, child) => ColoredBox(
        color: g.withValues(alpha: .16 * t),
        child: child,
      ),
      child: child,
    );
  }
}

// ── Photo preview ──

/// "Your new photo": the picked photo in the ring. True: Use photo; false:
/// Choose another.
class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({required this.photo});
  final ImageProvider photo;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Your new photo',
          textAlign: TextAlign.center,
          style: PNTypography.titleL.copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: 4),
        Text(
          'It shows on your profile and in App Settings.',
          textAlign: TextAlign.center,
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 16),
        Center(
          child: ProfileAvatar(size: 128, photo: photo, initials: ''),
        ),
        const SizedBox(height: 18),
        PNButton(
          label: 'Use photo',
          size: PNButtonSize.lg,
          expand: true,
          onPressed: () => popIfCurrent(context, true),
        ),
        PNTextButton(label: 'Choose another', onTap: () => popIfCurrent(context, false)),
      ],
    );
  }
}

// ── Name ──

/// "Update your name": the current name, ↓, then the field. Save holds until
/// the name is valid and different. Typing changes only the hint and Save.
class _NameSheet extends StatefulWidget {
  const _NameSheet({required this.current, required this.full});
  final String current;

  /// The NID name (account open): first and last. Otherwise a call name.
  final bool full;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final _field = TextEditingController(text: widget.current);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  String get _v => _field.text.trim();
  bool get _same => _v == widget.current;
  bool get _valid => validProfileName(_v, full: widget.full);
  bool get _ok => _valid && !_same;

  void _save() {
    if (_ok) popIfCurrent(context, _v);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Update your name', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 4),
        Text(
          widget.full ? 'Your full name, as on your NID.' : 'What should we call you? We use it to greet you.',
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 14),
        ChangeCards(
          current: CurrentValueCard(tag: 'Current name', value: widget.current, glyph: PNGlyph.user),
          next: SheetInput(
            fieldKey: const ValueKey('name-field'),
            controller: _field,
            hint: widget.full ? 'Your full name' : 'Your name',
            autofocus: true,
            keyboard: TextInputType.name,
            autofill: const [AutofillHints.name],
            formatters: const [NameFormatter()],
            edge: c.accentWord,
            onSubmitted: _save,
          ),
        ),
        ValueListenableBuilder(
          valueListenable: _field,
          builder: (_, _, _) => !_valid && !_same
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
                  child: Text(
                    widget.full ? 'Your first and last name' : 'At least 2 letters',
                    style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: 16),
        ValueListenableBuilder(
          valueListenable: _field,
          builder: (_, _, _) =>
              PNButton(label: 'Save', size: PNButtonSize.lg, expand: true, onPressed: _ok ? _save : null),
        ),
      ],
    );
  }
}

// ── Email ──

/// "Add your email" / "Update your email": the field, help with typos, and
/// Send code once it's a whole address that isn't the current one.
class _EmailSheet extends StatefulWidget {
  const _EmailSheet({required this.current, required this.initial});
  final String? current;
  final String initial;

  @override
  State<_EmailSheet> createState() => _EmailSheetState();
}

class _EmailSheetState extends State<_EmailSheet> {
  late final _field = TextEditingController(text: widget.initial);

  /// A pause in typing (1.2s): an incomplete address may now say so.
  final _paused = ValueNotifier(false);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _field.addListener(_typed);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _field.dispose();
    _paused.dispose();
    super.dispose();
  }

  String _last = '';
  void _typed() {
    if (_field.text == _last) return; // a selection change
    _last = _field.text;
    _timer?.cancel();
    _paused.value = false;
    _timer = Timer(const Duration(milliseconds: 1200), () => _paused.value = true);
  }

  String get _v => _field.text.trim();
  bool get _same => widget.current != null && _v.toLowerCase() == widget.current!.toLowerCase();
  bool get _ok => validEmail(_v) && !_same;

  /// Wrong and worth saying: once it ends like a domain, or after a pause.
  bool get _incomplete =>
      _v.isNotEmpty &&
      !validEmail(_v) &&
      emailTypo(_v) == null &&
      (RegExp(r'\.[A-Za-z]{2,}$').hasMatch(_v) || _paused.value);

  void _send() {
    if (_ok) popIfCurrent(context, _v);
  }

  void _use(String fix) {
    HapticFeedback.selectionClick();
    _field.value = TextEditingValue(
      text: fix,
      selection: TextSelection.collapsed(offset: fix.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final current = widget.current;
    final watch = Listenable.merge([_field, _paused]);
    final field = ListenableBuilder(
      listenable: watch,
      builder: (_, _) => SheetInput(
        fieldKey: const ValueKey('email-field'),
        controller: _field,
        hint: 'name@example.com',
        autofocus: true,
        keyboard: TextInputType.emailAddress,
        autofill: const [AutofillHints.email],
        formatters: [FilteringTextInputFormatter.deny(RegExp(r'\s'))],
        edge: _same || _incomplete ? c.danger : (current == null ? null : c.accentWord),
        onSubmitted: _send,
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          current == null ? 'Add your email' : 'Update your email',
          style: PNTypography.titleL.copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: 4),
        Text(
          'We’ll send a 6-digit code to it, so use one you can open now.',
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 14),
        ChangeCards(
          current: current == null
              ? null
              : CurrentValueCard(tag: 'Current email', value: current, glyph: PNGlyph.atSign),
          next: field,
        ),
        ListenableBuilder(
          listenable: watch,
          builder: (_, _) {
            final fix = emailTypo(_v);
            final small = PNTypography.caption1.copyWith(fontSize: 12.5);
            final Widget? hint = fix != null
                ? PNPressable(
                    onTap: () => _use(fix),
                    scale: .98,
                    semanticLabel: 'Did you mean $fix? Use it',
                    child: Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(text: 'Did you mean '),
                          TextSpan(
                            text: fix,
                            style: TextStyle(color: c.accentWord, fontWeight: FontWeight.w600),
                          ),
                          const TextSpan(text: '?'),
                        ],
                      ),
                      style: small.copyWith(color: c.textSecondary),
                    ),
                  )
                : _same
                ? Text('That’s already your email.', style: small.copyWith(color: c.danger))
                : _incomplete
                ? Text(
                    'That’s not a full email address. Check it and try again.',
                    style: small.copyWith(color: c.danger),
                  )
                : null;
            return hint == null
                ? const SizedBox.shrink()
                : Padding(padding: const EdgeInsets.fromLTRB(6, 8, 6, 0), child: hint);
          },
        ),
        const SizedBox(height: 16),
        ListenableBuilder(
          listenable: _field,
          builder: (_, _) =>
              PNButton(label: 'Send code', size: PNButtonSize.lg, expand: true, onPressed: _ok ? _send : null),
        ),
      ],
    );
  }
}

// ── Communication address ──

/// The change of address, over the profile: it slides up while the profile
/// dims. Returns the new address line once updated; null when left.
Future<String?> openAddressChange(BuildContext context, {required SettingsState settings, ProofPicker? pick}) {
  final still = MediaQuery.of(context).disableAnimations;
  return Navigator.of(context).push<String>(
    PageRouteBuilder<String>(
      opaque: false,
      barrierColor: Colors.black.withValues(alpha: .45),
      transitionDuration: const Duration(milliseconds: 460),
      reverseTransitionDuration: PNMotion.sheetIn,
      pageBuilder: (_, _, _) => ObPage(
        child: AddressChangeFlow(settings: settings, pick: pick),
      ),
      transitionsBuilder: (_, a, _, child) {
        final curved = CurvedAnimation(parent: a, curve: PNMotion.sheet);
        // Reduce Motion: a fade, no slide.
        if (still) return FadeTransition(opacity: curved, child: child);
        return SlideTransition(
          position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(curved),
          child: child,
        );
      },
    ),
  );
}

/// "Communication Address" (✕ only, a stacking flow): the current address,
/// the picker rising by itself, then the new address with its proof, checked
/// before Update address.
class AddressChangeFlow extends StatefulWidget {
  const AddressChangeFlow({super.key, required this.settings, this.pick});
  final SettingsState settings;
  final ProofPicker? pick;

  @override
  State<AddressChangeFlow> createState() => _AddressChangeFlowState();
}

class _AddressChangeFlowState extends State<AddressChangeFlow> {
  SettingsState get _s => widget.settings;

  /// The new address's line, once picked.
  String? _new;
  final _proof = Proof();

  /// A file being checked (about a second).
  ProofFile? _checking;
  bool _updating = false;

  @override
  void initState() {
    super.initState();
    // As the page settles, the picker rises by itself.
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      if (mounted && _new == null && (ModalRoute.of(context)?.isCurrent ?? false)) _choose();
    });
  }

  static String _plain(String a) => a.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  Future<void> _choose() async {
    final a = await showAddressSheet(
      context,
      title: 'New communication address',
      reject: (a) => _plain(a.line) == _plain(_s.address) ? 'That’s already your communication address.' : null,
    );
    if (a == null || !mounted) return;
    await _sheetGone();
    if (!mounted) return;
    setState(() {
      // A different address needs its own proof.
      if (_new != a.line) {
        _proof.file = null;
        _checking = null;
      }
      _new = a.line;
    });
  }

  Future<void> _upload() async {
    final type = _proof.type;
    if (type == null) return;
    final file = await pickProof(context, photoName: '$type photo', pick: widget.pick);
    if (file == null || !mounted) return;
    setState(() => _checking = file);
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!mounted || _checking != file) return;
    if (_s.failProof) {
      _s.setFailProof(false);
      setState(() => _checking = null);
      HapticFeedback.heavyImpact();
      final again = await showPNAlert(
        context,
        icon: PNGlyph.alertCircle,
        title: 'Document not verified',
        message:
            'We couldn’t verify this proof of address. Make sure it’s clear, recent and shows your name '
            'and the new address, then try again.',
        confirmLabel: 'Try again',
        cancelLabel: 'Contact support',
        stacked: true,
      );
      if (again == false && mounted) showPNToast(context, 'Contact support · coming soon');
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _proof.file = file;
      _checking = null;
    });
  }

  Future<void> _update() async {
    setState(() => _updating = true);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    HapticFeedback.heavyImpact();
    popIfCurrent(context, _new);
  }

  /// ✕: straight out before an address is picked; after, it asks.
  Future<void> _close() async {
    if (_updating) return;
    if (_new != null) {
      final leave = await showPNAlert(
        context,
        title: 'Stop updating your address?',
        message: 'What you’ve entered won’t be saved. Your current one stays.',
        cancelLabel: 'Keep going',
        confirmLabel: 'Leave',
        destructive: true,
      );
      if (leave != true || !mounted) return;
    }
    popIfCurrent<String>(context);
  }

  @override
  Widget build(BuildContext context) {
    final picked = _new != null;
    final ready = _proof.file != null && _checking == null;
    final current = CurrentValueCard(tag: 'Current address', value: _s.address, glyph: PNGlyph.home);
    return PopScope(
      canPop: !picked && !_updating,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Column(
        children: [
          FlowHeader(title: 'Communication', accent: ' Address', onClose: _close),
          Expanded(
            child: ObConversation(
              stepKey: (_new, _proof.file != null),
              dock: Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 8),
                child: picked
                    ? PNButton(
                        label: 'Update address',
                        size: PNButtonSize.lg,
                        expand: true,
                        loading: _updating,
                        loadingLabel: 'Updating your address…',
                        onPressed: ready ? _update : null,
                      )
                    : PNButton(
                        label: 'Choose the new address',
                        size: PNButtonSize.lg,
                        expand: true,
                        onPressed: _choose,
                      ),
              ),
              children: picked
                  ? [
                      const SizedBox(height: 6),
                      ChangeCards(
                        current: current,
                        next: SpringIn(
                          key: ValueKey(_new),
                          child: NewValueCard(tag: 'New address', value: _new!, glyph: PNGlyph.mapPin, onEdit: _choose),
                        ),
                      ),
                      const SizedBox(height: 22),
                      const _After(
                        delay: Duration(milliseconds: 120),
                        child: FlowQuestion(
                          title: 'Add proof of your new address',
                          subtitle: 'A recent document that shows your name and the new address.',
                        ),
                      ),
                      const SizedBox(height: 14),
                      _After(
                        delay: const Duration(milliseconds: 220),
                        child: ProofCard(
                          kind: ProofKind.address,
                          proof: _proof,
                          onPickType: (t) => setState(() => _proof.type = t),
                          onUpload: _upload,
                          onRemove: () => setState(() => _proof.file = null),
                          checking: _checking,
                          checked: true,
                        ),
                      ),
                    ]
                  : [
                      const SizedBox(height: 6),
                      current,
                      const SizedBox(height: 22),
                      const FlowQuestion(
                        title: 'What’s your new communication address?',
                        subtitle: 'Pick it step by step: division, district, area, then your road and house.',
                      ),
                    ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows [child] after [delay], so the parts of a step land in order.
class _After extends StatefulWidget {
  const _After({required this.delay, required this.child});
  final Duration delay;
  final Widget child;

  @override
  State<_After> createState() => _AfterState();
}

class _AfterState extends State<_After> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(widget.delay, () {
      if (mounted) setState(() => _shown = true);
    });
  }

  @override
  Widget build(BuildContext context) => _shown ? widget.child : const SizedBox.shrink();
}

// ── Demo ──

/// Press and hold "My Profile": what's on file, and the next upload that
/// fails. The stage follows the app's own (the logo's Demo sheet).
Future<void> _showProfileDemo(BuildContext context, SettingsState s) => showGlassSheet<void>(
  context,
  builder: (ctx) => ListenableBuilder(
    listenable: s,
    builder: (ctx, _) {
      final c = ctx.pn.colors;
      Widget toggle(String label, String line, bool value, ValueChanged<bool> on) => MergeSemantics(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                    Text(line, style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CupertinoSwitch(value: value, activeTrackColor: c.accentWord, onChanged: on),
            ],
          ),
        ),
      );
      const demoEmail = 'mariah391@gmail.com';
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
          const SizedBox(height: 4),
          Text(
            'The stage follows the app’s own: hold the logo on Home to change it.',
            style: PNTypography.caption1.copyWith(color: c.textSecondary),
          ),
          SettingsGroup(
            label: 'What’s on file',
            rows: [
              toggle('Email added', s.email ?? 'Otherwise + and “Not added yet”', s.email != null, (v) {
                s.setEmail(v ? demoEmail : null);
              }),
              toggle('Profile photo', 'Otherwise initials', s.photo != null, (v) {
                s.setPhoto(v ? sampleProfilePhoto : null);
              }),
              toggle('TFN on file', 'Otherwise “Not available”', s.tfn != null, (v) {
                s.setTfn(v ? '482 109 376' : null);
              }),
            ],
          ),
          SettingsGroup(
            label: 'Make the next attempt fail',
            rows: [
              toggle('Next upload fails verification', 'Shows “Document not verified”', s.failProof, s.setFailProof),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Also in the demo: the email code 000000 is wrong and 111111 has expired; any other six digits work.',
            style: PNTypography.caption2.copyWith(color: c.textSecondary),
          ),
        ],
      );
    },
  ),
);
