import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import '../../../brand/brand_config.dart';
import '../../transfer/frost/frost_flow_shell.dart';
import '../../transfer/frost/frost_form.dart';
import '../../transfer/frost/frost_other_steps.dart';
import 'frost_add_data.dart';
import 'frost_add_widgets.dart';

/// "Add account" / "Add card": its own page, opened from the From sheet. An
/// account is a 13-digit number; a card is its 16 digits, expiry and CVV.
/// Returns the new source (or null if the user backed out).
class FrostAddSourcePage extends StatefulWidget {
  const FrostAddSourcePage({super.key, required this.account});

  final bool account;

  static Future<FrostSavedCard?> open(BuildContext context, {required bool account}) =>
      Navigator.of(context, rootNavigator: true).push<FrostSavedCard>(
        PageRouteBuilder<FrostSavedCard>(
          opaque: true,
          transitionDuration: const Duration(milliseconds: 380),
          reverseTransitionDuration: const Duration(milliseconds: 260),
          pageBuilder: (_, _, _) => FrostAddSourcePage(account: account),
          transitionsBuilder: (_, a, _, child) {
            final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
            return FadeTransition(
              opacity: c,
              child: SlideTransition(position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(c), child: child),
            );
          },
        ),
      );

  @override
  State<FrostAddSourcePage> createState() => _FrostAddSourcePageState();
}

class _FrostAddSourcePageState extends State<FrostAddSourcePage> {
  final _no = TextEditingController(), _exp = TextEditingController(), _cvv = TextEditingController();
  final _holder = TextEditingController();
  bool _save = true;

  /// The account's bank; null is our own.
  FrostInst? _bank;

  int get _len => widget.account ? (_bank == null ? 13 : 16) : 16;

  /// The number without the card's dashes.
  String get _digits => _no.text.replaceAll('-', '');

  bool get _ok => widget.account
      ? _holder.text.trim().length >= 3 && (_bank == null ? _digits.length == 13 : _digits.length >= 10)
      : _holder.text.trim().length >= 3 &&
            _digits.length == 16 &&
            frostCardNumberError(_digits) == null &&
            _exp.text.length == 5 &&
            frostExpiryError(_exp.text) == null &&
            _cvv.text.length == 3;

  @override
  void dispose() {
    _no.dispose();
    _exp.dispose();
    _cvv.dispose();
    _holder.dispose();
    super.dispose();
  }

