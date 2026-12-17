import 'package:flutter/material.dart';

import '../../data/portal_repository.dart';
import 'grade_submission_screen.dart';

class SubmissionsScreen extends StatefulWidget {
  const SubmissionsScreen({super.key});

  @override
  State<SubmissionsScreen> createState() => _SubmissionsScreenState();
}

class _SubmissionsScreenState extends State<SubmissionsScreen> {
  late Future<List<Map<String, dynamic>>> submissions;
  late Future<List<Map<String, dynamic>>> classrooms;
  String? classroomId;
  String status = 'terkirim';

  @override
  void initState() {
    super.initState();
    classrooms = PortalRepository.hasActiveSession
        ? PortalRepository().teacherClassrooms()
        : Future.value(const <Map<String, dynamic>>[]);
    if (PortalRepository.hasActiveSession) {
      _reload();
    } else {
      submissions = Future.value(const <Map<String, dynamic>>[]);
    }
  }

  void _reload() {
    submissions = PortalRepository().teacherSubmissions(
      classroomId: classroomId,
      status: status,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Tugas Masuk Siswa')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Kiriman Siswa',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: classrooms,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const LinearProgressIndicator();
            }
            if (snapshot.hasError) {
              return Text('Rombel gagal dimuat: ${snapshot.error}');
            }
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) {
              return const Text('Akun ini belum ditugaskan ke rombel.');
            }
            return DropdownButtonFormField<String>(
              initialValue: classroomId,
              decoration: const InputDecoration(
                labelText: 'Filter rombel',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<String>(
                  value: null,
                  child: Text('Semua rombel'),
                ),
                ...rows.map(
                  (row) => DropdownMenuItem<String>(
                    value: row['id'] as String,
                    child: Text('Kelas ${row['grade']}${row['section'] ?? ''}'),
                  ),
                ),
              ],
              onChanged: (value) => setState(() {
                classroomId = value;
                _reload();
              }),
            );
          },
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final item in [
              ('terkirim', 'Perlu dinilai'),
              ('perlu_revisi', 'Perlu revisi'),
              ('dinilai', 'Selesai'),
            ])
              ChoiceChip(
                label: Text(item.$2),
                selected: status == item.$1,
                onSelected: (_) => setState(() {
                  status = item.$1;
                  _reload();
                }),
              ),
          ],
        ),
        const SizedBox(height: 8),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: submissions,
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
              return ListTile(
                title: Text('Kiriman gagal dimuat: ${snapshot.error}'),
                trailing: IconButton(
                  onPressed: () => setState(_reload),
                  icon: const Icon(Icons.refresh),
                ),
              );
            }
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(20),
                child: Center(
                  child: Text('Tidak ada kiriman pada status ini.'),
                ),
              );
            }
            return Column(
              children: [
                for (final row in rows)
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.person_outline),
                      ),
                      title: Text(
                        ((row['profiles'] as Map?)?['full_name'] as String?) ??
                            'Siswa',
                      ),
                      subtitle: Text(
                        '${row['assignment_title'] ?? 'Tugas'} · ${row['subject_name'] ?? ''}\n${row['file_path'] == null ? 'Jawaban teks' : (row['file_path'] as String).split('/').last}',
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await Navigator.push<bool>(
                          context,
                          MaterialPageRoute<bool>(
                            builder: (_) => GradeSubmissionScreen(
                              submissionId: row['id'] as String,
                              studentName:
                                  ((row['profiles'] as Map?)?['full_name']
                                      as String?) ??
                                  'Siswa',
                              fileName:
                                  (row['file_path'] as String?)
                                      ?.split('/')
                                      .last ??
                                  'Jawaban teks',
                              answerText: row['answer_text'] as String? ?? '',
                              submissionFilePath: row['file_path'] as String?,
                              initialScore: row['score'] as num?,
                              initialFeedback: row['feedback'] as String? ?? '',
                              isLate: row['is_late'] as bool? ?? false,
                            ),
                          ),
                        );
                        if (mounted) setState(_reload);
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}
