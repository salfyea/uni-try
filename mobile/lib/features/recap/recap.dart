import '../../core/format/wib.dart';
import '../../models/booking.dart';
import '../../models/enums.dart';
import '../../models/passport_stamp.dart';
import '../progress/progress.dart';

enum RecapPeriod { semester, all }

/// Awal semester yang sedang berjalan, di WIB: Agustus sampai Januari adalah semester ganjil,
/// Februari sampai Juli semester genap.
DateTime semesterStart(DateTime now) {
  final today = wibDate(now);
  if (today.month >= 8) return DateTime.utc(today.year, 8, 1);
  if (today.month == 1) return DateTime.utc(today.year - 1, 8, 1);
  return DateTime.utc(today.year, 2, 1);
}

/// "Semester Ganjil 2026/2027" atau "Semester Genap 2026/2027".
String semesterLabel(DateTime now) {
  final start = semesterStart(now);
  return start.month == 8
      ? 'Semester Ganjil ${start.year}/${start.year + 1}'
      : 'Semester Genap ${start.year - 1}/${start.year}';
}

class Recap {
  const Recap({
    required this.label,
    required this.stamps,
    required this.categories,
    required this.topCategory,
    required this.reflections,
    required this.booked,
    required this.hours,
    required this.longestStreakWeeks,
    required this.level,
    required this.levelTitle,
    required this.badges,
    required this.title,
  });

  final String label;
  final int stamps;
  final Set<String> categories;

  /// Kategori yang paling sering dihadiri; null bila belum ada kehadiran.
  final String? topCategory;
  final int reflections;
  final int booked;

  /// Jam kegiatan yang benar-benar dihadiri.
  final double hours;

  /// Jumlah minggu berturut-turut terpanjang yang punya kehadiran.
  final int longestStreakWeeks;
  final int level;
  final String levelTitle;
  final int badges;

  /// Julukan lucu berdasarkan kebiasaanmu.
  final String title;

  bool get isEmpty => stamps == 0 && booked == 0;
}

String recapTitle({
  required int stamps,
  required int categories,
  required int reflections,
  required int streak,
}) {
  if (stamps == 0) return 'Baru Mulai';
  if (streak >= 4) return 'Si Konsisten';
  if (categories >= 4) return 'Penjelajah Sejati';
  if (reflections >= 3) return 'Pemikir Reflektif';
  if (stamps >= 5) return 'Rajin Banget';
  return 'Pencoba Handal';
}

/// Rangkuman dari kehadiran dan booking; tidak ada yang disimpan.
Recap computeRecap({
  required List<PassportStamp> stamps,
  required List<Booking> bookings,
  required DateTime now,
  required Progress progress,
  RecapPeriod period = RecapPeriod.semester,
}) {
  final from = period == RecapPeriod.semester ? semesterStart(now) : null;
  bool inPeriod(DateTime t) => from == null || !wibDate(t).isBefore(from);

  final mine = stamps.where((s) => inPeriod(s.attendedAt)).toList();
  final counts = <String, int>{};
  for (final s in mine) {
    counts[s.category] = (counts[s.category] ?? 0) + 1;
  }
  final top = counts.entries.isEmpty
      ? null
      : (counts.entries.toList()..sort((a, b) {
              final c = b.value.compareTo(a.value);
              return c != 0 ? c : a.key.compareTo(b.key);
            }))
            .first
            .key;

  final attended = bookings
      .where((b) => b.attendedAt != null && inPeriod(b.attendedAt!))
      .toList();
  final minutes = attended.fold<int>(
    0,
    (sum, b) => sum + b.session.endsAt.difference(b.session.startsAt).inMinutes,
  );

  // Minggu berturut-turut dengan kehadiran (Senin 00.00 WIB sebagai awal minggu).
  final weeks = {
    for (final s in mine) wibWeekStart(s.attendedAt).millisecondsSinceEpoch,
  }.toList()..sort();
  var streak = 0, run = 0;
  for (var i = 0; i < weeks.length; i++) {
    final consecutive =
        i > 0 &&
        weeks[i] - weeks[i - 1] == const Duration(days: 7).inMilliseconds;
    run = consecutive ? run + 1 : 1;
    if (run > streak) streak = run;
  }

  final reflections = attended.where((b) => b.reflectionDone).length;
  final booked = bookings
      .where(
        (b) =>
            b.status == BookingStatus.booked &&
            !b.session.isCancelled &&
            inPeriod(b.session.startsAt),
      )
      .length;
  final categories = {for (final s in mine) s.category};
  return Recap(
    label: period == RecapPeriod.semester ? semesterLabel(now) : 'Sejak awal',
    stamps: mine.length,
    categories: categories,
    topCategory: top,
    reflections: reflections,
    booked: booked,
    hours: minutes / 60,
    longestStreakWeeks: streak,
    level: progress.level,
    levelTitle: progress.title,
    badges: progress.unlockedCount,
    title: recapTitle(
      stamps: mine.length,
      categories: categories.length,
      reflections: reflections,
      streak: streak,
    ),
  );
}

String _hours(double h) =>
    h == h.roundToDouble() ? '${h.round()}' : h.toStringAsFixed(1);

/// Teks siap tempel. Hanya angka dan julukan; tidak memuat nama, email, atau nama kegiatan.
String recapText(Recap r) {
  if (r.isEmpty) {
    return '${r.label} di UniTRY, aku baru mulai. Doakan aku dapat stempel pertama!';
  }
  final lines = [
    '${r.label} di UniTRY, ${r.title}',
    '${r.stamps} stempel dari ${r.categories.length} kategori, ${_hours(r.hours)} jam mencoba hal baru',
    if (r.longestStreakWeeks > 1)
      'Rekor ${r.longestStreakWeeks} minggu berturut-turut hadir',
    'Level ${r.level} ${r.levelTitle} · ${r.badges} lencana',
    'Ayo coba juga!',
  ];
  return lines.join('\n');
}