  /// Bank Name: ours, or any other bank from the same searchable list.
  Future<void> _pickBank() async {
    const ours = FrostInst('', '', Color(0xFF3B5BDB));
    final b = await showModalBottomSheet<FrostInst>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xFF0E1533),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SizedBox(
        height: MediaQuery.sizeOf(c).height * .88,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: FrostOption(
                title: kBrandLegal,
                sub: 'Our own bank',
                selected: _bank == null,
                leading: const HugeIcon(icon: HugeIcons.strokeRoundedBank, size: 22, color: PNFrost.text),
                onTap: () => Navigator.pop(c, ours),
              ),
            ),
            Expanded(child: FrostBankPickStep(onPick: (x) => Navigator.pop(c, x))),
          ],
        ),
      ),
    );
    if (b == null) return;
    setState(() {
      _bank = identical(b, ours) ? null : b;
      if (_no.text.length > _len) _no.text = _no.text.substring(0, _len);
    });
  }

  void _submit() {
    final n = _digits;
    Navigator.of(context).pop(
      FrostSavedCard(
        brand: widget.account ? 'account' : (n.startsWith('4') ? 'visa' : 'mastercard'),
        no: n.substring(n.length - 4),
        type: widget.account ? (_bank == null ? 'Savings account' : '${_bank!.label} account') : 'Credit card',
        from: const Color(0xFF3A3D48),
        to: const Color(0xFF16171C),
        holder: _holder.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final acct = widget.account;
    return FrostFlowShell(
      title: acct ? 'Add account' : 'Add card',
      closes: true,
      onLeading: () => Navigator.of(context).pop(),
      cta: FrostCta(label: acct ? 'Add account' : 'Add card', enabled: _ok, onTap: _submit),
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        children: [
          FrostH1(
            acct ? 'Which account?' : 'Which card?',
            sub: 'You can only add money from your own ${acct ? 'accounts' : 'cards'}.',
          ),
          const SizedBox(height: 16),
          FrostField(
            label: acct ? 'Account Holder Name' : 'Card Holder Name',
            controller: _holder,
            hint: 'Full name',
            caps: TextCapitalization.words,
            autofocus: true,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          FrostField(
            label: acct ? 'Account Number' : 'Card number · 16 digits',
            controller: _no,
            digits: true,
            maxLength: _len,
            formatters: acct ? const [] : const [FrostCardNumberFormat()],
            hint: acct ? null : '0000-0000-0000-0000',
            prefix: acct
                ? null
                : const HugeIcon(icon: HugeIcons.strokeRoundedCreditCard, size: 20, color: PNFrost.textSoft),
            onChanged: (_) => setState(() {}),
          ),
          if (!acct) _FieldError(frostCardNumberError(_digits)),
          if (acct) ...[
            const SizedBox(height: 12),
            _BankField(bank: _bank, onTap: _pickBank),
          ],
          if (!acct) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FrostField(
                    label: 'Expiry (MM/YY)',
                    controller: _exp,
                    digits: true,
                    maxLength: 4,
                    formatters: const [FrostExpiryFormat()],
                    hint: 'MM/YY',
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FrostField(
                    label: 'CVV',
                    controller: _cvv,
                    digits: true,
                    maxLength: 3,
                    hint: '•••',
                    obscure: true,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
            _FieldError(frostExpiryError(_exp.text)),
            const SizedBox(height: 12),
            FrostToggleRow(
              title: 'Save this card',
              sub: 'Add from it in one tap next time',
              value: _save,
              onChanged: (v) => setState(() => _save = v),
            ),
          ],
          const SizedBox(height: 14),
          Text(
            acct
                ? '${_bank == null ? 'Account numbers are 13 digits' : 'Account numbers are 10 to 16 digits'}.'
                : 'Card numbers are 16 digits.',
            style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
          ),
        ],
      ),
    );
  }
}

/// The From sheet for the chosen kind: your accounts (or cards) and one button
/// to add another. Pops a [FrostSavedCard], or `true` to add one.
Future<Object?> showFrostFromSheet(
  BuildContext context, {
  required bool account,
  required List<FrostSavedCard> sources,
  FrostSavedCard? current,
}) => showModalBottomSheet<Object>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  builder: (_) => _FromSheet(account: account, sources: sources, current: current),
);

class _FromSheet extends StatelessWidget {
  const _FromSheet({required this.account, required this.sources, required this.current});

  final bool account;
  final List<FrostSavedCard> sources;
  final FrostSavedCard? current;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final noun = account ? 'account' : 'card';
    return Container(
      constraints: BoxConstraints(maxHeight: mq.size.height * .85),
      padding: EdgeInsets.fromLTRB(16, 10, 16, 16 + mq.padding.bottom),
      decoration: const BoxDecoration(
        color: Color(0xFF0B1230),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: Color(0x26FFFFFF))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: const Color(0x40FFFFFF), borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Text('Your ${noun}s', style: PNFrost.style(18, FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Pick the $noun to add money from.', style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted)),
          const SizedBox(height: 14),
          if (sources.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text('No $noun added yet.', style: PNFrost.style(13.5, FontWeight.w400, color: PNFrost.textSoft)),
            )
          else
            Flexible(
              child: SingleChildScrollView(
                child: FrostGlass(
                  child: Column(
                    children: [
                      for (final c in sources)
                        PNPressable(
                          onTap: () => Navigator.of(context).pop(c),
                          semanticLabel: '${c.label}, ${c.type}',
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            color: c == current ? const Color(0x1F9DB8FF) : Colors.transparent,
                            child: Row(
                              children: [
                                if (account)
                                  Container(
                                    width: 46,
                                    height: 30,
                                    decoration: BoxDecoration(color: const Color(0x249DB8FF), borderRadius: BorderRadius.circular(8)),
                                    child: const Center(child: HugeIcon(icon: HugeIcons.strokeRoundedBank, size: 17, color: Color(0xFFCFE0FF))),
                                  )
                                else
                                  FrostCardBadge(c),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(c.label, style: PNFrost.style(13.5, FontWeight.w600)),
                                      Text(c.type, style: PNFrost.style(11, FontWeight.w400, color: PNFrost.textMuted)),
                                    ],
                                  ),
                                ),
                                if (c == current) const Icon(Icons.check_rounded, size: 18, color: Color(0xFF9DB8FF)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          _AddButton(label: 'Add $noun', onTap: () => Navigator.of(context).pop(true)),
        ],
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 48,
      decoration: BoxDecoration(
        color: const Color(0x12FFFFFF),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0x4DFFFFFF)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add_rounded, size: 17, color: PNFrost.text),
          const SizedBox(width: 6),
          Text(label, style: PNFrost.style(14, FontWeight.w600)),
        ],
      ),
    ),
  );
}

/// Bank Name: a read-only input that opens the bank list, with a down arrow.
class _BankField extends StatelessWidget {
  const _BankField({required this.bank, required this.onTap});

  final FrostInst? bank;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: 'Bank name, ${bank?.name ?? kBrandLegal}. Tap to change.',
    child: FrostCard(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      child: Row(
        children: [
          if (bank != null) ...[FrostBankMark(bank!, size: 28), const SizedBox(width: 10)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Bank Name', style: PNFrost.style(11.5, FontWeight.w500, color: PNFrost.textMuted)),
                const SizedBox(height: 4),
                Text(bank?.name ?? kBrandLegal, style: PNFrost.style(16, FontWeight.w600)),
              ],
            ),
          ),
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0x66FFFFFF))),
            child: const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: PNFrost.textSoft),
          ),
        ],
      ),
    ),
  );
}

