import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:hugeicons/hugeicons.dart';

import '../../../design_system/design_system.dart';
import '../../home/frost_cards_tilted.dart';
import '../../transfer/frost/frost_form.dart';
import 'frost_card_data.dart';
import 'frost_card_details_page.dart';
import 'frost_card_insights_data.dart';
import 'frost_card_widgets.dart';

const _used = Color(0xFFFF8A6B);
const _pending = Color(0xFFFFC46B);
const _free = Color(0xFF7BE89A);
const _line = Color(0xFF9DB8FF);
const _sheet = Color(0xFF0F1530);

/// Card insights: the bottom sheet behind the graph button on Home's cards.
/// For the card in front it shows a ring of the whole (outstanding, pending,
/// available), the three amounts, the pending payments, a line of spending
/// over time, and the minimum due (Credit) or a way into the card (Debit).
class FrostCardInsightsSheet extends StatelessWidget {
  const FrostCardInsightsSheet({super.key, required this.card, this.hidden = false, this.onPayBill});

  /// Index into [FrostCardStore.cards] and [frostCardInsights].
  final int card;

  /// The balance is hidden on Home: the available amount stays masked here
  /// too. Spending and pending amounts always show.
  final bool hidden;

  /// Credit card's Pay bill (Home opens Card payment).
  final VoidCallback? onPayBill;

