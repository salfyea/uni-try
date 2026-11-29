import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/format/wib.dart';
import 'package:unitry/features/home/companion.dart';
import 'package:unitry/features/progress/progress.dart';
import 'package:unitry/models/booking.dart';
import 'package:unitry/models/passport_stamp.dart';

import '../../support/fixtures.dart';

// Senin 30 Nov 2026, 16.00 WIB; minggu ini dimulai Senin 30 Nov 00.00 WIB.
final now = DateTime.utc(2026, 11, 30, 9);

PassportStamp stamp(String category, DateTime at, {int id = 1}) =>
    PassportStamp(
      sessionId: id,
      activityTitle: 'Kegiatan $id',
      providerName: 'Penyelenggara',
      category: category,
      attendedAt: at,
    );

List<Booking> bookings() => [
  for (final b in fixture('bookings') as List)
    Booking.fromJson(b as Map<String, dynamic>),
];

void main() {
  group('level dan XP', () {
    test('trial memberi XP kecil dan hanya 5 yang dihitung', () {
      final p = computeProgress(stamps: [], bookings: [], now: now, trials: 7);
      expect(p.xp, xpProfile + 5 * xpPerTrial);
      expect(xpPerTrial, lessThan(xpPerStamp));
    });

    test('pengguna baru ada di level 1 dan hanya mendapat XP profil', () {
      final p = computeProgress(stamps: [], bookings: [], now: now);
      expect(p.xp, xpProfile);
      expect(p.level, 1);
      expect(p.title, 'Pendatang Baru');
      expect(p.xpIntoLevel, 10);
      expect(p.xpForLevel, 30);
      expect(p.levelFraction, closeTo(10 / 30, 1e-9));
    });

    test('tanpa profil XP-nya nol', () {
      expect(
        computeProgress(
          stamps: [],
          bookings: [],
          now: now,
          hasProfile: false,
        ).xp,
        0,
      );
    });

    test('stempel menambah XP dan menaikkan level di batasnya', () {
      // 1 stempel = 25 + 10 profil = 35 XP, melewati batas level 2 di 30.
      final p = computeProgress(
        stamps: [stamp('Desain', now)],
        bookings: [],
        now: now,
      );
      expect(p.xp, 35);
      expect(p.level, 2);
      expect(p.xpIntoLevel, 5);
      expect(p.xpForLevel, 50);
    });

    test('level maksimal tidak punya sisa bilah dan tidak melewati batas', () {
      final many = [for (var i = 0; i < 40; i++) stamp('K$i', now, id: i)];
      final p = computeProgress(stamps: many, bookings: [], now: now);
      expect(p.level, levelStarts.length);
      expect(p.isMaxLevel, isTrue);
      expect(p.levelFraction, 1);
      expect(p.title, levelTitles.last);
    });

    test('booking mendatang dihitung paling banyak enam kali', () {
      final b = bookings().first;
      final many = List.filled(20, b);
      final p = computeProgress(
        stamps: [],
        bookings: many,
        now: DateTime.utc(2026, 11, 1),
        hasProfile: false,
      );
      expect(p.xp, 6 * xpPerUpcoming);
    });
  });

  group('lencana', () {
    test(
      'terkunci dengan progres yang terbaca, lalu terbuka saat target tercapai',
      () {
        var p = computeProgress(
          stamps: [stamp('Desain', now)],
          bookings: [],
          now: now,
        );
        final colors = p.achievements.firstWhere((a) => a.id == 'colors');
        expect(colors.unlocked, isFalse);
        expect(colors.current, 1);
        expect(
          p.achievements.firstWhere((a) => a.id == 'first').unlocked,
          isTrue,
        );

        p = computeProgress(
          stamps: [
            stamp('Desain', now, id: 1),
            stamp('Robotika', now, id: 2),
            stamp('Olahraga', now, id: 3),
          ],
          bookings: [],
          now: now,
        );
        expect(
          p.achievements.firstWhere((a) => a.id == 'colors').unlocked,
          isTrue,
        );
        expect(p.categories, {'Desain', 'Robotika', 'Olahraga'});
      },
    );

    test('progres tidak pernah melebihi target', () {
      final p = computeProgress(
        stamps: [for (var i = 0; i < 9; i++) stamp('A', now, id: i)],
        bookings: [],
        now: now,
      );
      for (final a in p.achievements) {
        expect(a.current, lessThanOrEqualTo(a.target), reason: a.id);
      }
    });

    test('refleksi hanya dihitung dari kehadiran', () {
      final attended = bookings().firstWhere((b) => b.attendedAt != null);
      final reflected = Booking(
        session: attended.session,
        activity: attended.activity,
        status: attended.status,
        reflectionDone: true,
        attendedAt: attended.attendedAt,
      );
      final p = computeProgress(
        stamps: [],
        bookings: [reflected],
        now: now,
        hasProfile: false,
      );
      expect(
        p.achievements.firstWhere((a) => a.id == 'reflect').unlocked,
        isTrue,
      );
      expect(p.xp, xpPerReflection);
    });
  });

  group('tantangan mingguan', () {
    test(
      'kehadiran minggu lalu tidak dihitung, kategori baru dihitung minggu ini',
      () {
        final lastWeek = stamp('Desain', DateTime.utc(2026, 11, 20, 9), id: 1);
        final thisWeekSame = stamp(
          'Desain',
          DateTime.utc(2026, 11, 30, 2),
          id: 2,
        );
        var p = computeProgress(stamps: [lastWeek], bookings: [], now: now);
        expect(p.quests.firstWhere((q) => q.id == 'attend').done, isFalse);

        p = computeProgress(
          stamps: [lastWeek, thisWeekSame],
          bookings: [],
          now: now,
        );
        expect(p.quests.firstWhere((q) => q.id == 'attend').done, isTrue);
        expect(
          p.quests.firstWhere((q) => q.id == 'new-category').done,
          isFalse,
        );

        final thisWeekNew = stamp(
          'Robotika',
          DateTime.utc(2026, 11, 30, 2),
          id: 3,
        );
        p = computeProgress(
          stamps: [lastWeek, thisWeekNew],
          bookings: [],
          now: now,
        );
        expect(p.quests.firstWhere((q) => q.id == 'new-category').done, isTrue);
      },
    );

    test('Senin 00.00 WIB sudah masuk minggu baru, Minggu 23.59 WIB masih minggu lama', () {
      final monday = DateTime.utc(2026, 11, 29, 17); // Senin 30 Nov 00.00 WIB
      expect(wibWeekStart(monday), monday);
      expect(
        wibWeekStart(monday.subtract(const Duration(minutes: 1))),
        DateTime.utc(2026, 11, 22, 17),
      );
      expect(wibWeekStart(DateTime.utc(2026, 12, 4, 5)), monday);
    });
  });

  group('maskot', () {
    test('jam WIB dari waktu UTC', () {
      expect(wibHour(DateTime.utc(2026, 11, 30, 11, 30)), 18.5);
      expect(wibHour(DateTime.utc(2026, 11, 30, 18)), 1);
    });

    test('hitung mundur', () {
      expect(formatCountdown(const Duration(seconds: 20)), 'sebentar lagi');
      expect(formatCountdown(const Duration(minutes: 45)), '45 menit lagi');
      expect(formatCountdown(const Duration(hours: 2)), '2 jam lagi');
      expect(
        formatCountdown(const Duration(hours: 2, minutes: 15)),
        '2 jam 15 menit lagi',
      );
      expect(formatCountdown(const Duration(days: 3, hours: 5)), '3 hari lagi');
    });

    test('kalimat mengutamakan sesi terdekat, lalu stempel pertama, lalu tantangan', () {
      final next = bookings().firstWhere((b) => b.session.id == 20);
      final soon = next.session.startsAt.subtract(const Duration(hours: 3));
      final withSession = companionLine(
        progress: Progress.empty,
        bookings: [next],
        now: soon,
      );
      expect(withSession, contains(next.activity.title));
      expect(withSession, contains('3 jam lagi'));

      expect(
        companionLine(progress: Progress.empty, bookings: [], now: now),
        contains('stempel pertama'),
      );

      final p = computeProgress(
        stamps: [stamp('Desain', DateTime.utc(2026, 11, 1))],
        bookings: [],
        now: now,
      );
      expect(
        companionLine(progress: p, bookings: [], now: now),
        contains('Tantangan minggu ini'),
      );
    });

    test('sesi yang sudah lewat tidak dipakai', () {
      final past = bookings().firstWhere((b) => b.session.id == 21);
      expect(nextBooking([past], past.session.endsAt), isNull);
    });
  });
}
