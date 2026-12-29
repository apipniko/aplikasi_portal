import 'package:flutter/material.dart';

/// Warna penanda tiap mata pelajaran, sama di halaman siswa dan guru.
Color subjectColor(String subject) {
  final name = subject.toLowerCase();
  bool has(String part) => name.contains(part);
  if (has('matematika')) return const Color(0xFF2F6DB5);
  if (has('indonesia')) return const Color(0xFFC8473F);
  if (has('ipas') || has('alam')) return const Color(0xFF1F8A8A);
  if (has('islam') || has('agama') || has('muhammadiyah') || has('quran')) {
    return const Color(0xFF0D6E3F);
  }
  if (has('pancasila')) return const Color(0xFFC77A0A);
  if (has('pjok') || has('jasmani')) return const Color(0xFF7A56A8);
  if (has('inggris') || has('jawa') || has('arab')) {
    return const Color(0xFFB84D86);
  }
  if (has('seni')) return const Color(0xFF8A5A3C);
  return const Color(0xFF6B7C93);
}
