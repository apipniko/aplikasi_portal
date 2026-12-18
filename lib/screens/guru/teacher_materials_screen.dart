import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/portal_repository.dart';

import 'upload_material_screen.dart';
import 'create_assignment_screen.dart';
import 'submissions_screen.dart';
import 'grade_submission_screen.dart';

const _green = Color(0xFF0D6E3F);
const _ink = Color(0xFF111C2D);
const _muted = Color(0xFF64748B);

class TeacherMaterialsScreen extends StatefulWidget {
  const TeacherMaterialsScreen({super.key});
  @override
  State<TeacherMaterialsScreen> createState() => _TeacherMaterialsScreenState();
}

class _TeacherMaterialsScreenState extends State<TeacherMaterialsScreen> {
  bool showTasks = false;
  bool showAssignmentManagement = false;
  String selectedSubject = 'Semua';
  String selectedSubmissionStatus = 'Terkumpul';
  Future<List<Map<String, dynamic>>> materialsFuture = Future.value(const []);
  Future<List<Map<String, dynamic>>> assignmentsFuture = Future.value(const []);
  Future<List<String>> subjectsFuture = Future.value(const []);
  Future<List<Map<String, dynamic>>> classroomsFuture = Future.value(const []);
  Future<List<Map<String, dynamic>>> managedAssignmentsFuture = Future.value(
    const [],
  );

  @override
  void initState() {
    super.initState();
    if (PortalRepository.hasActiveSession) {
      _reload();
    } else {
      subjectsFuture = Future.value(const ['Semua']);
    }
  }

  void _reload() {
    materialsFuture = PortalRepository().teacherMaterials();
    assignmentsFuture = PortalRepository().teacherSubmissions();
    managedAssignmentsFuture = PortalRepository().teacherAssignments();
    subjectsFuture = PortalRepository().teacherSubjects();
    classroomsFuture = PortalRepository().teacherClassrooms();
  }

