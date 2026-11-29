import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Data milik akun yang sedang masuk; dihapus saat keluar, token dicabut, atau akun dihapus.
const userDataKeys = ['trial_attempts', 'path_cache', 'quest_progress'];

/// Penyimpanan kecil di perangkat untuk data milik pengguna yang belum ada di server
/// (percobaan Trial Class, kemajuan Tri Quest, cache jalur).
abstract class LocalStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);

  /// Data rusak dibaca sebagai kosong: lebih baik mulai ulang daripada app macet.
  Future<Object?> readJson(String key) async {
    final raw = await read(key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw);
    } on FormatException {
      return null;
    }
  }

  Future<void> writeJson(String key, Object? value) =>
      write(key, jsonEncode(value));
}

class SecureLocalStore extends LocalStore {
  SecureLocalStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: 'unitry_$key');
  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: 'unitry_$key', value: value);
  @override
  Future<void> remove(String key) => _storage.delete(key: 'unitry_$key');
}

class MemoryLocalStore extends LocalStore {
  MemoryLocalStore([Map<String, String>? initial]) : _data = {...?initial};

  final Map<String, String> _data;

  @override
  Future<String?> read(String key) async => _data[key];
  @override
  Future<void> write(String key, String value) async => _data[key] = value;
  @override
  Future<void> remove(String key) async => _data.remove(key);
}
