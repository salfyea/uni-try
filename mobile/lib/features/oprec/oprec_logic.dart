import '../../core/format/wib.dart';

// Nama bulan yang dikenal persis (penuh atau singkatan lazim). Kata lain yang kebetulan diawali
// tiga huruf yang sama, seperti "sepanjang", tidak boleh dibaca sebagai bulan.
const _months = {
  'jan': 1,
  'januari': 1,
  'feb': 2,
  'februari': 2,
  'mar': 3,
  'maret': 3,
  'apr': 4,
  'april': 4,
  'mei': 5,
  'jun': 6,
  'juni': 6,
  'jul': 7,
  'juli': 7,
  'agu': 8,
  'agt': 8,
  'ags': 8,
  'agus': 8,
  'agustus': 8,
  'sep': 9,
  'sept': 9,
  'september': 9,
  'okt': 10,
  'oktober': 10,
  'nov': 11,
  'november': 11,
  'des': 12,
  'desember': 12,
};

const monthNames = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// Jendela bulan seperti "Okt–Feb". Bulan akhir boleh lebih kecil dari bulan awal (melewati tahun).
typedef MonthWindow = ({int start, int end});

int? _month(String raw) =>
    _months[raw.trim().toLowerCase().replaceAll('.', '')];

/// Membaca teks jendela; mengembalikan null bila bentuknya tidak dikenal, tidak pernah menebak.
MonthWindow? parseMonthWindow(String text) {
  final parts = text.split(
    RegExp(r'\s*(?:–|—|-|sampai|s\.?d\.?)\s*', caseSensitive: false),
  );
  // "Okt–" atau "–" bukan jendela; hanya satu bulan atau dua bulan yang dikenal.
  if (parts.length > 2 || parts.any((p) => p.trim().isEmpty)) return null;
  final start = _month(parts.first);
  final end = parts.length == 1 ? start : _month(parts.last);
  if (start == null || end == null) return null;
  return (start: start, end: end);
}

bool windowContains(MonthWindow w, int month) => w.start <= w.end
    ? month >= w.start && month <= w.end
    : month >= w.start || month <= w.end;

enum WindowPhase {
  /// Bulan ini termasuk jendela.
  open,

  /// Jendela mulai bulan depan.
  soon,

  /// Lebih dari bulan depan.
  later,
}

WindowPhase windowPhase(MonthWindow w, DateTime now) {
  final month = toWibMonth(now);
  if (windowContains(w, month)) return WindowPhase.open;
  return (w.start - month + 12) % 12 == 1
      ? WindowPhase.soon
      : WindowPhase.later;
}

int toWibMonth(DateTime now) => wibDate(now).month;

/// Tanggal 1 pada bulan awal jendela berikutnya, atau null bila sedang dalam jendela.
DateTime? nextOpening(MonthWindow w, DateTime now) {
  final today = wibDate(now);
  if (windowContains(w, today.month)) return null;
  final year = w.start > today.month ? today.year : today.year + 1;
  return DateTime.utc(year, w.start, 1);
}

/// Pengingat saat jendela sedang berjalan: pertengahan bulan penutup, paling cepat besok.
DateTime closingReminder(MonthWindow w, DateTime now) {
  final today = wibDate(now);
  final tomorrow = today.add(const Duration(days: 1));
  // Bulan penutup yang akan datang (atau yang sedang berjalan).
  var year = today.year;
  if (w.start > w.end && today.month >= w.start) year += 1;
  var target = DateTime.utc(year, w.end, 15);
  if (target.isBefore(tomorrow)) target = tomorrow;
  return target;
}

String windowLabel(MonthWindow w) => w.start == w.end
    ? monthNames[w.start - 1]
    : '${monthNames[w.start - 1]} sampai ${monthNames[w.end - 1]}';

/// "Tutup hari ini", "Tutup besok", atau "Tutup 20 Des · 21 hari lagi". Hari dihitung di WIB.
String deadlineLabel(DateTime until, DateTime now) {
  final days = wibDate(until).difference(wibDate(now)).inDays;
  if (days < 0) return 'Sudah ditutup';
  if (days == 0) return 'Tutup hari ini';
  if (days == 1) return 'Tutup besok';
  return 'Tutup ${formatWibDate(until).split(', ').last} · $days hari lagi';
}

/// Pengingat dua hari sebelum tutup, tetapi tidak sebelum besok.
DateTime deadlineReminder(DateTime until, DateTime now) {
  final today = wibDate(now);
  final candidate = wibDate(until).subtract(const Duration(days: 2));
  final tomorrow = today.add(const Duration(days: 1));
  return candidate.isBefore(tomorrow) ? tomorrow : candidate;
}

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

/// Tautan "tambah ke Google Kalender" untuk acara sehari penuh. Selalu https.
Uri googleCalendarUrl({
  required String title,
  required DateTime day,
  String details = '',
}) {
  final start = DateTime.utc(day.year, day.month, day.day);
  final end = start.add(const Duration(days: 1));
  return Uri.https('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': title.length > 200 ? title.substring(0, 200) : title,
    'dates': '${_ymd(start)}/${_ymd(end)}',
    'details': details.length > 800 ? details.substring(0, 800) : details,
  });
}