  Future<void> _openForm(Widget screen) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(builder: (_) => screen),
    );
    if (mounted) setState(_reload);
  }

  Future<void> _openMaterial(Map<String, dynamic> material) async {
    final filePath = material['file_path'] as String?;
    if (filePath == null || filePath.isEmpty) {
      _message('Materi ini belum memiliki berkas.');
      return;
    }
    try {
      final url = await PortalRepository().signedMaterialUrl(filePath);
      final isPublished = material['published_at'] != null;
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(material['title'] as String? ?? 'Materi'),
          content: const Text(
            'Berkas tersimpan secara privat. Salin tautan sementara untuk membukanya.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Tutup'),
            ),
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: url));
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                _message('Tautan materi disalin. Berlaku selama 1 jam.');
              },
              icon: const Icon(Icons.link),
              label: const Text('Salin tautan'),
            ),
            TextButton.icon(
              onPressed: () async {
                Navigator.pop(dialogContext);
                try {
                  await PortalRepository().setMaterialPublished(
                    materialId: material['id'] as String,
                    publish: !isPublished,
                  );
                  if (!mounted) return;
                  setState(_reload);
                  _message(
                    isPublished
                        ? 'Materi diubah menjadi draf.'
                        : 'Materi berhasil diterbitkan.',
                  );
                } catch (error) {
                  if (mounted) _message('Status materi belum berubah: $error');
                }
              },
              icon: Icon(
                isPublished ? Icons.unpublished_outlined : Icons.publish,
              ),
              label: Text(isPublished ? 'Jadikan draf' : 'Terbitkan'),
            ),
            TextButton.icon(
              onPressed: () async {
                final confirm = await showDialog<bool>(
                  context: dialogContext,
                  builder: (context) => AlertDialog(
                    title: const Text('Hapus materi?'),
                    content: const Text('Materi ini akan dihapus dari kelas.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Batal'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Hapus'),
                      ),
                    ],
                  ),
                );
                if (confirm != true || !dialogContext.mounted) return;
                Navigator.pop(dialogContext);
                try {
                  await PortalRepository().deleteMaterial(
                    materialId: material['id'] as String,
                    filePath: filePath,
                  );
                  if (!mounted) return;
                  setState(_reload);
                  _message('Materi berhasil dihapus.');
                } catch (error) {
                  if (mounted) _message('Materi belum terhapus: $error');
                }
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Hapus'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) _message('Berkas materi belum dapat dibuka: $error');
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
    children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FutureBuilder<List<Map<String, dynamic>>>(
              future: classroomsFuture,
              builder: (context, snapshot) => _StatusBadge(
                snapshot.hasData
                    ? '${snapshot.data!.length} Kelas Diampu'
                    : 'Memuat kelas...',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Kelola Materi & Tugas',
              style: TextStyle(
                color: _ink,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Text(
              'Materi dan tugas untuk kelas yang ditugaskan kepada Anda.',
              style: TextStyle(color: _muted, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _openForm(const UploadMaterialScreen()),
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: const Text('Unggah Materi'),
                    style: FilledButton.styleFrom(
                      backgroundColor: _green,
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _openForm(const CreateAssignmentScreen()),
                    icon: const Icon(Icons.add_task, size: 18),
                    label: const Text('Buat Tugas'),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFEA619),
                      foregroundColor: const Color(0xFF684000),
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: const Color(0xFFE7EEFF),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: _TabButton(
                active: !showTasks,
                icon: Icons.menu_book,
                label: 'Materi Ajar',
                count: PortalRepository.hasActiveSession ? 'DB' : '14',
                onTap: () => setState(() {
                  showTasks = false;
                  showAssignmentManagement = false;
                }),
              ),
            ),
            Expanded(
              child: _TabButton(
                active: showTasks,
                icon: Icons.assignment_late,
                label: 'Tugas Masuk',
                count: PortalRepository.hasActiveSession ? 'DB' : '3',
                onTap: () => setState(() {
                  showTasks = true;
                  showAssignmentManagement = false;
                }),
              ),
            ),
            Expanded(
              child: _TabButton(
                active: showAssignmentManagement,
                icon: Icons.edit_note,
                label: 'Kelola Tugas',
                count: PortalRepository.hasActiveSession ? 'DB' : '0',
                onTap: () => setState(() {
                  showTasks = false;
                  showAssignmentManagement = true;
                }),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      FutureBuilder<List<String>>(
        future: subjectsFuture,
        builder: (context, snapshot) {
          final subjects = snapshot.data ?? const ['Semua'];
          const spacing = 6.0;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < subjects.length; i++) ...[
                  if (i > 0) const SizedBox(width: spacing),
                  _FilterChip(
                    subjects[i],
                    active: selectedSubject == subjects[i],
                    onTap: () => setState(() => selectedSubject = subjects[i]),
                  ),
                ],
              ],
            ),
          );
        },
      ),
      const SizedBox(height: 12),
      if (showAssignmentManagement) ...[
        if (PortalRepository.hasActiveSession)
          FutureBuilder<List<Map<String, dynamic>>>(
            future: managedAssignmentsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return _TeacherEmptyState(
                  text: 'Tugas gagal dimuat: ${snapshot.error}',
                  onRetry: () => setState(_reload),
                );
              }
              final rows = (snapshot.data ?? []).where((row) {
                final subject = row['subject_name'] as String? ?? '';
                return selectedSubject == 'Semua' ||
                    subject.toLowerCase().contains(
                      selectedSubject.toLowerCase(),
                    );
              }).toList();
              if (rows.isEmpty) {
                return _TeacherEmptyState(
                  text: 'Belum ada tugas untuk dikelola.',
                  onRetry: () => setState(_reload),
                );
              }
              return Column(
                children: [
                  for (final row in rows)
                    Card(
                      child: ListTile(
                        title: Text(row['title'] as String? ?? 'Tugas'),
                        subtitle: Text(
                          '${row['subject_name'] ?? 'Mapel'} · ${switch (row['status']) {
                            'terbit' => 'Terbit',
                            'ditutup' => 'Ditutup',
                            _ => 'Draf',
                          }} · Bobot ${row['weight'] ?? 20}%',
                        ),
                        trailing: IconButton(
                          tooltip: row['status'] == 'ditutup'
                              ? 'Tugas ditutup; tidak dapat diedit'
                              : 'Edit tugas',
                          onPressed: row['status'] == 'ditutup'
                              ? null
                              : () => _openForm(
                                  CreateAssignmentScreen(assignment: row),
                                ),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ),
                    ),
                ],
              );
            },
          )
        else
          _TeacherEmptyState(
            text: 'Masuk sebagai guru untuk mengelola tugas.',
            onRetry: () => setState(_reload),
          ),
      ] else if (!showTasks) ...[
        if (PortalRepository.hasActiveSession)
          FutureBuilder<List<Map<String, dynamic>>>(
            future: materialsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return _TeacherEmptyState(
                  text: 'Materi belum dapat dimuat: ${snapshot.error}',
                  onRetry: () => setState(_reload),
                );
              }
              final rows = (snapshot.data ?? []).where((row) {
                final subject = row['subject_name'] as String? ?? '';
                return selectedSubject == 'Semua' ||
                    subject.toLowerCase().contains(
                      selectedSubject.toLowerCase(),
                    );
              }).toList();
              if (rows.isEmpty) {
                return _TeacherEmptyState(
                  text: 'Belum ada materi pada filter ini.',
                  onRetry: () => setState(_reload),
                );
              }
              return Column(
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    _TeacherBackendCard(
                      title: rows[i]['title'] as String? ?? 'Materi',
                      subject: rows[i]['subject_name'] as String? ?? 'Mapel',
                      detail:
                          rows[i]['description'] as String? ??
                          'Materi diterbitkan',
                      status: rows[i]['published_at'] == null
                          ? 'Draf'
                          : 'Terbit',
                      icon: Icons.menu_book,
                      onTap: () => _openMaterial(rows[i]),
                    ),
                    if (i < rows.length - 1) const SizedBox(height: 10),
                  ],
                ],
              );
            },
          )
        else ...[
          if (selectedSubject == 'Semua' ||
              selectedSubject == 'Kemuhammadiyahan')
            const _MaterialCard(
              subject: 'Kemuhammadiyahan',
              chapter: 'Bab 4',
              title: 'Biografi Tokoh KH Ahmad Dahlan',
              detail: 'PDF • 4.2 MB • Disusun 12 Feb 2025',
              icon: Icons.picture_as_pdf,
              tone: Color(0xFFE8F5EE),
            ),
          const SizedBox(height: 10),
          if (selectedSubject == 'Semua' || selectedSubject == 'IPAS')
            const _MaterialCard(
              subject: 'IPAS',
              chapter: 'Bab 5',
              title: 'Ekosistem & Air Tamantirto',
              detail: 'Slide Interaktif • 18 Lembar',
              icon: Icons.slideshow,
              tone: Color(0xFFE0F2FE),
            ),
          const SizedBox(height: 10),
          if (selectedSubject == 'Semua' || selectedSubject == 'Matematika')
            const _MaterialCard(
              subject: 'Matematika',
              chapter: 'Tema 3',
              title: 'Pecahan Senilai dengan Peraga',
              detail: 'Video 08:45 • Rangkuman Catatan',
              icon: Icons.smart_display,
              tone: Color(0xFFFEF3C7),
            ),
        ],
      ] else ...[
        if (PortalRepository.hasActiveSession)
          FutureBuilder<List<Map<String, dynamic>>>(
            future: assignmentsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return _TeacherEmptyState(
                  text: 'Kiriman belum dapat dimuat: ${snapshot.error}',
                  onRetry: () => setState(_reload),
                );
              }
              final rows = (snapshot.data ?? []).where((row) {
                final status = row['status'] as String? ?? '';
                final subject = row['subject_name'] as String? ?? '';
                if (selectedSubject != 'Semua' &&
                    !subject.toLowerCase().contains(
                      selectedSubject.toLowerCase(),
                    )) {
                  return false;
                }
                if (selectedSubmissionStatus == 'Perlu Nilai') {
                  return status == 'terkirim';
                }
                if (selectedSubmissionStatus == 'Perlu Revisi') {
                  return status == 'perlu_revisi';
                }
                if (selectedSubmissionStatus == 'Selesai') {
                  return status == 'dinilai';
                }
                if (selectedSubmissionStatus == 'Terkumpul') {
                  return status == 'terkirim' ||
                      status == 'dinilai' ||
                      status == 'perlu_revisi';
                }
                return status == 'terkirim' ||
                    status == 'dinilai' ||
                    status == 'perlu_revisi';
              }).toList();
              if (rows.isEmpty) {
                return _TeacherEmptyState(
                  text: 'Belum ada kiriman pada status ini.',
                  onRetry: () => setState(_reload),
                );
              }
              return Column(
                children: [
                  _SubmissionMetrics(
                    selectedStatus: selectedSubmissionStatus,
                    counts: {
                      'Terkumpul': (snapshot.data ?? [])
                          .where(
                            (row) =>
                                row['status'] == 'terkirim' ||
                                row['status'] == 'dinilai' ||
                                row['status'] == 'perlu_revisi',
                          )
                          .length,
                      'Perlu Nilai': (snapshot.data ?? [])
                          .where((row) => row['status'] == 'terkirim')
                          .length,
                      'Perlu Revisi': (snapshot.data ?? [])
                          .where((row) => row['status'] == 'perlu_revisi')
                          .length,
                      'Selesai': (snapshot.data ?? [])
                          .where((row) => row['status'] == 'dinilai')
                          .length,
                    },
                    onStatusSelected: (value) =>
                        setState(() => selectedSubmissionStatus = value),
                  ),
                  const SizedBox(height: 10),
                  if (selectedSubject != 'Semua')
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Filter: $selectedSubject',
                        style: const TextStyle(color: _muted, fontSize: 12),
                      ),
                    ),
                  if (rows.isEmpty)
                    _TeacherEmptyState(
                      text: 'Belum ada kiriman pada status ini.',
                      onRetry: () => setState(_reload),
                    ),
                  for (var i = 0; i < rows.length; i++) ...[
                    _TeacherBackendSubmissionCard(
                      row: rows[i],
                      onPressed: () async {
                        await Navigator.push<void>(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => GradeSubmissionScreen(
                              submissionId: rows[i]['id'] as String,
                              studentName:
                                  ((rows[i]['profiles'] as Map?)?['full_name']
                                      as String?) ??
                                  'Siswa',
                              fileName:
                                  (rows[i]['file_path'] as String?)
                                      ?.split('/')
                                      .last ??
                                  'Jawaban teks',
                              submissionFilePath:
                                  rows[i]['file_path'] as String?,
                              answerText:
                                  rows[i]['answer_text'] as String? ?? '',
                              initialScore: rows[i]['score'] as num?,
                              initialFeedback:
                                  rows[i]['feedback'] as String? ?? '',
                              isLate: rows[i]['is_late'] as bool? ?? false,
                            ),
                          ),
                        );
                        if (mounted) setState(_reload);
                      },
                    ),
                    if (i < rows.length - 1) const SizedBox(height: 10),
                  ],
                ],
              );
            },
          )
        else ...[
          FutureBuilder<List<Map<String, dynamic>>>(
            future: assignmentsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return _TeacherEmptyState(
                  text: 'Kiriman belum dapat dimuat: ${snapshot.error}',
                  onRetry: () => setState(_reload),
                );
              }
              final allRows = (snapshot.data ?? []).where((row) {
                final status = row['status'] as String?;
                final subject = row['subject_name'] as String? ?? '';
                return status != 'draf' &&
                    (selectedSubject == 'Semua' ||
                        subject.toLowerCase().contains(
                          selectedSubject.toLowerCase(),
                        ));
              }).toList();
              final counts = <String, int>{
                'Terkumpul': allRows.length,
                'Perlu Nilai': allRows
                    .where((r) => r['status'] == 'terkirim')
                    .length,
                'Perlu Revisi': allRows
                    .where((r) => r['status'] == 'perlu_revisi')
                    .length,
                'Selesai': allRows
                    .where((r) => r['status'] == 'dinilai')
                    .length,
              };
              final rows = allRows.where((row) {
                final status = row['status'];
                return switch (selectedSubmissionStatus) {
                  'Perlu Nilai' => status == 'terkirim',
                  'Perlu Revisi' => status == 'perlu_revisi',
                  'Selesai' => status == 'dinilai',
                  _ => true,
                };
              }).toList();
              return Column(
                children: [
                  _SubmissionMetrics(
                    selectedStatus: selectedSubmissionStatus,
                    counts: counts,
                    onStatusSelected: (status) =>
                        setState(() => selectedSubmissionStatus = status),
                  ),
                  const SizedBox(height: 10),
                  if (rows.isEmpty)
                    _TeacherEmptyState(
                      text: 'Belum ada kiriman pada status ini.',
                      onRetry: () => setState(_reload),
                    )
                  else
                    for (var i = 0; i < rows.length; i++) ...[
                      _TeacherBackendSubmissionCard(
                        row: rows[i],
                        onPressed: () async {
                          await Navigator.push<void>(
                            context,
                            MaterialPageRoute<void>(
                              builder: (_) => GradeSubmissionScreen(
                                submissionId: rows[i]['id'] as String,
                                studentName:
                                    ((rows[i]['profiles'] as Map?)?['full_name']
                                        as String?) ??
                                    'Siswa',
                                fileName:
                                    (rows[i]['file_path'] as String?)
                                        ?.split('/')
                                        .last ??
                                    'Jawaban teks',
                                answerText:
                                    rows[i]['answer_text'] as String? ?? '',
                                submissionFilePath:
                                    rows[i]['file_path'] as String?,
                                initialScore: rows[i]['score'] as num?,
                                initialFeedback:
                                    rows[i]['feedback'] as String? ?? '',
                                isLate: rows[i]['is_late'] as bool? ?? false,
                              ),
                            ),
                          );
                          if (mounted) setState(_reload);
                        },
                      ),
                      if (i < rows.length - 1) const SizedBox(height: 8),
                    ],
                ],
              );
            },
          ),
        ],
      ],
    ],
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFE8F5EE),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: _green,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _TeacherEmptyState extends StatelessWidget {
  const _TeacherEmptyState({required this.text, required this.onRetry});
  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Text(text, style: const TextStyle(fontSize: 12)),
      trailing: IconButton(onPressed: onRetry, icon: const Icon(Icons.refresh)),
    ),
  );
}

