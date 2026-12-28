import 'package:flutter/material.dart';

import '../../data/error_text.dart';
import '../../data/score_summary.dart';
import '../../data/portal_repository.dart';
import '../../data/schedule_now.dart';
import '../../widgets/notebook.dart';
import 'pending_assignments_screen.dart';

const _primary = Color(0xFF0B6B3A);
const _ink = Color(0xFF17264A);
const _page = Color(0xFFEDF2F6);

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  late Future<Map<String, dynamic>> _summaryFuture;

  @override
  void initState() {
    super.initState();
    if (PortalRepository.hasActiveSession) _load();
  }

  void _load() {
    _summaryFuture = PortalRepository().studentDashboardSummary();
  }

  @override
  Widget build(BuildContext context) {
    if (PortalRepository.hasActiveSession) return _buildConnectedDashboard();

    return const Scaffold(
      backgroundColor: _page,
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.school_outlined, color: _primary, size: 38),
              SizedBox(height: 12),
              Text(
                'Masuk untuk melihat beranda siswa',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Jadwal, tugas, nilai, dan pengumuman ditampilkan sesuai akun Anda.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF56627A),
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConnectedDashboard() {
    return Scaffold(
      backgroundColor: _page,
      body: Column(
        children: [
          Expanded(
            child: FutureBuilder<Map<String, dynamic>>(
              future: _summaryFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: ListTile(
                      title: Text(
                        'Data siswa gagal dimuat: ${errorText(snapshot.error)}',
                      ),
                      trailing: IconButton(
                        onPressed: () => setState(_load),
                        icon: const Icon(Icons.refresh),
                      ),
                    ),
                  );
                }

                final data = snapshot.data!;
                final profile = data['profile'] as Map<String, dynamic>;
                final schedule = data['schedule'] as List<Map<String, dynamic>>;
                final grades = data['grades'] as List<Map<String, dynamic>>;
                final announcements =
                    data['announcements'] as List<Map<String, dynamic>>;
                final weekday = DateTime.now().weekday;
                final today = schedule
                    .where(
                      (row) => (row['weekday'] as num?)?.toInt() == weekday,
                    )
                    .toList();
                final pending =
                    data['pending_assignments'] as List<Map<String, dynamic>>;
                final average = weightedAverage(grades);

                final now = DateTime.now();
                return ListView(
                  padding: const EdgeInsets.only(bottom: 14),
                  children: [
                    PageTitle(
                      "Assalamu'alaikum, ${profile['full_name'] ?? 'Siswa'}",
                      note: scheduleNowSentence(today, now),
                    ),
                    const SizedBox(height: 10),
                    NotebookSection(
                      title: 'Pelajaran hari ${_weekdayLabel(weekday)}',
                      empty: 'Belum ada jadwal untuk hari ini.',
                      rows: [
                        for (final row in today)
                          NotebookRow(
                            lead: clockLabel(row['starts_at']),
                            leadNote: clockLabel(row['ends_at']),
                            title:
                                row['subject_name'] as String? ?? 'Pelajaran',
                            note: row['subject_name'] == 'Istirahat'
                                ? null
                                : (row['teacher'] as Map?)?['full_name']
                                      as String?,
                            subject: row['subject_name'] as String?,
                            quiet: row['subject_name'] == 'Istirahat',
                            marked: isCurrentSession(row, now),
                          ),
                      ],
                    ),
                    NotebookSection(
                      title: pending.isEmpty
                          ? 'Tugas'
                          : '${pending.length} tugas belum dikumpulkan',
                      empty: 'Semua tugas sudah dikumpulkan.',
                      rows: [
                        for (final row in pending.take(4))
                          NotebookRow(
                            lead: shortDate(row['due_at']),
                            title: row['title'] as String? ?? 'Tugas',
                            note: row['subject_name'] as String?,
                            subject: row['subject_name'] as String?,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    PendingAssignmentsScreen.fromRow(
                                      row,
                                      onSubmitted: () async {
                                        if (mounted) setState(_load);
                                      },
                                    ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    NotebookSection(
                      title: 'Nilai rata-rata',
                      empty: 'Belum ada nilai yang diterbitkan guru.',
                      rows: [
                        if (average != null)
                          NotebookRow(
                            lead: average.toStringAsFixed(1),
                            title: achievementLabel(average),
                            note: 'Dari ${grades.length} penilaian',
                          ),
                      ],
                    ),
                    NotebookSection(
                      title: 'Pengumuman',
                      empty: 'Belum ada pengumuman.',
                      rows: [
                        for (final row in announcements.take(3))
                          NotebookRow(
                            lead: shortDate(row['published_at']),
                            title: row['title'] as String? ?? 'Pengumuman',
                            note: row['body'] as String?,
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

String _weekdayLabel(int weekday) => switch (weekday) {
  1 => 'Senin',
  2 => 'Selasa',
  3 => 'Rabu',
  4 => 'Kamis',
  5 => 'Jumat',
  6 => 'Sabtu',
  _ => 'Minggu',
};
