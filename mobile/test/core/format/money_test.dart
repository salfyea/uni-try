import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/format/money.dart';

void main() {
  test('zero cost reads as free', () => expect(formatCost(0), 'Gratis'));
  test('rupiah uses dot thousand separators', () {
    expect(formatCost(15000), 'Rp15.000');
    expect(formatCost(1250000), 'Rp1.250.000');
    expect(formatCost(500), 'Rp500');
  });
}
