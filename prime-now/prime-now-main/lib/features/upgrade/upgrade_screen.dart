import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../design_system/design_system.dart';
import '../account/account_state.dart';
import '../dashboard/overlays/widget_sheets.dart' show showGlassSheet;
import '../onboarding/address_sheet.dart' show showAddressSheet;
import '../onboarding/onboarding_data.dart' show occupations;
import '../onboarding/onboarding_ui.dart';
import '../transfer/flow_ui.dart';
import 'upgrade_data.dart';
import '../../brand/brand_config.dart';

/// Gets the file for a proof from the camera, Photos or Files. Null:
/// cancelled.
typedef ProofPicker = Future<ProofFile?> Function(ProofSource source);

/// The picker uploads use; tests swap in their own.
ProofPicker proofPicker = pickProofFile;

/// The phone's own pickers.
Future<ProofFile?> pickProofFile(ProofSource source) async {
  if (source == ProofSource.files) {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png']);
    if (f == null) return null;
    return ProofFile(name: f.name, bytes: await f.xFile.length(), path: f.path);
  }
  final x = await ImagePicker().pickImage(
    source: source == ProofSource.camera ? ImageSource.camera : ImageSource.gallery,
    imageQuality: 85,
  );
  if (x == null) return null;
  return ProofFile(name: x.name, bytes: await x.length(), path: x.path);
}

/// Picks a proof's file: the iOS options (Take Photo / Photo Library /
/// Choose File), then the phone's picker ([pick], or [proofPicker]). A photo
/// is named [photoName] ("Utility bill photo.jpg") rather than the picker's
/// generated name. Null when cancelled, unavailable or over 5 MB (it says so).
Future<ProofFile?> pickProof(BuildContext context, {required String photoName, ProofPicker? pick}) async {
  final source = await showCupertinoModalPopup<ProofSource>(
    context: context,
    // The standard iOS look (system blue), not the app's violet.
    builder: (ctx) => CupertinoTheme(
      data: const CupertinoThemeData(primaryColor: CupertinoColors.systemBlue),
      child: CupertinoActionSheet(
        actions: [
          for (final (s, label) in [
            (ProofSource.camera, 'Take Photo'),
            (ProofSource.photos, 'Photo Library'),
            (ProofSource.files, 'Choose File'),
          ])
            CupertinoActionSheetAction(onPressed: () => Navigator.of(ctx).pop(s), child: Text(label)),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
      ),
    ),
  );
  if (source == null || !context.mounted) return null;
  ProofFile? file;
  try {
    file = await (pick ?? proofPicker)(source);
  } on PlatformException {
    if (context.mounted) showPNToast(context, 'That isn’t available here. Try another option.');
    return null;
  }
  if (file == null || !context.mounted) return null;
  // Photos come back with generated names ("image_picker_4BDE…"): call them
  // what they are.
  if (source != ProofSource.files) {
    file = ProofFile(name: '$photoName.${file.format.toLowerCase()}', bytes: file.bytes, path: file.path);
  }
  if (file.bytes > 5 * 1024 * 1024) {
    showPNToast(context, 'That file is over 5 MB. Try a smaller one.');
    return null;
  }
  return file;
}

/// Opens the upgrade over Home; it slides up and closes back to Home.
Future<void> openUpgrade(
  BuildContext context, {
  required AccountState account,
  required UpgradeProfile profile,
  ProofPicker? pick,
  bool demo = true,
}) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    transitionDuration: PNMotion.sheetIn,
    reverseTransitionDuration: PNMotion.base,
    pageBuilder: (_, a, _) => SlideTransition(
      position: Tween(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: a, curve: PNMotion.sheet)),
      child: UpgradeView(account: account, profile: profile, pick: pick, demo: demo),
    ),
  ),
);

const _steps = ['Your income', 'Your address'];

/// Simplified → Regular: an intro, step 1 (income and its proof), step 2
/// (address and its proof, with Apply), then the account is Regular.
class UpgradeView extends StatefulWidget {
  const UpgradeView({
    super.key,
    required this.account,
    required this.profile,
    this.pick,
    this.demo = true,
  });

  final AccountState account;
  final UpgradeProfile profile;

  /// Null: [proofPicker].
  final ProofPicker? pick;

  /// Demo builds: holding the intro's title opens the demo controls.
  final bool demo;

