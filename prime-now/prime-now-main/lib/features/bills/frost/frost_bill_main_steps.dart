import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_form.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import 'frost_bill_data.dart';
import 'frost_bill_details_step.dart';
import 'frost_bill_widgets.dart' show FrostBillerLogo;

/// Main's bill steps: account number → "Your Oct bill" → note → ready to pay.

/// "What's your account number?" with the numbers saved for this biller.
class FrostBillAccountStep extends StatelessWidget {
  const FrostBillAccountStep({super.key, required this.biller, required this.number, required this.onChanged});

  final FrostBiller biller;
  final TextEditingController number;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final saved = [
      for (final s in frostSavedBills)
        if (frostBillCats[s.cat].billers[s.biller] == biller) (s.name.replaceFirst(RegExp(r' \w+$'), ''), s.customer),
    ];
    final shown = saved.isEmpty ? const [('Home', '1277640'), ('Office', '3390218')] : saved;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
      children: [
        FrostH1('What’s your account number?', sub: 'It’s on the top of your ${biller.name.split(' ').first} bill.'),
        const SizedBox(height: 16),
        FrostField(
          label: 'Account number',
          controller: number,
          digits: true,
          maxLength: 12,
          hint: '6 to 12 digits',
          autofocus: number.text.isEmpty,
          onChanged: (_) => onChanged(),
        ),
        const SizedBox(height: 20),
        FrostLabel('Saved for ${biller.name.split(' ').first}'),
        const SizedBox(height: 10),
        for (final (name, no) in shown) ...[
          FrostOption(
            title: name,
            sub: no,
            selected: number.text == no,
            leading: const Icon(Icons.bookmark_outline_rounded, size: 20, color: PNFrost.textSoft),
            onTap: () {
              number.text = no;
              onChanged();
            },
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

/// "Your Oct bill": the fetched bill, with Yes / No / a different month.
class FrostBillFetchStep extends StatelessWidget {
  const FrostBillFetchStep({
    super.key,
    required this.biller,
    required this.details,
    required this.amount,
    required this.onMonth,
    required this.onChangeAccount,
  });

  final FrostBiller biller;
  final FrostBillDetails details;
  final int amount;
  final VoidCallback onMonth;
  final VoidCallback onChangeAccount;

  @override
  Widget build(BuildContext context) {
    final p = frostBillPeriods[details.period];
    final month = p.split(' ').first;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      children: [
        FrostH1('Your $month bill', sub: 'Latest unpaid bill, fetched automatically.'),
        const SizedBox(height: 16),
        FrostCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  FrostBillerLogo(biller, size: 36),
                  const SizedBox(width: 10),
                  Expanded(child: Text(biller.name, style: PNFrost.style(14, FontWeight.w600))),
                ],
              ),
              const SizedBox(height: 14),
              Text('৳ ${fmtTaka(amount)}', style: PNFrost.style(36, FontWeight.w700)),
              Text('Due 15 of the next month', style: PNFrost.style(12.5, FontWeight.w400, color: const Color(0xFFF5B14C))),
              const SizedBox(height: 14),
              const Divider(height: 1, thickness: 1, color: Color(0x14FFFFFF)),
              const SizedBox(height: 6),
              for (final (k, v) in [
                ('Customer', 'Mariah Khatun'),
                ('Account', details.customer),
                ('Bill month', p),
                ('Usage', '${amount ~/ 7} units'),
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(k, style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft)),
                      Text(v, style: PNFrost.style(13.5, FontWeight.w600)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _Ghost('Pay a different month', onMonth)),
            const SizedBox(width: 10),
            Expanded(child: _Ghost('No, change account', onChangeAccount)),
          ],
        ),
      ],
    );
  }
}

/// "Add a note?": optional, with suggestions; Skip in the trail-free CTA row.
class FrostBillNoteStep extends StatelessWidget {
  const FrostBillNoteStep({super.key, required this.note, required this.onChanged});

  final TextEditingController note;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
    children: [
      const FrostH1('Add a note?', sub: 'Only you see it, in your history.'),
      const SizedBox(height: 16),
      FrostField(label: 'Note', controller: note, hint: 'e.g. This month', maxLength: 40, onChanged: (_) => onChanged()),
      const SizedBox(height: 12),
      FrostChoice(
        options: const ['This month', 'Family', 'Office'],
        value: note.text,
        onPick: (v) {
          note.text = v;
          onChanged();
        },
      ),
    ],
  );
}

/// "Ready to pay": every answer as a card; tap one to change it.
class FrostBillReadyStep extends StatelessWidget {
  const FrostBillReadyStep({
    super.key,
    required this.biller,
    required this.details,
    required this.total,
    required this.note,
    required this.from,
    required this.onBiller,
    required this.onAccount,
    required this.onMonth,
    required this.onNote,
    required this.onFrom,
  });

  final FrostBiller biller;
  final FrostBillDetails details;
  final int total;
  final String note;
  final FrostAccount from;
  final VoidCallback onBiller, onAccount, onMonth, onNote, onFrom;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('Biller', biller.name, onBiller),
      ('Account', details.customer, onAccount),
      ('Bill month', frostBillPeriods[details.period], onMonth),
      ('Note', note.isEmpty ? 'Add a note' : note, onNote),
      ('Pay from', '${from.name} ··${from.no}', onFrom),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      children: [
        const FrostH1('Ready to pay', sub: 'Check everything above. Tap any card to change it.'),
        const SizedBox(height: 18),
        Center(child: Text('৳ ${fmtTaka(total)}', style: PNFrost.style(40, FontWeight.w700))),
        Center(
          child: Text(takaInWords(total), style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted)),
        ),
        const SizedBox(height: 18),
        for (final (k, v, tap) in rows) ...[
          FrostOption(title: v, sub: k, onTap: tap),
          const SizedBox(height: 8),
        ],
        FrostCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Fee', style: PNFrost.style(13.5, FontWeight.w400, color: PNFrost.textSoft)),
              Text('No charge', style: PNFrost.style(13.5, FontWeight.w600)),
            ],
          ),
        ),
      ],
    );
  }
}

class _Ghost extends StatelessWidget {
  const _Ghost(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0x12FFFFFF),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0x1FFFFFFF)),
      ),
      child: Text(label, style: PNFrost.style(13, FontWeight.w600)),
    ),
  );
}
