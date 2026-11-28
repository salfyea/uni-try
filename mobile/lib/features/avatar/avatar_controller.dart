import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../ui/avatar.dart';

/// Tempat menyimpan karakter di perangkat. Hanya tampilan, tidak dikirim ke server.
abstract class AvatarStore {
  Future<String?> read();
  Future<void> write(String value);
}

class SecureAvatarStore implements AvatarStore {
  SecureAvatarStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'unitry_avatar';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
}

class MemoryAvatarStore implements AvatarStore {
  String? _value;

  @override
  Future<String?> read() async => _value;

  @override
  Future<void> write(String value) async => _value = value;
}

class AvatarController extends ChangeNotifier {
  AvatarController(this._store);

  final AvatarStore _store;
  AvatarSpec _spec = const AvatarSpec();

  AvatarSpec get spec => _spec;

  Future<void> load() async {
    try {
      _spec = AvatarSpec.decode(await _store.read());
    } catch (_) {
      // Penyimpanan tidak tersedia (misalnya mode privat); pakai karakter bawaan.
    }
    notifyListeners();
  }

  /// Tampilan langsung berubah; kegagalan menyimpan tidak mengganggu pengguna.
  Future<void> save(AvatarSpec spec) async {
    _spec = spec;
    notifyListeners();
    try {
      await _store.write(spec.encode());
    } catch (_) {}
  }
}
