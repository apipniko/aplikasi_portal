import 'package:flutter/material.dart';

import '../../widgets/subject_color.dart';
import '../../data/error_text.dart';
import '../../data/portal_repository.dart';
import '../announcements_screen.dart';
import '../portal_routes.dart';
import 'teacher_schedule_screen.dart';
import 'teacher_materials_screen.dart';
import 'teacher_announcement_screen.dart';

const _green = Color(0xFF0D6E3F);
const _ink = Color(0xFF111C2D);
const _muted = Color(0xFF64748B);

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

  Widget _buildConnectedDashboard(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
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
            onOpenSchedule: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const PortalPage(
                  title: 'Jadwal Mengajar',
                  child: TeacherScheduleScreen(),
                ),
              ),
            ),
            onOpenMaterials: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const PortalPage(
                  title: 'Kelola Materi dan Tugas',
                  child: TeacherMaterialsScreen(),
                ),
              ),
            ),
            onOpenAnnouncements: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const TeacherAnnouncementScreen(),
              ),
            ),
            onReadAnnouncements: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const PortalPage(
                  title: 'Pengumuman',
                  child: AnnouncementsScreen(showHeader: false),
                ),
              ),
            ),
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
    required this.onOpenAnnouncements,
    required this.onReadAnnouncements,
  });
  final Map<String, dynamic> data;
  final VoidCallback onOpenSchedule,
      onOpenMaterials,
      onOpenAnnouncements,
      onReadAnnouncements;

  String _clock(dynamic value) {
    final parts = '$value'.split(':');
    return parts.length < 2 ? '$value' : '${parts[0]}.${parts[1]}';
  }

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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 17, 18, 18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE3E7E1)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 4,
                height: 70,
                decoration: BoxDecoration(
                  color: _green,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DASHBOARD GURU',
                      style: TextStyle(
                        color: _green,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      "Assalamu'alaikum, ${profile['full_name'] as String? ?? 'Guru'}",
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 21,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -.35,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      profile['assignment_label'] as String? ?? 'Guru pengampu',
                      style: const TextStyle(
                        color: Color(0xFF657067),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const _SectionTitle(
          icon: Icons.analytics_outlined,
          title: 'Ringkasan Mengajar',
        ),
        const SizedBox(height: 8),
        GridView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            // Tinggi mengikuti ukuran huruf agar isi kartu tidak terpotong.
            mainAxisExtent: MediaQuery.textScalerOf(context).scale(124),
          ),
          children: [
            _StatCard(
              label: 'Beban Mengajar',
              value: '${schedule.length}',
              unit: 'Sesi',
              note: 'Jadwal terdaftar',
              icon: Icons.menu_book,
              tone: const Color(0xFFE8F5EE),
            ),
            _StatCard(
              label: 'Kelas Binaan',
              value: '${classrooms.length}',
              unit: 'Kelas',
              note: 'Sesuai penugasan',
              icon: Icons.groups,
              tone: const Color(0xFFE0F2FE),
            ),
            _StatCard(
              label: 'Perlu Diperiksa',
              value: '$toGrade',
              unit: 'Kiriman',
              note: 'Belum dinilai',
              icon: Icons.pending_actions,
              tone: const Color(0xFFFEF3C7),
            ),
            _StatCard(
              label: 'Materi & Tugas',
              value: '${materials.length + assignments.length}',
              unit: 'Konten',
              note: '${materials.length} materi · ${assignments.length} tugas',
              icon: Icons.library_books,
              tone: const Color(0xFFE8F5EE),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const _SectionTitle(icon: Icons.bolt, title: 'Akses Cepat'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _QuickAction(
                icon: Icons.library_books,
                label: 'Kelola materi & tugas',
                onTap: onOpenMaterials,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickAction(
                icon: Icons.campaign,
                label: 'Buat pengumuman',
                onTap: onOpenAnnouncements,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _QuickAction(
          icon: Icons.notifications_none,
          label: 'Baca pengumuman sekolah',
          onTap: onReadAnnouncements,
        ),
        const SizedBox(height: 8),
        const _SectionTitle(icon: Icons.schedule, title: 'Jadwal Hari Ini'),
        const SizedBox(height: 8),
        if (todayRows.isEmpty)
          const _ScheduleCard(
            time: '—',
            title: 'Tidak ada jadwal mengajar hari ini',
            subtitle: 'Lihat jadwal lengkap untuk hari lain',
            status: 'Data dari jadwal aktif',
            icon: Icons.event_available,
            accent: _green,
          )
        else
          for (final row in todayRows) ...[
            _ScheduleCard(
              time: '${_clock(row['starts_at'])} - ${_clock(row['ends_at'])}',
              title:
                  '${row['subject_name']} ${row['classrooms'] is Map ? 'Kelas ${(row['classrooms'] as Map)['grade']}${(row['classrooms'] as Map)['section'] ?? ''}' : ''}',
              subtitle: row['rooms'] is Map
                  ? '${(row['rooms'] as Map)['name']}'
                  : 'Ruang belum ditentukan',
              status: 'Terjadwal',
              icon: Icons.co_present,
              accent: subjectColor('${row['subject_name']}'),
            ),
            const SizedBox(height: 8),
          ],
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: onOpenSchedule,
            icon: const Icon(Icons.calendar_month),
            label: const Text('Buka jadwal lengkap'),
          ),
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.title});
  final IconData icon;
  final String title;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: _green, size: 20),
      const SizedBox(width: 6),
      Text(
        title,
        style: const TextStyle(
          color: _ink,
          fontWeight: FontWeight.w800,
          fontSize: 14,
        ),
      ),
    ],
  );
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.unit,
    required this.note,
    required this.icon,
    required this.tone,
  });
  final String label, value, unit, note;
  final IconData icon;
  final Color tone;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(color: _muted, fontSize: 11),
              ),
            ),
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: tone,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: _green, size: 16),
            ),
          ],
        ),
        const Spacer(),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              value,
              style: const TextStyle(
                color: _ink,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 4),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                unit,
                style: const TextStyle(color: _muted, fontSize: 10),
              ),
            ),
          ],
        ),
        Text(note, style: const TextStyle(color: _green, fontSize: 10)),
      ],
    ),
  );
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({
    required this.time,
    required this.title,
    required this.subtitle,
    required this.status,
    required this.icon,
    required this.accent,
  });
  final String time, title, subtitle, status;
  final IconData icon;
  final Color accent;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border(left: BorderSide(color: accent, width: 5)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          time,
          style: TextStyle(
            color: accent,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: const TextStyle(
            color: _ink,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        Text(subtitle, style: const TextStyle(color: _muted, fontSize: 12)),
        const SizedBox(height: 8),
        Text(
          status,
          style: TextStyle(
            color: accent,
            fontWeight: FontWeight.w700,
            fontSize: 11,
          ),
        ),
      ],
    ),
  );
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilledButton.tonalIcon(
    onPressed: onTap,
    icon: Icon(icon, size: 20),
    label: Text(label, maxLines: 2),
    style: FilledButton.styleFrom(
      backgroundColor: const Color(0xFFE8F5EE),
      foregroundColor: _green,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      minimumSize: const Size.fromHeight(56),
    ),
  );
}
