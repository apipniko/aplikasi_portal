import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'submission_persistence.dart';
import 'grade_score.dart';
import 'assignment_input.dart';
import 'assignment_payload.dart';
import 'grade_submission_payload.dart';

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

  Future<Map<String, dynamic>?> _currentTerm() async {
    final rows = await _client
        .from('terms')
        .select(
          'id,period,starts_on,ends_on,academic_years!inner(name,is_current)',
        )
        .eq('academic_years.is_current', true)
        .order('starts_on');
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

  Future<String?> _studentClassroomId() async {
    final row = await _client
        .from('student_enrollments')
        .select('classroom_id')
        .eq('student_id', _userId)
        .isFilter('ended_at', null)
        .maybeSingle();
    return row?['classroom_id'] as String?;
  }

  Future<List<String>> _teacherClassroomIds() async {
    final assignments = await _client
        .from('teacher_assignments')
        .select('classroom_id')
        .eq('teacher_id', _userId);
    final homerooms = await _client
        .from('classrooms')
        .select('id')
        .eq('homeroom_teacher_id', _userId);
    return {
      ...assignments.map((row) => row['classroom_id'] as String),
      ...homerooms.map((row) => row['id'] as String),
    }.toList();
  }

  Future<List<Map<String, dynamic>>> teacherClassrooms() async {
    final rows = await _client
        .from('classrooms')
        .select('id,name,grade,section,school_year_id')
        .eq('homeroom_teacher_id', _userId);
    final classes = <String, Map<String, dynamic>>{
      for (final row in rows)
        row['id'] as String: Map<String, dynamic>.from(row),
    };
    final assignments = await _client
        .from('teacher_assignments')
        .select('classrooms(id,name,grade,section,school_year_id)')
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
        .order('enrolled_at');
    return rows.map((row) {
      final assignment = Map<String, dynamic>.from(row);
      final submissions = assignment['submissions'];
      if (submissions is List && submissions.isNotEmpty) {
        assignment['submissions'] = [
          Map<String, dynamic>.from(submissions.first as Map),
        ];
      }
      return assignment;
    }).toList();
  }

  Future<List<Map<String, dynamic>>> studentSchedule() async {
    final classroomId = await _studentClassroomId();
    if (classroomId == null) return [];
    final rows = await _client
        .from('schedule_entries')
        .select(
          'id,subject_name,weekday,starts_at,ends_at,rooms(name),teacher:profiles!schedule_entries_teacher_id_fkey(full_name)',
        )
        .eq('classroom_id', classroomId)
        .eq('term_id', await _currentTermId())
        .order('weekday')
        .order('starts_at');
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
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
        .select(
          'id,name,grade,section,homeroom_teacher:profiles!classrooms_homeroom_teacher_fk(full_name)',
        )
        .eq('id', classroomId)
        .maybeSingle();
    final term = await _currentTerm();
    return {
      'profile': profile,
      'classroom': classroom,
      'term': term,
      'homeroom_teacher': classroom != null
          ? classroom['homeroom_teacher']
          : null,
    };
  }

  Future<Map<String, dynamic>> studentDashboardSummary() async {
    final profile = await currentProfile();
    final schedule = await studentSchedule();
    final assignments = await studentAssignments();
    final grades = await studentGrades();
    final announcements = await this.announcements();
    final pendingAssignments = assignments.where((row) {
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
    final profile = await currentProfile();
    final classrooms = await teacherClassrooms();
    final schedule = await teacherSchedule();
    final materials = await teacherMaterials();
    final assignments = await teacherAssignments();
    final submissions = await teacherSubmissions();
    final pendingSubmissions = submissions
        .where((row) => row['status'] == 'terkirim')
        .toList();
    return {
      'profile': profile,
      'classrooms': classrooms,
      'schedule': schedule,
      'materials': materials,
      'assignments': assignments,
      'submissions': submissions,
      'pending_submissions': pendingSubmissions,
    };
  }

  Future<List<Map<String, dynamic>>> teacherSchedule() async {
    final classroomIds = await _teacherClassroomIds();
    if (classroomIds.isEmpty) return [];
    final rows = await _client
        .from('schedule_entries')
        .select(
          'id,classroom_id,subject_name,weekday,starts_at,ends_at,rooms(name),classrooms(name,grade,section)',
        )
        .inFilter('classroom_id', classroomIds)
        .eq('term_id', await _currentTermId())
        .order('weekday')
        .order('starts_at');
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> studentMaterials() async {
    final classroomId = await _studentClassroomId();
    if (classroomId == null) return [];
    final rows = await _client
        .from('materials')
        .select(
          'id,subject_name,title,description,file_path,published_at,created_at,teacher:profiles!materials_teacher_id_fkey(full_name)',
        )
        .eq('classroom_id', classroomId)
        .not('published_at', 'is', null)
        .order('published_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> teacherMaterials({
    String? classroomId,
  }) async {
    final query = _client
        .from('materials')
        .select(
          'id,classroom_id,subject_name,title,description,file_path,published_at,created_at',
        );
    final rows = classroomId == null
        ? await query.order('created_at', ascending: false)
        : await query
              .eq('classroom_id', classroomId)
              .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<String>> teacherSubjects() async {
    final materials = await teacherMaterials();
    final assignments = await teacherAssignments();
    final names = <String>{
      for (final row in materials)
        if ((row['subject_name'] as String? ?? '').trim().isNotEmpty)
          (row['subject_name'] as String).trim(),
      for (final row in assignments)
        if ((row['subject_name'] as String? ?? '').trim().isNotEmpty)
          (row['subject_name'] as String).trim(),
    }.toList()..sort();
    return ['Semua', ...names];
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
    await _client.from('materials').delete().eq('id', materialId);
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
    await _client
        .from('materials')
        .update({
          'published_at': publish
              ? DateTime.now().toUtc().toIso8601String()
              : null,
        })
        .eq('id', materialId);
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
          'id,subject_name,title,instructions,due_at,status,created_at,category,weight,allow_late,submissions(id,status,answer_text,file_path,submitted_at,score,feedback)',
        )
        .eq('classroom_id', classroomId)
        .eq('status', 'terbit')
        .order('due_at');
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> teacherAssignments({
    String? classroomId,
  }) async {
    final classroomIds = classroomId == null
        ? await _teacherClassroomIds()
        : [classroomId];
    if (classroomIds.isEmpty) return [];
    final rows = await _client
        .from('assignments')
        .select(
          'id,classroom_id,subject_name,title,category,weight,instructions,due_at,allow_late,status,created_at,submissions(id,student_id,status,answer_text,file_path,submitted_at,score,feedback,profiles!submissions_student_id_fkey(full_name,identity_number))',
        )
        .inFilter('classroom_id', classroomIds)
        .order('created_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> teacherSubmissions({
    String? classroomId,
    String? status,
  }) async {
    final assignments = await teacherAssignments(classroomId: classroomId);
    final results = <Map<String, dynamic>>[];
    for (final assignment in assignments) {
      final submissions = assignment['submissions'];
      if (submissions is! List) continue;
      for (final submission in submissions) {
        if (submission is! Map ||
            (status != null && submission['status'] != status)) {
          continue;
        }
        final submittedAt = DateTime.tryParse(
          submission['submitted_at']?.toString() ?? '',
        );
        final dueAt = DateTime.tryParse(assignment['due_at']?.toString() ?? '');
        results.add({
          ...Map<String, dynamic>.from(submission),
          'assignment_id': assignment['id'],
          'assignment_title': assignment['title'],
          'subject_name': assignment['subject_name'],
          'due_at': assignment['due_at'],
          'is_late':
              submittedAt != null &&
              dueAt != null &&
              submittedAt.isAfter(dueAt),
        });
      }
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
      'subject_name': subject,
      'title': title.trim(),
      'instructions': instructions.trim(),
      'category': category,
      'weight': weight,
      'allow_late': allowLate,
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
    await _client
        .from('assignments')
        .update(
          assignmentEditPayload(
            subject: subject,
            title: title,
            instructions: instructions,
            category: category,
            weight: weight,
            allowLate: allowLate,
            dueAt: dueAt,
            status: status,
          ),
        )
        .eq('id', assignmentId)
        .eq('classroom_id', classroomId)
        .eq('teacher_id', _userId);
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
        : () => _client
              .from('submissions')
              .update(payload)
              .eq('id', existing['id']);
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
    final submission = await _client
        .from('submissions')
        .select(
          'assignment_id,student_id,assignments!inner(classroom_id,term_id,subject_name,title)',
        )
        .eq('id', submissionId)
        .single();
    final assignment = submission['assignments'] as Map<String, dynamic>;
    await _client
        .from('submissions')
        .update(
          gradeSubmissionPayload(
            score: score,
            feedback: feedback,
            requestRevision: requestRevision,
          ),
        )
        .eq('id', submissionId);
    if (!requestRevision) {
      await _client.from('grades').upsert({
        'student_id': submission['student_id'],
        'teacher_id': _userId,
        'classroom_id': assignment['classroom_id'],
        'term_id': assignment['term_id'],
        'subject_name': assignment['subject_name'],
        'assessment_name': assignment['title'],
        'score': score,
        'published_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'student_id,term_id,subject_name,assessment_name');
    }
  }

  Future<List<Map<String, dynamic>>> studentGrades() async {
    final rows = await _client
        .from('grades')
        .select(
          'id,subject_name,assessment_name,score,published_at,terms(period,academic_years(name))',
        )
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
        .select(
          'id,student_id,subject_name,assessment_name,score,published_at,profiles!grades_student_id_fkey(full_name,identity_number)',
        )
        .eq('classroom_id', classroomId)
        .eq('term_id', termId);
    final rows = subject == null
        ? await query
        : await query.eq('subject_name', subject);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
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
          'id,title,body,audience_classroom_id,published_at,expires_at,profiles!announcements_author_id_fkey(full_name)',
        )
        .not('published_at', 'is', null)
        .or('expires_at.is.null,expires_at.gte.$now')
        .order('published_at', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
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
}
