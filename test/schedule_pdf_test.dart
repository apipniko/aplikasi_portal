import 'dart:convert';

import 'package:apk_sd_muh_tamantirto/data/schedule_pdf.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  SchedulePdfRow row(String day, String subject) => SchedulePdfRow(
    day: day,
    time: '07.30 - 08.15',
    subject: subject,
    teacher: 'Siti Rahmawati, S.Pd.',
    room: 'Ruang 3A',
  );

  test('schedule PDF has valid object offsets and stream lengths', () {
    final text = latin1.decode(
      buildSchedulePdf(
        title: 'Jadwal Pelajaran Kelas 3A',
        details: const ['Semester ganjil'],
        rows: [
          row('Senin', r'Seni (Tari) \ Musik'),
          row('Selasa', 'Istirahat'),
        ],
      ),
    );
    expect(text, startsWith('%PDF-1.4'));
    expect(text, endsWith('%%EOF\n'));
    expect(text, contains(r'Seni \(Tari\) \\ Musik'));

    final xref = int.parse(
      RegExp(r'startxref\n(\d+)').firstMatch(text)!.group(1)!,
    );
    expect(text.substring(xref), startsWith('xref'));
    final offsets = RegExp(r'(\d{10}) 00000 n ').allMatches(text).toList();
    for (var i = 0; i < offsets.length; i++) {
      final offset = int.parse(offsets[i].group(1)!);
      expect(text.substring(offset), startsWith('${i + 1} 0 obj'));
    }
    for (final match in RegExp(
      r'/Length (\d+) >>\nstream\n([\s\S]*?)\nendstream',
    ).allMatches(text)) {
      expect(match.group(2)!.length, int.parse(match.group(1)!));
    }
  });

  test('long schedule continues on another page', () {
    final text = latin1.decode(
      buildSchedulePdf(
        title: 'Jadwal',
        details: const [],
        rows: [for (var i = 0; i < 90; i++) row('Senin', 'Mapel $i')],
      ),
    );
    expect(text, contains('Senin \\(lanjutan\\)'));
    expect(text, contains('Mapel 89'));
  });

  test('characters outside Latin-1 do not break the PDF', () {
    expect(
      () => buildSchedulePdf(
        title: 'Jadwal – “3A” الفصل 📚',
        details: const ['Ma’ruf • Nur'],
        rows: [row('Senin', 'Al-Qur’an')],
      ),
      returnsNormally,
    );
  });

  test('file name is safe', () {
    expect(schedulePdfFileName('Kelas 3A'), 'Jadwal-Kelas-3A.pdf');
    expect(schedulePdfFileName('Kelas 3/A: "x"'), 'Jadwal-Kelas-3-A-x.pdf');
    expect(schedulePdfFileName('  '), 'Jadwal-Pelajaran.pdf');
  });
}
