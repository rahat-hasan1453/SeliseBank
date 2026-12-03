import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import 'frost_form.dart';
import 'frost_transfer_money.dart';

/// A bank or wallet to send to (demo list until the NPSB / MFS directory API).
class FrostInst {
  const FrostInst(this.name, this.mono, this.color, {this.short, this.logo});

  final String name;
  final String mono;
  final Color color;
  final String? short;

  /// Asset path of the bank's logo, or null for its letters.
  final String? logo;

  String get label => short ?? name;
}

const _logo = 'assets/transfer_frost/banks/';

/// A bank's round mark: its logo on a white disc, or its letters on its colour.
/// Wallet marks (.svg) are white glass marks, so they sit on the wallet's colour.
class FrostBankMark extends StatelessWidget {
  const FrostBankMark(this.bank, {super.key, this.size = 40});

  final FrostInst bank;
  final double size;

  @override
  Widget build(BuildContext context) {
    final logo = bank.logo;
    final onColour = logo == null || logo.endsWith('.svg');
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      padding: logo == null ? null : EdgeInsets.all(size * (onColour ? 0.2 : 0.14)),
      decoration: BoxDecoration(color: onColour ? bank.color : Colors.white, shape: BoxShape.circle),
      child: logo == null
          ? Text(bank.mono, style: PNFrost.style(size * 0.32, FontWeight.w700))
          : logo.endsWith('.svg')
          ? SvgPicture.asset(logo, fit: BoxFit.contain)
          : Image.asset(logo, fit: BoxFit.contain),
    );
  }
}

const frostPopularBanks = [
  FrostInst('BRAC Bank', 'BR', Color(0xFF1E4E9C), short: 'BRAC', logo: '${_logo}brac.png'),
  FrostInst('City Bank', 'CB', Color(0xFFC0392B), short: 'City', logo: '${_logo}city.png'),
  FrostInst('Dutch-Bangla Bank', 'DB', Color(0xFF1B7A3E), short: 'DBBL', logo: '${_logo}dbbl.png'),
  FrostInst('Eastern Bank', 'EB', Color(0xFF0E6E8C), short: 'EBL', logo: '${_logo}ebl.png'),
  FrostInst('Islami Bank', 'IB', Color(0xFF2E7D32), short: 'IBBL', logo: '${_logo}islami.png'),
  FrostInst('Mutual Trust Bank', 'MT', Color(0xFF8E2C48), short: 'MTB', logo: '${_logo}mtb.png'),
  FrostInst('HSBC', 'HS', Color(0xFFB71C1C), logo: '${_logo}hsbc.png'),
  FrostInst('Citibank', 'CI', Color(0xFF1565C0), short: 'Citi', logo: '${_logo}citi.png'),
];

const frostAllBanks = [
  FrostInst('AB Bank', 'AB', Color(0xFF6A4FC9), logo: '${_logo}ab.png'),
  FrostInst('Bank Asia', 'BA', Color(0xFF3A5BA0), logo: '${_logo}bankasia.png'),
  ...frostPopularBanks,
  FrostInst('Dhaka Bank', 'DH', Color(0xFF0D47A1), logo: '${_logo}dhaka.png'),
  FrostInst('Jamuna Bank', 'JB', Color(0xFF7B5E2A), logo: '${_logo}jamuna.png'),
  FrostInst('One Bank', 'OB', Color(0xFF00897B), logo: '${_logo}one.png'),
  FrostInst('Pubali Bank', 'PB', Color(0xFF4E342E), logo: '${_logo}pubali.png'),
  FrostInst('Sonali Bank', 'SB', Color(0xFFB8860B), logo: '${_logo}sonali.png'),
  FrostInst('Standard Chartered', 'SC', Color(0xFF00796B), logo: '${_logo}sc.png'),
  FrostInst('Trust Bank', 'TB', Color(0xFF283593), logo: '${_logo}trust.png'),
  FrostInst('United Commercial Bank', 'UC', Color(0xFFAD1457), logo: '${_logo}ucb.png'),
];

/// The MFS services (Figma "Select MFS Service"), with the wallet marks in assets/transfer.
const frostWallets = [
  FrostInst('bKash', 'bK', Color(0xFFE2136E), logo: 'assets/transfer/bkash.svg'),
  FrostInst('Nagad', 'Ng', Color(0xFFEC1C24), logo: 'assets/transfer/nagad.svg'),
  FrostInst('Rocket', 'Rk', Color(0xFF8C3494), logo: 'assets/transfer/rocket.svg'),
  FrostInst('U-Pay', 'UP', Color(0xFF3949AB), logo: 'assets/transfer/upay.svg'),
];

