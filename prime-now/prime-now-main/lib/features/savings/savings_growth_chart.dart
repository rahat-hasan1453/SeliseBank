import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design_system/design_system.dart';
import 'savings_products.dart';

/// Series colours, both from the palette: violetSoft for what's been put in,
/// greenWordLight for interest. Checked with the dataviz palette validator on
/// the dark card (lightness band, chroma, colour-blind separation pass); they
/// sit under 3:1 against the card, so the final values are also written in
/// the legend and the table.
const savingsDepositColor = PNPalette.violetSoft;
const savingsInterestColor = PNPalette.greenWordLight;

/// Growth from today to maturity: the deposit line, the total line above it
/// and the interest between. Drag or tap to read any month.
class SavingsGrowthChart extends StatefulWidget {
  const SavingsGrowthChart({
    super.key,
    required this.points,
    required this.start,
    required this.interestLabel,
    this.height = 150,
  });

  final List<GrowthPoint> points;
  final DateTime start;

  /// "Interest", or "Interest paid to you" for a quarterly FD.
  final String interestLabel;
  final double height;

  @override
  State<SavingsGrowthChart> createState() => _SavingsGrowthChartState();
}

class _SavingsGrowthChartState extends State<SavingsGrowthChart> {
  int? _month;

  String _taka(num v) => pnTaka(v, decimals: false).replaceFirst(' ', '');

  void _read(double dx, double width) {
    final n = widget.points.last.month;
    final m = (dx / width * n).round().clamp(0, n);
    if (m != _month) HapticFeedback.selectionClick();
    setState(() => _month = m);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.pn.colors;
    final last = widget.points.last;
    final n = last.month;
    return Semantics(
      label:
          'Growth over ${termLabel(n)}: you put in ${_taka(last.deposit)}, '
          '${widget.interestLabel.toLowerCase()} before tax ${_taka(last.interest)}, '
          'total ${_taka(last.deposit + last.interest)}',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final p = _month == null ? null : widget.points[_month!];
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _read(d.localPosition.dx, w),
            onHorizontalDragStart: (d) => _read(d.localPosition.dx, w),
            onHorizontalDragUpdate: (d) => _read(d.localPosition.dx, w),
            onHorizontalDragEnd: (_) => setState(() => _month = null),
            onTapUp: (_) => Future.delayed(const Duration(seconds: 2), () {
              if (mounted) setState(() => _month = null);
            }),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                CustomPaint(
                  size: Size(w, widget.height),
                  painter: _GrowthPainter(
                    points: widget.points,
                    hover: _month,
                    grid: c.textPrimary.withValues(alpha: .12),
                    cross: c.textPrimary.withValues(alpha: .5),
                    ring: c.isDark ? const Color(0xFF4A3D6E) : Colors.white,
                    tick: PNTypography.caption3.copyWith(color: c.textSecondary.withValues(alpha: .75)),
                    axis: PNTypography.caption3Semi.copyWith(color: c.textSecondary),
                    end: shortDate(addMonths(widget.start, n)),
                  ),
                ),
                if (p != null) _tooltip(context, p, w),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _tooltip(BuildContext context, GrowthPoint p, double w) {
    final n = widget.points.last.month;
    const tipW = 168.0;
    final x = (w * p.month / n - tipW / 2).clamp(0.0, w - tipW);
    final small = PNTypography.caption2.copyWith(color: Colors.white.withValues(alpha: .86));
    final strong = PNTypography.caption2.copyWith(color: Colors.white, fontWeight: FontWeight.w600);
    Widget row(Color? dot, String label, String value) => Row(
      children: [
        if (dot != null) ...[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
        ],
        Expanded(child: Text(label, style: small)),
        Text(value, style: strong),
      ],
    );
    return Positioned(
      left: x,
      bottom: widget.height + 6,
      width: tipW,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            color: context.pn.colors.menuFill.withValues(alpha: .92),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.white.withValues(alpha: .16)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${p.month == 0 ? 'Today' : termLabel(p.month)} · ${shortDate(addMonths(widget.start, p.month))}',
                style: strong,
              ),
              const SizedBox(height: 2),
              row(savingsDepositColor, 'Put in', _taka(p.deposit)),
              row(savingsInterestColor, widget.interestLabel, '+${_taka(p.interest)}'),
              row(null, 'Total', _taka(p.deposit + p.interest)),
            ],
          ),
        ),
      ),
    );
  }
}

