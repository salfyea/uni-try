import 'dart:io';

import 'package:flutter/services.dart';
import 'package:unitry/data/mock/mock_store.dart';
import 'package:unitry/models/enums.dart';
import 'package:unitry/models/profile.dart';

/// Membaca aset langsung dari disk agar bisa dipakai di dalam testWidgets (fake async).
class _DiskBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(File(key).readAsBytesSync());
}

Future<MockStore> testStore({DateTime? now}) =>
    MockStore.load(_DiskBundle(), now: now ?? MockStore.anchor);

const sampleProfile = Profile(
  interests: ['desain'],
  goals: ['teman-proyek'],
  experienceLevel: ExperienceLevel.beginner,
  campus: Campus.ganesha,
  maxDurationMin: 60,
  formatPrefs: [FormatPref.smallGroup],
  slots: [Slot(weekday: 1, part: PartOfDay.sore)],
);
