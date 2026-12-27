import 'package:flutter/material.dart';

import '../../data/portal_repository.dart';

const _green = Color(0xFF0D6E3F);
const _ink = Color(0xFF1E293B);
const _muted = Color(0xFF64748B);
const _page = Color(0xFFF7F8F5);
const _line = Color(0xFFE2E8F0);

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
    final average = scores.reduce((a, b) => a + b) / scores.length;
    final highest = scores.reduce((a, b) => a > b ? a : b);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
      children: [
        const Text(
          'Nilai',
          style: TextStyle(
            color: _ink,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          'Hasil penilaian yang sudah diterbitkan guru.',
          style: TextStyle(color: _muted, fontSize: 13),
        ),
        const SizedBox(height: 18),
        _Summary(average: average, highest: highest, count: rows.length),
        const SizedBox(height: 24),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            const Expanded(
              child: Text(
                'Rincian penilaian',
                style: TextStyle(
                  color: _ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              '${subjects.length} mata pelajaran',
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 10),
        for (final entry in subjects.entries) ...[
          _SubjectSection(subject: entry.key, rows: entry.value),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.average,
    required this.highest,
    required this.count,
  });
  final double average, highest;
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFE8F5EE),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Wrap(
      spacing: 20,
      runSpacing: 14,
      children: [
        _SummaryItem(
          label: 'Rata-rata',
          value: average.toStringAsFixed(1),
          major: true,
        ),
        _SummaryItem(label: 'Tertinggi', value: highest.toStringAsFixed(1)),
        _SummaryItem(label: 'Nilai terbit', value: '$count'),
      ],
    ),
  );
}

class _SummaryItem extends StatelessWidget {
  const _SummaryItem({
    required this.label,
    required this.value,
    this.major = false,
  });
  final String label, value;
  final bool major;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: major ? 112 : 82,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _muted, fontSize: 11)),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            color: _green,
            fontSize: major ? 27 : 21,
            fontWeight: FontWeight.w800,
            height: 1.1,
          ),
        ),
      ],
    ),
  );
}

class _SubjectSection extends StatelessWidget {
  const _SubjectSection({required this.subject, required this.rows});
  final String subject;
  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) {
    final mean =
        rows
            .map((row) => (row['score'] as num).toDouble())
            .reduce((a, b) => a + b) /
        rows.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  subject,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                mean.toStringAsFixed(1),
                style: const TextStyle(
                  color: _green,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          const Text(
            'Rata-rata mata pelajaran',
            style: TextStyle(color: _muted, fontSize: 11),
          ),
          const Divider(height: 20),
          for (var i = 0; i < rows.length; i++) ...[
            _AssessmentRow(row: rows[i]),
            if (i < rows.length - 1) const SizedBox(height: 13),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _AssessmentRow extends StatelessWidget {
  const _AssessmentRow({required this.row});
  final Map<String, dynamic> row;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              row['assessment_name'] as String? ?? 'Penilaian',
              style: const TextStyle(
                color: _ink,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              _termLabel(row['terms']),
              style: const TextStyle(color: _muted, fontSize: 11),
            ),
          ],
        ),
      ),
      const SizedBox(width: 12),
      Text(
        (row['score'] as num).toStringAsFixed(0),
        style: const TextStyle(
          color: _green,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
    ],
  );

  String _termLabel(dynamic term) {
    if (term is Map && term['academic_years'] is Map) {
      final period = term['period']?.toString() ?? '';
      final year = (term['academic_years'] as Map)['name']?.toString() ?? '';
      if (period.isNotEmpty || year.isNotEmpty) return '$period · $year';
    }
    return 'Nilai diterbitkan';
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
