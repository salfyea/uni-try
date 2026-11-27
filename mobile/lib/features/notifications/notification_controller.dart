import 'package:flutter/foundation.dart';

import '../../data/passport_repository.dart';
import '../../models/app_notification.dart';

class NotificationController extends ChangeNotifier {
  NotificationController(this._repo);

  final PassportRepository _repo;
  List<AppNotification> _items = const [];
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> markRead(int id) async {
    await _repo.markRead(id);
    await load();
  }

  List<AppNotification> get items => _items;
  int get unreadCount => _items.where((n) => !n.read).length;

  /// Gagal memuat cukup dibiarkan diam: notifikasi bukan alur inti.
  Future<void> load() async {
    try {
      _items = await _repo.notifications();
      if (!_disposed) notifyListeners();
    } catch (_) {
      return;
    }
  }
}
