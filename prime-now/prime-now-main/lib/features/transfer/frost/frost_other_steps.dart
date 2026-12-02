import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import 'frost_form.dart';
import 'frost_transfer_data.dart';

/// A bank or wallet to send to (demo list until the NPSB / MFS directory API).
class FrostInst {
  const FrostInst(this.name, this.mono, this.color, {this.short});

  final String name;
  final String mono;
  final Color color;
  final String? short;

  String get label => short ?? name;
}

const frostPopularBanks = [
  FrostInst('BRAC Bank', 'BR', Color(0xFF1E4E9C), short: 'BRAC'),
  FrostInst('City Bank', 'CB', Color(0xFFC0392B), short: 'City'),
  FrostInst('Dutch-Bangla Bank', 'DB', Color(0xFF1B7A3E), short: 'DBBL'),
  FrostInst('Eastern Bank', 'EB', Color(0xFF0E6E8C), short: 'EBL'),
  FrostInst('Islami Bank', 'IB', Color(0xFF2E7D32), short: 'IBBL'),
  FrostInst('Mutual Trust Bank', 'MT', Color(0xFF8E2C48), short: 'MTB'),
  FrostInst('HSBC', 'HS', Color(0xFFB71C1C)),
  FrostInst('Citibank', 'CI', Color(0xFF1565C0), short: 'Citi'),
];

const frostAllBanks = [
  FrostInst('AB Bank', 'AB', Color(0xFF6A4FC9)),
  FrostInst('Bank Asia', 'BA', Color(0xFF3A5BA0)),
  ...frostPopularBanks,
  FrostInst('Dhaka Bank', 'DH', Color(0xFF0D47A1)),
  FrostInst('Jamuna Bank', 'JB', Color(0xFF7B5E2A)),
  FrostInst('One Bank', 'OB', Color(0xFF00897B)),
  FrostInst('Pubali Bank', 'PB', Color(0xFF4E342E)),
  FrostInst('Sonali Bank', 'SB', Color(0xFFB8860B)),
  FrostInst('Standard Chartered', 'SC', Color(0xFF00796B)),
  FrostInst('Trust Bank', 'TB', Color(0xFF283593)),
  FrostInst('United Commercial Bank', 'UC', Color(0xFFAD1457)),
];

const frostWallets = [
  FrostInst('bKash', 'bK', Color(0xFFE2136E)),
  FrostInst('Nagad', 'Ng', Color(0xFFEC1C24)),
  FrostInst('OK Wallet', 'OK', Color(0xFF00A651)),
  FrostInst('Rocket', 'Rk', Color(0xFF8C3494)),
  FrostInst('Islamic Wallet', 'IW', Color(0xFF2E7D32)),
  FrostInst('mCash', 'mC', Color(0xFF1E88E5)),
  FrostInst('SureCash', 'SC', Color(0xFF00897B)),
  FrostInst('TAP', 'TP', Color(0xFFF57C00)),
  FrostInst('UPay', 'UP', Color(0xFF3949AB)),
];

const frostBranches = [
  'Gulshan Avenue · Routing 060261726',
  'Motijheel · Routing 060272841',
  'Dhanmondi · Routing 060260437',
  'Uttara · Routing 060264359',
];

/// Demo wallet contacts.
const frostWalletContacts = [
  ('Shuvo Ahmed', '01911334455'),
  ('Nabila Islam', '01712889001'),
  ('Ammu', '01819456120'),
];

/// "Which bank?": search, popular grid, then A–Z.
class FrostBankPickStep extends StatefulWidget {
  const FrostBankPickStep({super.key, required this.onPick});

  final ValueChanged<FrostInst> onPick;

  @override
  State<FrostBankPickStep> createState() => _FrostBankPickStepState();
}