  @override
  State<UpgradeView> createState() => _UpgradeViewState();
}

class _UpgradeViewState extends State<UpgradeView> {
  late final _u = Upgrade(widget.profile);

  @override
  void dispose() {
    _u.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).maybePop();

  Future<void> _upload(ProofKind k) async {
    final file = await pickProof(context, photoName: '${_u.proof(k).type} photo', pick: widget.pick);
    if (file == null || !mounted) return;
    if (_u.uploaded(k, file)) {
      HapticFeedback.lightImpact();
      return;
    }
    final retry = await showPNAlert(
      context,
      title: 'Document not verified',
      message: 'We couldn’t verify this ${k.lower}. Make sure it’s clear, recent and in your name, then try again.',
      cancelLabel: 'Contact support',
      confirmLabel: 'Try again',
    );
    if (retry == false && mounted) showPNToast(context, 'Opening Support');
  }

  Future<void> _changeAddress() async {
    final a = await showAddressSheet(context, title: 'Your present address');
    if (a != null) _u.changeAddress(a);
  }

  void _apply() {
    widget.account.upgradeToRegular();
    HapticFeedback.mediumImpact();
    _u.applied();
  }

  @override
  Widget build(BuildContext context) => ObPage(
    child: ListenableBuilder(
      listenable: _u,
      builder: (context, _) => AnimatedSwitcher(
        duration: PNMotion.base,
        child: KeyedSubtree(
          key: ValueKey(_u.page),
          child: switch (_u.page) {
            UpgradePage.intro => _Intro(u: _u, demo: widget.demo, onClose: _close),
            UpgradePage.income => _Income(u: _u, onClose: _close, onUpload: _upload),
            UpgradePage.address => _Address(
              u: _u,
              onClose: _close,
              onUpload: _upload,
              onChangeAddress: _changeAddress,
              onApply: _apply,
            ),
            UpgradePage.done => _Done(onHome: _close),
          },
        ),
      ),
    ),
  );
}

FlowHeader _header({VoidCallback? onBack, required VoidCallback onClose, VoidCallback? onTitleHold}) =>
    FlowHeader(title: 'Upgrade', accent: ' Account', onClose: onClose, onBack: onBack, onTitleHold: onTitleHold);

// ── Intro ──

class _Intro extends StatelessWidget {
  const _Intro({required this.u, required this.demo, required this.onClose});
  final Upgrade u;
  final bool demo;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    return Column(
      children: [
        // Demo builds: press and hold the title for who is upgrading.
        _header(onClose: onClose, onTitleHold: demo ? () => _showUpgradeDemo(context, u) : null),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(PNSpace.edge, 16, PNSpace.edge, 20),
            child: SpringIn(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        const TextSpan(text: 'Send and spend '),
                        TextSpan(
                          text: 'ten times more',
                          style: TextStyle(color: c.accentWord),
                        ),
                      ],
                    ),
                    style: PNTypography.title.copyWith(color: c.textPrimary, fontSize: 24, height: 1.2),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'A Regular account raises your limits. Two short steps, about 2 minutes.',
                    style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  const _LimitsUp(),
                  const ObLabel('You’ll need'),
                  const InfoLines([
                    (PNGlyph.fileText, 'A proof of income, like a bank statement'),
                    (PNGlyph.home, 'A proof of address, like a utility bill'),
                  ]),
                ],
              ),
            ),
          ),
        ),
        ObDock(primary: 'Let’s go', onPrimary: u.begin),
      ],
    );
  }
}

/// Daily and monthly transfer limits, before → after.
class _LimitsUp extends StatelessWidget {
  const _LimitsUp();

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    String tk(double v) => pnTaka(v, decimals: false).replaceFirst(' ', '');
    Widget row(String label, double from, double to) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5)),
          ),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: tk(from)),
                TextSpan(
                  text: '  →  ',
                  style: TextStyle(color: c.accentWord),
                ),
                TextSpan(text: tk(to)),
              ],
            ),
            style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14),
          ),
        ],
      ),
    );
    return PNGlass(
      radius: BorderRadius.circular(20),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      child: Column(
        children: [
          row('Daily transfer', simplifiedLimits.daily, regularLimits.daily),
          Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
          row('Monthly transfer', simplifiedLimits.monthly, regularLimits.monthly),
        ],
      ),
    );
  }
}

// ── Step 1: income ──

