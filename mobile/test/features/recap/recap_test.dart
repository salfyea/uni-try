import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/features/progress/progress.dart';
import 'package:unitry/features/recap/recap.dart';
import 'package:unitry/models/booking.dart';
import 'package:unitry/models/passport_stamp.dart';

import '../../support/app_harness.dart';
import '../../support/fixtures.dart';

// Senin 30 November 2026, 16.00 WIB: semester ganjil 2026/2027 (mulai 1 Agustus 2026).
final now = DateTime.utc(2026, 11, 30, 9);

PassportStamp stamp(DateTime at, {String category = 'Desain', int id = 1}) =>
    PassportStamp(
      sessionId: id,
      activityTitle: 'Kegiatan rahasia $id',
      providerName: 'Penyelenggara rahasia',
      category: category,
      attendedAt: at,
    );

Progress progress(List<PassportStamp> stamps, List<Booking> bookings) =>
    computeProgress(stamps: stamps, bookings: bookings, now: now);

List<Booking> bookings() => [
  for (final b in fixture('bookings') as List)
    Booking.fromJson(b as Map<String, dynamic>),
];

Recap recap(
  List<PassportStamp> stamps, {
  List<Booking>? withBookings,
  RecapPeriod period = RecapPeriod.semester,
  DateTime? at,
}) {
  final all = withBookings ?? const <Booking>[];
  return computeRecap(
    stamps: stamps,
    bookings: all,
    now: at ?? now,
    progress: progress(stamps, all),
    period: period,
  );
}