class _FrostBankPickStepState extends State<FrostBankPickStep> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim().toLowerCase();
    final all = [...frostAllBanks]..sort((a, b) => a.name.compareTo(b.name));
    final hits = all.where((b) => b.name.toLowerCase().contains(q) || b.label.toLowerCase().contains(q)).toList();
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
      children: [
        const FrostH1('Which bank?'),
        const SizedBox(height: 16),
        FrostField(
          label: 'Search',
          controller: _q,
          hint: 'Bank name or routing number',
          onChanged: (_) => setState(() {}),
        ),
        if (q.isEmpty) ...[
          const SizedBox(height: 20),
          const FrostLabel('Popular'),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            childAspectRatio: 0.95,
            children: [for (final b in frostPopularBanks) _Tile(inst: b, onTap: () => widget.onPick(b))],
          ),
        ],
        const SizedBox(height: 18),
        FrostLabel(q.isEmpty ? 'All banks' : '${hits.length} found'),
        const SizedBox(height: 10),
        for (final b in hits) ...[
          FrostOption(title: b.name, leading: FrostMono(b.mono, b.color, size: 36), onTap: () => widget.onPick(b)),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

/// "Their account details": account number, branch, beneficiary name.
class FrostAccountDetailsStep extends StatelessWidget {
  const FrostAccountDetailsStep({
    super.key,
    required this.bank,
    required this.account,
    required this.name,
    required this.branch,
    required this.onBranch,
    required this.onChanged,
    required this.onChangeBank,
  });

  final FrostInst bank;
  final TextEditingController account;
  final TextEditingController name;
  final String branch;
  final ValueChanged<String> onBranch;
  final VoidCallback onChanged;
  final VoidCallback onChangeBank;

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

  @override
  Widget build(BuildContext context) {
    final n = account.text.length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        FrostH1('Their account details', sub: 'As it appears on their ${bank.name} account.'),
        const SizedBox(height: 16),
        FrostOption(
          title: bank.name,
          sub: 'Tap to change bank',
          leading: FrostMono(bank.mono, bank.color, size: 36),
          onTap: onChangeBank,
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
          trailing: const Icon(Icons.expand_more_rounded, size: 20, color: PNFrost.textMuted),
          onTap: () => _pickBranch(context),
        ),
        const SizedBox(height: 10),
        FrostField(label: 'Beneficiary name', controller: name, hint: 'Full name', onChanged: (_) => onChanged()),
        const SizedBox(height: 12),
        const FrostWarn('Check the name with them. Other banks can’t confirm it before you send.'),
      ],
    );
  }
}

/// "Which wallet?": nine MFS wallets.
class FrostWalletPickStep extends StatelessWidget {
  const FrostWalletPickStep({super.key, required this.onPick, required this.onBank});

  final ValueChanged<FrostInst> onPick;
  final VoidCallback onBank;

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.fromLTRB(16, 18, 16, 24 + MediaQuery.of(context).padding.bottom),
    children: [
      const FrostH1('Which wallet?', sub: 'Money arrives instantly. No fee.'),
      const SizedBox(height: 18),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.05,
        children: [
          for (final w in frostWallets)
            PNPressable(
              onTap: () => onPick(w),
              semanticLabel: w.name,
              child: FrostCard(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FrostMono(w.mono, w.color, size: 42),
                    const SizedBox(height: 8),
                    Text(w.name, style: PNFrost.style(12.5, FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: 18),
      Center(
        child: PNPressable(
          onTap: onBank,
          semanticLabel: 'Send to a bank account instead',
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              'Not a wallet? It’s a bank account number',
              style: PNFrost.style(13.5, FontWeight.w600, color: const Color(0xFF9DB8FF)),
            ),
          ),
        ),
      ),
    ],
  );
}

/// "Send to bKash number": the number, or a contact.
class FrostWalletNumberStep extends StatelessWidget {
  const FrostWalletNumberStep({
    super.key,
    required this.wallet,
    required this.number,
    required this.onChanged,
    required this.onContact,
  });

  final FrostInst wallet;
  final TextEditingController number;
  final VoidCallback onChanged;
  final ValueChanged<FrostPerson> onContact;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
    children: [
      FrostH1('Send to ${wallet.name} number'),
      const SizedBox(height: 16),
      FrostField(
        label: '${wallet.name} number',
        controller: number,
        digits: true,
        maxLength: 11,
        hint: '01XXX XXXXXX',
        prefix: FrostMono(wallet.mono, wallet.color, size: 32),
        onChanged: (_) => onChanged(),
      ),
      const SizedBox(height: 20),
      FrostLabel('${wallet.name} contacts'),
      const SizedBox(height: 10),
      for (final (n, no) in frostWalletContacts) ...[
        Builder(
          builder: (_) {
            final p = FrostPerson(name: n, short: n.split(' ').first, account: no, bank: wallet.name, wallet: true);
            return FrostOption(
              title: n,
              sub: p.accountLabel,
              leading: FrostMono(p.initials, const Color(0xFF2B3563), size: 38),
              onTap: () => onContact(p),
            );
          },
        ),
        const SizedBox(height: 8),
      ],
    ],
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.inst, required this.onTap});

  final FrostInst inst;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: inst.name,
    child: Column(
      children: [
        FrostMono(inst.mono, inst.color, size: 48),
        const SizedBox(height: 6),
        Text(inst.label, style: PNFrost.style(12, FontWeight.w600)),
      ],
    ),
  );
}