  /// Slides the sheet up over a blurred, dimmed page. Drag it up to fill the
  /// screen; drag it down or tap outside to close.
  static Future<void> open(BuildContext context, {required int card, bool hidden = false, VoidCallback? onPayBill}) {
    return showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 340),
      pageBuilder: (_, _, _) => FrostCardInsightsSheet(card: card, hidden: hidden, onPayBill: onPayBill),
      transitionBuilder: (_, a, _, child) {
        final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
        return Stack(
          children: [
            Positioned.fill(
              child: FadeTransition(
                opacity: c,
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: const IgnorePointer(child: ColoredBox(color: Color(0x8C000000))), // taps reach the barrier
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

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final c = FrostCardStore.instance.cards[card];
    final data = frostCardInsights[card];
    var closing = false;
    return Padding(
      padding: EdgeInsets.only(top: pad.top + 8),
      child: NotificationListener<DraggableScrollableNotification>(
        // Dragged (or snapped) all the way down: close.
        onNotification: (n) {
          if (!closing && n.extent < .06) {
            closing = true;
            Navigator.of(context).pop();
          }
          return false;
        },
        child: DraggableScrollableSheet(
          initialChildSize: .9,
          minChildSize: 0,
          snap: true,
          snapSizes: const [.9],
          builder: (context, scroll) => Material(
            type: MaterialType.transparency,
            child: Container(
              decoration: const BoxDecoration(
                color: _sheet,
                borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                border: Border(top: BorderSide(color: Color(0x26FFFFFF))),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListView(
                controller: scroll,
                padding: EdgeInsets.fromLTRB(18, 10, 18, 20 + pad.bottom),
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(color: const Color(0x40FFFFFF), borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _Header(card: c),
                  const SizedBox(height: 18),
                  _Ring(data: data, hidden: hidden),
                  const SizedBox(height: 10),
                  Text(
                    data.credit
                        ? 'of ${pnTaka(data.limit!, decimals: false)} limit'
                        : '${pnTaka(data.used + data.pendingTotal, decimals: false)} spent or pending this month',
                    textAlign: TextAlign.center,
                    style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted),
                  ),
                  const SizedBox(height: 18),
                  _Breakdown(data: data, hidden: hidden),
                  const SizedBox(height: 14),
                  _Expenses(data: data),
                  const SizedBox(height: 14),
                  if (data.credit)
                    _MinDue(
                      data: data,
                      onPay: () {
                        Navigator.of(context).pop();
                        onPayBill?.call();
                      },
                    )
                  else
                    _GlassButton(
                      label: 'Open card details',
                      onTap: () {
                        Navigator.of(context).pop();
                        FrostCardDetailsPage.open(context, initial: card);
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The card's art in small, "Card insights", the card, its status if blocked,
/// and the close button.
class _Header extends StatelessWidget {
  const _Header({required this.card});

  final FrostPayCard card;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      FrostCardArt(look: card.look, width: 46),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Card insights', style: PNFrost.style(18, FontWeight.w700)),
            const SizedBox(height: 2),
            Text(
              '${card.title} · VISA •• ${card.last4}',
              style: PNFrost.style(13, FontWeight.w400, color: PNFrost.textMuted),
            ),
          ],
        ),
      ),
      if (card.status != FrostCardStatus.active) ...[FrostCardStatusChip(card.status), const SizedBox(width: 10)],
      PNPressable(
        onTap: () => Navigator.of(context).pop(),
        semanticLabel: 'Close',
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0x14FFFFFF),
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0x26FFFFFF)),
          ),
          alignment: Alignment.center,
          child: const HugeIcon(icon: HugeIcons.strokeRoundedCancel01, size: 18, color: PNFrost.text),
        ),
      ),
    ],
  );
}

/// The whole split three ways, drawn in on open; the available amount in
/// the middle.
class _Ring extends StatelessWidget {
  const _Ring({required this.data, required this.hidden});

  final FrostCardInsights data;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final whole = data.whole;
    // A part under 8% (the Debit card's spending against a large balance)
    // still gets a short arc of its own, so it reads as a part and not a dot.
    final raw = [data.used / whole, data.pendingTotal / whole, data.available / whole];
    final lifted = [for (final p in raw) p > 0 ? math.max(p, .08) : 0.0];
    final sum = lifted.fold<double>(0, (s, p) => s + p);
    final parts = [for (final p in lifted) p / sum];
    return Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, t, child) => CustomPaint(
          size: const Size.square(184),
          painter: _RingPainter(parts: parts, t: t),
          child: child,
        ),
        child: SizedBox.square(
          dimension: 184,
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  data.credit ? 'Available' : 'Balance',
                  style: PNFrost.style(13, FontWeight.w500, color: PNFrost.textMuted),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    hidden ? '৳ ••••••' : pnTaka(data.available, decimals: false),
                    style: PNFrost.style(22, FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.parts, required this.t});

  /// Shares of used, pending and available; they add up to 1.
  final List<double> parts;
  final double t;

  static const _colors = [_used, _pending, _free];

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final rect = Offset.zero & size;
    final arc = rect.deflate(stroke / 2);
    canvas.drawArc(
      arc,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = const Color(0x14FFFFFF),
    );
    // A small gap between parts; a part too thin for its round caps shows
    // as a dot.
    const gap = .05;
    var start = -math.pi / 2;
    final total = math.pi * 2 * t;
    for (var i = 0; i < parts.length; i++) {
      final sweep = parts[i] * math.pi * 2;
      final from = start;
      start += sweep;
      if (from - (-math.pi / 2) >= total || parts[i] <= 0) continue;
      final shown = math.min(sweep, total - (from + math.pi / 2));
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = _colors[i];
      // Round caps reach stroke/2 past each end; take that back so parts sit
      // apart.
      final cap = stroke / 2 / (arc.width / 2);
      final s = math.max(shown - cap * 2 - gap, 0.0001);
      canvas.drawArc(arc, from + cap + gap / 2, s, false, paint);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t || old.parts != parts;
}

/// The three amounts, each with its ring colour. Pending opens to list the
/// payments.
class _Breakdown extends StatefulWidget {
  const _Breakdown({required this.data, required this.hidden});

  final FrostCardInsights data;
  final bool hidden;

  @override
  State<_Breakdown> createState() => _BreakdownState();
}

class _BreakdownState extends State<_Breakdown> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    Widget row(Color dot, String label, String amount, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: PNFrost.style(14.5, FontWeight.w500, color: PNFrost.textSoft)),
          ),
          Text(amount, style: PNFrost.style(15, FontWeight.w700)),
          if (trailing != null) ...[const SizedBox(width: 6), trailing],
        ],
      ),
    );
    const line = Divider(height: 1, thickness: 1, color: Color(0x14FFFFFF), indent: 14, endIndent: 14);
    return FrostCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          row(_used, d.usedLabel, pnTaka(d.used, decimals: false)),
          line,
          PNPressable(
            onTap: () => setState(() => _open = !_open),
            scale: .99,
            semanticLabel: _open ? 'Hide pending payments' : 'Show pending payments',
            child: row(
              _pending,
              'Pending · ${d.pending.length}',
              pnTaka(d.pendingTotal, decimals: false),
              trailing: AnimatedRotation(
                turns: _open ? .5 : 0,
                duration: const Duration(milliseconds: 200),
                child: const HugeIcon(icon: HugeIcons.strokeRoundedArrowDown01, size: 16, color: PNFrost.textSoft),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _open
                ? Container(
                    margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0x0DFFFFFF),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        for (final p in d.pending)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(p.merchant, style: PNFrost.style(14, FontWeight.w600)),
                                      const SizedBox(height: 2),
                                      Text(
                                        p.when,
                                        style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(pnTaka(p.amount, decimals: false), style: PNFrost.style(14, FontWeight.w600)),
                                    const SizedBox(height: 2),
                                    Text('Pending', style: PNFrost.style(12, FontWeight.w500, color: _pending)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(top: 2, bottom: 8),
                          child: Text(
                            'Pending payments settle in 1–3 days and then move into ${d.credit ? 'your outstanding' : 'what you spent'}.',
                            style: PNFrost.style(12, FontWeight.w400, color: PNFrost.textMuted),
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
          line,
          row(_free, d.availableLabel, widget.hidden ? '৳ ••••••' : pnTaka(d.available, decimals: false)),
        ],
      ),
    );
  }
}

/// Spending over time: six months, or this cycle (Credit) / month (Debit)
/// day by day. Touch or drag along the line to read a point.
class _Expenses extends StatefulWidget {
  const _Expenses({required this.data});

  final FrostCardInsights data;

  @override
  State<_Expenses> createState() => _ExpensesState();
}

class _ExpensesState extends State<_Expenses> {
  bool _months = true;
  int? _sel;

  static const _full = {
    'Jul': 'July',
    'Aug': 'August',
    'Sep': 'September',
    'Oct': 'October',
    'Nov': 'November',
    'Dec': 'December',
  };

  List<double> get _values => _months ? widget.data.months : widget.data.days;
  List<String> get _labels => _months ? FrostCardInsights.monthNames : widget.data.dayLabels;

  void _pick(Offset p, double width) {
    final n = _values.length;
    final i = n == 1 ? 0 : ((p.dx - _ChartPainter.inset) / (width - _ChartPainter.inset * 2) * (n - 1)).round();
    final c = i.clamp(0, n - 1);
    if (c != _sel) setState(() => _sel = c);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final v = _values;
    final i = _sel ?? v.length - 1;
    final last = i == v.length - 1;
    String sub;
    Widget? change;
    if (_months) {
      final name = _full[FrostCardInsights.monthNames[i]]!;
      sub = last ? '$name so far' : name;
      if (!last && i > 0) {
        final diff = (v[i] - v[i - 1]) / v[i - 1] * 100;
        final less = diff < 0;
        change = Text(
          ' · ${diff.abs().round()}% ${less ? 'less' : 'more'} than ${_full[FrostCardInsights.monthNames[i - 1]]}',
          style: PNFrost.style(12.5, FontWeight.w500, color: less ? _free : _used),
        );
      }
    } else {
      sub = last ? 'Spent ${d.credit ? 'this cycle' : 'this month'} so far' : 'Spent by ${_labels[i]}';
    }
    return FrostCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Expenses', style: PNFrost.style(15, FontWeight.w700))),
              _Switch(
                options: ['6 months', d.periodLabel],
                selected: _months ? 0 : 1,
                onChanged: (k) => setState(() {
                  _months = k == 0;
                  _sel = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(pnTaka(v[i], decimals: false), style: PNFrost.style(24, FontWeight.w700)),
          const SizedBox(height: 2),
          Wrap(
            children: [
              Text(sub, style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted)),
              ?change,
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, box) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (e) => _pick(e.localPosition, box.maxWidth),
              onHorizontalDragStart: (e) => _pick(e.localPosition, box.maxWidth),
              onHorizontalDragUpdate: (e) => _pick(e.localPosition, box.maxWidth),
              child: TweenAnimationBuilder<double>(
                key: ValueKey(_months),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeOutCubic,
                builder: (_, t, _) => CustomPaint(
                  size: Size(box.maxWidth, 150),
                  painter: _ChartPainter(
                    values: v,
                    labels: _labels,
                    selected: i,
                    t: t,
                    // The month in progress is not a full month: its leg is dashed.
                    dashLast: _months,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartPainter extends CustomPainter {
  const _ChartPainter({
    required this.values,
    required this.labels,
    required this.selected,
    required this.t,
    required this.dashLast,
  });

  final List<double> values;
  final List<String> labels;
  final int selected;
  final double t;
  final bool dashLast;

  static const inset = 14.0;
  static const _labelH = 20.0;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height - _labelH;
    const top = 10.0;
    final w = size.width - inset * 2;
    final hi = values.reduce(math.max) * 1.15;
    final n = values.length;
    Offset at(int i) => Offset(inset + (n == 1 ? w / 2 : w * i / (n - 1)), top + (h - top) * (1 - values[i] / hi));

    // Three faint guides.
    final guide = Paint()
      ..color = const Color(0x12FFFFFF)
      ..strokeWidth = 1;
    for (final f in [0.0, .5, 1.0]) {
      final y = top + (h - top) * f;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), guide);
    }

    final pts = [for (var i = 0; i < n; i++) at(i)];
    final path = _smooth(pts);
    final metric = path.computeMetrics().first;
    final drawnTo = metric.length * t;

    // Soft fill under the line, revealed left to right with it.
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, inset + w * t + 1, h));
    final fill = Path.from(path)
      ..lineTo(pts.last.dx, h)
      ..lineTo(pts.first.dx, h)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, top), Offset(0, h), [const Color(0x409DB8FF), const Color(0x009DB8FF)]),
    );
    canvas.restore();

    // The line draws itself in. With [dashLast] the leg into the month in
    // progress is dashed: that month is not over.
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = _line;
    final solidTo = dashLast && n > 1 ? _smooth(pts, n - 2).computeMetrics().first.length : metric.length;
    canvas.drawPath(metric.extractPath(0, math.min(drawnTo, solidTo)), stroke);
    final dashed = Path();
    for (var d = solidTo + 3; d < drawnTo; d += 7) {
      dashed.addPath(metric.extractPath(d, math.min(d + 4, drawnTo)), Offset.zero);
    }
    canvas.drawPath(dashed, stroke);

    if (t >= 1) {
      final p = pts[selected];
      final dash = Paint()
        ..color = const Color(0x40FFFFFF)
        ..strokeWidth = 1;
      for (var y = top; y < h; y += 6) {
        canvas.drawLine(Offset(p.dx, y), Offset(p.dx, math.min(y + 3, h)), dash);
      }
      canvas.drawCircle(p, 7, Paint()..color = const Color(0x339DB8FF));
      canvas.drawCircle(p, 4.5, Paint()..color = _line);
      canvas.drawCircle(p, 2, Paint()..color = _sheet);
    }

    // Labels: every month; for days, the first, the middle and the last.
    final show = n <= 6 ? List.generate(n, (i) => i) : {0, n ~/ 2, n - 1}.toList();
    for (final i in show) {
      final sel = i == selected;
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: PNFrost.style(11.5, sel ? FontWeight.w700 : FontWeight.w500, color: sel ? PNFrost.text : PNFrost.textMuted),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final x = (pts[i].dx - tp.width / 2).clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(x, size.height - tp.height));
    }
  }

  /// A gentle curve through [p] (Catmull-Rom as cubic Béziers); [segments]
  /// stops it early, on the same curve.
  static Path _smooth(List<Offset> p, [int? segments]) {
    final path = Path()..moveTo(p.first.dx, p.first.dy);
    for (var i = 0; i < (segments ?? p.length - 1); i++) {
      final p0 = i == 0 ? p[i] : p[i - 1];
      final p1 = p[i];
      final p2 = p[i + 1];
      final p3 = i + 2 < p.length ? p[i + 2] : p2;
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path;
  }

  @override
  bool shouldRepaint(_ChartPainter old) =>
      old.t != t || old.selected != selected || old.values != values || old.dashLast != dashLast;
}

/// Two options in a small glass track; the picked one is a lighter pill.
class _Switch extends StatelessWidget {
  const _Switch({required this.options, required this.selected, required this.onChanged});

  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(color: const Color(0x14FFFFFF), borderRadius: BorderRadius.circular(100)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var k = 0; k < options.length; k++)
          PNPressable(
            onTap: () => onChanged(k),
            semanticLabel: options[k],
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: k == selected ? const Color(0x33FFFFFF) : Colors.transparent,
                borderRadius: BorderRadius.circular(100),
              ),
              child: Text(
                options[k],
                style: PNFrost.style(
                  12,
                  k == selected ? FontWeight.w700 : FontWeight.w500,
                  color: k == selected ? PNFrost.text : PNFrost.textSoft,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Credit: the minimum due and its date, with Pay bill.
class _MinDue extends StatelessWidget {
  const _MinDue({required this.data, required this.onPay});

  final FrostCardInsights data;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) => FrostCard(
    padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Minimum due · ${data.dueDate}',
                style: PNFrost.style(12.5, FontWeight.w400, color: PNFrost.textMuted),
              ),
              const SizedBox(height: 3),
              Text(pnTaka(data.minDue!, decimals: false), style: PNFrost.style(17, FontWeight.w700)),
            ],
          ),
        ),
        PNPressable(
          onTap: onPay,
          semanticLabel: 'Pay bill',
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(color: PNFrost.text, borderRadius: BorderRadius.circular(100)),
            child: Text('Pay bill', style: PNFrost.style(14.5, FontWeight.w700, color: const Color(0xFF0B1024))),
          ),
        ),
      ],
    ),
  );
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PNPressable(
    onTap: onTap,
    semanticLabel: label,
    child: Container(
      height: 52,
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0x33FFFFFF)),
      ),
      alignment: Alignment.center,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const HugeIcon(icon: HugeIcons.strokeRoundedCreditCard, size: 18, color: PNFrost.text),
          const SizedBox(width: 8),
          Text(label, style: PNFrost.style(15, FontWeight.w700)),
        ],
      ),
    ),
  );
}
