import 'package:flutter/material.dart';

import '../../data/score_summary.dart';
import '../../data/portal_repository.dart';
import '../../data/schedule_now.dart';
import '../../widgets/notebook.dart';

const _green = Color(0xFF0B6B3A);
const _ink = Color(0xFF17264A);
const _muted = Color(0xFF56627A);
const _page = Color(0xFFEDF2F6);

class StudentGradesScreen extends StatefulWidget {
  const StudentGradesScreen({super.key});

  @override
  State<StudentGradesScreen> createState() => _StudentGradesScreenState();
}

class _StudentGradesScreenState extends State<StudentGradesScreen> {
  late Future<List<Map<String, dynamic>>> _gradesFuture;

  @override
  void initState() {
    super.initState();
    if (PortalRepository.hasActiveSession) _loadGrades();
  }

  void _loadGrades() {
    _gradesFuture = PortalRepository().studentGrades();
  }

  @override
  Widget build(BuildContext context) {
    if (!PortalRepository.hasActiveSession) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Masuk sebagai siswa untuk melihat nilai.'),
        ),
      );
    }

    return Container(
      color: _page,
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _gradesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _GradeState(
              icon: Icons.cloud_off_outlined,
              title: 'Nilai belum dapat dimuat',
              detail: 'Periksa koneksi internet, lalu coba lagi.',
              action: 'Muat ulang',
              onPressed: () => setState(_loadGrades),
            );
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return const _GradeState(
              icon: Icons.menu_book_outlined,
              title: 'Belum ada nilai terbit',
              detail: 'Nilai yang sudah diterbitkan guru akan muncul di sini.',
            );
          }
          return StudentGradesContent(rows: rows);
        },
      ),
    );
  }
}

class StudentGradesContent extends StatelessWidget {
  const StudentGradesContent({super.key, required this.rows});
  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) {
    final subjects = <String, List<Map<String, dynamic>>>{};
    for (final row in rows) {
      final subject = row['subject_name'] as String? ?? 'Mata pelajaran';
      subjects.putIfAbsent(subject, () => []).add(row);
    }
    final scores = rows.map((row) => (row['score'] as num).toDouble()).toList();
    final average = weightedAverage(rows)!;
    final highest = scores.reduce((a, b) => a > b ? a : b);

    return PageFrame(
      title: 'Nilai',
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 10),
        children: [
          NotebookSheet(
            rows: [
              NotebookRow(
                lead: average.toStringAsFixed(1),
                title: 'Rata-rata',
                note: achievementLabel(average),
              ),
              NotebookRow(lead: highest.toStringAsFixed(1), title: 'Tertinggi'),
              NotebookRow(lead: '${rows.length}', title: 'Nilai terbit'),
            ],
          ),
          const SizedBox(height: 10),
          for (final entry in subjects.entries)
            NotebookSection(
              title: entry.key,
              action: entry.value.length < 2
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Text(
                        'Rata-rata ${weightedAverage(entry.value)!.toStringAsFixed(1)}',
                        style: const TextStyle(color: _muted, fontSize: 14),
                      ),
                    ),
              rows: [
                for (final row in entry.value)
                  NotebookRow(
                    lead: formatScore(row['score'] as num),
                    title: row['assessment_name'] as String? ?? 'Penilaian',
                    note: 'Diterbitkan ${shortDate(row['published_at'])}',
                    subject: entry.key,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _GradeState extends StatelessWidget {
  const _GradeState({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
    this.onPressed,
  });
  final IconData icon;
  final String title, detail;
  final String? action;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: _green, size: 34),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _ink,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, fontSize: 13, height: 1.4),
          ),
          if (action != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: onPressed, child: Text(action!)),
          ],
        ],
      ),
    ),
  );
}
