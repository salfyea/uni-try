const _days = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

// WIB tidak punya DST, jadi offset tetap lebih andal daripada zona waktu HP.
DateTime _wib(DateTime t) => t.toUtc().add(const Duration(hours: 7));

/// Tanggal kalender di WIB (tengah malam UTC pada tanggal itu), tidak bergantung zona HP.
DateTime wibDate(DateTime instant) {
  final w = _wib(instant);
  return DateTime.utc(w.year, w.month, w.day);
}

/// Jam di WIB sebagai pecahan, misalnya 18.5 untuk 18.30.
double wibHour(DateTime instant) {
  final w = _wib(instant);
  return w.hour + w.minute / 60;
}

/// Awal minggu (Senin 00.00 WIB) yang memuat [instant], sebagai waktu UTC.
DateTime wibWeekStart(DateTime instant) {
  final w = _wib(instant);
  final midnight = DateTime.utc(w.year, w.month, w.day);
  return midnight.subtract(Duration(days: w.weekday - 1, hours: 7));
}

String _two(int n) => n.toString().padLeft(2, '0');
String _date(DateTime w) =>
    '${_days[w.weekday - 1]}, ${w.day} ${_months[w.month - 1]}';
String _time(DateTime w) => '${_two(w.hour)}.${_two(w.minute)}';

String formatWib(DateTime instant) {
  final w = _wib(instant);
  return '${_date(w)} · ${_time(w)} WIB';
}

String formatWibRange(DateTime start, DateTime end) {
  final s = _wib(start), e = _wib(end);
  final sameDay = s.year == e.year && s.month == e.month && s.day == e.day;
  if (sameDay) return '${_date(s)} · ${_time(s)}–${_time(e)} WIB';
  return '${_date(s)} · ${_time(s)} – ${_date(e)} · ${_time(e)} WIB';
}

String formatWibDate(DateTime instant) => _date(_wib(instant));

bool isSameWibDay(DateTime a, DateTime b) {
  final x = _wib(a), y = _wib(b);
  return x.year == y.year && x.month == y.month && x.day == y.day;
}
