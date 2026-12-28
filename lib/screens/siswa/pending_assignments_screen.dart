import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../../data/date_label.dart';
import '../../data/error_text.dart';
import '../../data/material_teacher_name.dart';
import '../../data/submission_format.dart';
import '../../data/portal_repository.dart';
import '../../data/submission_file.dart';
import '../../data/submission_status.dart';
import '../../data/submission_answer.dart';

const _page = Color(0xFFF7F8F5);
const _ink = Color(0xFF111C2D);
const _primary = Color(0xFF0D6E3F);
const _rose = Color(0xFFE11D48);

class PendingAssignmentsScreen extends StatefulWidget {
  const PendingAssignmentsScreen({
    super.key,
    this.title = 'Tugas',
    this.subject = 'Mata pelajaran',
    this.teacher = 'Guru pengampu',
    this.deadline = 'Tanpa tenggat',
    this.instructions = '',
    this.formats,
    this.assignmentId,
    this.dueAt,
    this.allowLate = false,
    this.submission,
    this.onSubmitted,
    this.readOnly = false,
  });

  /// Membuka baris dari `PortalRepository.studentAssignments`.
  factory PendingAssignmentsScreen.fromRow(
    Map<String, dynamic> row, {
    required Future<void> Function() onSubmitted,
  }) {
    final submissions = row['submissions'];
    final submission = submissions is List && submissions.isNotEmpty
        ? Map<String, dynamic>.from(submissions.first as Map)
        : null;
    final status = submission?['status'];
    return PendingAssignmentsScreen(
      assignmentId: row['id'] as String,
      title: row['title'] as String? ?? 'Tugas',
      subject: row['subject_name'] as String? ?? 'Mata pelajaran',
      teacher: materialTeacherName(row),
      deadline: dateTimeLabelOf(row['due_at']) ?? 'Tanpa tenggat',
      instructions: row['instructions'] as String? ?? '',
      formats: submissionFormatsOf(row),
      dueAt: DateTime.tryParse('${row['due_at']}'),
      allowLate: row['allow_late'] == true,
      submission: submission,
      onSubmitted: onSubmitted,
      readOnly:
          status == 'terkirim' ||
          status == 'dinilai' ||
          row['status'] == 'ditutup',
    );
  }

  final String title, subject, teacher, deadline, instructions;
  final Set<String>? formats;
  final String? assignmentId;
  final DateTime? dueAt;
  final bool allowLate;
  final Map<String, dynamic>? submission;
  final Future<void> Function()? onSubmitted;
  final bool readOnly;

  @override
  State<PendingAssignmentsScreen> createState() =>
      _PendingAssignmentsScreenState();
}

class _PendingAssignmentsScreenState extends State<PendingAssignmentsScreen> {
  final noteController = TextEditingController();
  bool savedDraft = false;
  PlatformFile? selectedFile;
  bool saving = false;

  late final formats = widget.formats ?? submissionFormats.keys.toSet();
  late final extensions = submissionExtensions(formats);

  @override
  void initState() {
    super.initState();
    noteController.text = widget.submission?['answer_text'] as String? ?? '';
  }

  @override
  void dispose() {
    noteController.dispose();
    super.dispose();
  }

