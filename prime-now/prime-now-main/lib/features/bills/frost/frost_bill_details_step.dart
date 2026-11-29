import 'package:flutter/material.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import 'frost_bill_data.dart';
import 'frost_bill_widgets.dart';

/// What the person has typed on the details step.
class FrostBillDetails {
  FrostBillDetails({this.customer = '', this.mobile = '01712345678', this.period = 1, this.remarks = '', this.monthly = false});

  String customer;
  String mobile;
  int period;
  String remarks;
  bool monthly;

  bool get customerOk => RegExp(r'^\d{6,12}$').hasMatch(customer);
  bool get mobileOk => RegExp(r'^01[3-9]\d{8}$').hasMatch(mobile);
}

/// Step 2 · Bill details: pay from, period, customer number, mobile, optional
/// remarks and a monthly schedule.
class FrostBillDetailsStep extends StatefulWidget {
  const FrostBillDetailsStep({
    super.key,
    required this.biller,
    required this.details,
    required this.from,
    required this.onFrom,
    required this.onChanged,
  });

  final FrostBiller biller;
  final FrostBillDetails details;
  final FrostAccount? from;
  final VoidCallback onFrom;
  final VoidCallback onChanged;

  @override
  State<FrostBillDetailsStep> createState() => _FrostBillDetailsStepState();
}

class _FrostBillDetailsStepState extends State<FrostBillDetailsStep> {
  late final _cust = TextEditingController(text: widget.details.customer);
  late final _mob = TextEditingController(text: widget.details.mobile);
  late final _rmk = TextEditingController(text: widget.details.remarks);
  late bool _showRmk = widget.details.remarks.isNotEmpty;
  bool _custTouched = false, _mobTouched = false;

  FrostBillDetails get d => widget.details;

  @override
  void dispose() {
    _cust.dispose();
    _mob.dispose();
    _rmk.dispose();
    super.dispose();
  }

  void _change(VoidCallback f) {
    setState(f);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final from = widget.from;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(16, 10, 16, 24 + MediaQuery.of(context).viewInsets.bottom),
      children: [
        FrostPayingTo(widget.biller),
        const SizedBox(height: 16),
        const _Label('Pay from'),
        const SizedBox(height: 8),
        PNPressable(
          onTap: widget.onFrom,
          semanticLabel: from == null ? 'Select account to pay from' : 'Pay from ${from.label}',
          child: Container(
            height: 54,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: frostGlass(radius: 16),
            child: Row(
              children: [
                const Icon(Icons.account_balance_rounded, size: 20, color: frostBlue),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    from?.label ?? 'Select account',
                    style: PNFrost.style(14.5, FontWeight.w600, color: from == null ? PNFrost.textSoft : PNFrost.text),
                  ),
                ),
                if (from != null)
                  Text('৳${fmtTaka(from.balance)}', style: PNFrost.style(12.5, FontWeight.w500, color: PNFrost.textMuted)),
                const SizedBox(width: 6),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: Color(0x80FFFFFF)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const _Label('Bill period'),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < frostBillPeriods.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: PNPressable(
                  onTap: () => _change(() => d.period = i),
                  semanticLabel: frostBillPeriods[i],
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: d.period == i ? frostBlue : const Color(0x0FFFFFFF),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: d.period == i ? frostBlue : const Color(0x1FFFFFFF)),
                    ),
                    child: Text(
                      frostBillPeriods[i],
                      style: PNFrost.style(13, FontWeight.w600, color: d.period == i ? frostInk : PNFrost.textSoft),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        FrostField(
          label: 'Customer number',
          controller: _cust,
          hint: 'e.g. 1277640',
          digits: true,
          maxLength: 12,
          bad: _custTouched && _cust.text.isNotEmpty && !d.customerOk,
          onChanged: (v) => _change(() {
            d.customer = v;
            _custTouched = v.length >= 6;
          }),
        ),
        const SizedBox(height: 8),
        PNPressable(
          onTap: () => showPNToast(context, 'Customer number is printed at the top right of your bill'),
          semanticLabel: 'Where to find it',
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.visibility_outlined, size: 14, color: frostBlue),
                const SizedBox(width: 6),
                Text('Where to find it', style: PNFrost.style(12, FontWeight.w600, color: frostBlue)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        FrostField(
          label: 'Mobile number',
          controller: _mob,
          hint: '01XXXXXXXXX',
          digits: true,
          maxLength: 11,
          keyboard: TextInputType.phone,
          bad: _mobTouched && _mob.text.isNotEmpty && !d.mobileOk,
          onChanged: (v) => _change(() {
            d.mobile = v;
            _mobTouched = v.length == 11;
          }),
        ),
        const SizedBox(height: 18),
        const _Label('Optional'),
        const SizedBox(height: 8),
        Row(
          children: [
            _Pill(
              icon: Icons.sticky_note_2_outlined,
              off: 'Add remarks',
              on: 'Remarks added',
              set: _showRmk,
              onTap: () => setState(() {
                _showRmk = !_showRmk;
                if (!_showRmk) {
                  _rmk.clear();
                  d.remarks = '';
                  widget.onChanged();
                }
              }),
            ),
            const SizedBox(width: 8),
            _Pill(
              icon: Icons.event_repeat_rounded,
              off: 'Schedule payment',
              on: 'Monthly · 10th',
              set: d.monthly,
              onTap: () {
                _change(() => d.monthly = !d.monthly);
                showPNToast(context, d.monthly ? 'Pays automatically on the 10th of every month' : 'Schedule removed');
              },
            ),
          ],
        ),
        if (_showRmk) ...[
          const SizedBox(height: 10),
          FrostField(
            label: 'Remarks',
            controller: _rmk,
            hint: 'e.g. Home gas, Gulshan',
            maxLength: 40,
            onChanged: (v) => _change(() => d.remarks = v),
          ),
        ],
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.off, required this.on, required this.set, required this.onTap});

  final IconData icon;
  final String off, on;
  final bool set;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: PNPressable(
        onTap: onTap,
        semanticLabel: set ? on : off,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: set ? const Color(0x339DB8FF) : const Color(0x0FFFFFFF),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: set ? frostBlue : const Color(0x1FFFFFFF)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: set ? frostBlue : PNFrost.textSoft),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  set ? on : off,
                  overflow: TextOverflow.ellipsis,
                  style: PNFrost.style(12, FontWeight.w600, color: set ? frostBlue : PNFrost.textSoft),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text.toUpperCase(), style: PNFrost.style(11, FontWeight.w600, color: PNFrost.textMuted, tracking: .8));
}
