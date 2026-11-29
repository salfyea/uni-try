import '../../core/format/wib.dart';
import '../../models/booking.dart';
import '../../models/enums.dart';
import '../../models/passport_stamp.dart';

/// Batas XP awal tiap level. Level maksimal adalah enam.
const levelStarts = [0, 30, 80, 150, 250, 400];

const levelTitles = [
  'Pendatang Baru',
  'Penjelajah',
  'Pencoba Handal',
  'Petualang Kampus',
  'Penjaga Kampus',
  'Legenda UniTRY',
];

const xpPerStamp = 25;
const xpPerReflection = 10;
const xpPerUpcoming = 5;
const xpProfile = 10;

/// Jauh di bawah XP kehadiran agar Trial Class tidak menggantikan sesi nyata.
const xpPerTrial = 3;
const maxTrialsForXp = 5;

class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.hint,
    required this.current,
    required this.target,
  });

  final String id;
  final String title;

  /// Cara membukanya, ditampilkan juga saat masih terkunci.
  final String hint;
  final int current;
  final int target;

  bool get unlocked => current >= target;
}

class Quest {
  const Quest({required this.id, required this.title, required this.done});
  final String id;
  final String title;
  final bool done;
}

class Progress {
  const Progress({
    required this.xp,
    required this.level,
    required this.xpIntoLevel,
    required this.xpForLevel,
    required this.achievements,
    required this.quests,
    required this.stamps,
    required this.categories,
  });

  final int xp;

  /// 1 sampai 6.
  final int level;

  /// XP yang sudah terkumpul di level ini, dan yang dibutuhkan sampai level berikutnya.
  /// [xpForLevel] bernilai 0 di level maksimal.
  final int xpIntoLevel;
  final int xpForLevel;
  final List<Achievement> achievements;
  final List<Quest> quests;
  final int stamps;
  final Set<String> categories;

  String get title => levelTitles[level - 1];
  bool get isMaxLevel => xpForLevel == 0;
  double get levelFraction =>
      isMaxLevel ? 1 : (xpIntoLevel / xpForLevel).clamp(0, 1).toDouble();
  int get unlockedCount => achievements.where((a) => a.unlocked).length;
  int get questsDone => quests.where((q) => q.done).length;

  static const empty = Progress(
    xp: 0,
    level: 1,
    xpIntoLevel: 0,
    xpForLevel: 30,
    achievements: [],
    quests: [],
    stamps: 0,
    categories: {},
  );
}

/// Menghitung progres dari kehadiran dan booking. Semuanya turunan data yang
/// sudah ada, jadi tidak ada angka yang perlu disimpan atau disinkronkan.
Progress computeProgress({
  required List<PassportStamp> stamps,
  required List<Booking> bookings,
  required DateTime now,
  bool hasProfile = true,
  int trials = 0,
}) {
  final attended = bookings.where((b) => b.attendedAt != null).toList();
  final reflections = attended.where((b) => b.reflectionDone).length;
  final upcoming = bookings
      .where(
        (b) =>
            b.status == BookingStatus.booked &&
            !b.session.isCancelled &&
            b.attendedAt == null &&
            b.session.endsAt.isAfter(now),
      )
      .length;
  final activeBookings = bookings
      .where((b) => b.status == BookingStatus.booked && !b.session.isCancelled)
      .length;
  final categories = {for (final s in stamps) s.category};
  final campuses = {for (final b in attended) b.session.campus};

  final xp =
      stamps.length * xpPerStamp +
      reflections * xpPerReflection +
      (upcoming > 6 ? 6 : upcoming) * xpPerUpcoming +
      (hasProfile ? xpProfile : 0) +
      (trials > maxTrialsForXp ? maxTrialsForXp : trials) * xpPerTrial;

  var level = 1;
  for (var i = 0; i < levelStarts.length; i++) {
    if (xp >= levelStarts[i]) level = i + 1;
  }
  final isMax = level == levelStarts.length;
  final into = xp - levelStarts[level - 1];
  final span = isMax ? 0 : levelStarts[level] - levelStarts[level - 1];

  final weekStart = wibWeekStart(now);
  final weekEnd = weekStart.add(const Duration(days: 7));
  bool inWeek(DateTime t) => !t.isBefore(weekStart) && t.isBefore(weekEnd);

  final bookedThisWeek = bookings.any(
    (b) =>
        b.status == BookingStatus.booked &&
        !b.session.isCancelled &&
        inWeek(b.session.startsAt),
  );
  final attendedThisWeek = stamps.any((s) => inWeek(s.attendedAt));
  final before = {
    for (final s in stamps)
      if (s.attendedAt.isBefore(weekStart)) s.category,
  };
  final newCategory = stamps.any(
    (s) => inWeek(s.attendedAt) && !before.contains(s.category),
  );

  int cap(int v, int t) => v > t ? t : v;
  return Progress(
    xp: xp,
    level: level,
    xpIntoLevel: into,
    xpForLevel: span,
    stamps: stamps.length,
    categories: categories,
    quests: [
      Quest(id: 'book', title: 'Daftar satu kegiatan', done: bookedThisWeek),
      Quest(
        id: 'attend',
        title: 'Hadir di satu kegiatan',
        done: attendedThisWeek,
      ),
      Quest(id: 'new-category', title: 'Coba kategori baru', done: newCategory),
    ],
    achievements: [
      Achievement(
        id: 'first',
        title: 'Langkah Pertama',
        hint: 'Hadir di kegiatan pertamamu',
        current: cap(stamps.length, 1),
        target: 1,
      ),
      Achievement(
        id: 'colors',
        title: 'Tiga Warna',
        hint: 'Coba 3 kategori berbeda',
        current: cap(categories.length, 3),
        target: 3,
      ),
      Achievement(
        id: 'regular',
        title: 'Rajin Datang',
        hint: 'Kumpulkan 5 stempel',
        current: cap(stamps.length, 5),
        target: 5,
      ),
      Achievement(
        id: 'reflect',
        title: 'Si Reflektif',
        hint: 'Isi satu refleksi setelah sesi',
        current: cap(reflections, 1),
        target: 1,
      ),
      Achievement(
        id: 'planner',
        title: 'Perencana',
        hint: 'Daftar ke 3 kegiatan',
        current: cap(activeBookings, 3),
        target: 3,
      ),
      Achievement(
        id: 'campus',
        title: 'Keliling Kampus',
        hint: 'Hadir di 2 kampus berbeda',
        current: cap(campuses.length, 2),
        target: 2,
      ),
    ],
  );
}
