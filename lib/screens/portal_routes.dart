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

final portalRoutes = <PortalRoute>[
  PortalRoute('Siswa', 'Beranda Siswa', const StudentDashboardScreen()),
  PortalRoute('Siswa', 'Jadwal Pelajaran', const StudentScheduleScreen()),
  PortalRoute('Siswa', 'Materi dan Tugas', const StudentMaterialsScreen()),
  PortalRoute('Siswa', 'Nilai Siswa', const StudentGradesScreen()),
  PortalRoute('Siswa', 'Pengumuman dan Kegiatan', const AnnouncementsScreen()),
  PortalRoute('Guru', 'Beranda Guru', const TeacherDashboardScreen()),
  PortalRoute('Guru', 'Jadwal Mengajar', const TeacherScheduleScreen()),
  PortalRoute(
    'Guru',
    'Kelola Materi dan Tugas',
    const TeacherMaterialsScreen(),
  ),
  PortalRoute(
    'Guru',
    'Unggah Materi Pembelajaran',
    const UploadMaterialScreen(),
  ),
  PortalRoute('Guru', 'Buat Penugasan Baru', const CreateAssignmentScreen()),
  PortalRoute('Guru', 'Tugas Masuk untuk Dikoreksi', const SubmissionsScreen()),
  PortalRoute('Guru', 'Kelola Input Nilai', const TeacherGradebookScreen()),
  PortalRoute('Guru', 'Buat Pengumuman', const TeacherAnnouncementScreen()),
];