class _TeacherBackendCard extends StatelessWidget {
  const _TeacherBackendCard({
    required this.title,
    required this.subject,
    required this.detail,
    required this.icon,
    required this.onTap,
    required this.status,
  });
  final String title, subject, detail;
  final IconData icon;
  final VoidCallback onTap;
  final String status;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(14),
    child: _MaterialCard(
      subject: subject,
      chapter: 'Materi',
      title: title,
      detail: detail,
      icon: icon,
      status: status,
      tone: const Color(0xFFE8F5EE),
    ),
  );
}

class _TeacherBackendSubmissionCard extends StatelessWidget {
  const _TeacherBackendSubmissionCard({
    required this.row,
    required this.onPressed,
  });
  final Map<String, dynamic> row;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final profile = row['profiles'] as Map?;
    final name = profile?['full_name'] as String? ?? 'Siswa';
    final status = row['status'] as String? ?? 'terkirim';
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.person_outline)),
        title: Text(name),
        subtitle: Text(
          '${row['assignment_title'] ?? 'Tugas'} · ${row['subject_name'] ?? ''} · $status',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onPressed,
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.active,
    required this.icon,
    required this.label,
    required this.count,
    required this.onTap,
  });
  final bool active;
  final IconData icon;
  final String label, count;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(9),
    child: Container(
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 17, color: active ? _green : _muted),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: active ? _green : _muted,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            count,
            style: const TextStyle(
              color: _green,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}

