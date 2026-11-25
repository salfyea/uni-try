import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/auth/token_store.dart';

void main() {
  test('memory store reads what was written and forgets on clear', () async {
    final store = MemoryTokenStore();
    expect(await store.read(), isNull);

    await store.write('abc');
    expect(await store.read(), 'abc');

    await store.clear();
    expect(await store.read(), isNull);
  });
}