/// A red line under a field when what's typed can't be right.
class _FieldError extends StatelessWidget {
  const _FieldError(this.text);

  final String? text;

  @override
  Widget build(BuildContext context) => text == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Row(
            children: [
              const Icon(Icons.error_outline_rounded, size: 14, color: Color(0xFFFF8A8A)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(text!, style: PNFrost.style(12, FontWeight.w500, color: const Color(0xFFFF8A8A))),
              ),
            ],
          ),
        );
}

/// "1123-1231-1233-1145" while typing (runs after the digits-only filter).
class FrostCardNumberFormat extends TextInputFormatter {
  const FrostCardNumberFormat();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue _, TextEditingValue v) {
    final d = v.text.replaceAll(RegExp(r'\D'), '');
    final t = [for (var i = 0; i < d.length; i += 4) d.substring(i, i + 4 > d.length ? d.length : i + 4)].join('-');
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}

/// "12/26" while typing (runs after the digits-only filter).
class FrostExpiryFormat extends TextInputFormatter {
  const FrostExpiryFormat();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue _, TextEditingValue v) {
    final d = v.text.replaceAll(RegExp(r'\D'), '');
    final t = d.length > 2 ? '${d.substring(0, 2)}/${d.substring(2)}' : d;
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}

/// Why a card number (digits only) can't be right, or null: only a network we
/// don't take. No checksum, since the cards are demo data.
String? frostCardNumberError(String digits) =>
    digits.isNotEmpty && !RegExp(r'^[245]').hasMatch(digits) ? 'Only VISA and Mastercard cards can be added' : null;

/// Why an expiry ("MM/YY", or part of it) can't be right, or null.
String? frostExpiryError(String text, {DateTime? now}) {
  final d = text.replaceAll('/', '');
  if (d.length >= 2) {
    final m = int.parse(d.substring(0, 2));
    if (m < 1 || m > 12) return 'Enter a month from 01 to 12';
  }
  if (d.length == 4) {
    final t = now ?? DateTime.now();
    final y = 2000 + int.parse(d.substring(2));
    final m = int.parse(d.substring(0, 2));
    if (y < t.year || (y == t.year && m < t.month)) return 'This card has expired';
  }
  return null;
}
