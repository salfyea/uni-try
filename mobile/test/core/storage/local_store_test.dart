import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/storage/local_store.dart';

void main() {
  test('memory store keeps json values per key', () async {
    final store = MemoryLocalStore();
    expect(await store.readJson('trial'), isNull);
    await store.writeJson('trial', {'a': 1});
    expect(await store.readJson('trial'), {'a': 1});
    await store.remove('trial');
    expect(await store.readJson('trial'), isNull);
  });

  test('broken stored json reads as empty instead of crashing', () async {
    final store = MemoryLocalStore({'trial': '{rusak'});
    expect(await store.readJson('trial'), isNull);
  });
}
