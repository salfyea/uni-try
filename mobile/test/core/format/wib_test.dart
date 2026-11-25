import 'package:flutter_test/flutter_test.dart';
import 'package:unitry/core/format/wib.dart';

void main() {
  test('formats UTC instant as WIB with Indonesian day and month', () {
    expect(formatWib(DateTime.utc(2026, 12, 3, 9)), 'Kam, 3 Des · 16.00 WIB');
  });

  test('crosses into the next WIB day', () {
    expect(
      formatWib(DateTime.utc(2026, 12, 3, 18, 5)),
      'Jum, 4 Des · 01.05 WIB',
    );
  });

  test('ignores the device time zone', () {
    // Instan yang sama dalam bentuk lokal tetap menghasilkan teks WIB yang sama.
    final utc = DateTime.utc(2026, 12, 3, 9);
    expect(formatWib(utc.toLocal()), formatWib(utc));
  });

  test('formats a same-day range compactly', () {
    expect(
      formatWibRange(
        DateTime.utc(2026, 12, 3, 9),
        DateTime.utc(2026, 12, 3, 10),
      ),
      'Kam, 3 Des · 16.00–17.00 WIB',
    );
  });

  test('formats a range across days in full', () {
    expect(
      formatWibRange(
        DateTime.utc(2026, 12, 3, 16),
        DateTime.utc(2026, 12, 3, 18),
      ),
      'Kam, 3 Des · 23.00 – Jum, 4 Des · 01.00 WIB',
    );
  });

  test('formats a WIB date without time', () {
    expect(formatWibDate(DateTime.utc(2026, 12, 20, 16, 59)), 'Min, 20 Des');
  });

  test('same WIB day uses the WIB calendar, not UTC', () {
    // 18.00 UTC tanggal 3 sudah tanggal 4 di WIB.
    expect(
      isSameWibDay(DateTime.utc(2026, 12, 3, 18), DateTime.utc(2026, 12, 4, 2)),
      isTrue,
    );
    expect(
      isSameWibDay(
        DateTime.utc(2026, 12, 3, 16),
        DateTime.utc(2026, 12, 3, 18),
      ),
      isFalse,
    );
  });
}
