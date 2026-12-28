import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'submission_persistence.dart';
import 'grade_score.dart';
import 'assignment_input.dart';
import 'assignment_payload.dart';

class PortalException implements Exception {
  const PortalException(this.message);
  final String message;
  @override
  String toString() => message;
}

Map<String, List<String>> subjectsByClassroom(
  Iterable<Map<String, dynamic>> rows,
) {
  final result = <String, List<String>>{};
  for (final row in rows) {
    final name = (row['subject_name'] as String).trim();
    if (name.isEmpty || name.toLowerCase() == 'istirahat') continue;
    final names = result.putIfAbsent(row['classroom_id'] as String, () => []);
    if (!names.any((item) => item.toLowerCase() == name.toLowerCase())) {
      names.add(name);
    }
  }
  for (final names in result.values) {
    names.sort();
  }
  return result;
}

/// Supabase data access for authenticated student and teacher sessions.
/// Database RLS policies remain the authority for every query and mutation.
class PortalRepository {
  PortalRepository([SupabaseClient? client])
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  static bool get hasActiveSession {
    try {
      return Supabase.instance.client.auth.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('Sesi pengguna sudah berakhir.');
    return id;
  }

  Future<Map<String, dynamic>> currentProfile() async {
    final row = await _client
        .from('profiles')
        .select('id,full_name,identity_number,role,status,assignment_label')
        .eq('id', _userId)
        .single();
    return Map<String, dynamic>.from(row);
  }

  /// RLS menolak perubahan dengan mengembalikan nol baris, bukan galat.
  static void _requireChanged(List<dynamic> rows, String message) {
    if (rows.isEmpty) throw PortalException(message);
  }

  /// Memastikan sandi lama benar, lalu menyimpan sandi baru.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final profile = await currentProfile();
    final FunctionResponse response;
    try {
      response = await _client.functions.invoke(
        'identity-sign-in',
        body: {
          'identity_number': profile['identity_number'],
          'password': currentPassword,
        },
      );
    } on FunctionException catch (error) {
      if (error.status == 401) {
        throw const PortalException('Sandi saat ini salah.');
      }
      final details = error.details;
      throw PortalException(
        details is Map && details['error'] is String
            ? details['error'] as String
            : 'Sandi belum dapat diubah. Coba lagi.',
      );
    }
    final data = Map<String, dynamic>.from(response.data as Map);
    await _client.auth.setSession(data['refresh_token'] as String);
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  /// Nama guru di kelas yang dapat diakses pengguna, menurut ID profil.
  Future<Map<String, String>> _teacherNames() async {
    try {
      final rows = await _client.rpc('class_teacher_directory') as List;
      return {
        for (final row in rows.cast<Map>())
          row['id'] as String: row['full_name'] as String,
      };
    } on PostgrestException {
      return const {};
    }
  }

  static Map<String, dynamic>? _teacher(
    Map<String, String> names,
    Object? teacherId,
  ) => names[teacherId] == null ? null : {'full_name': names[teacherId]};

  Future<Map<String, dynamic>?> _currentTerm() async {
    final rows = await _client
        .from('terms')
        .select(
          'id,period,starts_on,ends_on,academic_years!inner(name,is_current)',
        )
        .eq('academic_years.is_current', true)
        .order('starts_on', ascending: true);
    if (rows.isEmpty) return null;

    final now = DateTime.now();
    for (final raw in rows) {
      final row = Map<String, dynamic>.from(raw);
      final start = DateTime.tryParse(row['starts_on']?.toString() ?? '');
      final end = DateTime.tryParse(row['ends_on']?.toString() ?? '');
      if (start != null &&
          end != null &&
          !now.isBefore(DateTime(start.year, start.month, start.day)) &&
          !now.isAfter(DateTime(end.year, end.month, end.day, 23, 59, 59))) {
        return row;
      }
    }

    final undatedRows = rows
        .map((row) => Map<String, dynamic>.from(row))
        .where((row) => row['starts_on'] == null || row['ends_on'] == null)
        .toList();
    if (undatedRows.length == 1) return undatedRows.single;
    if (undatedRows.length > 1) {
      final expectedPeriod = now.month >= 7 ? 'ganjil' : 'genap';
      for (final row in undatedRows) {
        if (row['period']?.toString().toLowerCase() == expectedPeriod) {
          return row;
        }
      }
    }

    return null;
  }

  Future<String> _currentTermId() async {
    final row = await _currentTerm();
    if (row == null) {
      throw const PostgrestException(
        message: 'Semester aktif belum disiapkan dengan tanggal mulai dan selesai yang sesuai.',
      );
    }
    return row['id'] as String;
  }

  Future<String> currentTermId() => _currentTermId();

  Future<Map<String, dynamic>?> currentTerm() => _currentTerm();

  Future<String?> _studentClassroomId() async {
    final row = await _client
        .from('student_enrollments')
        .select('classroom_id')
        .eq('student_id', _userId)
        .isFilter('ended_at', null)
        .maybeSingle();
    return row?['classroom_id'] as String?;
  }

  Future<Map<String, dynamic>> teacherProfile() async {
    final (profile, classrooms, term) = await (
      currentProfile(),
      teacherClassrooms(),
      _currentTerm(),
    ).wait;
    return {'profile': profile, 'classrooms': classrooms, 'term': term};
  }

  Future<List<Map<String, dynamic>>> teacherClassrooms() async {
    final rows = await _client
        .from('classrooms')
        .select('id,name,grade,section,school_year_id,homeroom_teacher_id')
        .eq('homeroom_teacher_id', _userId);
    final classes = <String, Map<String, dynamic>>{
      for (final row in rows)
        row['id'] as String: Map<String, dynamic>.from(row),
    };
    final assignments = await _client
        .from('teacher_assignments')
        .select(
          'classrooms(id,name,grade,section,school_year_id,homeroom_teacher_id)',
        )
        .eq('teacher_id', _userId);
    for (final row in assignments) {
      final classroom = row['classrooms'];
      if (classroom is Map && classroom['id'] != null) {
        final item = Map<String, dynamic>.from(classroom);
        classes[item['id'] as String] = item;
      }
    }
    return classes.values.toList();
  }

  Future<List<Map<String, dynamic>>> classRoster(String classroomId) async {
    final rows = await _client
        .from('student_enrollments')
        .select(
          'student_id,profiles!student_enrollments_student_id_fkey(full_name,identity_number)',
        )
        .eq('classroom_id', classroomId)
        .isFilter('ended_at', null)
        .order('enrolled_at', ascending: true);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> studentSchedule() async {
    final classroomId = await _studentClassroomId();
    if (classroomId == null) return [];
    final rows = await _client
        .from('schedule_entries')
        .select(
          'id,subject_name,weekday,starts_at,ends_at,teacher_id,rooms(name)',
        )
        .eq('classroom_id', classroomId)
        .eq('term_id', await _currentTermId())
        .order('weekday', ascending: true)
        .order('starts_at', ascending: true);
    final names = await _teacherNames();
    return [
      for (final row in rows)
        {...row, 'teacher': _teacher(names, row['teacher_id'])},
    ];
  }

  Future<Map<String, dynamic>> studentScheduleContext() async {
    final profile = await currentProfile();
    final classroomId = await _studentClassroomId();
    if (classroomId == null) {
      return {
        'profile': profile,
        'classroom': null,
        'term': null,
        'homeroom_teacher': null,
      };
    }
    final classroom = await _client
        .from('classrooms')
        .select('id,name,grade,section,homeroom_teacher_id')
        .eq('id', classroomId)
        .maybeSingle();
    final term = await _currentTerm();
    return {
      'profile': profile,
      'classroom': classroom,
      'term': term,
      'homeroom_teacher': _teacher(
        await _teacherNames(),
        classroom?['homeroom_teacher_id'],
      ),
    };
  }

  Future<Map<String, dynamic>> studentDashboardSummary() async {
    final (profile, schedule, assignments, grades, announcements) = await (
      currentProfile(),
      studentSchedule(),
      studentAssignments(),
      studentGrades(),
      this.announcements(),
    ).wait;
    final pendingAssignments = assignments.where((row) {
      if (row['status'] != 'terbit') return false;
      final submissions = row['submissions'];
      if (submissions is! List || submissions.isEmpty) return true;
      final status = (submissions.first as Map)['status'];
      return status != 'terkirim' && status != 'dinilai';
    }).toList();
    return {
      'profile': profile,
      'schedule': schedule,
      'assignments': assignments,
      'pending_assignments': pendingAssignments,
      'grades': grades,
      'announcements': announcements,
    };
  }

  Future<Map<String, dynamic>> teacherDashboardSummary() async {
    final (
      profile,
      classrooms,
      schedule,
      materials,
      assignments,
      submissions,
    ) = await (
      currentProfile(),
      teacherClassrooms(),
      teacherSchedule(),
      teacherMaterials(),
      teacherAssignments(),
      teacherSubmissions(status: 'terkirim'),
    ).wait;
    return {
      'profile': profile,
      'classrooms': classrooms,
      'schedule': schedule,
      'materials': materials,
      'assignments': assignments,
      'pending_submissions': submissions,
    };
  }

  Future<List<Map<String, dynamic>>> teacherSchedule() async {
    final rows = await _client
        .from('schedule_entries')
        .select(
          'id,classroom_id,subject_name,weekday,starts_at,ends_at,rooms(name),classrooms(name,grade,section)',
        )
        .eq('teacher_id', _userId)
        .eq('term_id', await _currentTermId())
        .order('weekday', ascending: true)
        .order('starts_at', ascending: true);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> studentMaterials() async {
    final classroomId = await _studentClassroomId();
    if (classroomId == null) return [];
    final rows = await _client
        .from('materials')
        .select(
          'id,subject_name,title,description,file_path,published_at,created_at,teacher_id',
        )
        .eq('classroom_id', classroomId)
        .not('published_at', 'is', null)
        .order('published_at', ascending: false);
    final names = await _teacherNames();
    return [
      for (final row in rows)
        {...row, 'teacher': _teacher(names, row['teacher_id'])},
    ];
  }

  Future<List<Map<String, dynamic>>> teacherMaterials({
    String? classroomId,
  }) async {
    final query = _client
        .from('materials')
        .select(
          'id,classroom_id,subject_name,title,description,file_path,published_at,created_at',
        )
        .eq('teacher_id', _userId);
    final rows = classroomId == null
        ? await query.order('created_at', ascending: false)
        : await query
              .eq('classroom_id', classroomId)
              .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  /// Mapel yang boleh diajar, per rombel. Wali kelas mendapat semua mapel yang
  /// terjadwal di rombelnya karena memegang seluruh mapel.
  Future<Map<String, List<String>>> teachingSubjects() async {
    final (assigned, homerooms) = await (
      _client
          .from('teacher_assignments')
          .select('classroom_id,subject_name')
          .eq('teacher_id', _userId),
      _client
          .from('classrooms')
          .select('id')
          .eq('homeroom_teacher_id', _userId),
    ).wait;
    final homeroomIds = [for (final row in homerooms) row['id'] as String];
    final scheduled = homeroomIds.isEmpty
        ? const <Map<String, dynamic>>[]
        : await _client
              .from('schedule_entries')
              .select('classroom_id,subject_name')
              .inFilter('classroom_id', homeroomIds);
    return subjectsByClassroom([...assigned, ...scheduled]);
  }

  Future<void> createMaterial({
    required String classroomId,
    required String subject,
    required String title,
    required String description,
    required Uint8List fileBytes,
    required String fileName,
    required String contentType,
    bool publish = true,
  }) async {
    if (fileBytes.length > 25 * 1024 * 1024) {
      throw ArgumentError('Ukuran berkas maksimal 25 MB.');
    }
    final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final filePath =
        '$classroomId/$_userId/${DateTime.now().microsecondsSinceEpoch}_$safeName';
    final storage = _client.storage.from('portal-materials');
    await storage.uploadBinary(
      filePath,
      fileBytes,
      fileOptions: FileOptions(
        cacheControl: '3600',
        upsert: false,
        contentType: contentType,
      ),
    );
    try {
      await _client.from('materials').insert({
        'teacher_id': _userId,
        'classroom_id': classroomId,
        'subject_name': subject,
        'title': title.trim(),
        'description': description.trim(),
        'file_path': filePath,
        'published_at': publish
            ? DateTime.now().toUtc().toIso8601String()
            : null,
      });
    } catch (_) {
      await storage.remove([filePath]);
      rethrow;
    }
  }

  Future<String> signedMaterialUrl(String filePath) async {
    return _client.storage
        .from('portal-materials')
        .createSignedUrl(filePath, 60 * 60);
  }

  Future<void> deleteMaterial({
    required String materialId,
    String? filePath,
  }) async {
    _requireChanged(
      await _client
          .from('materials')
          .delete()
          .eq('id', materialId)
          .select('id'),
      'Materi tidak ditemukan atau bukan milik Anda.',
    );
    if (filePath != null && filePath.isNotEmpty) {
      try {
        await _client.storage.from('portal-materials').remove([filePath]);
      } catch (_) {
        // A failed storage cleanup must not reverse the database deletion.
      }
    }
  }

  Future<void> setMaterialPublished({
    required String materialId,
    required bool publish,
  }) async {
    _requireChanged(
      await _client
          .from('materials')
          .update({
            'published_at': publish
                ? DateTime.now().toUtc().toIso8601String()
                : null,
          })
          .eq('id', materialId)
          .select('id'),
      'Materi tidak ditemukan atau bukan milik Anda.',
    );
  }

  Future<String> signedSubmissionUrl(String filePath) async {
    return _client.storage
        .from('portal-submissions')
        .createSignedUrl(filePath, 60 * 60);
  }

  Future<String> uploadSubmissionFile({
    required String assignmentId,
    required Uint8List fileBytes,
    required String fileName,
    required String contentType,
  }) async {
    if (fileBytes.length > 20 * 1024 * 1024) {
      throw ArgumentError('Ukuran berkas maksimal 20 MB.');
    }
    final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final filePath =
        '$assignmentId/$_userId/${DateTime.now().microsecondsSinceEpoch}_$safeName';
    await _client.storage
        .from('portal-submissions')
        .uploadBinary(
          filePath,
          fileBytes,
          fileOptions: FileOptions(
            cacheControl: '3600',
            upsert: false,
            contentType: contentType,
          ),
        );
    return filePath;
  }

  Future<List<Map<String, dynamic>>> studentAssignments() async {
    final classroomId = await _studentClassroomId();
    if (classroomId == null) return [];
    final rows = await _client
        .from('assignments')
        .select(
          '*,submissions(id,status,answer_text,file_path,submitted_at,score,feedback)',
        )
        .eq('classroom_id', classroomId)
        .inFilter('status', ['terbit', 'ditutup'])
        .order('due_at', ascending: true);
    final names = await _teacherNames();
    return [
      for (final row in rows)
        // Tugas tertutup hanya berguna bagi siswa yang pernah mengumpulkannya.
        if (row['status'] == 'terbit' ||
            (row['submissions'] as List).isNotEmpty)
          {...row, 'teacher': _teacher(names, row['teacher_id'])},
    ];
  }

  Future<List<Map<String, dynamic>>> teacherAssignments({
    String? classroomId,
  }) async {
    final query = _client
        .from('assignments')
        .select('*,classrooms(grade,section)')
        .eq('teacher_id', _userId);
    final rows =
        await (classroomId == null
                ? query
                : query.eq('classroom_id', classroomId))
            .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  /// Kiriman pada tugas buatan sendiri dan pada mapel yang sedang diampu.
  Future<List<Map<String, dynamic>>> teacherSubmissions({
    String? classroomId,
    String? status,
  }) async {
    var query = _client
        .from('submissions')
        .select(
          'id,assignment_id,student_id,status,answer_text,file_path,submitted_at,score,feedback,profiles!submissions_student_id_fkey(full_name,identity_number),assignments!inner(title,subject_name,due_at,classroom_id,teacher_id,classrooms(grade,section))',
        )
        .neq('status', 'draf');
    if (status != null) query = query.eq('status', status);
    if (classroomId != null) {
      query = query.eq('assignments.classroom_id', classroomId);
    }
    final (rows, assigned) = await (
      query.order('submitted_at', ascending: false),
      _client
          .from('teacher_assignments')
          .select('classroom_id,subject_name')
          .eq('teacher_id', _userId),
    ).wait;
    final subjects = subjectsByClassroom(assigned);
    final results = <Map<String, dynamic>>[];
    for (final row in rows) {
      final assignment = Map<String, dynamic>.from(row['assignments'] as Map);
      final subject = assignment['subject_name'] as String;
      final teachesSubject = (subjects[assignment['classroom_id']] ?? const [])
          .any((name) => name.toLowerCase() == subject.trim().toLowerCase());
      if (assignment['teacher_id'] != _userId && !teachesSubject) continue;
      final submittedAt = DateTime.tryParse('${row['submitted_at']}');
      final dueAt = DateTime.tryParse('${assignment['due_at']}');
      results.add({
        ...row,
        'assignment_title': assignment['title'],
        'subject_name': subject,
        'classroom': assignment['classrooms'],
        'due_at': assignment['due_at'],
        'is_late':
            submittedAt != null && dueAt != null && submittedAt.isAfter(dueAt),
      });
    }
    return results;
  }

  Future<void> createAssignment({
    required String classroomId,
    required String subject,
    required String title,
    required String instructions,
    required String category,
    required int weight,
    required bool allowLate,
    required Set<String> formats,
    DateTime? dueAt,
    bool publish = true,
  }) async {
    if (!isValidAssignmentInput(
      subject: subject,
      title: title,
      instructions: instructions,
      weight: weight,
    )) {
      throw ArgumentError(
        'Mapel, judul, petunjuk, dan bobot 0–100 wajib valid.',
      );
    }
    final termId = await _currentTermId();
    await _client.from('assignments').insert({
      'teacher_id': _userId,
      'classroom_id': classroomId,
      'term_id': termId,
      'subject_name': subject.trim(),
      'title': title.trim(),
      'instructions': instructions.trim(),
      'category': category,
      'weight': weight,
      'allow_late': allowLate,
      'submission_formats': formats.toList(),
      'due_at': dueAt?.toUtc().toIso8601String(),
      'status': publish ? 'terbit' : 'draft',
    });
  }

  Future<void> updateAssignment({
    required String assignmentId,
    required String classroomId,
    required String subject,
    required String title,
    required String instructions,
    required String category,
    required int weight,
    required bool allowLate,
    required Set<String> formats,
    DateTime? dueAt,
    required String status,
  }) async {
    if (!isValidAssignmentInput(
      subject: subject,
      title: title,
      instructions: instructions,
      weight: weight,
    )) {
      throw ArgumentError(
        'Mapel, judul, petunjuk, dan bobot 0–100 wajib valid.',
      );
    }
    if (!const {'draft', 'terbit', 'ditutup'}.contains(status)) {
      throw ArgumentError.value(status, 'status', 'Status tugas tidak valid.');
    }
    _requireChanged(
      await _client
          .from('assignments')
          .update({
            ...assignmentEditPayload(
              subject: subject,
              title: title,
              instructions: instructions,
              category: category,
              weight: weight,
              allowLate: allowLate,
              dueAt: dueAt,
              status: status,
            ),
            'submission_formats': formats.toList(),
          })
          .eq('id', assignmentId)
          .eq('classroom_id', classroomId)
          .eq('teacher_id', _userId)
          .select('id'),
      'Tugas tidak ditemukan atau bukan milik Anda.',
    );
  }

  Future<void> setAssignmentStatus({
    required String assignmentId,
    required String status,
  }) async {
    _requireChanged(
      await _client
          .from('assignments')
          .update({'status': status})
          .eq('id', assignmentId)
          .eq('teacher_id', _userId)
          .select('id'),
      'Tugas tidak ditemukan atau bukan milik Anda.',
    );
  }

  Future<void> deleteAssignment(String assignmentId) async {
    _requireChanged(
      await _client
          .from('assignments')
          .delete()
          .eq('id', assignmentId)
          .eq('teacher_id', _userId)
          .select('id'),
      'Tugas yang sudah memiliki kiriman tidak dapat dihapus. Tutup saja tugasnya.',
    );
  }

  Future<void> submitAssignment({
    required String assignmentId,
    required String answer,
    String? filePath,
    bool submit = true,
  }) async {
    final existing = await _client
        .from('submissions')
        .select('id,status,file_path')
        .eq('assignment_id', assignmentId)
        .eq('student_id', _userId)
        .maybeSingle();
    final oldFilePath = existing?['file_path'] as String?;
    final oldStatus = existing?['status'] as String?;
    final now = DateTime.now().toUtc().toIso8601String();
    final payload = {
      'assignment_id': assignmentId,
      'student_id': _userId,
      'answer_text': answer.trim(),
      'file_path': filePath,
      // The database keeps revision requests in this state until resubmitted.
      'status': submit
          ? 'terkirim'
          : oldStatus == 'perlu_revisi'
          ? 'perlu_revisi'
          : 'draf',
      'submitted_at': submit ? now : null,
    };
    final save = existing == null
        ? () => _client.from('submissions').insert(payload)
        : () async => _requireChanged(
            await _client
                .from('submissions')
                .update(payload)
                .eq('id', existing['id'] as String)
                .select('id'),
            'Jawaban sudah dikirim dan tidak dapat diubah.',
          );
    await persistSubmission(
      save: save,
      rollbackUpload: filePath != null && filePath != oldFilePath
          ? () async {
              await _client.storage.from('portal-submissions').remove([
                filePath,
              ]);
            }
          : null,
    );
    if (oldFilePath != null && oldFilePath != filePath) {
      try {
        await _client.storage.from('portal-submissions').remove([oldFilePath]);
      } catch (_) {
        // Keep a successful submission successful if orphan cleanup fails.
      }
    }
  }

  Future<void> gradeSubmission({
    required String submissionId,
    required num score,
    required String feedback,
    bool requestRevision = false,
  }) async {
    if (!requestRevision && !isValidGradeScore(score)) {
      throw ArgumentError.value(
        score,
        'score',
        'Nilai harus antara 0 dan 100.',
      );
    }
    if (requestRevision && feedback.trim().isEmpty) {
      throw ArgumentError('Berikan catatan yang perlu diperbaiki siswa.');
    }
    await _client.rpc(
      'grade_submission',
      params: {
        'p_submission_id': submissionId,
        'p_score': requestRevision ? null : score,
        'p_feedback': feedback.trim(),
        'p_request_revision': requestRevision,
      },
    );
  }

  Future<List<Map<String, dynamic>>> studentGrades() async {
    final rows = await _client
        .from('grades')
        .select('*,terms(period,academic_years(name))')
        .eq('student_id', _userId)
        .not('published_at', 'is', null)
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> teacherGrades({
    required String classroomId,
    required String termId,
    String? subject,
  }) async {
    final query = _client
        .from('grades')
        .select('*,profiles!grades_student_id_fkey(full_name,identity_number)')
        .eq('classroom_id', classroomId)
        .eq('term_id', termId);
    final rows = subject == null
        ? await query.order('created_at', ascending: true)
        : await query
              .ilike('subject_name', _exactPattern(subject))
              .order('created_at', ascending: true);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  static String _exactPattern(String value) =>
      value.replaceAllMapped(RegExp(r'[\\%_]'), (match) => '\\${match[0]}');

  Future<void> updateGradeScore({
    required String gradeId,
    required num score,
  }) async {
    if (!isValidGradeScore(score)) {
      throw ArgumentError.value(
        score,
        'score',
        'Nilai harus antara 0 dan 100.',
      );
    }
    final grade = await _client
        .from('grades')
        .select('student_id,assignment_id')
        .eq('id', gradeId)
        .maybeSingle();
    if (grade != null && grade['assignment_id'] != null) {
      final submission = await _client
          .from('submissions')
          .select('id,feedback')
          .eq('assignment_id', grade['assignment_id'] as String)
          .eq('student_id', grade['student_id'] as String)
          .eq('status', 'dinilai')
          .maybeSingle();
      // Nilai dari kiriman tugas dikoreksi di dua tempat sekaligus agar
      // halaman Nilai dan Detail Tugas siswa selalu sama.
      if (submission != null) {
        await _client.rpc(
          'grade_submission',
          params: {
            'p_submission_id': submission['id'],
            'p_score': score,
            'p_feedback': submission['feedback'] ?? '',
          },
        );
        return;
      }
    }
    _requireChanged(
      await _client
          .from('grades')
          .update({
            'score': score,
            'teacher_id': _userId,
            'published_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', gradeId)
          .select('id'),
      'Nilai tidak ditemukan atau bukan mapel Anda.',
    );
  }

  Future<void> saveGrade({
    required String studentId,
    required String classroomId,
    required String termId,
    required String subject,
    required String assessment,
    required num score,
    bool publish = false,
  }) async {
    if (!isValidGradeScore(score)) {
      throw ArgumentError.value(
        score,
        'score',
        'Nilai harus antara 0 dan 100.',
      );
    }
    await _client.from('grades').upsert({
      'student_id': studentId,
      'teacher_id': _userId,
      'classroom_id': classroomId,
      'term_id': termId,
      'subject_name': subject,
      'assessment_name': assessment,
      'score': score,
      'published_at': publish ? DateTime.now().toUtc().toIso8601String() : null,
    }, onConflict: 'student_id,term_id,subject_name,assessment_name');
  }

  Future<List<Map<String, dynamic>>> announcements() async {
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = await _client
        .from('announcements')
        .select(
          'id,title,body,audience_classroom_id,published_at,expires_at,author_id',
        )
        .not('published_at', 'is', null)
        .or('expires_at.is.null,expires_at.gte.$now')
        .order('published_at', ascending: false);
    final names = await _teacherNames();
    return [
      for (final row in rows)
        {...row, 'profiles': _teacher(names, row['author_id'])},
    ];
  }

  Future<void> publishAnnouncement({
    required String title,
    required String body,
    required String classroomId,
    DateTime? expiresAt,
  }) async {
    await _client.from('announcements').insert({
      'author_id': _userId,
      'title': title.trim(),
      'body': body.trim(),
      'audience_classroom_id': classroomId,
      'published_at': DateTime.now().toUtc().toIso8601String(),
      'expires_at': expiresAt?.toUtc().toIso8601String(),
    });
  }

  Future<List<Map<String, dynamic>>> ownAnnouncements() async {
    final rows = await _client
        .from('announcements')
        .select(
          'id,title,body,audience_classroom_id,published_at,expires_at,classrooms(grade,section)',
        )
        .eq('author_id', _userId)
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> updateAnnouncement({
    required String announcementId,
    required String title,
    required String body,
    required String classroomId,
    DateTime? expiresAt,
  }) async {
    _requireChanged(
      await _client
          .from('announcements')
          .update({
            'title': title.trim(),
            'body': body.trim(),
            'audience_classroom_id': classroomId,
            'expires_at': expiresAt?.toUtc().toIso8601String(),
          })
          .eq('id', announcementId)
          .select('id'),
      'Pengumuman tidak ditemukan atau bukan milik Anda.',
    );
  }

  Future<void> deleteAnnouncement(String announcementId) async {
    _requireChanged(
      await _client
          .from('announcements')
          .delete()
          .eq('id', announcementId)
          .select('id'),
      'Pengumuman tidak ditemukan atau bukan milik Anda.',
    );
  }
}