const frostBranches = [
  'Gulshan Avenue · Routing 060261726',
  'Motijheel · Routing 060272841',
  'Dhanmondi · Routing 060260437',
  'Uttara · Routing 060264359',
];

/// Demo wallet contacts.
/// Own Accounts · "To which account?": the customer's own accounts and cards.
class FrostOwnAccountPickStep extends StatelessWidget {
  const FrostOwnAccountPickStep({super.key, required this.onPick});

  final ValueChanged<FrostAccount> onPick;

  @override
  Widget build(BuildContext context) {
    Widget option(FrostAccount a) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FrostOption(
        title: a.name,
        sub: '-${a.no} · ${a.type}',
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: const Color(0xFF1E2750), borderRadius: BorderRadius.circular(11)),
          child: Center(
            child: HugeIcon(icon: a.icon, size: 18, color: const Color(0xFFDCE4FF)),
          ),
        ),
        trailing: Text('৳${fmtTaka(a.balance)}', style: PNFrost.style(13.5, FontWeight.w600)),
        onTap: () => onPick(a),
      ),
    );
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
      children: [
        const FrostH1('To which account?', sub: 'Move money between your own accounts and cards.'),
        const SizedBox(height: 20),
        const FrostLabel('Accounts'),
        const SizedBox(height: 10),
        for (final a in frostAccounts) option(a),
        const SizedBox(height: 10),
        const FrostLabel('Cards'),
        const SizedBox(height: 10),
        for (final a in frostCards) option(a),
      ],
    );
  }
}

/// How an other-bank transfer goes (Figma "Transfer Method").
enum FrostMethod {
  npsb('NPSB', 'Instant', 'Up to ৳50,000 a day', '৳10', 'npsb.png'),
  beftn('BEFTN', 'Next working day', 'Up to ৳5,00,000 a day', 'Free', 'beftn.svg'),
  rtgs('RTGS', 'Same day', 'Up to ৳5,00,000 a transfer, 5 a day', '৳10', 'rtgs.svg');

  const FrostMethod(this.code, this.speed, this.limits, this.fee, this.icon);

  final String code, speed, limits, fee;

  /// File in assets/transfer_frost/methods/ (from the MTB Neo Figma).
  final String icon;

  /// "Instant · NPSB"
  String get label => '$speed · $code';
}

/// Other banks · step 1: NPSB, BEFTN or RTGS, with their limits.
class FrostMethodStep extends StatelessWidget {
  const FrostMethodStep({super.key, required this.method, required this.onPick});

  final FrostMethod? method;
  final ValueChanged<FrostMethod> onPick;

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
    children: [
      const FrostH1('How should it go?', sub: 'Choose a transfer method.'),
      const SizedBox(height: 18),
      for (final m in FrostMethod.values) ...[
        FrostMethodOption(m, selected: m == method, onTap: () => onPick(m)),
        const SizedBox(height: 8),
      ],
    ],
  );
}

/// One method row: its icon, the code as the title, speed and limit under it, the fee.
class FrostMethodOption extends StatelessWidget {
  const FrostMethodOption(this.m, {super.key, this.selected = false, required this.onTap});

  final FrostMethod m;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: m.label,
    child: FrostOption(
      title: m.code,
      sub: '${m.speed} · ${m.limits}',
      leading: Container(
        width: 36,
        height: 36,
        padding: EdgeInsets.all(m.icon.endsWith('.svg') ? 8 : 3),
        decoration: BoxDecoration(
          color: m.icon.endsWith('.svg') ? const Color(0xFF1E2750) : Colors.white, // the NPSB logo needs a light tile
          borderRadius: BorderRadius.circular(11),
        ),
        child: m.icon.endsWith('.svg')
            ? SvgPicture.asset(
                'assets/transfer_frost/methods/${m.icon}',
                colorFilter: const ColorFilter.mode(Color(0xFFDCE4FF), BlendMode.srcIn),
              )
            : Image.asset('assets/transfer_frost/methods/${m.icon}', fit: BoxFit.contain),
      ),
      trailing: Text(m.fee, style: PNFrost.style(14, FontWeight.w600)),
      selected: selected,
      onTap: onTap,
    ),
  );
}

