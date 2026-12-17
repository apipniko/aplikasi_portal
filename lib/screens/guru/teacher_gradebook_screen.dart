import 'package:flutter/material.dart';

import '../../data/portal_repository.dart';

const _green = Color(0xFF0D6E3F);
const _ink = Color(0xFF111C2D);
const _muted = Color(0xFF64748B);

class TeacherGradebookScreen extends StatefulWidget {
  const TeacherGradebookScreen({super.key});

  @override
  State<TeacherGradebookScreen> createState() => _TeacherGradebookScreenState();
}

class _TeacherGradebookScreenState extends State<TeacherGradebookScreen> {
  final _repository = PortalRepository();
  final _searchController = TextEditingController();
  final _subjectController = TextEditingController();
  late Future<List<Map<String, dynamic>>> _classroomsFuture;
  String? _classroomId;
  String _query = '';
  Future<_GradeBookData>? _gradeBookFuture;

  @override
  void initState() {
    super.initState();
    _classroomsFuture = _repository.teacherClassrooms();
  }

  void _retryClassrooms() {
    setState(() => _classroomsFuture = _repository.teacherClassrooms());
  }

  @override
  void dispose() {
    _searchController.dispose();
    _subjectController.dispose();
    super.dispose();
  }

  Future<_GradeBookData> _loadGradeBook(String classroomId) async {
    final termId = await _repository.currentTermId();
    final subject = _subjectController.text.trim();
    final students = await _repository.classRoster(classroomId);
    final grades = await _repository.teacherGrades(
      classroomId: classroomId,
      termId: termId,
      subject: subject.isEmpty ? null : subject,
    );
    return _GradeBookData(termId: termId, students: students, grades: grades);
  }

  void _refreshGradeBook() {
    final id = _classroomId;
    if (id == null) return;
    setState(() => _gradeBookFuture = _loadGradeBook(id));
  }

