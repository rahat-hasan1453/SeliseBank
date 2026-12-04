import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../design_system/design_system.dart';
import '../../transfer/frost/frost_form.dart';
import '../../transfer/frost/frost_send_from_sheet.dart';
import '../../transfer/frost/frost_transfer_money.dart';
import '../savings_data.dart';
import '../savings_products.dart';
import 'savings_calc.dart';

const svFdColor = Color(0xFF8CB2FF);
const svDpsColor = Color(0xFF73E5CC);
const svGood = Color(0xFF9BE07A);
const svWarn = Color(0xFFFFBF80);
const svBad = Color(0xFFFF8FA3);
const svBlue = Color(0xFF9DB8FF);

Color svColor(SavingsProduct p) => p == SavingsProduct.fd ? svFdColor : svDpsColor;

/// Pushes a frost savings page the way the other frost flows do.
Future<T?> svPush<T>(BuildContext context, Widget page) => Navigator.of(context, rootNavigator: true).push<T>(
  PageRouteBuilder<T>(
    opaque: true,
    transitionDuration: const Duration(milliseconds: 380),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, a, _, child) {
      final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: c,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, 0.04), end: Offset.zero).animate(c),
          child: child,
        ),
      );
    },
  ),
);

/// A frost bottom sheet: the page behind blurs and dims.
Future<T?> showSvSheet<T>(BuildContext context, {required WidgetBuilder builder}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 320),
    pageBuilder: (ctx, _, _) => Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        color: Colors.transparent,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.9),
              decoration: const BoxDecoration(
                color: Color(0xE6101627),
                border: Border(top: BorderSide(color: Color(0x33FFFFFF))),
              ),
              padding: EdgeInsets.fromLTRB(16, 10, 16, 14 + MediaQuery.of(ctx).padding.bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 5,
                      decoration: BoxDecoration(color: const Color(0x59FFFFFF), borderRadius: BorderRadius.circular(3)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Flexible(child: builder(ctx)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
    transitionBuilder: (_, a, _, child) {
      final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      return Stack(
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: c,
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: const IgnorePointer(child: ColoredBox(color: Color(0x73000000))),
              ),
            ),
          ),
          SlideTransition(
            position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(c),
            child: child,
          ),
        ],
      );
    },
  );
}

/// Label on the left, value on the right, hairlines between.
class SvKv extends StatelessWidget {
  const SvKv(this.rows, {super.key});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => FrostCard(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const Divider(height: 1, thickness: 1, color: Color(0x14FFFFFF)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rows[i].$1, style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textSoft)),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    rows[i].$2,
                    textAlign: TextAlign.right,
                    style: PNFrost.style(13.5, FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

/// A small pill: a status, a rate.
class SvBadge extends StatelessWidget {
  const SvBadge(this.text, this.color, {super.key});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.7)),
    ),
    child: Text(text, style: PNFrost.style(11, FontWeight.w700, color: color)),
  );
}

(String, Color) svStatus(HoldingStatus s) => switch (s) {
  HoldingStatus.running => ('Running', svGood),
  HoldingStatus.due => ('Due soon', svWarn),
  HoldingStatus.overdue => ('Overdue', svBad),
  HoldingStatus.matured => ('Matured', svBlue),
  HoldingStatus.closed => ('Closed', PNFrost.textMuted),
};

class SvBar extends StatelessWidget {
  const SvBar(this.value, {super.key, this.color = svBlue, this.height = 6});

  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height),
    child: Stack(
      children: [
        Container(height: height, color: const Color(0x2EFFFFFF)),
        FractionallySizedBox(
          widthFactor: value.clamp(0.0, 1.0),
          child: Container(height: height, color: color),
        ),
      ],
    ),
  );
}

/// A plan on the list: type, number, what it is worth and when it ends.
class SvPlanCard extends StatelessWidget {
  const SvPlanCard({super.key, required this.h, required this.today, required this.onTap});

