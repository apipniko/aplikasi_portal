import 'package:flutter/material.dart';

import '../../data/error_text.dart';
import '../../data/portal_repository.dart';
import '../../widgets/open_file.dart';

import 'upload_material_screen.dart';
import 'create_assignment_screen.dart';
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
    final repository = PortalRepository();
    materialsFuture = repository.teacherMaterials();
    assignmentsFuture = repository.teacherSubmissions();
    managedAssignmentsFuture = repository.teacherAssignments();
    subjectsFuture = _subjectNames(repository);
    classroomsFuture = repository.teacherClassrooms();
  }

  Future<List<String>> _subjectNames(PortalRepository repository) async {
    final (teaching, materials, assignments) = await (
      repository.teachingSubjects(),
      materialsFuture,
      managedAssignmentsFuture,
    ).wait;
    final names = {
      for (final subjects in teaching.values) ...subjects,
      for (final row in [...materials, ...assignments])
        (row['subject_name'] as String).trim(),
    }.toList()..sort();
    return ['Semua', ...names];
  }

  Future<void> _changeAssignment(
    Map<String, dynamic> assignment, {
    required String title,
    required String question,
    required String confirmLabel,
    required String success,
    required Future<void> Function(String id) action,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(question),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await action(assignment['id'] as String);
      if (!mounted) return;
      setState(_reload);
      _message(success);
    } catch (error) {
      if (mounted) _message(errorText(error));
    }
  }

  void _onAssignmentAction(String action, Map<String, dynamic> assignment) {
    final name = '"${assignment['title']}"';
    switch (action) {
      case 'edit':
        _openForm(CreateAssignmentScreen(assignment: assignment));
      case 'close':
        _changeAssignment(
          assignment,
          title: 'Tutup tugas?',
          question: 'Siswa tidak dapat lagi mengirim jawaban untuk $name.',
          confirmLabel: 'Tutup tugas',
          success: 'Tugas ditutup.',
          action: (id) => PortalRepository().setAssignmentStatus(
            assignmentId: id,
            status: 'ditutup',
          ),
        );
      case 'reopen':
        _changeAssignment(
          assignment,
          title: 'Buka kembali tugas?',
          question:
              'Siswa dapat mengirim jawaban untuk $name selama tenggat mengizinkan.',
          confirmLabel: 'Buka kembali',
          success: 'Tugas dibuka kembali.',
          action: (id) => PortalRepository().setAssignmentStatus(
            assignmentId: id,
            status: 'terbit',
          ),
        );
      case 'delete':
        _changeAssignment(
          assignment,
          title: 'Hapus tugas?',
          question:
              '$name akan dihapus permanen. Tugas yang sudah memiliki kiriman hanya dapat ditutup.',
          confirmLabel: 'Hapus',
          success: 'Tugas dihapus.',
          action: PortalRepository().deleteAssignment,
        );
    }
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
      final isPublished = material['published_at'] != null;
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(material['title'] as String? ?? 'Materi'),
          content: const Text(
            'Buka berkas, ubah status terbit, atau hapus materi ini.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Tutup'),
            ),
            TextButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext);
                openSignedFile(
                  context,
                  () => PortalRepository().signedMaterialUrl(filePath),
                );
              },
              icon: const Icon(Icons.open_in_new),
              label: const Text('Buka berkas'),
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
                  if (mounted) {
                    _message(
                      'Status materi belum berubah: ${errorText(error)}',
                    );
                  }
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
                  if (mounted) {
                    _message('Materi belum terhapus: ${errorText(error)}');
                  }
                }
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Hapus'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) {
        _message('Berkas materi belum dapat dibuka: ${errorText(error)}');
      }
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
                    label: const FittedBox(child: Text('Unggah Materi')),
                    style: FilledButton.styleFrom(
                      backgroundColor: _green,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _openForm(const CreateAssignmentScreen()),
                    icon: const Icon(Icons.add_task, size: 18),
                    label: const FittedBox(child: Text('Buat Tugas')),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFEA619),
                      foregroundColor: const Color(0xFF684000),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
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
                countFuture: materialsFuture,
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
                countFuture: assignmentsFuture,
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
                countFuture: managedAssignmentsFuture,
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
                  text: 'Tugas gagal dimuat: ${errorText(snapshot.error)}',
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
                        trailing: PopupMenuButton<String>(
                          tooltip: 'Kelola tugas',
                          onSelected: (action) =>
                              _onAssignmentAction(action, row),
                          itemBuilder: (_) => [
                            if (row['status'] != 'ditutup')
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                            if (row['status'] == 'terbit')
                              const PopupMenuItem(
                                value: 'close',
                                child: Text('Tutup tugas'),
                              ),
                            if (row['status'] == 'ditutup')
                              const PopupMenuItem(
                                value: 'reopen',
                                child: Text('Buka kembali'),
                              ),
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Hapus'),
                            ),
                          ],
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
                  text:
                      'Materi belum dapat dimuat: ${errorText(snapshot.error)}',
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
        else
          _TeacherEmptyState(
            text: 'Masuk sebagai guru untuk mengelola materi.',
            onRetry: () => setState(_reload),
          ),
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
                  text:
                      'Kiriman belum dapat dimuat: ${errorText(snapshot.error)}',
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
                            builder: (_) =>
                                GradeSubmissionScreen.fromRow(rows[i]),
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
                  text:
                      'Kiriman belum dapat dimuat: ${errorText(snapshot.error)}',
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
                              builder: (_) =>
                                  GradeSubmissionScreen.fromRow(rows[i]),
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
    required this.countFuture,
    required this.onTap,
  });
  final bool active;
  final IconData icon;
  final String label;
  final Future<List<Map<String, dynamic>>> countFuture;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(9),
    child: Container(
      height: 56,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: active ? _green : _muted),
                const SizedBox(width: 5),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: countFuture,
                  builder: (context, snapshot) => Text(
                    snapshot.hasData ? '${snapshot.data!.length}' : '',
                    style: TextStyle(
                      color: active ? _green : _muted,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              label,
              style: TextStyle(
                color: active ? _green : _muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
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
  Widget build(BuildContext context) => Column(
    children: [
      Row(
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
        ],
      ),
      const SizedBox(height: 8),
      Row(
        children: [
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
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(icon, color: color, size: 16),
              ],
            ),
            const SizedBox(height: 8),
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
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
