import '../core/api/api_client.dart';
import '../core/api/api_exception.dart';
import '../core/clock.dart';
import '../models/booking.dart';
import '../models/enums.dart';
import '../models/json.dart';
import '../models/session.dart';
import '../models/waitlist_entry.dart';
import 'mock/mock_store.dart';

typedef Reflection = ({int? fitClarity, String note, NextStep nextStep});

Reflection _parseReflection(Json data) => (
  fitClarity: data['fit_clarity'] as int?,
  note: data['note'] as String,
  nextStep: fromWire(NextStep.values, data['next_step']),
);

abstract class BookingRepository {
  Future<void> book(int sessionId);
  Future<void> cancel(int sessionId);
  Future<List<Booking>> mine();

  /// Mengantre untuk sesi penuh; mengembalikan posisimu (1 = terdepan). Aman diulang.
  Future<int> joinWaitlist(int sessionId);
  Future<void> leaveWaitlist(int sessionId);
  Future<List<WaitlistEntry>> myWaitlist();
  Future<DateTime> checkIn(int sessionId, String code);
  Future<Reflection?> reflection(int sessionId);

  /// `fitClarity` wajib untuk Sprint (1 sampai 5) dan null untuk Kumpul Rutin.
  Future<void> reflect(
    int sessionId, {
    int? fitClarity,
    required String note,
    required NextStep nextStep,
  });
}

Json _reflectionBody(int? fitClarity, String note, NextStep nextStep) => {
  'fit_clarity': fitClarity,
  'note': note,
  'next_step': nextStep.wire,
};

List<Booking> _bookings(Object? json) => [
  for (final b in json as List) Booking.fromJson(b as Json),
];

class HttpBookingRepository implements BookingRepository {
  HttpBookingRepository(this._api);
  final ApiClient _api;

  @override
  Future<void> book(int sessionId) =>
      _api.put('/api/sessions/$sessionId/booking');

  @override
  Future<void> cancel(int sessionId) =>
      _api.delete('/api/sessions/$sessionId/booking');

  @override
  Future<List<Booking>> mine() async =>
      _bookings(await _api.get('/api/me/bookings'));

  @override
  Future<int> joinWaitlist(int sessionId) async {
    final json = await _api.put('/api/sessions/$sessionId/waitlist');
    return (json as Json)['position'] as int;
  }

  @override
  Future<void> leaveWaitlist(int sessionId) =>
      _api.delete('/api/sessions/$sessionId/waitlist');

  @override
  Future<List<WaitlistEntry>> myWaitlist() async => [
    for (final e in await _api.get('/api/me/waitlist') as List)
      WaitlistEntry.fromJson(e as Json),
  ];

  @override
  Future<Reflection?> reflection(int sessionId) async {
    final data = await _api.get('/api/sessions/$sessionId/reflection');
    return data == null ? null : _parseReflection(data as Json);
  }

  @override
  Future<void> reflect(
    int sessionId, {
    int? fitClarity,
    required String note,
    required NextStep nextStep,
  }) => _api.put(
    '/api/sessions/$sessionId/reflection',
    body: _reflectionBody(fitClarity, note, nextStep),
  );

  @override
  Future<DateTime> checkIn(int sessionId, String code) async {
    final json = await _api.post(
      '/api/sessions/$sessionId/checkin',
      body: {'code': code},
    );
    return parseTime((json as Json)['attended_at']);
  }
}

/// Meniru aturan server di atas MockStore: kuota, booking ditutup saat mulai, jendela check-in.
class FakeBookingRepository implements BookingRepository {
  FakeBookingRepository(this._store, {required this._clock});
  FakeBookingRepository.from(FakeBookingRepository other)
    : _store = other._store,
      _clock = other._clock;

  static const demoCode = '424242';

  final MockStore _store;
  final Clock _clock;

  List<Json> get _activities =>
      (_store.json('activities') as List).cast<Json>();
  List<Json> get _raw => (_store.json('bookings') as List).cast<Json>();

  (Json activity, Json session)? _find(int sessionId) {
    for (final a in _activities) {
      for (final s in (a['sessions'] as List).cast<Json>()) {
        if (s['id'] == sessionId) return (a, s);
      }
    }
    return null;
  }

  Json? _active(int sessionId) => _raw
      .where((b) => b['session']['id'] == sessionId && b['status'] == 'booked')
      .firstOrNull;

  @override
  Future<void> book(int sessionId) async {
    final found = _find(sessionId);
    if (found == null) {
      throw const ApiException('Sesi tidak ditemukan', status: 404);
    }
    final (activity, session) = found;
    final s = Session.fromJson(session);
    if (s.isCancelled) throw const ApiException('sesi dibatalkan', status: 409);
    if (!_clock().isBefore(s.startsAt)) {
      throw const ApiException('booking ditutup', status: 409);
    }
    if (_active(sessionId) != null) return;
    if (s.isFull) throw const ApiException('sesi penuh', status: 409);
    if (!s.isUnlimited) session['remaining'] = s.remaining! - 1;
    _store.put('bookings', [
      ..._raw.where((b) => b['session']['id'] != sessionId),
      {
        'session': session,
        'activity': {...activity}..remove('sessions'),
        'status': 'booked',
        'attended_at': null,
        'reflection_done': false,
      },
    ]);
  }

