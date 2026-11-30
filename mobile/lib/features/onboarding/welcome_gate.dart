import 'package:flutter/foundation.dart';

import '../../core/storage/local_store.dart';

/// Ingat apakah perangkat ini sudah melihat sambutan. Ini milik perangkat, bukan akun,
/// jadi tidak ikut terhapus saat keluar.
class WelcomeGate extends ChangeNotifier {
  WelcomeGate(this._local, {required this._pending});

  static const storageKey = 'welcome_seen';

  final LocalStore _local;
  bool _pending;

  static Future<WelcomeGate> load(LocalStore local) async {
    String? seen;
    try {
      seen = await local.read(storageKey);
    } catch (_) {
      // Penyimpanan yang rusak tidak boleh menahan aplikasi; sambutan cukup tampil lagi.
    }
    return WelcomeGate(local, pending: seen == null);
  }

  /// Benar selama pengguna belum menutup sambutan.
  bool get pending => _pending;

  Future<void> dismiss() async {
    if (!_pending) return;
    _pending = false;
    notifyListeners();
    try {
      await _local.write(storageKey, '1');
    } catch (_) {
      // Gagal menyimpan hanya berarti sambutan tampil sekali lagi di peluncuran berikutnya.
    }
  }
}