  Future<void> _editGrade({
    required String studentId,
    required String studentName,
    required String classroomId,
    required String termId,
    Map<String, dynamic>? existing,
  }) async {
    if (_subjectController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Isi mata pelajaran terlebih dahulu.')),
      );
      return;
    }
    final assessmentController = TextEditingController(
      text: existing?['assessment_name'] as String? ?? '',
    );
    final scoreController = TextEditingController(
      text: existing?['score']?.toString() ?? '',
    );
    final formKey = GlobalKey<FormState>();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(existing == null ? 'Input nilai' : 'Ubah nilai'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(studentName, style: const TextStyle(color: _muted)),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: assessmentController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Nama penilaian',
                  hintText: 'Contoh: Kuis Bab 1',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Nama penilaian wajib diisi.'
                    : null,
              ),
              TextFormField(
                controller: scoreController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Nilai (0–100)'),
                validator: (value) {
                  final score = num.tryParse(value ?? '');
                  return score == null || score < 0 || score > 100
                      ? 'Masukkan nilai antara 0 dan 100.'
                      : null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('Terbitkan nilai'),
          ),
        ],
      ),
    );

    if (submitted == true) {
      try {
        await _repository.saveGrade(
          studentId: studentId,
          classroomId: classroomId,
          termId: termId,
          subject: _subjectController.text.trim(),
          assessment: assessmentController.text.trim(),
          score: num.parse(scoreController.text.trim()),
          publish: true,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Nilai berhasil disimpan.')),
          );
          _refreshGradeBook();
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Nilai belum tersimpan: $error')),
          );
        }
      }
    }
    assessmentController.dispose();
    scoreController.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!PortalRepository.hasActiveSession) {
      return const Center(
        child: Text('Masuk sebagai guru untuk mengelola nilai.'),
      );
    }

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _classroomsFuture,
      builder: (context, classroomSnapshot) {
        if (classroomSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (classroomSnapshot.hasError) {
          return _Notice(
            text: 'Rombel gagal dimuat: ${classroomSnapshot.error}',
            onRetry: _retryClassrooms,
          );
        }
        final classrooms = classroomSnapshot.data ?? [];
        if (classrooms.isEmpty) {
          return const _Notice(
            text: 'Akun guru belum ditugaskan ke rombel. Minta admin mengatur penugasan.',
          );
        }
        final selectedId = classrooms.any((row) => row['id'] == _classroomId)
            ? _classroomId!
            : classrooms.first['id'] as String;
        if (_classroomId != selectedId) {
          _classroomId = selectedId;
          _gradeBookFuture ??= _loadGradeBook(selectedId);
        }

        return ListView(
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
                  const Text(
                    'Buku Nilai',
                    style: TextStyle(
                      color: _ink,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Text(
                    'Nilai diterbitkan ke akun siswa setelah disimpan.',
                    style: TextStyle(color: _muted, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: selectedId,
                    decoration: const InputDecoration(
                      labelText: 'Pilih rombel',
                      border: OutlineInputBorder(),
                    ),
                    items: classrooms
                        .map(
                          (row) => DropdownMenuItem(
                            value: row['id'] as String,
                            child: Text(
                              'Kelas ${row['grade']}${row['section'] ?? ''}',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      _classroomId = value;
                      _refreshGradeBook();
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _subjectController,
                    decoration: const InputDecoration(
                      labelText: 'Mata pelajaran',
                      hintText: 'Contoh: Matematika',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _refreshGradeBook(),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _refreshGradeBook,
                      icon: const Icon(Icons.search),
                      label: const Text('Tampilkan nilai'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _searchController,
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              decoration: const InputDecoration(
                hintText: 'Cari nama siswa atau NISN',
                prefixIcon: Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            if (_gradeBookFuture == null)
              const Center(child: CircularProgressIndicator())
            else
              FutureBuilder<_GradeBookData>(
                future: _gradeBookFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return _Notice(
                      text: 'Nilai gagal dimuat: ${snapshot.error}',
                      onRetry: _refreshGradeBook,
                    );
                  }
                  final data = snapshot.data!;
                  final filteredStudents = data.students.where((row) {
                    final profile = row['profiles'] as Map?;
                    final name =
                        profile?['full_name']?.toString().toLowerCase() ?? '';
                    final identity =
                        profile?['identity_number']?.toString() ?? '';
                    return name.contains(_query) || identity.contains(_query);
                  }).toList();
                  if (filteredStudents.isEmpty) {
                    return const _Notice(
                      text: 'Belum ada siswa aktif di rombel ini.',
                    );
                  }
                  return Column(
                    children: [
                      for (final row in filteredStudents) ...[
                        _StudentCard(
                          row: row,
                          grades: data.grades
                              .where(
                                (grade) =>
                                    grade['student_id'] == row['student_id'],
                              )
                              .toList(),
                          onInput: (profile) => _editGrade(
                            studentId: row['student_id'] as String,
                            studentName:
                                profile?['full_name'] as String? ?? 'Siswa',
                            classroomId: selectedId,
                            termId: data.termId,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ],
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _GradeBookData {
  const _GradeBookData({
    required this.termId,
    required this.students,
    required this.grades,
  });

  final String termId;
  final List<Map<String, dynamic>> students;
  final List<Map<String, dynamic>> grades;
}

class _StudentCard extends StatelessWidget {
  const _StudentCard({
    required this.row,
    required this.grades,
    required this.onInput,
  });
  final Map<String, dynamic> row;
  final List<Map<String, dynamic>> grades;
  final ValueChanged<Map?> onInput;

  @override
  Widget build(BuildContext context) {
    final profile = row['profiles'] as Map?;
    final name = profile?['full_name'] as String? ?? 'Siswa';
    final identity = profile?['identity_number'] as String? ?? '—';
    final average = grades.isEmpty
        ? null
        : grades
                  .map((row) => (row['score'] as num).toDouble())
                  .reduce((a, b) => a + b) /
              grades.length;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFE8F5EE),
          child: Text(name.isEmpty ? 'S' : name[0].toUpperCase()),
        ),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          '$identity · ${grades.length} nilai${average == null ? '' : ' · Rata-rata ${average.toStringAsFixed(1)}'}',
        ),
        trailing: IconButton(
          tooltip: 'Input nilai',
          onPressed: () => onInput(profile),
          icon: const Icon(Icons.add_circle_outline, color: _green),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.onRetry});
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Text(text),
      trailing: onRetry == null
          ? null
          : IconButton(onPressed: onRetry, icon: const Icon(Icons.refresh)),
    ),
  );
}