class _FilterChip extends StatelessWidget {
  const _FilterChip(this.label, {this.active = false, required this.onTap});
  final String label;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: active ? _green : Colors.white,
    borderRadius: BorderRadius.circular(999),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : _muted,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}

class _MaterialCard extends StatelessWidget {
  const _MaterialCard({
    required this.subject,
    required this.chapter,
    required this.title,
    required this.detail,
    required this.icon,
    required this.tone,
    this.status = 'Terbit',
  });
  final String subject, chapter, title, detail;
  final IconData icon;
  final Color tone;
  final String status;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '$subject • $chapter',
              style: const TextStyle(
                color: _green,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
            Text(
              status,
              style: TextStyle(
                color: status == 'Draf' ? const Color(0xFF855300) : _green,
                fontSize: 11,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: tone,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: _green, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    detail,
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _SubmissionMetrics extends StatelessWidget {
  const _SubmissionMetrics({
    required this.selectedStatus,
    required this.counts,
    required this.onStatusSelected,
  });
  final String selectedStatus;
  final Map<String, int> counts;
  final ValueChanged<String> onStatusSelected;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: _MetricCard(
          title: 'Terkumpul',
          value: '${counts['Terkumpul'] ?? 0}',
          suffix: 'Kiriman',
          note: 'Semua status',
          color: _ink,
          icon: Icons.inbox,
          active: selectedStatus == 'Terkumpul',
          onTap: () => onStatusSelected('Terkumpul'),
        ),
      ),
      SizedBox(width: 8),
      Expanded(
        child: _MetricCard(
          title: 'Perlu Nilai',
          value: '${counts['Perlu Nilai'] ?? 0}',
          suffix: 'Berkas',
          note: 'Menunggu penilaian',
          color: Color(0xFF855300),
          icon: Icons.pending_actions,
          background: Color(0xFFFEF3C7),
          active: selectedStatus == 'Perlu Nilai',
          onTap: () => onStatusSelected('Perlu Nilai'),
        ),
      ),
      SizedBox(width: 8),
      Expanded(
        child: _MetricCard(
          title: 'Perlu Revisi',
          value: '${counts['Perlu Revisi'] ?? 0}',
          suffix: 'Siswa',
          note: 'Menunggu perbaikan',
          color: Color(0xFFB45309),
          icon: Icons.replay,
          background: Color(0xFFFFF7ED),
          active: selectedStatus == 'Perlu Revisi',
          onTap: () => onStatusSelected('Perlu Revisi'),
        ),
      ),
      SizedBox(width: 8),
      Expanded(
        child: _MetricCard(
          title: 'Selesai',
          value: '${counts['Selesai'] ?? 0}',
          suffix: 'Siswa',
          note: 'Tuntas Dinilai',
          color: _green,
          icon: Icons.check_circle,
          active: selectedStatus == 'Selesai',
          onTap: () => onStatusSelected('Selesai'),
        ),
      ),
    ],
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.suffix,
    required this.note,
    required this.color,
    required this.icon,
    this.background = Colors.white,
    this.active = false,
    required this.onTap,
  });
  final String title, value, suffix, note;
  final Color color;
  final IconData icon;
  final Color background;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: background,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: 104,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFE8F5EE) : background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? _green : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: color,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(icon, color: color, size: 16),
              ],
            ),
            const Spacer(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 2),
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    suffix,
                    style: const TextStyle(color: _muted, fontSize: 9),
                  ),
                ),
              ],
            ),
            Text(
              note,
              style: TextStyle(
                color: color,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ignore: unused_element
class _SubmissionAssignmentCard extends StatelessWidget {
  const _SubmissionAssignmentCard();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Expanded(child: _SubjectBadge('Kemuhammadiyahan • Tugas 2')),
            SizedBox(width: 6),
            _CountBadge('3 Kiriman Baru'),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          'Resume Biografi Tokoh KH Ahmad Dahlan & Muhammadiyah',
          style: TextStyle(
            color: _ink,
            fontWeight: FontWeight.w800,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Tenggat: Kemarin, 14:00 WIB • 19/21 Terkumpul',
          style: TextStyle(
            color: Color(0xFFE11D48),
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'MENUNGGU PENILAIAN:',
          style: TextStyle(
            color: _muted,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        const _SubmissionStudent(
          initials: 'FP',
          name: 'Farhan Pratama',
          attendanceNumber: '01',
          detail: 'Absen 01 • Kemarin 13:45 WIB',
          fileName: 'Resume_AhmadDahlan_Farhan.pdf',
          size: '1.2 MB',
          late: false,
        ),
        const SizedBox(height: 8),
        const _SubmissionStudent(
          initials: 'AP',
          name: 'Aisyah Putri',
          attendanceNumber: '02',
          detail: 'Absen 02 • Kemarin 12:10 WIB',
          fileName: 'Tugas_KH_Ahmad_Dahlan_Aisyah.pdf',
          size: '980 KB',
          late: false,
        ),
        const SizedBox(height: 8),
        const _SubmissionStudent(
          initials: 'FA',
          name: 'Fatih Al-Farisi',
          attendanceNumber: '03',
          detail: 'Absen 03 • Hari ini 07:15 WIB',
          fileName: 'Catatan_Kemuhammadiyahan_Fatih.jpg',
          size: '2.1 MB',
          late: true,
        ),
        const SizedBox(height: 10),
        Builder(
          builder: (context) => OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const SubmissionsScreen(),
              ),
            ),
            icon: const Icon(Icons.arrow_forward, size: 18),
            label: const Text('Lihat Semua 19 Pengumpulan'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _green,
              minimumSize: const Size.fromHeight(44),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
          ),
        ),
      ],
    ),
  );
}

