import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:lottie/lottie.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import 'frost_bill_data.dart';
import 'frost_bill_widgets.dart';

/// Done: the bill is paid. Same screen as Fund Transfer's, with a receipt for
/// the bill and "Save this bill" (blue checkbox).
class FrostBillDoneStep extends StatefulWidget {
  const FrostBillDoneStep({
    super.key,
    required this.biller,
    required this.from,
    required this.customer,
    required this.period,
    required this.total,
    required this.reference,
    required this.when,
    required this.alreadySaved,
    required this.onDone,
  });

  final FrostBiller biller;
  final FrostAccount from;
  final String customer, reference;
  final int period, total;
  final DateTime when;
  final bool alreadySaved;
  final VoidCallback onDone;

  @override
  State<FrostBillDoneStep> createState() => _FrostBillDoneStepState();
}

class _FrostBillDoneStepState extends State<FrostBillDoneStep> {
  late bool _save = widget.alreadySaved;

  String get _stamp {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final w = widget.when;
    final h = w.hour % 12 == 0 ? 12 : w.hour % 12;
    return '$h:${w.minute.toString().padLeft(2, '0')} ${w.hour < 12 ? 'AM' : 'PM'} · ${w.day.toString().padLeft(2, '0')} ${m[w.month - 1]} ${w.year}';
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: PNFrost.canvas,
      body: Stack(
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 380,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.6),
                  radius: 1.0,
                  colors: [Color(0x663CC765), Color(0x00040716)],
                ),
              ),
            ),
          ),
          Column(
            children: [
              Expanded(
                child: ListView(
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(16, mq.padding.top + 56, 16, 12),
                  children: [
                    Center(
                      child: SizedBox(
                        height: 104,
                        width: 104,
                        child: OverflowBox(
                          maxHeight: 320,
                          maxWidth: 320,
                          child: Lottie.asset('assets/transfer_frost/success.json', repeat: false, height: 320, fit: BoxFit.contain),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Center(child: Text('৳${fmtTaka(widget.total)}', style: PNFrost.style(44, FontWeight.w700, height: 1.1))),
                    const SizedBox(height: 4),
                    Center(child: Text('paid to ${widget.biller.name}', textAlign: TextAlign.center, style: PNFrost.style(15, FontWeight.w400, color: PNFrost.textSoft))),
                    const SizedBox(height: 6),
                    Center(child: Text('$_stamp · Ref ${widget.reference}', style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted))),
                    const SizedBox(height: 22),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: frostGlass(radius: 20),
                      child: Column(
                        children: [
                          _Row('Pay from', widget.from.label),
                          _Row('Customer no.', widget.customer, top: true),
                          _Row('Bill period', frostBillPeriods[widget.period], top: true),
                          _Row('Fees', 'No charge', top: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _Action(icon: HugeIcons.strokeRoundedShare08, label: 'Share', onTap: () => showPNToast(context, 'Receipt shared')),
                        const SizedBox(width: 26),
                        _Action(icon: HugeIcons.strokeRoundedDownload04, label: 'Download', onTap: () => showPNToast(context, 'Receipt saved')),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      decoration: frostGlass(radius: 20),
                      child: Row(
                        children: [
                          FrostBillerLogo(widget.biller, size: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Save this bill', style: PNFrost.style(13.5, FontWeight.w600)),
                                const SizedBox(height: 1),
                                Text('Pay it again in one tap next time', style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
                              ],
                            ),
                          ),
                          FrostCheck(
                            on: _save,
                            onTap: () {
                              setState(() => _save = !_save);
                              showPNToast(context, _save ? 'Bill saved for next time' : 'Bill removed');
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + mq.padding.bottom),
                child: PNPressable(
                  onTap: widget.onDone,
                  semanticLabel: 'Done',
                  child: Container(
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: PNFrost.text, borderRadius: BorderRadius.circular(26)),
                    child: Text('Done', style: PNFrost.style(15, FontWeight.w700, color: const Color(0xFF0B1230))),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.top = false});

  final String label, value;
  final bool top;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 11),
    decoration: BoxDecoration(border: top ? const Border(top: BorderSide(color: Color(0x14FFFFFF))) : null),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted)),
        Flexible(child: Text(value, style: PNFrost.style(12.5, FontWeight.w600), textAlign: TextAlign.right)),
      ],
    ),
  );
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});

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
          width: 46,
          height: 46,
          decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0x14FFFFFF), border: Border.all(color: const Color(0x26FFFFFF))),
          child: Center(child: HugeIcon(icon: icon, size: 19, color: PNFrost.text)),
        ),
        const SizedBox(height: 6),
        Text(label, style: PNFrost.style(11.5, FontWeight.w500, color: PNFrost.textSoft)),
      ],
    ),
  );
}