class _Income extends StatelessWidget {
  const _Income({required this.u, required this.onClose, required this.onUpload});
  final Upgrade u;
  final VoidCallback onClose;
  final ValueChanged<ProofKind> onUpload;

  @override
  Widget build(BuildContext context) {
    final sub = u.sub;
    final fetched = u.kase == UpgradeCase.existing;
    final r = u.profile.record;
    return Column(
      children: [
        _header(onClose: onClose),
        Expanded(
          child: ObConversation(
            stepKey: ('income', sub),
            top: const StepBar(current: 0, done: {}, titles: _steps),
            dock: switch (sub) {
              IncomeSub.monthly => FlowPanel(
                child: AmountEntry(
                  key: const ValueKey('monthly'),
                  balance: 0,
                  quick: const [],
                  initial: u.monthly,
                  line: (_) => (text: 'per month', warn: false),
                  onContinue: u.setMonthly,
                ),
              ),
              IncomeSub.proof => ObDock(
                primary: 'Continue',
                onPrimary: u.has(ProofKind.income) ? u.toAddress : null,
              ),
              _ => null,
            },
            children: [
              if (!fetched) ...pinsThen(_pins()) else const SizedBox(height: 14),
              ...switch (sub) {
                IncomeSub.occupation => [
                  const FlowQuestion(key: ValueKey('q-occ'), title: 'What do you do?'),
                  const SizedBox(height: 14),
                  ChoiceList<String>(
                    items: [for (final o in occupations) choice(o)],
                    current: u.occupation,
                    onPick: u.pickOccupation,
                  ),
                ],
                IncomeSub.role => [
                  FlowQuestion(
                    key: const ValueKey('q-role'),
                    title: 'What’s your role?',
                    subtitle: switch (occupationPhrase(u.occupation!)) {
                      final p? when u.occupationFromOnboarding =>
                        'As $p, which you told us when you opened your account.',
                      _ => u.occupation,
                    },
                  ),
                  const SizedBox(height: 14),
                  ChoiceList<String>(items: [for (final o in u.roles) choice(o)], onPick: u.pickRole),
                ],
                IncomeSub.sector => [
                  const FlowQuestion(key: ValueKey('q-sector'), title: 'Which sector?'),
                  const SizedBox(height: 14),
                  ChoiceList<String>(items: [for (final o in u.sectors) choice(o)], onPick: u.pickSector),
                ],
                IncomeSub.monthly => [
                  const FlowQuestion(
                    key: ValueKey('q-monthly'),
                    title: 'Your monthly income?',
                    subtitle: 'Roughly, before tax. It helps us set your limits.',
                  ),
                ],
                IncomeSub.source => [
                  const FlowQuestion(key: ValueKey('q-source'), title: 'Where does it come from?'),
                  const SizedBox(height: 14),
                  ChoiceList<String>(items: [for (final o in incomeSources) choice(o)], onPick: u.pickSource),
                ],
                IncomeSub.proof => [
                  const FlowQuestion(
                    key: ValueKey('q-proof-income'),
                    title: 'Confirm your income',
                    subtitle: 'Before raising your limits, $kBrandBank needs proof of what you earn.',
                  ),
                  if (fetched) ...[
                    const ObLabel('On file at $kBrandBank'),
                    ReadOut([
                      ('Occupation', '${r.occupation} · ${r.role}'),
                      ('Monthly income', pnTaka(r.monthly, decimals: false).replaceFirst(' ', '')),
                      ('Income source', r.source),
                    ]),
                    const SizedBox(height: 8),
                    const _Fine('Something changed? Visit a branch to update it first.'),
                  ],
                  const SizedBox(height: 14),
                  ProofCard.upgrade(u: u, kind: ProofKind.income, onUpload: () => onUpload(ProofKind.income)),
                ],
              },
            ],
          ),
        ),
      ],
    );
  }

