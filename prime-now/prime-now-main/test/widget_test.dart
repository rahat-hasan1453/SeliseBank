import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';

void main() {
  test('pnTaka uses lakh grouping', () {
    expect(pnTaka(12500000), '৳ 1,25,00,000.00');
    expect(pnTaka(86000, decimals: false), '৳ 86,000');
    expect(pnTaka(999), '৳ 999.00');
    expect(pnTaka(-1234.5, symbol: false), '-1,234.50');
  });
}
