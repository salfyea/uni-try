import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Tempat menyimpan pilihan tema di perangkat.
abstract class ThemeStore {
  Future<String?> read();
  Future<void> write(String value);
}

class SecureThemeStore implements ThemeStore {
  SecureThemeStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'unitry_theme';
  final FlutterSecureStorage _storage;

  @override
  Future<String?> read() => _storage.read(key: _key);

  @override
  Future<void> write(String value) => _storage.write(key: _key, value: value);
}

class MemoryThemeStore implements ThemeStore {
  String? _value;

  @override
  Future<String?> read() async => _value;

  @override
  Future<void> write(String value) async => _value = value;
}

/// Pilihan tampilan: mengikuti perangkat, selalu siang, atau selalu malam.
class ThemeController extends ChangeNotifier {
  ThemeController(this._store);

  final ThemeStore _store;
  ThemeMode _mode = ThemeMode.system;

  ThemeMode get mode => _mode;

  static ThemeMode decode(String? raw) => switch (raw) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  static String encode(ThemeMode mode) => switch (mode) {
    ThemeMode.light => 'light',
    ThemeMode.dark => 'dark',
    ThemeMode.system => 'system',
  };

  Future<void> load() async {
    try {
      _mode = decode(await _store.read());
    } catch (_) {
      // Penyimpanan tidak tersedia; ikuti perangkat.
    }
    notifyListeners();
  }

  Future<void> set(ThemeMode mode) async {
    _mode = mode;
    notifyListeners();
    try {
      await _store.write(encode(mode));
    } catch (_) {}
  }
}