  /// What's answered, except the question being asked again.
  List<Widget> _pins() {
    PinnedCard pin(IncomeSub s, PNGlyph g, String label, String value, {String? detail}) => PinnedCard(
      key: ValueKey(('pin', s)),
      label: label,
      leading: pinGlyph(g),
      value: value,
      detail: detail,
      onEdit: () => u.edit(s),
    );
    final sub = u.sub;
    return [
      if (u.occupation != null && sub != IncomeSub.occupation)
        pin(
          IncomeSub.occupation,
          PNGlyph.briefcase,
          'Occupation',
          u.occupation!,
          detail: u.occupationFromOnboarding ? 'From when you opened your account' : null,
        ),
      if (u.role != null && sub != IncomeSub.role) pin(IncomeSub.role, PNGlyph.idCard, 'Role', u.role!),
      if (u.sector != null && sub != IncomeSub.sector) pin(IncomeSub.sector, PNGlyph.bank, 'Sector', u.sector!),
      if (u.monthly != null && sub != IncomeSub.monthly)
        pin(
          IncomeSub.monthly,
          PNGlyph.calendar,
          'Monthly income',
          pnTaka(u.monthly!, decimals: false).replaceFirst(' ', ''),
        ),
      if (u.source != null && sub != IncomeSub.source)
        pin(IncomeSub.source, PNGlyph.arrowDownLeft, 'Income source', u.source!),
    ];
  }
}

class _Fine extends StatelessWidget {
  const _Fine(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 2),
    child: Text(text, style: PNTypography.caption2.copyWith(color: context.pn.colors.textSecondary)),
  );
}

// ── Step 2: address ──

class _Address extends StatelessWidget {
  const _Address({
    required this.u,
    required this.onClose,
    required this.onUpload,
    required this.onChangeAddress,
    required this.onApply,
  });
  final Upgrade u;
  final VoidCallback onClose;
  final ValueChanged<ProofKind> onUpload;
  final VoidCallback onChangeAddress;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final moved = u.newAddress != null;
    return Column(
      children: [
        _header(onBack: u.back, onClose: onClose),
        Expanded(
          child: ObConversation(
            stepKey: ('address', u.newAddress),
            top: const StepBar(current: 1, done: {0}, titles: _steps),
            dock: ObDock(primary: 'Apply for the upgrade', onPrimary: u.has(ProofKind.address) ? onApply : null),
            children: [
              const SizedBox(height: 14),
              const FlowQuestion(
                key: ValueKey('q-proof-address'),
                title: 'Confirm your address',
                subtitle: '$kBrandBank needs proof of where you live now.',
              ),
              const SizedBox(height: 14),
              PinnedCard(
                key: ValueKey(('pin-address', u.address)),
                label: moved ? 'Present address · new' : 'Present address',
                leading: pinGlyph(PNGlyph.mapPin),
                value: u.address,
                wrap: true,
                detail: moved
                    ? 'Replaces the old one once verified'
                    : u.kase.banksWithUs
                    ? 'From your $kBrandBank account · tap to change'
                    : 'From when you opened your account · tap to change',
                onEdit: onChangeAddress,
              ),
              const SizedBox(height: 10),
              ProofCard.upgrade(u: u, kind: ProofKind.address, onUpload: () => onUpload(ProofKind.address)),
            ],
          ),
        ),
      ],
    );
  }
}

// ── Success ──

class _Done extends StatelessWidget {
  const _Done({required this.onHome});
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) => ObMoment(
    top: const ObCheck(),
    title: 'You’re now a',
    accent: 'Regular',
    rest: ' account holder',
    text: 'Your new limits are live.',
    extra: ReadOut([
      ('Daily transfer', pnTaka(regularLimits.daily, decimals: false).replaceFirst(' ', '')),
      ('Monthly transfer', pnTaka(regularLimits.monthly, decimals: false).replaceFirst(' ', '')),
    ]),
    button: 'Go to Home',
    onButton: onHome,
  );
}

// ── The proof card ──

/// One proof as its own glass area, tinted apart from the screen: the title
/// and ⓘ, "Which one will you upload?" with the document types as chips, and
/// an upload button that follows the choice. Once uploaded: the chosen chip
/// and the file, with ✕ to remove it (the chips come back, the type kept).
///
/// Shared by the upgrade and My Profile's address change. [checking]: a file
/// being checked (its row with a spinner, the chips still open); [checked]
/// adds "· Checked" to the kept file.
class ProofCard extends StatelessWidget {
  const ProofCard({
    super.key,
    required this.kind,
    required this.proof,
    required this.onPickType,
    required this.onUpload,
    required this.onRemove,
    this.checking,
    this.checked = false,
  });

