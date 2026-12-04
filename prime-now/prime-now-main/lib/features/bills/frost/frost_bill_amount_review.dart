import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import 'frost_bill_data.dart';
import 'frost_bill_details_step.dart';
import 'frost_bill_widgets.dart';

/// Step 3 · the bill that was fetched: usage / due date, bill amount, late
/// fee and the total in figures and words.
class FrostBillAmountStep extends StatelessWidget {
  const FrostBillAmountStep({super.key, required this.cat, required this.biller, required this.details, required this.amount, required this.surcharge, required this.from});

  final int cat;
  final FrostBiller biller;
  final FrostBillDetails details;
  final int amount, surcharge;
  final FrostAccount from;

  @override
  Widget build(BuildContext context) {
    final c = frostBillCats[cat];
    final due = '10 ${frostBillPeriods[(details.period + 1).clamp(0, 2)].split(' ').first}';
    final (l1, v1) = biller.nonMetered
        ? ('Appliance type', 'Double burner')
        : (cat == 3 ? 'Package' : 'Usage', cat == 3 ? 'Home 40 Mbps' : '${(amount / 7.5).round()}${cat == 2 ? ' kL' : ' units'}');
    final (l2, v2) = biller.nonMetered ? ('Quantity', '1') : ('Due date', due);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: frostGlass(),
          child: Row(
            children: [
              Icon(biller.nonMetered ? Icons.local_fire_department_rounded : c.icon, color: frostBlue, size: 24),
              const SizedBox(width: 14),
              Expanded(child: FrostKv(l1, v1)),
              Expanded(child: FrostKv(l2, v2)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('AMOUNT', style: PNFrost.style(11, FontWeight.w600, color: PNFrost.textMuted, tracking: .8)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: frostGlass(radius: 22),
          child: Column(
            children: [
              _Ln('Bill amount', '৳${fmtTaka(amount)}'),
              _Ln('Late fee / surcharge', surcharge > 0 ? '৳${fmtTaka(surcharge)}' : 'None'),
              const SizedBox(height: 12),
              const Divider(height: 1, color: Color(0x12FFFFFF)),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 4, right: 4),
                    child: Text('৳', style: PNFrost.style(22, FontWeight.w600, color: PNFrost.textSoft)),
                  ),
                  Text(fmtTaka(amount + surcharge), style: PNFrost.style(40, FontWeight.w800, tracking: -1)),
                ],
              ),
              const SizedBox(height: 4),
              Text(takaInWords(amount + surcharge), style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FrostBillReviewStep(cat: cat, biller: biller, details: details, from: from, total: amount + surcharge),
      ],
    );
  }
}

class _Ln extends StatelessWidget {
  const _Ln(this.l, this.v);

  final String l, v;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(l, style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textSoft)),
        Text(v, style: PNFrost.style(12.5, FontWeight.w600)),
      ],
    ),
  );
}

/// Step 4 · Review: pay from → pay to, bill facts, optional "View more
/// details", the total, then remarks / schedule chips.
class FrostBillReviewStep extends StatefulWidget {
  const FrostBillReviewStep({super.key, required this.cat, required this.biller, required this.details, required this.from, required this.total});

  final int cat;
  final FrostBiller biller;
  final FrostBillDetails details;
  final FrostAccount from;
  final int total;

  @override
  State<FrostBillReviewStep> createState() => _FrostBillReviewStepState();
}

class _FrostBillReviewStepState extends State<FrostBillReviewStep> {
  @override
  Widget build(BuildContext context) {
    final d = widget.details;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: frostGlass(radius: 22),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: frostBlue),
                      child: const Icon(Icons.account_balance_rounded, size: 19, color: frostInk),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: _Party('Pay from', widget.from.name, '••${widget.from.no} · ${widget.from.type.replaceAll('*', '')}')),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(36, 4, 0, 4),
                child: Align(alignment: Alignment.centerLeft, child: SizedBox(height: 18, child: VerticalDivider(width: 2, thickness: 1.5, color: Color(0x4DFFFFFF)))),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Row(
                  children: [
                    FrostBillerLogo(widget.biller, size: 40),
                    const SizedBox(width: 12),
                    Expanded(child: _Party('Pay to', widget.biller.name, frostBillCats[widget.cat].name)),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0x14FFFFFF)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: Row(
                  children: [
                    Expanded(child: FrostKv('Customer no.', d.customer)),
                    Expanded(child: FrostKv('Bill period', frostBillPeriods[d.period])),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(child: FrostKv('Customer name', 'Mariah Khatun')),
                        Expanded(child: FrostKv('Mobile', d.mobile)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const FrostKv('Address', 'Flat 6/4, Road 52/1, Gulshan 2, Dhaka'),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (d.remarks.isNotEmpty || d.monthly) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (d.remarks.isNotEmpty) _Meta('Remarks', d.remarks),
              if (d.monthly) const _Meta('Schedule', '10th, monthly'),
            ],
          ),
        ],
      ],
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta(this.l, this.v);

  final String l, v;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: frostGlass(radius: 14),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l, style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
        const SizedBox(width: 8),
        Text(v, style: PNFrost.style(13, FontWeight.w600)),
      ],
    ),
  );
}

class _Party extends StatelessWidget {
  const _Party(this.tag, this.name, this.sub);

  final String tag, name, sub;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(tag.toUpperCase(), style: PNFrost.style(10, FontWeight.w500, color: PNFrost.textMuted, tracking: .6)),
      const SizedBox(height: 2),
      Text(name, style: PNFrost.style(15, FontWeight.w700)),
      Text(sub, style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
    ],
  );
}
