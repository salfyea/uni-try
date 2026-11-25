import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const mockFiles = [
  'activities',
  'bookings',
  'notifications',
  'passport',
  'profile',
  'providers',
  'recommendations',
  'tags',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final name in mockFiles) {
    test('assets/mock/$name.json is bundled and valid JSON', () async {
      final raw = await rootBundle.loadString('assets/mock/$name.json');
      expect(() => jsonDecode(raw), returnsNormally);
    });
  }
}
