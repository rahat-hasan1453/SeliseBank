import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:image_picker/image_picker.dart';

import '../../../design_system/design_system.dart';
import '../../card/frost/frost_card_widgets.dart' show FrostPillButton;
import '../../settings/settings_data.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import 'frost_profile_widgets.dart';

/// Profile → My profile: the photo, then account, contact and personal
/// details. Content follows the Figma "My Profile" screen; name, email,
/// communication address and photo change here. The mobile number and
/// permanent address change only at a branch.
class FrostMyProfilePage extends StatelessWidget {
  const FrostMyProfilePage({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(
    context,
    rootNavigator: true,
  ).push(CupertinoPageRoute<void>(builder: (_) => const FrostMyProfilePage()));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: frostProfile,
    builder: (context, _) {
      final s = frostProfile;
      final p = s.profile;
      Widget edit(String label, VoidCallback onTap) =>
          FrostPillButton(label: label, icon: HugeIcons.strokeRoundedPencilEdit02, onTap: onTap);
      return FrostFlowShell(
        title: 'My profile',
        onLeading: () => Navigator.of(context).pop(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          children: [
            Center(child: _PhotoEditor(state: s)),
            const SizedBox(height: 12),
            Text(s.displayName, textAlign: TextAlign.center, style: PNFrost.style(21, FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              'Customer ID ${p.customerId}',
              textAlign: TextAlign.center,
              style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted),
            ),
            const SizedBox(height: 24),
            const FrostLabel('Account'),
            const SizedBox(height: 8),
            FrostGroup(
              children: [
                FrostInfoRow('Name', s.name, action: edit('Edit', () => _editName(context))),
                FrostInfoRow('Username', s.username),
              ],
            ),
            const SizedBox(height: 20),
            const FrostLabel('Contact'),
            const SizedBox(height: 8),
            FrostGroup(
              children: [
                FrostInfoRow('Mobile number', p.maskedPhone),
                FrostInfoRow(
                  'Email',
                  s.email ?? 'Not added yet',
                  dim: s.email == null,
                  action: edit(s.email == null ? 'Add' : 'Edit', () => _editEmail(context)),
                ),
                FrostInfoRow('Permanent address', p.permanentAddress),
                FrostInfoRow(
                  'Communication address',
                  s.address,
                  action: edit('Edit', () => _editAddress(context)),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const FrostLabel('Personal'),
            const SizedBox(height: 8),
            FrostGroup(
              children: [
                FrostInfoRow('Date of birth', maskedDob(p.dob)),
                FrostInfoRow('TFN number', s.tfn ?? 'Not available', dim: s.tfn == null),
                FrostInfoRow('Marital status', p.marital),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HugeIcon(icon: HugeIcons.strokeRoundedInformationCircle, size: 16, color: PNFrost.textMuted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'To change your mobile number or permanent address, visit any branch with your NID.',
                    style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );

  void _editName(BuildContext context) => _editText(
    context,
    title: 'Change name',
    label: 'Full name, as on your NID',
    initial: frostProfile.name,
    check: (v) => validProfileName(v, full: true) ? null : 'Write your first and last name',
    save: frostProfile.setName,
    done: 'Name updated',
  );

  void _editEmail(BuildContext context) => _editText(
    context,
    title: frostProfile.email == null ? 'Add email' : 'Change email',
    label: 'Email',
    initial: frostProfile.email ?? '',
    check: (v) {
      final typo = emailTypo(v);
      if (typo != null) return 'Did you mean $typo?';
      return validEmail(v) ? null : 'Write a whole email, like name@gmail.com';
    },
    save: frostProfile.setEmail,
    done: 'Email saved',
  );

  void _editAddress(BuildContext context) => _editText(
    context,
    title: 'Change communication address',
    label: 'Where you live now',
    initial: frostProfile.address,
    check: (v) => v.trim().length >= 10 ? null : 'Add the house, road and area',
    save: frostProfile.setAddress,
    done: 'Address updated',
  );
}

/// A sheet with one field and Save. [check] returns what's wrong, or null.
void _editText(
  BuildContext context, {
  required String title,
  required String label,
  required String initial,
  required String? Function(String) check,
  required ValueChanged<String> save,
  required String done,
}) => showFrostSheet<void>(
  context,
  (_) => _EditSheet(
    title: title,
    label: label,
    initial: initial,
    check: check,
    save: (v) {
      save(v);
      showPNToast(context, done);
    },
  ),
);

/// Owns its field, so the text stays until the sheet has slid away.
class _EditSheet extends StatefulWidget {
  const _EditSheet({
    required this.title,
    required this.label,
    required this.initial,
    required this.check,
    required this.save,
  });

  final String title;
  final String label;
  final String initial;
  final String? Function(String) check;
  final ValueChanged<String> save;

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final _ctrl = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    final v = _ctrl.text.trim();
    final wrong = widget.check(v);
    if (wrong != null) return setState(() => _error = wrong);
    Navigator.pop(context);
    widget.save(v);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(widget.title, style: PNFrost.style(18, FontWeight.w700)),
      const SizedBox(height: 14),
      FrostField(
        label: widget.label,
        controller: _ctrl,
        autofocus: true,
        onChanged: (_) => setState(() => _error = null),
      ),
      if (_error != null) ...[
        const SizedBox(height: 8),
        Text(_error!, style: PNFrost.style(12.5, FontWeight.w500, color: const Color(0xFFFF9A9A))),
      ],
      const SizedBox(height: 16),
      FrostCta(label: 'Save', onTap: _save),
    ],
  );
}

/// The photo with a camera badge: add, change or remove it.
class _PhotoEditor extends StatelessWidget {
  const _PhotoEditor({required this.state});

  final SettingsState state;

  Future<void> _pick(BuildContext context, ImageSource source) async {
    Navigator.pop(context);
    try {
      final x = await ImagePicker().pickImage(source: source, imageQuality: 85, maxWidth: 1200);
      if (x == null) return;
      state.setPhoto(MemoryImage(await x.readAsBytes()));
    } catch (_) {
      if (context.mounted) showPNToast(context, source == ImageSource.camera ? 'No camera here' : 'Could not open photos');
    }
  }

  void _options(BuildContext context) => showFrostSheet<void>(
    context,
    (c) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Profile photo', style: PNFrost.style(18, FontWeight.w700)),
        const SizedBox(height: 12),
        FrostOption(
          title: 'Choose from library',
          leading: const HugeIcon(icon: HugeIcons.strokeRoundedImage01, size: 22, color: PNFrost.text),
          onTap: () => _pick(c, ImageSource.gallery),
        ),
        const SizedBox(height: 8),
        FrostOption(
          title: 'Take a photo',
          leading: const HugeIcon(icon: HugeIcons.strokeRoundedCamera01, size: 22, color: PNFrost.text),
          onTap: () => _pick(c, ImageSource.camera),
        ),
        if (state.photo != null) ...[
          const SizedBox(height: 8),
          FrostOption(
            title: 'Remove photo',
            leading: const HugeIcon(icon: HugeIcons.strokeRoundedDelete02, size: 22, color: Color(0xFFFF9A9A)),
            trailing: const SizedBox.shrink(),
            onTap: () {
              Navigator.pop(c);
              state.setPhoto(null);
            },
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: () => _options(context),
    semanticLabel: 'Change photo',
    child: SizedBox.square(
      dimension: 108,
      child: Stack(
        children: [
          FrostAvatar(photo: state.photo, initials: state.initials, size: 108),
          Positioned(
            right: 2,
            bottom: 2,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: PNFrost.text,
                border: Border.all(color: PNFrost.canvas, width: 3),
              ),
              child: const Center(
                child: HugeIcon(icon: HugeIcons.strokeRoundedCamera01, size: 16, color: Color(0xFF0B1230)),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
