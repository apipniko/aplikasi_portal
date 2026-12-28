import 'package:flutter/material.dart';

import '../../data/error_text.dart';
import '../../data/portal_repository.dart';
import '../../data/schedule_now.dart';
import '../../widgets/notebook.dart';
import 'submissions_screen.dart';
import '../portal_routes.dart';
import 'teacher_schedule_screen.dart';
import 'teacher_materials_screen.dart';
import 'teacher_announcement_screen.dart';

const _green = Color(0xFF0B6B3A);
const _ink = Color(0xFF17264A);
const _muted = Color(0xFF56627A);

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});
  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  late Future<Map<String, dynamic>> _dashboardFuture;
  @override
  void initState() {
    super.initState();
    if (PortalRepository.hasActiveSession) _load();
  }

  void _load() {
    _dashboardFuture = PortalRepository().teacherDashboardSummary();
  }

  @override
  Widget build(BuildContext context) {
    if (!PortalRepository.hasActiveSession) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.co_present_outlined, color: _green, size: 36),
              SizedBox(height: 12),
              Text(
                'Masuk untuk melihat dashboard guru',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Jadwal, kelas, dan tugas ditampilkan sesuai penugasan akun Anda.',
                textAlign: TextAlign.center,
                style: TextStyle(color: _muted, fontSize: 13, height: 1.4),
              ),
            ],
          ),
        ),
      );
    }
    return _buildConnectedDashboard(context);
  }

  /// Angka di beranda ikut berubah setelah guru bekerja di halaman lain.
  Future<void> _open(Widget page) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => page),
    );
    if (mounted) setState(_load);
  }

  Widget _buildConnectedDashboard(BuildContext context) => ListView(
    padding: const EdgeInsets.only(bottom: 14),
    children: [
      FutureBuilder<Map<String, dynamic>>(
        future: _dashboardFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            );
          }
          if (snapshot.hasError) {
            return Card(
              child: ListTile(
                title: Text(
                  'Ringkasan belum dapat dimuat: ${errorText(snapshot.error)}',
                ),
                trailing: IconButton(
                  onPressed: () => setState(_load),
                  icon: const Icon(Icons.refresh),
                ),
              ),
            );
          }
          final data = snapshot.data!;
          return _BackendTeacherDashboard(
            data: data,
            onOpenSchedule: () => _open(
              const PortalPage(
                title: 'Jadwal mengajar',
                child: TeacherScheduleScreen(),
              ),
            ),
            onOpenMaterials: () => _open(
              const PortalPage(
                title: 'Materi dan tugas',
                child: TeacherMaterialsScreen(),
              ),
            ),
            onOpenSubmissions: () => _open(const SubmissionsScreen()),
            onOpenAnnouncements: () => _open(const TeacherAnnouncementScreen()),
          );
        },
      ),
    ],
  );
}

class _BackendTeacherDashboard extends StatelessWidget {
  const _BackendTeacherDashboard({
    required this.data,
    required this.onOpenSchedule,
    required this.onOpenMaterials,
    required this.onOpenSubmissions,
    required this.onOpenAnnouncements,
  });
  final Map<String, dynamic> data;
  final VoidCallback onOpenSchedule,
      onOpenMaterials,
      onOpenSubmissions,
      onOpenAnnouncements;

  @override
  Widget build(BuildContext context) {
    final profile = data['profile'] as Map<String, dynamic>;
    final classrooms = data['classrooms'] as List<Map<String, dynamic>>;
    final schedule = data['schedule'] as List<Map<String, dynamic>>;
    final materials = data['materials'] as List<Map<String, dynamic>>;
    final assignments = data['assignments'] as List<Map<String, dynamic>>;
    final toGrade =
        (data['pending_submissions'] as List<Map<String, dynamic>>).length;
    final today = DateTime.now().weekday;
    final todayRows = schedule
        .where((row) => (row['weekday'] as num).toInt() == today)
        .toList();
    final now = DateTime.now();
    String className(dynamic value) => value is Map
        ? 'Kelas ${value['grade']}${value['section'] ?? ''}'
        : 'Kelas belum ditentukan';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageTitle(
          "Assalamu'alaikum, ${profile['full_name'] ?? 'Guru'}",
          note: scheduleNowSentence(todayRows, now),
        ),
        const SizedBox(height: 10),
        NotebookSection(
          title: 'Mengajar hari ini',
          empty: 'Tidak ada jadwal mengajar hari ini.',
          action: TextButton(
            onPressed: onOpenSchedule,
            child: const Text('Semua jadwal'),
          ),
          rows: [
            for (final row in todayRows)
              NotebookRow(
                lead: clockLabel(row['starts_at']),
                leadNote: clockLabel(row['ends_at']),
                title: row['subject_name'] as String? ?? 'Pelajaran',
                note: row['subject_name'] == 'Istirahat'
                    ? null
                    : [
                        className(row['classrooms']),
                        if (row['rooms'] is Map) '${row['rooms']['name']}',
                      ].join(', '),
                subject: row['subject_name'] as String?,
                quiet: row['subject_name'] == 'Istirahat',
                marked: isCurrentSession(row, now),
              ),
          ],
        ),
        NotebookSection(
          title: 'Pekerjaan guru',
          rows: [
            NotebookRow(
              lead: '$toGrade',
              title: toGrade == 0
                  ? 'Tidak ada kiriman yang menunggu dinilai'
                  : 'Kiriman siswa menunggu dinilai',
              quiet: toGrade == 0,
              onTap: onOpenSubmissions,
            ),
            NotebookRow(
              lead: '${materials.length + assignments.length}',
              title: 'Materi dan tugas',
              note: '${materials.length} materi, ${assignments.length} tugas',
              onTap: onOpenMaterials,
            ),
            NotebookRow(
              lead: '${classrooms.length}',
              title: 'Kelas yang diajar',
              note: classrooms.map(className).join(', '),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: FilledButton.icon(
            onPressed: onOpenAnnouncements,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.campaign_outlined),
            label: const Text('Buat pengumuman kelas'),
          ),
        ),
      ],
    );
  }
}
