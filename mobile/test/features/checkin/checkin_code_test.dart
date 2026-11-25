import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/features/checkin/checkin_code.dart';

void main() {
  test('reads session id and code', () {
    expect(parseCheckinCode('unitry:checkin:20:ab12CD'), (
      sessionId: 20,
      code: 'ab12CD',
    ));
    expect(parseCheckinCode('  unitry:checkin:7:424242\n'), (
      sessionId: 7,
      code: '424242',
    ));
  });

  test('rejects anything else', () {
    for (final raw in [
      'https://unitry.id',
      'unitry:checkin:abc:424242',
      'unitry:checkin:20',
      'unitry:checkin:20:',
      'unitry:checkin:20:42 42',
      'unitry:checkin:20:424242:extra',
      'UNITRY:CHECKIN:20:424242',
    ]) {
      expect(parseCheckinCode(raw), isNull, reason: raw);
    }
  });
}
