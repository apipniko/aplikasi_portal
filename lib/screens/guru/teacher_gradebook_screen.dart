import 'package:flutter/material.dart';

import '../../data/error_text.dart';
import '../../data/score_summary.dart';
import '../../widgets/subject_field.dart';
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
  late final _repository = PortalRepository();
  final _searchController = TextEditingController();
  late Future<List<Map<String, dynamic>>> _classroomsFuture;
  Map<String, List<String>> _subjectsByClass = const {};
  String _subject = '';
  String? _classroomId;
  String _query = '';
  Future<_GradeBookData>? _gradeBookFuture;

  @override
  void initState() {
    super.initState();
    _classroomsFuture = PortalRepository.hasActiveSession
        ? _loadClassrooms()
        : Future.value(const []);
  }

  Future<List<Map<String, dynamic>>> _loadClassrooms() async {
    final (classrooms, subjects) = await (
      _repository.teacherClassrooms(),
      _repository.teachingSubjects(),
    ).wait;
    _subjectsByClass = subjects;
    if (classrooms.isNotEmpty) {
      _selectClassroom(classrooms.first['id'] as String);
    }
    return classrooms;
  }

  void _selectClassroom(String classroomId) {
    _classroomId = classroomId;
    final options = _subjectsByClass[classroomId] ?? const [];
    if (!options.contains(_subject)) {
      _subject = options.isEmpty ? '' : options.first;
    }
    _gradeBookFuture = _loadGradeBook(classroomId);
  }

  void _retryClassrooms() {
    setState(() {
      _classroomsFuture = _loadClassrooms();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<_GradeBookData> _loadGradeBook(String classroomId) async {
    final termId = await _repository.currentTermId();
    final subject = _subject.trim();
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
    setState(() {
      _gradeBookFuture = _loadGradeBook(id);
    });
  }

  Future<void> _openStudentGrades({
    required String studentId,
    required String studentName,
    required String classroomId,
    required String termId,
    required List<Map<String, dynamic>> grades,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          studentName,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const Text(
          'Ketuk nilai untuk mengoreksinya.',
          style: TextStyle(color: _muted, fontSize: 12),
        ),
        for (final grade in grades)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(grade['assessment_name'] as String),
            subtitle: Text(grade['subject_name'] as String),
            trailing: Text(
              formatScore(grade['score'] as num),
              style: const TextStyle(
                color: _green,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            onTap: () {
              Navigator.pop(sheetContext);
              _editGrade(
                studentId: studentId,
                studentName: studentName,
                classroomId: classroomId,
                termId: termId,
                existing: grade,
              );
            },
          ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () {
            Navigator.pop(sheetContext);
            _editGrade(
              studentId: studentId,
              studentName: studentName,
              classroomId: classroomId,
              termId: termId,
            );
          },
          icon: const Icon(Icons.add),
          label: const Text('Tambah nilai'),
        ),
      ],
    ),
  );

  Future<void> _editGrade({
    required String studentId,
    required String studentName,
    required String classroomId,
    required String termId,
    Map<String, dynamic>? existing,
  }) async {
    if (existing == null && _subject.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Isi mata pelajaran terlebih dahulu.')),
      );
      return;
    }
    final assessmentController = TextEditingController(
      text: existing?['assessment_name'] as String? ?? '',
    );
    final scoreController = TextEditingController(
      text: existing == null ? '' : formatScore(existing['score'] as num),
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
                enabled: existing == null,
                autofocus: existing == null,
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
                  final score = _parseScore(value ?? '');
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
        final score = _parseScore(scoreController.text)!;
        if (existing != null) {
          await _repository.updateGradeScore(
            gradeId: existing['id'] as String,
            score: score,
          );
        } else {
          await _repository.saveGrade(
            studentId: studentId,
            classroomId: classroomId,
            termId: termId,
            subject: _subject.trim(),
            assessment: assessmentController.text.trim(),
            score: score,
            publish: true,
          );
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Nilai berhasil disimpan.')),
          );
          _refreshGradeBook();
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Nilai belum tersimpan: ${errorText(error)}'),
            ),
          );
        }
      }
    }
    // Dialog masih memakai controller selama animasi penutupnya.
    Future.delayed(const Duration(seconds: 1), () {
      assessmentController.dispose();
      scoreController.dispose();
    });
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
            text: 'Rombel gagal dimuat: ${errorText(classroomSnapshot.error)}',
            onRetry: _retryClassrooms,
          );
        }
        final classrooms = classroomSnapshot.data ?? [];
        if (classrooms.isEmpty) {
          return const _Notice(
            text: 'Akun guru belum ditugaskan ke rombel. Minta admin mengatur penugasan.',
          );
        }
        final selectedId = _classroomId!;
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
                      setState(() => _selectClassroom(value));
                    },
                  ),
                  const SizedBox(height: 8),
                  SubjectField(
                    key: ValueKey(selectedId),
                    options: _subjectsByClass[selectedId] ?? const [],
                    value: _subject,
                    decoration: const InputDecoration(
                      labelText: 'Mata pelajaran',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) {
                      _subject = value;
                      if ((_subjectsByClass[selectedId] ?? const [])
                          .isNotEmpty) {
                        _refreshGradeBook();
                      }
                    },
                  ),
                  if ((_subjectsByClass[selectedId] ?? const []).isEmpty)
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
                      text: 'Nilai gagal dimuat: ${errorText(snapshot.error)}',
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
                        Builder(
                          builder: (context) {
                            final grades = data.grades
                                .where(
                                  (grade) =>
                                      grade['student_id'] == row['student_id'],
                                )
                                .toList();
                            return _StudentCard(
                              row: row,
                              grades: grades,
                              onOpen: (profile) => _openStudentGrades(
                                studentId: row['student_id'] as String,
                                studentName:
                                    profile?['full_name'] as String? ?? 'Siswa',
                                classroomId: selectedId,
                                termId: data.termId,
                                grades: grades,
                              ),
                            );
                          },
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

num? _parseScore(String value) =>
    num.tryParse(value.trim().replaceAll(',', '.'));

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
    required this.onOpen,
  });
  final Map<String, dynamic> row;
  final List<Map<String, dynamic>> grades;
  final ValueChanged<Map?> onOpen;

  @override
  Widget build(BuildContext context) {
    final profile = row['profiles'] as Map?;
    final name = profile?['full_name'] as String? ?? 'Siswa';
    final identity = profile?['identity_number'] as String? ?? '—';
    final average = weightedAverage(grades);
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
        trailing: const Icon(Icons.chevron_right, color: _green),
        onTap: () => onOpen(profile),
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
