import 'package:flutter/material.dart';

/// The prototype's seeded pseudo-QR (`qrSvg`): a 25×25 grid of dots, three
/// finder squares and a clear middle for the badge. Same seed → same code.
class FrostQrPainter extends CustomPainter {
  FrostQrPainter(this.seed, {this.ink = Colors.white});
  final String seed;
  final Color ink;

  static int _imul(int a, int b) => (a.toSigned(32) * b.toSigned(32)).toSigned(32);

  /// The prototype's mulberry32 generator, with JS int32 arithmetic.
  static double Function() _rng(int s0) {
    var s = s0.toSigned(32);
    return () {
      s = (s + 0x6D2B79F5).toSigned(32);
      var t = _imul(s ^ (s.toUnsigned(32) >> 15), 1 | s);
      t = ((t + _imul(t ^ (t.toUnsigned(32) >> 7), 61 | t)).toSigned(32)) ^ t;
      return ((t ^ (t.toUnsigned(32) >> 14)).toUnsigned(32)) / 4294967296;
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    const n = 25;
    final k = size.width / n;
    var h = 7;
    for (final c in seed.codeUnits) {
      h = (h * 31 + c).toSigned(32);
    }
    final r = _rng(h);
    bool fz(int x, int y) => (x < 8 && y < 8) || (x > 16 && y < 8) || (x < 8 && y > 16);
    bool mid(int x, int y) => x > 8 && x < 16 && y > 8 && y < 16;
    final fill = Paint()..color = ink;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        if (!fz(x, y) && !mid(x, y) && r() < .5) {
          canvas.drawCircle(Offset((x + .5) * k, (y + .5) * k), .42 * k, fill);
        }
      }
    }
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = k;
    void finder(int x, int y) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH((x + .5) * k, (y + .5) * k, 6 * k, 6 * k), Radius.circular(1.8 * k)),
        stroke,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH((x + 2) * k, (y + 2) * k, 3 * k, 3 * k), Radius.circular(.8 * k)),
        fill,
      );
    }

    finder(0, 0);
    finder(18, 0);
    finder(0, 18);
  }

  @override
  bool shouldRepaint(FrostQrPainter old) => old.seed != seed || old.ink != ink;
}