  /// The upgrade's proof of [kind].
  ProofCard.upgrade({Key? key, required Upgrade u, required ProofKind kind, required VoidCallback onUpload})
    : this(
        key: key,
        kind: kind,
        proof: u.proof(kind),
        onPickType: (t) => u.pickType(kind, t),
        onUpload: onUpload,
        onRemove: () => u.removeFile(kind),
      );

  final ProofKind kind;
  final Proof proof;
  final ValueChanged<String> onPickType;
  final VoidCallback onUpload;
  final VoidCallback onRemove;
  final ProofFile? checking;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final p = proof;
    final file = p.file;
    final dark = c.isDark;
    return SpringIn(
      child: Container(
        key: ValueKey(('proof', kind)),
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? const [Color(0x2EFFFFFF), Color(0x268E6CF5)]
                : const [Color(0xD9FFFFFF), Color(0xB3EEE8FD)],
          ),
          border: Border.all(color: dark ? const Color(0x3DFFFFFF) : context.pn.colors.accent.withAlpha(0x29)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .18 : .05),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(kind.title, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15)),
                ),
                PNPressable(
                  onTap: () => showProofInfo(context, kind),
                  scale: .9,
                  semanticLabel: 'Which documents work for ${kind.lower}',
                  child: SizedBox.square(
                    dimension: 36,
                    child: Center(child: PNIcon(PNGlyph.info, size: 19, color: c.textSecondary)),
                  ),
                ),
              ],
            ),
            if (file == null) ...[
              Text(
                'Which one will you upload?',
                style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5),
              ),
              const SizedBox(height: 8),
            ] else
              const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (d, _) in kind.documents)
                    if (file == null || d == p.type)
                      _DocChip(
                        label: d,
                        on: d == p.type,
                        onTap: file == null && checking == null ? () => onPickType(d) : null,
                      ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 12, right: 4),
              child: checking != null
                  ? ProofFileRow(file: checking!, onRemove: null)
                  : file == null
                  ? UploadButton(
                      label: p.type == null ? 'Choose the document type above' : 'Upload ${p.type!.toLowerCase()}',
                      enabled: p.type != null,
                      onTap: onUpload,
                    )
                  : ProofFileRow(file: file, checked: checked, onRemove: onRemove),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small document-type chip; the chosen one violet.
class _DocChip extends StatelessWidget {
  const _DocChip({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final chip = AnimatedContainer(
      duration: PNMotion.fast,
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(17),
        color: on ? context.pn.colors.accent.withAlpha(0xD9) : Colors.white.withValues(alpha: c.isDark ? .1 : .6),
        border: Border.all(
          color: on
              ? Colors.white.withValues(alpha: .4)
              : (c.isDark ? Colors.white.withValues(alpha: .22) : Colors.black.withValues(alpha: .08)),
        ),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          label,
          style: PNTypography.caption1Semi.copyWith(color: on ? Colors.white : c.textPrimary, fontSize: 12.5),
        ),
      ),
    );
    final spoken = on ? '$label, selected' : label;
    if (onTap == null) return Semantics(label: spoken, excludeSemantics: true, child: chip);
    return PNPressable(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap!();
      },
      scale: .95,
      semanticLabel: spoken,
      child: chip,
    );
  }
}

/// The dashed upload button; disabled, it says what's missing and does nothing.
class UploadButton extends StatelessWidget {
  const UploadButton({
    super.key,
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.icon = PNGlyph.upload,
  });
  final String label;

  /// Upload by default; a plus where it adds someone (SME's nominees).
  final PNGlyph icon;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final on = enabled;
    final ink = on ? c.accentWord : c.textSecondary;
    final button = Opacity(
      opacity: on ? 1 : .55,
      child: CustomPaint(
        painter: _Dashed(color: on ? ink.withValues(alpha: .6) : c.textPrimary.withValues(alpha: .35)),
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: on ? ink.withValues(alpha: .07) : Colors.transparent,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (on) ...[PNIcon(icon, size: 18, color: ink), const SizedBox(width: 8)],
              Text(label, style: PNTypography.caption1Semi.copyWith(color: ink, fontSize: 14)),
            ],
          ),
        ),
      ),
    );
    if (!on) return Semantics(label: label, button: true, enabled: false, excludeSemantics: true, child: button);
    return PNPressable(onTap: onTap, scale: .98, semanticLabel: label, child: button);
  }
}