  @override
  Future<void> cancel(int sessionId) async {
    final booking = _active(sessionId);
    if (booking == null) return;
    final session = _find(sessionId)!.$2;
    if (!_clock().isBefore(Session.fromJson(session).startsAt)) {
      throw const ApiException('booking ditutup', status: 409);
    }
    booking['status'] = 'cancelled';
    if (session['capacity'] != null) {
      session['remaining'] = (session['remaining'] as int) + 1;
    }
  }

  @override
  Future<List<Booking>> mine() async => _bookings(_raw);

  @override
  Future<int> joinWaitlist(int sessionId) async {
    final found = _find(sessionId);
    if (found == null) {
      throw const ApiException('Sesi tidak ditemukan', status: 404);
    }
    final session = found.$2;
    final s = Session.fromJson(session);
    if (s.isCancelled || !_clock().isBefore(s.startsAt)) {
      throw const ApiException('booking ditutup', status: 409);
    }
    if (_active(sessionId) != null) {
      throw const ApiException(
        'Kamu sudah terdaftar di sesi ini.',
        status: 409,
      );
    }
    if (s.isUnlimited || !s.isFull) {
      throw const ApiException(
        'Masih ada kursi, langsung daftar saja.',
        status: 409,
      );
    }
    if (s.isWaiting) return s.waitlistPosition!;
    final position = s.waitlistCount + 1;
    session['waitlist_count'] = position;
    session['waitlist_position'] = position;
    return position;
  }

  @override
  Future<void> leaveWaitlist(int sessionId) async {
    final session = _find(sessionId)?.$2;
    if (session == null) return;
    final s = Session.fromJson(session);
    if (!s.isWaiting) return;
    session['waitlist_count'] = s.waitlistCount - 1;
    session['waitlist_position'] = null;
  }

  @override
  Future<List<WaitlistEntry>> myWaitlist() async => [
    for (final a in _activities)
      for (final s in (a['sessions'] as List).cast<Json>())
        if (s['waitlist_position'] != null)
          WaitlistEntry.fromJson({
            'session': s,
            'activity': {...a}..remove('sessions'),
            'position': s['waitlist_position'],
          }),
  ];

  @override
  Future<DateTime> checkIn(int sessionId, String code) async {
    if (code != demoCode) {
      throw const ApiException(
        'Kode tidak valid atau kedaluwarsa',
        status: 400,
      );
    }
    final found = _find(sessionId);
    if (found == null) {
      throw const ApiException('Kamu belum terdaftar di sesi ini', status: 403);
    }
    final (activity, session) = found;
    final s = Session.fromJson(session);
    if (s.isCancelled) throw const ApiException('sesi dibatalkan', status: 409);
    final now = _clock();
    if (!s.isCheckinOpen(now)) {
      throw const ApiException(
        'Check-in hanya saat sesi berlangsung',
        status: 400,
      );
    }
    var booking = _active(sessionId);
    if (booking == null && activity['kind'] == 'meetup' && s.isUnlimited) {
      _store.put('bookings', [
        ..._raw,
        booking = {
          'session': session,
          'activity': {...activity}..remove('sessions'),
          'status': 'booked',
          'attended_at': null,
          'reflection_done': false,
        },
      ]);
    }
    if (booking == null) {
      throw const ApiException('Kamu belum terdaftar di sesi ini', status: 403);
    }
    booking['attended_at'] ??= now.toIso8601String();
    return DateTime.parse(booking['attended_at'] as String).toUtc();
  }

  Iterable<Json> get _reflections =>
      (_store.json('reflections') as List? ?? const []).cast<Json>();

  @override
  Future<Reflection?> reflection(int sessionId) async {
    final saved = _reflections
        .where((item) => item['session_id'] == sessionId)
        .lastOrNull;
    return saved == null ? null : _parseReflection(saved);
  }

  @override
  Future<void> reflect(
    int sessionId, {
    int? fitClarity,
    required String note,
    required NextStep nextStep,
  }) async {
    final booking = _raw
        .where(
          (b) => b['session']['id'] == sessionId && b['attended_at'] != null,
        )
        .firstOrNull;
    final ended =
        booking != null &&
        _clock().isAfter(Session.fromJson(booking['session'] as Json).endsAt);
    if (!ended) {
      throw const ApiException(
        'Refleksi hanya setelah hadir dan sesi selesai',
        status: 403,
      );
    }
    booking['reflection_done'] = true;
    _store.put('reflections', [
      ..._reflections.where((item) => item['session_id'] != sessionId),
      {'session_id': sessionId, ..._reflectionBody(fitClarity, note, nextStep)},
    ]);
  }
}