void main() {
  group('periode semester', () {
    test('Agustus sampai Januari ganjil, Februari sampai Juli genap', () {
      expect(semesterStart(DateTime.utc(2026, 8, 1)), DateTime.utc(2026, 8, 1));
      expect(
        semesterStart(DateTime.utc(2026, 11, 30)),
        DateTime.utc(2026, 8, 1),
      );
      expect(
        semesterStart(DateTime.utc(2027, 1, 15)),
        DateTime.utc(2026, 8, 1),
      ); // Januari masih ganjil tahun lalu
      expect(semesterStart(DateTime.utc(2027, 2, 1)), DateTime.utc(2027, 2, 1));
      expect(
        semesterStart(DateTime.utc(2027, 7, 31)),
        DateTime.utc(2027, 2, 1),
      );
      expect(
        semesterLabel(DateTime.utc(2026, 11, 30)),
        'Semester Ganjil 2026/2027',
      );
      expect(
        semesterLabel(DateTime.utc(2027, 1, 15)),
        'Semester Ganjil 2026/2027',
      );
      expect(
        semesterLabel(DateTime.utc(2027, 3, 1)),
        'Semester Genap 2026/2027',
      );
    });

    test('batas semester dihitung di WIB, bukan UTC', () {
      // 31 Jul 17.00 UTC sudah 1 Agu 00.00 WIB; 31 Jul 16.59 UTC masih 31 Jul WIB.
      expect(
        semesterStart(DateTime.utc(2026, 7, 31, 17)),
        DateTime.utc(2026, 8, 1),
      );
      expect(
        semesterStart(DateTime.utc(2026, 7, 31, 16, 59)),
        DateTime.utc(2026, 2, 1),
      );
    });
  });

  group('hitungan', () {
    test('hanya kehadiran di periode yang dihitung', () {
      final stamps = [
        stamp(
          DateTime.utc(2026, 7, 31, 16, 59),
          id: 1,
        ), // 31 Jul WIB: semester lalu
        stamp(DateTime.utc(2026, 7, 31, 17), id: 2), // 1 Agu 00.00 WIB: masuk
        stamp(DateTime.utc(2026, 11, 2), category: 'Robotika', id: 3),
      ];
      final semester = recap(stamps);
      expect(semester.stamps, 2);
      expect(semester.categories, {'Desain', 'Robotika'});
      expect(recap(stamps, period: RecapPeriod.all).stamps, 3);
      expect(recap(stamps, period: RecapPeriod.all).label, 'Sejak awal');
    });

    test('kategori terbanyak, dengan seri diputus menurut nama', () {
      final stamps = [
        stamp(DateTime.utc(2026, 9, 1), category: 'Seni', id: 1),
        stamp(DateTime.utc(2026, 9, 8), category: 'Seni', id: 2),
        stamp(DateTime.utc(2026, 9, 15), category: 'Desain', id: 3),
        stamp(DateTime.utc(2026, 9, 22), category: 'Desain', id: 4),
      ];
      expect(recap(stamps).topCategory, 'Desain');
      expect(recap(const []).topCategory, isNull);
    });

    test('jam hanya dari sesi yang dihadiri, dan booking tanpa kehadiran tidak dihitung', () {
      final all = bookings();
      final attended = all.where((b) => b.attendedAt != null).toList();
      expect(attended, isNotEmpty);
      final expected =
          attended.fold<int>(
            0,
            (sum, b) =>
                sum + b.session.endsAt.difference(b.session.startsAt).inMinutes,
          ) /
          60;
      final r = recap(const [], withBookings: all, period: RecapPeriod.all);
      expect(r.hours, expected);
      expect(
        recap(
          const [],
          withBookings: all.where((b) => b.attendedAt == null).toList(),
          period: RecapPeriod.all,
        ).hours,
        0,
      );
    });

    test('rentetan minggu berturut-turut, melewati pergantian tahun dan melewati celah', () {
      final weekly = [
        stamp(DateTime.utc(2026, 12, 28, 3), id: 1), // Senin 28 Des
        stamp(
          DateTime.utc(2027, 1, 5, 3),
          id: 2,
        ), // Selasa 5 Jan (minggu berikutnya)
        stamp(DateTime.utc(2027, 1, 12, 3), id: 3), // minggu berikutnya
        stamp(DateTime.utc(2027, 1, 27, 3), id: 4), // ada celah satu minggu
      ];
      final r = recap(
        weekly,
        period: RecapPeriod.all,
        at: DateTime.utc(2027, 1, 30),
      );
      expect(r.longestStreakWeeks, 3);
      // Dua kehadiran di minggu yang sama tetap satu minggu.
      expect(
        recap([
          stamp(DateTime.utc(2026, 11, 30, 3), id: 1),
          stamp(DateTime.utc(2026, 12, 1, 3), id: 2),
        ]).longestStreakWeeks,
        1,
      );
      expect(recap(const []).longestStreakWeeks, 0);
    });

    test('minggu dimulai Senin 00.00 WIB', () {
      // Minggu 29 Nov 23.00 WIB dan Senin 30 Nov 00.30 WIB berada di minggu berbeda.
      final r = recap([
        stamp(DateTime.utc(2026, 11, 29, 16), id: 1),
        stamp(DateTime.utc(2026, 11, 29, 17, 30), id: 2),
      ]);
      expect(r.longestStreakWeeks, 2);
    });

    test('kosong berarti kosong, tanpa kesalahan', () {
      final r = recap(const []);
      expect(
        (r.isEmpty, r.stamps, r.hours, r.title),
        (true, 0, 0.0, 'Baru Mulai'),
      );
    });
  });

  group('julukan dan teks', () {
    test('julukan memakai urutan prioritas', () {
      String t({int s = 1, int c = 1, int r = 0, int w = 1}) =>
          recapTitle(stamps: s, categories: c, reflections: r, streak: w);
      expect(t(s: 0), 'Baru Mulai');
      expect(t(w: 4, c: 6), 'Si Konsisten');
      expect(t(c: 4), 'Penjelajah Sejati');
      expect(t(r: 3), 'Pemikir Reflektif');
      expect(t(s: 5), 'Rajin Banget');
      expect(t(), 'Pencoba Handal');
    });

    test('teks ringkasan hanya berisi angka dan julukan, tanpa nama kegiatan atau penyelenggara', () {
      final stamps = [
        for (var i = 0; i < 3; i++)
          stamp(
            DateTime.utc(2026, 9, 1 + 7 * i),
            id: i,
            category: ['Seni', 'Desain', 'Robotika'][i],
          ),
      ];
      final text = recapText(recap(stamps));
      expect(text, contains('Semester Ganjil 2026/2027'));
      expect(text, contains('3 stempel dari 3 kategori'));
      expect(text, contains('3 minggu berturut-turut'));
      expect(text, isNot(contains('rahasia')));
      expect(text, isNot(contains('@')));
      expect(recapText(recap(const [])), contains('aku baru mulai'));
    });

    test('jam utuh tampil tanpa desimal dan yang pecahan satu desimal', () {
      final base = recap(const []);
      Recap with_(double h) => Recap(
        label: base.label,
        stamps: 1,
        categories: {'A'},
        topCategory: 'A',
        reflections: 0,
        booked: 0,
        hours: h,
        longestStreakWeeks: 1,
        level: 1,
        levelTitle: 'Pendatang Baru',
        badges: 0,
        title: 'Pencoba Handal',
      );
      expect(recapText(with_(3)), contains('3 jam'));
      expect(recapText(with_(1.5)), contains('1.5 jam'));
    });
  });

  group('layar', () {
    testWidgets('Passport membuka rekap dan kartunya menampilkan angka', (
      tester,
    ) async {
      final h = await pumpApp(
        tester,
        auth: await signedIn(),
        initial: '/passport',
      );
      await tester.tap(find.byKey(const Key('open-recap')));
      await tester.pumpAndSettle();
      expect(h.location, '/recap');
      expect(find.text('Rekap semester'), findsOneWidget);
      expect(find.text('Sejak awal'), findsOneWidget);
    });

    testWidgets('mengganti periode tidak menimbulkan kesalahan', (
      tester,
    ) async {
      await pumpApp(tester, auth: await signedIn(), initial: '/recap');
      await tester.tap(find.text('Sejak awal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Semester ini'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('menyalin ringkasan ke papan klip dan memberi tahu pengguna', (
      tester,
    ) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await pumpApp(tester, auth: await signedIn(), initial: '/recap');
      await tester.tap(find.text('Sejak awal'));
      await tester.pumpAndSettle();
      final copy = find.byKey(const Key('recap-copy'));
      await tester.ensureVisible(copy);
      await tester.pumpAndSettle();
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(copied, isNotNull);
      expect(copied, contains('di UniTRY'));
      expect(copied, isNot(contains('@')));
      expect(find.textContaining('Ringkasan disalin'), findsOneWidget);
    });

    testWidgets(
      'tanpa kehadiran kartu mengajak mulai dan tombolnya membuka Jelajah',
      (tester) async {
        final h = await pumpApp(
          tester,
          auth: await signedIn(),
          initial: '/recap',
          seed: (s) => s.put('bookings', []),
        );
        expect(
          find.textContaining('Belum ada stempel di periode ini'),
          findsOneWidget,
        );
        await tester.tap(find.text('Cari kegiatan pertamamu'));
        await tester.pumpAndSettle();
        expect(h.location, '/explore');
      },
    );
  });
}