class _GrowthPainter extends CustomPainter {
  _GrowthPainter({
    required this.points,
    required this.hover,
    required this.grid,
    required this.cross,
    required this.ring,
    required this.tick,
    required this.axis,
    required this.end,
  });

  final List<GrowthPoint> points;
  final int? hover;
  final Color grid, cross, ring;
  final TextStyle tick, axis;
  final String end;

  static const _top = 8.0, _bottom = 22.0;

  /// A round top for the y-axis: 1, 1.2, 1.5, 2, 2.5, 3, 4, 5, 6, 8 × 10ⁿ.
  static double _niceMax(double v) {
    var p = 1.0;
    while (p * 10 <= v) {
      p *= 10;
    }
    return [1, 1.2, 1.5, 2, 2.5, 3, 4, 5, 6, 8, 10].map((k) => k * p).firstWhere((x) => x >= v);
  }

  static String _k(double v) => v >= 100000
      ? '৳${(v / 100000).toStringAsFixed(v % 100000 == 0 ? 0 : 1)}L'
      : v >= 1000
      ? '৳${(v / 1000).round()}k'
      : '৳${v.round()}';

  void _text(Canvas canvas, String s, TextStyle style, Offset at, {bool right = false}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, right ? at - Offset(tp.width, 0) : at);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final n = points.last.month;
    final top = points.map((p) => p.deposit + p.interest).reduce((a, b) => a > b ? a : b);
    final max = _niceMax(top * 1.04);
    final plotH = size.height - _top - _bottom;
    double x(int m) => size.width * m / n;
    double y(double v) => _top + plotH * (1 - v / max);

    // Recessive grid: half, top and the baseline; values above their line.
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final t in [max / 2, max]) {
      canvas.drawLine(Offset(0, y(t)), Offset(size.width, y(t)), gridPaint);
      _text(canvas, _k(t), tick, Offset(0, y(t) - 14));
    }
    canvas.drawLine(Offset(0, y(0)), Offset(size.width, y(0)), gridPaint);

    final dep = Path(), tot = Path();
    for (final p in points) {
      final px = x(p.month);
      p.month == 0 ? dep.moveTo(px, y(p.deposit)) : dep.lineTo(px, y(p.deposit));
      p.month == 0 ? tot.moveTo(px, y(p.deposit + p.interest)) : tot.lineTo(px, y(p.deposit + p.interest));
    }
    // Washes: deposit down to the baseline, interest between the two lines.
    final depArea = Path.from(dep)
      ..lineTo(x(n), y(0))
      ..lineTo(0, y(0))
      ..close();
    final intArea = Path.from(tot);
    for (final p in points.reversed) {
      intArea.lineTo(x(p.month), y(p.deposit));
    }
    intArea.close();
    canvas.drawPath(depArea, Paint()..color = savingsDepositColor.withValues(alpha: .14));
    canvas.drawPath(intArea, Paint()..color = savingsInterestColor.withValues(alpha: .22));

    Paint line(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(dep, line(savingsDepositColor));
    canvas.drawPath(tot, line(savingsInterestColor));

    void dot(Offset at, Color c) {
      canvas.drawCircle(at, 6, Paint()..color = ring);
      canvas.drawCircle(at, 4, Paint()..color = c);
    }

    final last = points.last;
    dot(Offset(x(n), y(last.deposit + last.interest)), savingsInterestColor);

    _text(canvas, 'Today', axis, Offset(0, size.height - 14));
    _text(canvas, end, axis, Offset(size.width, size.height - 14), right: true);

    if (hover != null) {
      final p = points[hover!];
      final px = x(p.month);
      canvas.drawLine(
        Offset(px, _top),
        Offset(px, y(0)),
        Paint()
          ..color = cross
          ..strokeWidth = 1,
      );
      dot(Offset(px, y(p.deposit)), savingsDepositColor);
      dot(Offset(px, y(p.deposit + p.interest)), savingsInterestColor);
    }
  }

  @override
  bool shouldRepaint(_GrowthPainter old) => old.points != points || old.hover != hover || old.ring != ring;
}
