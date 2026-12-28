import 'package:apk_sd_muh_tamantirto/data/schedule_now.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = [
    {
      'subject_name': 'Al-Islam',
      'starts_at': '07:30:00',
      'ends_at': '08:15:00',
    },
    {'subject_name': 'IPAS', 'starts_at': '09:30:00', 'ends_at': '10:15:00'},
  ];
  String at(int hour, int minute) =>
      scheduleNowSentence(today, DateTime(2026, 12, 28, hour, minute));

  test('describes the current, next, and finished session', () {
    expect(at(7, 0), 'Al-Islam mulai jam 07.30.');
    expect(at(7, 30), 'Sekarang Al-Islam, sampai jam 08.15.');
    expect(at(8, 15), 'IPAS mulai jam 09.30.');
    expect(at(10, 15), 'Pelajaran hari ini sudah selesai.');
    expect(
      scheduleNowSentence(const [], DateTime(2026)),
      'Tidak ada pelajaran hari ini.',
    );
  });

  test('short date is readable', () {
    expect(shortDate(DateTime(2027, 1, 2).toIso8601String()), '2 Jan');
    expect(shortDate(null), '-');
  });
}