class _Dashed extends CustomPainter {
  const _Dashed({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final rect = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2)).deflate(.75);
    for (final m in (Path()..addRRect(rect)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Dashed old) => old.color != color;
}

/// The uploaded file: thumbnail, name, "PDF · 1.2 MB", and ✕ to remove it.
/// With no [onRemove] it's being checked: "Checking the document…" and a
/// spinner. [checked]: "PDF · 1.2 MB · Checked", the last word green.
class ProofFileRow extends StatelessWidget {
  const ProofFileRow({super.key, required this.file, required this.onRemove, this.checked = false});
  final ProofFile file;
  final VoidCallback? onRemove;
  final bool checked;

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final image = file.isImage && file.path != null;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: c.textPrimary.withValues(alpha: .06),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 46,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(7), color: Colors.white),
            child: image
                ? Image.file(File(file.path!), fit: BoxFit.cover)
                : Center(
                    child: Text(
                      file.format,
                      style: PNTypography.caption3Semi.copyWith(color: const Color(0xFFD9342B), fontSize: 10),
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: PNTypography.caption1Semi.copyWith(color: c.textPrimary, fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: onRemove == null ? 'Checking the document…' : file.detail),
                      if (checked && onRemove != null)
                        TextSpan(
                          text: ' · Checked',
                          style: TextStyle(color: c.accentWord),
                        ),
                    ],
                  ),
                  style: PNTypography.caption2.copyWith(color: c.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (onRemove == null)
            Semantics(
              label: 'Checking the document',
              child: const SizedBox.square(dimension: 44, child: Center(child: CupertinoActivityIndicator(radius: 9))),
            )
          else
            PNPressable(
              onTap: onRemove,
              scale: .9,
              semanticLabel: 'Remove this file',
              child: SizedBox.square(
                dimension: 44,
                child: Center(
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: c.textPrimary.withValues(alpha: .12),
                      border: Border.all(color: c.textPrimary.withValues(alpha: .2)),
                    ),
                    child: Center(child: PNIcon(PNGlyph.close, size: 14, color: c.textPrimary)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// ⓘ: what the proof is for, each accepted document and what qualifies.
Future<void> showProofInfo(BuildContext context, ProofKind kind) => showGlassSheet<void>(
  context,
  builder: (ctx) {
    final c = ctx.pn.colors;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(kind.title, style: PNTypography.titleL.copyWith(color: c.textPrimary)),
        const SizedBox(height: 4),
        Text(
          '${kind.purpose} Any one of these works:',
          style: PNTypography.caption1.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: 10),
        for (final (d, hint) in kind.documents) ...[
          Divider(height: 1, thickness: 1, color: c.textPrimary.withValues(alpha: .1)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d, style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 14)),
                const SizedBox(height: 2),
                Text(hint, style: PNTypography.caption1.copyWith(color: c.textSecondary, fontSize: 12.5)),
              ],
            ),
          ),
        ],
        const SizedBox(height: 6),
        Text('$proofFormats.', style: PNTypography.caption2.copyWith(color: c.textSecondary)),
      ],
    );
  },
);

// ── Demo ──

/// Who is upgrading, and whether the next upload fails.
Future<void> _showUpgradeDemo(BuildContext context, Upgrade u) => showGlassSheet<void>(
  context,
  builder: (ctx) {
    final c = ctx.pn.colors;
    return ListenableBuilder(
      listenable: u,
      builder: (ctx, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Demo', style: PNTypography.titleL.copyWith(color: c.textPrimary)),
          const SizedBox(height: 4),
          Text('Who is upgrading?', style: PNTypography.caption1.copyWith(color: c.textSecondary)),
          const SizedBox(height: 12),
          ChoiceList<UpgradeCase>(
            items: [for (final k in UpgradeCase.values) (value: k, title: k.label, line: k.line, tag: null)],
            current: u.kase,
            onPick: (k) {
              u.setCase(k);
              Navigator.of(ctx).pop();
            },
          ),
          const SizedBox(height: 10),
          MergeSemantics(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Next upload fails verification',
                        style: PNTypography.bodySemi.copyWith(color: c.textPrimary, fontSize: 15),
                      ),
                      Text(
                        'Shows “Document not verified”',
                        style: PNTypography.caption2.copyWith(color: c.textSecondary, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
                CupertinoSwitch(value: u.failNext, activeTrackColor: c.accentWord, onChanged: u.setFailNext),
              ],
            ),
          ),
        ],
      ),
    );
  },
);
