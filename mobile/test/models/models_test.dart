import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/models/activity.dart';
import 'package:unitry/models/app_notification.dart';
import 'package:unitry/models/booking.dart';
import 'package:unitry/models/enums.dart';
import 'package:unitry/models/organizer.dart';
import 'package:unitry/models/passport_stamp.dart';
import 'package:unitry/models/profile.dart';
import 'package:unitry/models/recommendation.dart';
import 'package:unitry/models/session.dart';
import 'package:unitry/models/tag.dart';
import 'package:unitry/models/user.dart';

import '../support/fixtures.dart';

List<T> parseList<T>(String name, T Function(Map<String, dynamic>) f) =>
    (fixture(name) as List).cast<Map<String, dynamic>>().map(f).toList();

const profileJson = {
  'interests': ['desain'],
  'goals': ['teman-proyek'],
  'experience_level': 'beginner',
  'campus': 'jatinangor',
  'max_duration_min': 60,
  'format_prefs': ['small_group', 'offline'],
  'slots': [
    {'weekday': 1, 'part': 'sore'},
  ],
};

void main() {
  test('every mock fixture parses', () {
    expect(parseList('tags', Tag.fromJson), hasLength(9));
    expect(parseList('providers', Organizer.fromJson), hasLength(3));
    expect(parseList('activities', Activity.fromJson), hasLength(3));
    expect(parseList('bookings', Booking.fromJson), hasLength(3));
    expect(parseList('recommendations', Recommendation.fromJson), hasLength(2));
    expect(parseList('passport', PassportStamp.fromJson), hasLength(1));
    expect(parseList('notifications', AppNotification.fromJson), hasLength(1));
  });

  test('session times are UTC and capacity flags work', () {
    final sessions = parseList(
      'activities',
      Activity.fromJson,
    ).expand((a) => a.sessions).toList();
    final s10 = sessions.firstWhere((s) => s.id == 10);
    final s11 = sessions.firstWhere((s) => s.id == 11);
    final s30 = sessions.firstWhere((s) => s.id == 30);
    final s31 = sessions.firstWhere((s) => s.id == 31);

    expect(s10.startsAt, DateTime.utc(2026, 12, 3, 9));
    expect(s10.startsAt.isUtc, isTrue);
    expect(s10.isFull, isFalse);
    expect(s11.isFull, isTrue);
    expect(s30.isUnlimited, isTrue);
    expect(s30.isFull, isFalse);
    expect(s31.status, SessionStatus.cancelled);
    expect(s31.cancelReason, 'Hujan deras');
  });

  test('activity without sessions key has empty sessions', () {
    final rec = parseList('recommendations', Recommendation.fromJson).first;
    expect(rec.activity.sessions, isEmpty);
    expect(rec.reasons, ['Sesuai minatmu di Robotika', 'Cuma 45 menit']);
    expect(rec.activity.provider.type, OrganizerType.ukm);
  });

  test('profile json round-trips', () {
    expect(Profile.fromJson(profileJson).toJson(), profileJson);
  });

  test('wire names use snake_case', () {
    expect(NextStep.anotherSession.wire, 'another_session');
    expect(NextStep.comeAgain.wire, 'come_again');
    expect(FormatPref.smallGroup.wire, 'small_group');
  });

  test('unknown enum value is a FormatException', () {
    expect(
      () => Profile.fromJson({...profileJson, 'campus': 'bulan'}),
      throwsFormatException,
    );
  });

  test('oprec is open only until the deadline', () {
    final org = parseList('providers', Organizer.fromJson).first;
    expect(org.isOprecOpen(DateTime.utc(2026, 12, 20)), isTrue);
    expect(org.isOprecOpen(DateTime.utc(2026, 12, 21)), isFalse);
    expect(
      parseList(
        'providers',
        Organizer.fromJson,
      )[1].isOprecOpen(DateTime.utc(2026)),
      isFalse,
    );
  });

  test('user parses', () {
    expect(
      User.fromJson({'id': 1, 'email': 'a@mahasiswa.itb.ac.id'}).email,
      'a@mahasiswa.itb.ac.id',
    );
  });

  test('booking reads attendance', () {
    final bookings = parseList('bookings', Booking.fromJson);
    expect(bookings[0].attendedAt, isNull);
    expect(bookings[1].attendedAt, DateTime.utc(2026, 11, 30, 9, 5));
    expect(bookings[1].status, BookingStatus.booked);
  });

  test('session parse keeps location fields', () {
    final s = Session.fromJson(
      (fixture('bookings') as List).first['session'] as Map<String, dynamic>,
    );
    expect(s.campus, Campus.ganesha);
    expect(s.location, 'CC Barat');
  });
}