  void _message(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _pickFile() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: extensions,
      );
      if (!mounted || files.isEmpty) return;
      final size = await files.first.length();
      if (!mounted) return;
      if (size != null && !isValidSubmissionFileSize(size)) {
        _message('Ukuran berkas maksimal 20 MB.');
        return;
      }
      setState(() => selectedFile = files.first);
    } catch (error) {
      if (mounted) _message('Berkas gagal dibuka: ${errorText(error)}');
    }
  }

  Future<void> _saveSubmission({required bool submit}) async {
    final assignmentId = widget.assignmentId;
    if (assignmentId == null) {
      _message('Tugas ini belum terhubung ke data backend.');
      return;
    }
    if (submit && !_canSubmitLate) {
      _message(
        'Tenggat tugas sudah lewat. Pengumpulan terlambat tidak diizinkan.',
      );
      return;
    }
    if ((noteController.text.trim().isEmpty || !formats.contains('teks')) &&
        selectedFile == null &&
        widget.submission?['file_path'] == null) {
      _message(
        formats.contains('teks')
            ? 'Tulis jawaban atau lampirkan berkas terlebih dahulu.'
            : 'Lampirkan berkas jawaban terlebih dahulu.',
      );
      return;
    }
    setState(() => saving = true);
    String? newFilePath;
    final hasSelectedFile = selectedFile != null;
    try {
      String? filePath = submissionFilePath(
        widget.submission?['file_path'] as String?,
        null,
      );
      final file = selectedFile;
      if (file != null) {
        final bytes = await file.readAsBytes();
        if (!isValidSubmissionFileSize(bytes.length)) {
          throw ArgumentError('Ukuran berkas harus 1–20 MiB.');
        }
        final extension = file.extension?.toLowerCase();
        newFilePath = await PortalRepository().uploadSubmissionFile(
          assignmentId: assignmentId,
          fileBytes: bytes,
          fileName: file.name,
          contentType: switch (extension) {
            'pdf' => 'application/pdf',
            'jpg' || 'jpeg' => 'image/jpeg',
            'png' => 'image/png',
            'mp3' => 'audio/mpeg',
            'm4a' => 'audio/mp4',
            'doc' => 'application/msword',
            'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
            _ => 'application/octet-stream',
          },
        );
        filePath = newFilePath;
      }
      await PortalRepository().submitAssignment(
        assignmentId: assignmentId,
        answer: noteController.text,
        filePath: filePath,
        submit: submit,
      );
      if (!mounted) return;
      setState(() => savedDraft = !submit);
      _message(
        submit ? 'Jawaban berhasil dikirim.' : 'Draf jawaban tersimpan.',
      );
    } catch (error) {
      if (mounted) {
        setState(() => selectedFile = null);
        _message(
          hasSelectedFile && newFilePath == null
              ? 'Berkas gagal diunggah; pilih ulang lalu coba lagi.'
              : 'Jawaban belum tersimpan: ${errorText(error)}',
        );
      }
      return;
    } finally {
      if (mounted) setState(() => saving = false);
    }
    if (!mounted) return;
    try {
      await widget.onSubmitted?.call();
    } catch (_) {
      if (mounted) {
        _message('Jawaban tersimpan, tetapi daftar belum diperbarui.');
      }
    }
    if (submit && mounted) Navigator.of(context).pop(true);
  }

  // Revisi yang diminta guru tetap boleh dikirim setelah tenggat.
  bool get _canSubmitLate =>
      widget.submission?['status'] == 'perlu_revisi' ||
      widget.allowLate ||
      widget.dueAt == null ||
      !DateTime.now().isAfter(widget.dueAt!);

  @override
  Widget build(BuildContext context) {
    if (!PortalRepository.hasActiveSession || widget.assignmentId == null) {
      return const Scaffold(
        body: Center(
          child: Text('Pilih tugas yang diterbitkan guru terlebih dahulu.'),
        ),
      );
    }
    return Scaffold(
      backgroundColor: _page,
      appBar: AppBar(
        title: Text(widget.readOnly ? 'Detail Tugas' : 'Kerjakan Tugas'),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              children: [
                _TaskDescriptionCard(
                  title: widget.title,
                  subject: widget.subject,
                  teacher: widget.teacher,
                  deadline: widget.deadline,
                  instructions: widget.instructions,
                ),
                if (widget.submission != null) ...[
                  const SizedBox(height: 12),
                  _SubmissionStatusCard(submission: widget.submission!),
                ],
                const SizedBox(height: 12),
                if (!widget.readOnly && _canSubmitLate)
                  _SubmissionCard(
                    extensions: extensions,
                    acceptsText: formats.contains('teks'),
                    noteController: noteController,
                    onSelectFile: _pickFile,
                    selectedFileName: selectedFile?.name,
                    onSubmit: () => _saveSubmission(submit: true),
                    onSaveDraft: () => _saveSubmission(submit: false),
                    saving: saving,
                    savedDraft: savedDraft,
                  ),
                if (!widget.readOnly && !_canSubmitLate)
                  const Card(
                    child: ListTile(
                      leading: Icon(Icons.lock_clock, color: _rose),
                      title: Text('Tenggat pengumpulan sudah lewat'),
                      subtitle: Text(
                        'Guru tidak mengizinkan pengumpulan terlambat.',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SubmissionStatusCard extends StatelessWidget {
  const _SubmissionStatusCard({required this.submission});
  final Map<String, dynamic> submission;

  @override
  Widget build(BuildContext context) {
    final status = submission['status'] as String? ?? 'draf';
    final title = submissionStatusLabel(status);
    final color = status == 'perlu_revisi' ? const Color(0xFFB45309) : _primary;
    final feedback = submission['feedback'] as String? ?? '';
    final answer = submission['answer_text'] as String? ?? '';
    final score = submission['score'];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.assignment_turned_in_outlined, color: color, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(color: color, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          if (score != null) ...[
            const SizedBox(height: 8),
            Text(
              'Nilai: $score / 100',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
          if (feedback.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Umpan balik guru',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 3),
            Text(feedback),
          ],
          if (answer.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            const Text(
              'Jawaban sebelumnya',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 3),
            Text(answer),
          ],
          if (status == 'perlu_revisi') ...[
            const SizedBox(height: 8),
            const Text(
              'Perbarui jawaban di bawah, lalu kirim kembali untuk dinilai.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ],
        ],
      ),
    );
  }
}

BoxDecoration get _cardDecoration => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(14),
  boxShadow: const [
    BoxShadow(color: Color(0x0D000000), blurRadius: 8, offset: Offset(0, 2)),
  ],
);

class _TaskDescriptionCard extends StatelessWidget {
  const _TaskDescriptionCard({
    required this.title,
    required this.subject,
    required this.teacher,
    required this.deadline,
    required this.instructions,
  });

  final String title, subject, teacher, deadline, instructions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration.copyWith(
        border: const Border(left: BorderSide(color: _primary, width: 6)),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5EE),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.menu_book, size: 14, color: _primary),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            subject,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _primary,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    teacher,
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.black54, fontSize: 10),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Text(
              title,
              style: const TextStyle(
                color: _ink,
                fontSize: 17,
                height: 1.3,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.timer, size: 16, color: Color(0xFF855300)),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'Tenggat: $deadline',
                      style: const TextStyle(
                        color: Color(0xFF855300),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            const SizedBox(height: 9),
            Text.rich(
              TextSpan(
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 12,
                  height: 1.5,
                ),
                children: [
                  const TextSpan(
                    text: 'Instruksi Pengerjaan: ',
                    style: TextStyle(color: _ink, fontWeight: FontWeight.w900),
                  ),
                  TextSpan(text: instructions),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubmissionCard extends StatelessWidget {
  const _SubmissionCard({
    required this.extensions,
    required this.acceptsText,
    required this.noteController,
    required this.onSelectFile,
    required this.onSubmit,
    required this.onSaveDraft,
    required this.savedDraft,
    this.selectedFileName,
    required this.saving,
  });

  final List<String> extensions;
  final bool acceptsText, savedDraft;
  final String? selectedFileName;
  final bool saving;
  final TextEditingController noteController;
  final VoidCallback onSelectFile;
  final VoidCallback onSubmit, onSaveDraft;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Lembar Pengumpulan Tugas',
            style: TextStyle(
              color: _ink,
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 12),
          if (extensions.isNotEmpty)
            InkWell(
              onTap: onSelectFile,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 20,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F8F5),
                  border: Border.all(
                    color: const Color(0xFFBEC9BE),
                    width: 1.5,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE8F5EE),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        selectedFileName != null
                            ? Icons.description
                            : Icons.cloud_upload,
                        size: 24,
                        color: _primary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      selectedFileName ?? 'Ketuk untuk unggah berkas',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${extensions.map((item) => item.toUpperCase()).join(', ')} (maks. 20 MB)',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 14),
          Text(
            acceptsText ? 'Jawaban teks' : 'Catatan untuk guru (opsional)',
            style: const TextStyle(
              color: _ink,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 5),
          TextField(
            controller: noteController,
            minLines: 2,
            maxLines: 8,
            style: const TextStyle(color: _ink, fontSize: 12),
            decoration: InputDecoration(
              hintText: acceptsText
                  ? 'Tulis jawabanmu di sini...'
                  : 'Tulis catatan bila perlu...',
              hintStyle: const TextStyle(color: Colors.black38, fontSize: 11),
              filled: true,
              fillColor: const Color(0xFFF7F8F5),
              contentPadding: const EdgeInsets.all(12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(9),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: saving ? null : onSubmit,
              style: FilledButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              icon: const Icon(Icons.send, size: 20),
              label: Text(
                saving
                    ? 'Menyimpan jawaban...'
                    : 'Kirim Jawaban Tugas Sekarang',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton.icon(
              onPressed: saving ? null : onSaveDraft,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDEE8FF),
                foregroundColor: _ink,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              icon: Icon(savedDraft ? Icons.bookmark_added : Icons.bookmark),
              label: Text(savedDraft ? 'Draf Tersimpan' : 'Simpan Draf'),
            ),
          ),
        ],
      ),
    );
  }
}
