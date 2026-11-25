import 'package:flutter/foundation.dart';

import '../../core/api/api_exception.dart';
import '../../data/passport_repository.dart';
import '../../models/app_notification.dart';

class NotificationController extends ChangeNotifier {
  NotificationController(this._repo);

  final PassportRepository _repo;
  List<AppNotification> _items = const [];

  List<AppNotification> get items => _items;
  int get unreadCount => _items.where((n) => !n.read).length;

  /// Gagal memuat cukup dibiarkan diam: notifikasi bukan alur inti.
  Future<void> load() async {
    try {
      _items = await _repo.notifications();
      notifyListeners();
    } on ApiException {
      return;
    }
  }
}