  final SavingsHolding h;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final st = h.statusOn(today);
    final (label, sc) = svStatus(st);
    final color = svColor(h.product);
    final big = h.isFd ? h.saved : SvCalc.depositedOf(h);
    return PNPressable(
      onTap: onTap,
      semanticLabel: '${planName(h)} ${planTail(h)}, $label',
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: RadialGradient(center: const Alignment(1, -1), radius: 1.3, colors: [color.withValues(alpha: 0.2), Colors.transparent]),
        ),
        child: FrostCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    h.purpose == null ? planName(h) : '${planName(h)} · ${h.purpose}',
                    style: PNFrost.style(14, FontWeight.w700, color: color),
                  ),
                  const Spacer(),
                  SvBadge(label, sc),
                ],
              ),
              const SizedBox(height: 2),
              Text('${planTail(h)} · ${pct(h.rate)} p.a.', style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted)),
              const SizedBox(height: 12),
              Text(tk(big), style: PNFrost.style(28, FontWeight.w700)),
              Text(
                h.isFd ? 'Deposited' : 'Saved so far',
                style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
              ),
              const SizedBox(height: 12),
              SvBar(h.progressOn(today), color: color),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    st == HoldingStatus.closed
                        ? 'Closed ${shortDate(h.closedOn ?? today)}'
                        : st == HoldingStatus.matured
                        ? 'Ended ${shortDate(h.maturity)}'
                        : 'Ends ${shortDate(h.maturity)}',
                    style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textSoft),
                  ),
                  Text(
                    st.isRunning && !h.isFd && h.nextDue != null
                        ? 'Next ${tk(h.monthly!)} · ${shortDate(h.nextDue!)}'
                        : 'At maturity ${tk(SvCalc.maturityOf(h))}',
                    style: PNFrost.style(12, FontWeight.w600),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A tappable quick-pick pill.
class SvPill extends StatelessWidget {
  const SvPill({super.key, required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 36,
      decoration: BoxDecoration(
        color: on ? PNFrost.text : const Color(0x0FFFFFFF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: on ? PNFrost.text : const Color(0x33FFFFFF)),
      ),
      child: Center(
        widthFactor: 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(label, style: PNFrost.style(13, FontWeight.w600, color: on ? const Color(0xFF0B1230) : PNFrost.text)),
        ),
      ),
    ),
  );
}

/// The big ৳ amount field, centred.
class SvAmountField extends StatelessWidget {
  const SvAmountField({super.key, required this.controller, required this.onChanged, this.error});

  final TextEditingController controller;
  final ValueChanged<int> onChanged;
  final String? error;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text('৳', style: PNFrost.style(36, FontWeight.w600, color: PNFrost.textSoft)),
          const SizedBox(width: 6),
          IntrinsicWidth(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 80),
              child: TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                cursorColor: PNFrost.text,
                textAlign: TextAlign.center,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8), _TakaFormatter()],
                onChanged: (s) => onChanged(int.tryParse(s.replaceAll(',', '')) ?? 0),
                style: PNFrost.style(44, FontWeight.w700),
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: '0',
                  hintStyle: PNFrost.style(44, FontWeight.w700, color: const Color(0x33FFFFFF)),
                ),
              ),
            ),
          ),
        ],
      ),
      Container(height: 1.5, margin: const EdgeInsets.only(top: 6), color: error == null ? const Color(0x80FFFFFF) : svBad),
      if (error != null) ...[
        const SizedBox(height: 8),
        Text(error!, style: PNFrost.style(12.5, FontWeight.w600, color: svBad)),
      ],
    ],
  );
}

/// Groups digits the Bangladeshi way as you type.
class _TakaFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue v) {
    final raw = v.text.replaceAll(',', '');
    if (raw.isEmpty) return v.copyWith(text: '');
    final t = fmtTaka(int.parse(raw));
    return TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));
  }
}

/// A duration slider (months) with its big label.
class SvTenure extends StatelessWidget {
  const SvTenure({super.key, required this.months, required this.onChanged, this.endLabel});

  final int months;
  final ValueChanged<int> onChanged;

