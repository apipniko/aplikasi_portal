import 'package:flutter/material.dart';

import 'siswa/student_dashboard_screen.dart';
import 'siswa/student_schedule_screen.dart';
import 'siswa/student_materials_screen.dart';
import 'siswa/student_grades_screen.dart';
import 'announcements_screen.dart';
import 'guru/teacher_dashboard_screen.dart';
import 'guru/teacher_schedule_screen.dart';
import 'guru/teacher_materials_screen.dart';
import 'guru/upload_material_screen.dart';
import 'guru/create_assignment_screen.dart';
import 'guru/submissions_screen.dart';
import 'guru/teacher_gradebook_screen.dart';
import 'guru/teacher_announcement_screen.dart';

class PortalRoute {
  const PortalRoute(this.group, this.title, this.page);
  final String group, title;
  final Widget page;
}

/// Memberi Scaffold pada halaman tab yang dibuka sebagai rute tersendiri.
class PortalPage extends StatelessWidget {
  const PortalPage({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF7F8F5),
    appBar: AppBar(title: Text(title)),
    body: SafeArea(top: false, child: child),
  );
}

final portalRoutes = <PortalRoute>[
  PortalRoute(
    'Siswa',
    'Beranda Siswa',
    const PortalPage(title: 'Beranda Siswa', child: StudentDashboardScreen()),
  ),
  PortalRoute(
    'Siswa',
    'Jadwal Pelajaran',
    const PortalPage(title: 'Jadwal Pelajaran', child: StudentScheduleScreen()),
  ),
  PortalRoute(
    'Siswa',
    'Materi dan Tugas',
    const PortalPage(
      title: 'Materi dan Tugas',
      child: StudentMaterialsScreen(),
    ),
  ),
  PortalRoute(
    'Siswa',
    'Nilai Siswa',
    const PortalPage(title: 'Nilai Siswa', child: StudentGradesScreen()),
  ),
  PortalRoute(
    'Siswa',
    'Pengumuman dan Kegiatan',
    const PortalPage(
      title: 'Pengumuman dan Kegiatan',
      child: AnnouncementsScreen(),
    ),
  ),
  PortalRoute(
    'Guru',
    'Beranda Guru',
    const PortalPage(title: 'Beranda Guru', child: TeacherDashboardScreen()),
  ),
  PortalRoute(
    'Guru',
    'Jadwal Mengajar',
    const PortalPage(title: 'Jadwal Mengajar', child: TeacherScheduleScreen()),
  ),
  PortalRoute(
    'Guru',
    'Kelola Materi dan Tugas',
    const PortalPage(
      title: 'Kelola Materi dan Tugas',
      child: TeacherMaterialsScreen(),
    ),
  ),
  PortalRoute(
    'Guru',
    'Unggah Materi Pembelajaran',
    const UploadMaterialScreen(),
  ),
  PortalRoute('Guru', 'Buat Tugas', const CreateAssignmentScreen()),
  PortalRoute('Guru', 'Tugas Masuk untuk Dikoreksi', const SubmissionsScreen()),
  PortalRoute(
    'Guru',
    'Kelola Input Nilai',
    const PortalPage(
      title: 'Kelola Input Nilai',
      child: TeacherGradebookScreen(),
    ),
  ),
  PortalRoute(
    'Guru',
    'Kelola Pengumuman Kelas',
    const TeacherAnnouncementScreen(),
  ),
  PortalRoute(
    'Guru',
    'Pengumuman Sekolah',
    const PortalPage(
      title: 'Pengumuman',
      child: AnnouncementsScreen(showHeader: false),
    ),
  ),
];
