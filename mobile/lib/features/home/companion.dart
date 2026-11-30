import '../../models/booking.dart';
import '../../models/enums.dart';
import '../progress/progress.dart';

/// "2 jam 15 menit lagi", "45 menit lagi", "sebentar lagi".
String formatCountdown(Duration d) {
  if (d.inMinutes < 1) return 'sebentar lagi';
  if (d.inMinutes < 60) return '${d.inMinutes} menit lagi';
  if (d.inHours < 24) {
    final m = d.inMinutes % 60;
    return m == 0 ? '${d.inHours} jam lagi' : '${d.inHours} jam $m menit lagi';
  }
  return '${d.inDays} hari lagi';
}

/// Sesi terdekat yang sudah didaftar dan belum mulai.
Booking? nextBooking(List<Booking> bookings, DateTime now) {
  final upcoming =
      bookings
          .where(
            (b) =>
                b.status == BookingStatus.booked &&
                !b.session.isCancelled &&
                b.session.startsAt.isAfter(now),
          )
          .toList()
        ..sort((a, b) => a.session.startsAt.compareTo(b.session.startsAt));
  return upcoming.firstOrNull;
}

/// Kalimat maskot di Beranda. Aturan sederhana, bukan AI: yang paling mendesak menang.
String companionLine({
  required Progress progress,
  required List<Booking> bookings,
  required DateTime now,
}) {
  final next = nextBooking(bookings, now);
  if (next != null) {
    final wait = next.session.startsAt.difference(now);
    if (wait < const Duration(hours: 24)) {
      return '“${next.activity.title}” mulai ${formatCountdown(wait)}. Siap check-in?';
    }
  }
  if (progress.stamps == 0) {
    return 'Halo! Coba satu kegiatan dulu, nanti kamu dapat stempel pertama.';
  }
  final open = progress.quests.where((q) => !q.done).firstOrNull;
  if (open != null) {
    return 'Tantangan minggu ini, ${open.title.toLowerCase()}. Yuk!';
  }
  return 'Mantap! Semua tantangan minggu ini sudah beres.';
}