/// The bank list in a bottom sheet with a search; returns the bank picked.
Future<FrostInst?> showFrostBankSheet(BuildContext context, {FrostInst? selected}) => showModalBottomSheet<FrostInst>(
  context: context,
  isScrollControlled: true,
  backgroundColor: const Color(0xFF0E1533),
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
  builder: (_) => _BankSheet(selected: selected),
);

class _BankSheet extends StatefulWidget {
  const _BankSheet({this.selected});

  final FrostInst? selected;

  @override
  State<_BankSheet> createState() => _BankSheetState();
}

class _BankSheetState extends State<_BankSheet> {
  final _q = TextEditingController();
  final _all = [...frostAllBanks]..sort((a, b) => a.name.compareTo(b.name));

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = _q.text.trim().toLowerCase();
    final hits = _all.where((b) => b.name.toLowerCase().contains(t) || b.label.toLowerCase().contains(t)).toList();
    final m = MediaQuery.of(context);
    return SizedBox(
      height: m.size.height * 0.8,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 18, 16, m.viewInsets.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Select bank', style: PNFrost.style(18, FontWeight.w700)),
            const SizedBox(height: 12),
            FrostField(label: 'Search', controller: _q, hint: 'Bank name', onChanged: (_) => setState(() {})),
            const SizedBox(height: 12),
            Expanded(
              child: hits.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: Text(
                        'No bank matches “${_q.text.trim()}”',
                        style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted),
                      ),
                    )
                  : ListView.separated(
                      padding: EdgeInsets.only(bottom: 16 + m.padding.bottom),
                      itemCount: hits.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) => FrostOption(
                        title: hits[i].name,
                        leading: FrostBankMark(hits[i], size: 36),
                        trailing: hits[i] == widget.selected
                            ? const Icon(Icons.check_rounded, size: 20, color: PNFrost.text)
                            : const SizedBox.shrink(),
                        selected: hits[i] == widget.selected,
                        onTap: () => Navigator.pop(context, hits[i]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// New beneficiary, one step: scan to fill in, or type the bank (a dropdown),
/// account number, branch and name.
class FrostAccountDetailsStep extends StatelessWidget {
  const FrostAccountDetailsStep({
    super.key,
    required this.bank,
    required this.account,
    required this.name,
    required this.branch,
    required this.onBranch,
    required this.onChanged,
    required this.onBank,
    required this.onScanQr,
    required this.onScanCheque,
  });

  /// Null until one is picked.
  final FrostInst? bank;
  final TextEditingController account;
  final TextEditingController name;
  final String branch;
  final ValueChanged<String> onBranch;
  final VoidCallback onChanged;

  /// Null when the bank is fixed (our own bank's new beneficiary).
  final ValueChanged<FrostInst>? onBank;
  final VoidCallback onScanQr, onScanCheque;

  Future<void> _pickBranch(BuildContext context) async {
    final b = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF0E1533),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Branch', style: PNFrost.style(18, FontWeight.w700)),
              const SizedBox(height: 12),
              for (final x in frostBranches) ...[
                FrostOption(title: x, selected: x == branch, onTap: () => Navigator.pop(c, x)),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ),
    );
    if (b != null) onBranch(b);
  }

  Future<void> _pickBank(BuildContext context) async {
    final b = await showFrostBankSheet(context, selected: bank);
    if (b != null) onBank!(b);
  }

  @override
  Widget build(BuildContext context) {
    final n = account.text.length;
    final b = bank;
    const expand = Icon(Icons.expand_more_rounded, size: 20, color: PNFrost.textMuted);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        const FrostH1('Their account details', sub: 'Scan to fill them in, or type them.'),
        const SizedBox(height: 16),
        FrostCard(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _ScanOption(icon: HugeIcons.strokeRoundedQrCode, label: 'Scan QR', onTap: onScanQr),
              _ScanOption(icon: HugeIcons.strokeRoundedInvoice03, label: 'Scan cheque', onTap: onScanCheque),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FrostOption(
          title: b?.name ?? 'Select bank',
          sub: 'Bank',
          leading: b == null
              ? const HugeIcon(icon: HugeIcons.strokeRoundedBank, size: 20, color: PNFrost.textSoft)
              : FrostBankMark(b, size: 36),
          trailing: onBank == null ? const SizedBox.shrink() : expand, // fixed: nothing to open
          onTap: onBank == null ? null : () => _pickBank(context),
        ),
        const SizedBox(height: 10),
        FrostField(
          label: 'Account number',
          controller: account,
          digits: true,
          maxLength: 16,
          hint: 'e.g. 15010099007126',
          onChanged: (_) => onChanged(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
          child: Text(
            n > 0 && n < 10 ? '${10 - n} more digits' : '10–16 digits',
            style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
          ),
        ),
        const SizedBox(height: 10),
        FrostOption(
          title: branch,
          sub: 'Branch',
          leading: const Icon(Icons.place_outlined, size: 20, color: PNFrost.textSoft),
          trailing: expand,
          onTap: () => _pickBranch(context),
        ),
        const SizedBox(height: 10),
        FrostField(label: 'Beneficiary name', controller: name, hint: 'Full name', onChanged: (_) => onChanged()),
        if (onBank != null) ...[
          const SizedBox(height: 12),
          const FrostWarn('Check the name with them. Other banks can’t confirm it before you send.'),
        ],
      ],
    );
  }
}

/// A round scan button with its label under it.
class _ScanOption extends StatelessWidget {
  const _ScanOption({required this.icon, required this.label, required this.onTap});