class _SubjectBadge extends StatelessWidget {
  const _SubjectBadge(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFFE8F5EE),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: _green,
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFFFEA619),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: Color(0xFF684000),
        fontSize: 10,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _SubmissionStudent extends StatelessWidget {
  const _SubmissionStudent({
    required this.initials,
    required this.name,
    required this.attendanceNumber,
    required this.detail,
    required this.fileName,
    required this.size,
    required this.late,
  });
  final String initials, name, attendanceNumber, detail, fileName, size;
  final bool late;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: const Color(0xFFF0F3FF),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: late ? const Color(0xFF855300) : _green,
              foregroundColor: Colors.white,
              child: Text(
                initials,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                  Text(
                    detail,
                    style: const TextStyle(color: _muted, fontSize: 10),
                  ),
                ],
              ),
            ),
            Text(
              late ? 'Susulan' : 'Tepat Waktu',
              style: TextStyle(
                color: late ? const Color(0xFF855300) : _green,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(
                fileName.endsWith('.jpg')
                    ? Icons.image_outlined
                    : Icons.picture_as_pdf_outlined,
                color: late ? _green : const Color(0xFFE11D48),
                size: 18,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  fileName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10),
                ),
              ),
              Text(size, style: const TextStyle(color: _muted, fontSize: 9)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Builder(
          builder: (context) => FilledButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => GradeSubmissionScreen(
                  studentName: name,
                  initials: initials,
                  attendanceNumber: attendanceNumber,
                  fileName: fileName,
                  fileSize: size,
                  isLate: late,
                ),
              ),
            ),
            icon: const Icon(Icons.rate_review, size: 18),
            label: const Text('Beri Nilai & Koreksi'),
            style: FilledButton.styleFrom(
              backgroundColor: _green,
              minimumSize: const Size.fromHeight(42),
            ),
          ),
        ),
      ],
    ),
  );
}

// ignore: unused_element
class _CompletedAssignmentCard extends StatelessWidget {
  const _CompletedAssignmentCard({
    required this.subject,
    required this.title,
    required this.progress,
  });
  final String subject, title, progress;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              subject,
              style: const TextStyle(
                color: _green,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
            const Text(
              'Semua Dinilai',
              style: TextStyle(
                color: _green,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Text(
          title,
          style: const TextStyle(
            color: _ink,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
        const SizedBox(height: 6),
        Text(progress, style: const TextStyle(color: _muted, fontSize: 11)),
      ],
    ),
  );
}