  /// "Ends 15 Apr 2030".
  final String? endLabel;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Text(monthsLabel(months), style: PNFrost.style(20, FontWeight.w700)),
          const Spacer(),
          if (endLabel != null) Text(endLabel!, style: PNFrost.style(12.5, FontWeight.w500, color: PNFrost.textMuted)),
        ],
      ),
      SliderTheme(
        data: SliderThemeData(
          trackHeight: 6,
          activeTrackColor: svBlue,
          inactiveTrackColor: const Color(0x33FFFFFF),
          thumbColor: Colors.white,
          overlayColor: const Color(0x1FFFFFFF),
          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 13, elevation: 3),
        ),
        child: Slider(
          value: months.toDouble(),
          min: SvCalc.minMonths.toDouble(),
          max: SvCalc.maxMonths.toDouble(),
          divisions: SvCalc.maxMonths - SvCalc.minMonths,
          onChanged: (v) => onChanged(v.round()),
        ),
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('${SvCalc.minMonths} months', style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
          Text('${SvCalc.maxMonths} months', style: PNFrost.style(11.5, FontWeight.w400, color: PNFrost.textMuted)),
        ],
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final m in SvCalc.monthQuick)
            SvPill(label: m == 12 ? '1 yr' : m < 60 ? '${m ~/ 12} yrs' : '5 yrs', on: months == m, onTap: () => onChanged(m)),
        ],
      ),
    ],
  );
}

/// The "From account" row; tapping it opens the Send from sheet.
class SvAccountRow extends StatelessWidget {
  const SvAccountRow({super.key, required this.account, required this.need, required this.onPick, this.label = 'From account'});

  final FrostAccount account;
  final int need;
  final ValueChanged<FrostAccount> onPick;
  final String label;

  @override
  Widget build(BuildContext context) => PNPressable(
    semanticLabel: '$label ${account.label}',
    onTap: () async {
      final a = await showSendFromSheet(context, need: need, current: account, title: label, cardsNote: '');
      if (a != null) onPick(a);
    },
    child: FrostCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: PNFrost.style(11.5, FontWeight.w500, color: PNFrost.textMuted)),
                const SizedBox(height: 3),
                Text(account.label, style: PNFrost.style(15, FontWeight.w600)),
              ],
            ),
          ),
          Text(tk(account.balance), style: PNFrost.style(13, FontWeight.w500, color: PNFrost.textSoft)),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_right_rounded, size: 20, color: PNFrost.textMuted),
        ],
      ),
    ),
  );
}

/// A choice card with a radio dot: payout, pay now / later.
class SvRadio extends StatelessWidget {
  const SvRadio({super.key, required this.title, required this.sub, required this.on, required this.onTap});

  final String title;
  final String sub;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: title,
    child: FrostCard(
      tint: on ? svBlue : null,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            margin: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: on ? Colors.white : const Color(0x80FFFFFF), width: on ? 7 : 2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: PNFrost.style(15, FontWeight.w600)),
                const SizedBox(height: 3),
                Text(sub, style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textSoft)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// A square check with a label ("I agree to the terms").
class SvCheck extends StatelessWidget {
  const SvCheck({super.key, required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Row(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: on ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: on ? Colors.white : const Color(0x80FFFFFF), width: 2),
          ),
          child: on ? const Icon(Icons.check_rounded, size: 15, color: Color(0xFF0B1230)) : null,
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: PNFrost.style(13.5, FontWeight.w500, color: PNFrost.textSoft))),
      ],
    ),
  );
}

/// The estimate pinned above the button: "At maturity · 15 Apr 2030  ৳2,48,750".
class SvEstimate extends StatelessWidget {
  const SvEstimate({super.key, required this.title, required this.value, required this.sub});

  final String title;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) => FrostCard(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: PNFrost.style(12, FontWeight.w500, color: PNFrost.textMuted)),
              const SizedBox(height: 2),
              Text(sub, style: PNFrost.style(12.5, FontWeight.w600, color: svGood)),
            ],
          ),
        ),
        Text(value, style: PNFrost.style(22, FontWeight.w700)),
      ],
    ),
  );
}