  final List<List<dynamic>> icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Column(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0x14FFFFFF),
            border: Border.all(color: const Color(0x26FFFFFF)),
          ),
          child: Center(child: HugeIcon(icon: icon, size: 22, color: PNFrost.text)),
        ),
        const SizedBox(height: 8),
        Text(label, style: PNFrost.style(13, FontWeight.w500)),
      ],
    ),
  );
}

/// MFS · step 1 "Which service?": bKash, Nagad, Rocket or U-Pay.
class FrostWalletPickStep extends StatelessWidget {
  const FrostWalletPickStep({super.key, required this.wallet, required this.onPick});

  final FrostInst? wallet;
  final ValueChanged<FrostInst> onPick;

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
    children: [
      const FrostH1('Which MFS service?', sub: 'Money arrives instantly. No fee.'),
      const SizedBox(height: 18),
      for (final w in frostWallets) ...[
        FrostOption(
          title: w.name,
          leading: FrostBankMark(w, size: 36),
          trailing: const Icon(Icons.chevron_right_rounded, size: 20, color: PNFrost.textMuted),
          selected: w.name == wallet?.name,
          onTap: () => onPick(w),
        ),
        const SizedBox(height: 8),
      ],
    ],
  );
}

/// MFS · a new number: one step, the service fixed, Scan QR to fill it in.
class FrostWalletDetailsStep extends StatelessWidget {
  const FrostWalletDetailsStep({
    super.key,
    required this.wallet,
    required this.number,
    required this.name,
    required this.onChanged,
    required this.onScanQr,
  });

  final FrostInst wallet;
  final TextEditingController number, name;
  final VoidCallback onChanged, onScanQr;

  @override
  Widget build(BuildContext context) {
    final n = number.text.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        const FrostH1('Their wallet details', sub: 'Scan to fill them in, or type them.'),
        const SizedBox(height: 16),
        FrostCard(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Center(child: _ScanOption(icon: HugeIcons.strokeRoundedQrCode, label: 'Scan QR', onTap: onScanQr)),
        ),
        const SizedBox(height: 16),
        FrostOption(
          title: wallet.name,
          sub: 'MFS service',
          leading: FrostBankMark(wallet, size: 36),
          trailing: const SizedBox.shrink(), // chosen on step 1
        ),
        const SizedBox(height: 10),
        FrostField(
          label: '${wallet.name} number',
          controller: number,
          digits: true,
          maxLength: 11,
          hint: '01XXXXXXXXX',
          onChanged: (_) => onChanged(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
          child: Text(
            n > 0 && n < 11 ? '${11 - n} more digits' : '11 digits, starting 01',
            style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
          ),
        ),
        const SizedBox(height: 10),
        FrostField(label: 'Beneficiary name', controller: name, hint: 'Full name', onChanged: (_) => onChanged()),
        const SizedBox(height: 12),
        FrostWarn('Check the name with them. ${wallet.name} can’t confirm it before you send.'),
      ],
    );
  }
}
