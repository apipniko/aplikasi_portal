String clockLabel(Object? value) {
  final parts = '$value'.split(':');
  return parts.length < 2 ? '$value' : '${parts[0]}.${parts[1]}';
}

int? _minutes(Object? value) {
  final parts = '$value'.split(':');
  if (parts.length < 2) return null;
  final hour = int.tryParse(parts[0]), minute = int.tryParse(parts[1]);
  return hour == null || minute == null ? null : hour * 60 + minute;
}

/// Apakah [now] berada di dalam sesi ini. [row] harus jadwal hari yang sama.
bool isCurrentSession(Map<String, dynamic> row, DateTime now) {
  final start = _minutes(row['starts_at']), end = _minutes(row['ends_at']);
  final minute = now.hour * 60 + now.minute;
  return start != null && end != null && minute >= start && minute < end;
}

/// Satu kalimat tentang apa yang sedang atau akan berlangsung hari ini.
/// [today] harus terurut menurut jam mulai.
String scheduleNowSentence(List<Map<String, dynamic>> today, DateTime now) {
  if (today.isEmpty) return 'Tidak ada pelajaran hari ini.';
  for (final row in today) {
    if (isCurrentSession(row, now)) {
      return 'Sekarang ${row['subject_name']}, sampai jam ${clockLabel(row['ends_at'])}.';
    }
  }
  final minute = now.hour * 60 + now.minute;
  for (final row in today) {
    final start = _minutes(row['starts_at']);
    if (start != null && start > minute) {
      return '${row['subject_name']} mulai jam ${clockLabel(row['starts_at'])}.';
    }
  }
  return 'Pelajaran hari ini sudah selesai.';
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', //
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// Tanggal pendek untuk kolom tepi, misalnya "2 Jan".
String shortDate(Object? value) {
  final date = DateTime.tryParse('$value')?.toLocal();
  return date == null ? '-' : '${date.day} ${_months[date.month - 1]}';
}
