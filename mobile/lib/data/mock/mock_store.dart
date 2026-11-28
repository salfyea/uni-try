import 'dart:convert';

import 'package:flutter/services.dart';

/// Data contoh dari assets/mock untuk mode USE_MOCK. Waktu digeser agar
/// [anchor] jatuh pada "sekarang", sehingga sesi berlangsung/selesai tetap relevan.
class MockStore {
  MockStore._(this._data);

  static final anchor = DateTime.utc(2026, 12, 1, 9);
  static const files = [
    'activities',
    'bookings',
    'itb_catalog',
    'notifications',
    'passport',
    'profile',
    'providers',
    'recommendations',
    'tags',
  ];

  final Map<String, dynamic> _data;

  static Future<MockStore> load(AssetBundle bundle, {DateTime? now}) async {
    final shift = (now ?? DateTime.now()).toUtc().difference(anchor);
    final data = <String, dynamic>{};
    for (final name in files) {
      data[name] = _shiftTimes(
        jsonDecode(await bundle.loadString('assets/mock/$name.json')),
        shift,
      );
    }
    return MockStore._(data);
  }

  dynamic json(String name) => _data[name];
  void put(String name, dynamic value) => _data[name] = value;

  static dynamic _shiftTimes(dynamic node, Duration shift) {
    if (node is List) return [for (final n in node) _shiftTimes(n, shift)];
    if (node is! Map) return node;
    return {
      for (final e in node.entries)
        e.key as String: _isTimeKey(e.key as String) && e.value is String
            ? DateTime.parse(e.value as String)
                  .add(shift)
                  .toUtc()
                  .toIso8601String()
            : _shiftTimes(e.value, shift),
    };
  }

  static bool _isTimeKey(String key) =>
      key.endsWith('_at') || key == 'oprec_until';
}
