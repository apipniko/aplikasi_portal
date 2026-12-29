import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/date_label.dart';
import '../../data/error_text.dart';
import '../../data/score_summary.dart';
import '../../widgets/open_file.dart';
import '../../data/portal_repository.dart';

const _green = Color(0xFF0D6E3F);
const _ink = Color(0xFF111C2D);
const _muted = Color(0xFF64748B);
const _surface = Color(0xFFF7F8F5);

class GradeSubmissionScreen extends StatefulWidget {
  /// Membuka baris dari `PortalRepository.teacherSubmissions`.
  factory GradeSubmissionScreen.fromRow(Map<String, dynamic> row) {
    final profile = row['profiles'] as Map?;
    final classroom = row['classroom'] as Map?;
    final filePath = row['file_path'] as String?;
    return GradeSubmissionScreen(
      submissionId: row['id'] as String,
      studentName: profile?['full_name'] as String? ?? 'Siswa',
      identityNumber: profile?['identity_number'] as String?,
      classLabel: classroom == null
          ? null
          : 'Kelas ${classroom['grade']}${classroom['section'] ?? ''}',
      assignmentTitle: row['assignment_title'] as String?,
      subject: row['subject_name'] as String?,
      submittedAt: DateTime.tryParse('${row['submitted_at']}')?.toLocal(),
      fileName: filePath?.split('/').last ?? 'Jawaban teks',
      submissionFilePath: filePath,
      answerText: row['answer_text'] as String? ?? '',
      initialScore: row['score'] as num?,
      initialFeedback: row['feedback'] as String? ?? '',
      isLate: row['is_late'] as bool? ?? false,
    );
  }

  const GradeSubmissionScreen({
    super.key,
    this.studentName = 'Siswa',
    this.identityNumber,
    this.classLabel,
    this.assignmentTitle,
    this.subject,
    this.submittedAt,
    this.fileName = 'Berkas jawaban',
    this.isLate = false,
    this.submissionId,
    this.answerText = '',
    this.initialScore,
    this.initialFeedback = '',
    this.submissionFilePath,
  });

  final String studentName;
  final String? identityNumber, classLabel, assignmentTitle, subject;
  final DateTime? submittedAt;
  final String fileName;
  final bool isLate;
  final String? submissionId;
  final String answerText;
  final num? initialScore;
  final String initialFeedback;
  final String? submissionFilePath;

  @override
  State<GradeSubmissionScreen> createState() => _GradeSubmissionScreenState();
}

class _GradeSubmissionScreenState extends State<GradeSubmissionScreen> {
  late final TextEditingController _scoreController;
  late final TextEditingController _feedbackController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _scoreController = TextEditingController(
      text: widget.initialScore == null
          ? ''
          : formatScore(widget.initialScore!),
    );
    _feedbackController = TextEditingController(text: widget.initialFeedback);
  }

  @override
  void dispose() {
    _scoreController.dispose();
    _feedbackController.dispose();
    super.dispose();
  }

  num? get _enteredScore =>
      num.tryParse(_scoreController.text.replaceAll(',', '.'));
  num get _score => (_enteredScore ?? 0).clamp(0, 100);

  String get _predicate {
    if (_score >= 90) return 'Mumtaz (A)';
    if (_score >= 80) return 'Jayyid Jiddan (B)';
    if (_score >= 75) return 'Jayyid (C)';
    return 'Perlu Bimbingan';
  }

  Future<void> _openSubmissionFile() => openSignedFile(
    context,
    () => PortalRepository().signedSubmissionUrl(widget.submissionFilePath!),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _surface,
    appBar: AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        tooltip: 'Kembali ke Tugas Masuk',
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Koreksi & Nilai Tugas',
            style: TextStyle(
              color: _ink,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            [widget.studentName, ?widget.classLabel].join(' • '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 10),
          ),
        ],
      ),
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _SubmissionStatusBanner(
          isLate: widget.isLate,
          submittedAt: widget.submittedAt,
          detail: [?widget.subject, ?widget.assignmentTitle].join(' • '),
        ),
        const SizedBox(height: 12),
        _StudentCard(
          name: widget.studentName,
          identityNumber: widget.identityNumber,
        ),
        const SizedBox(height: 12),
        if (widget.answerText.isNotEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(widget.answerText),
            ),
          ),
        if (widget.submissionFilePath != null)
          _DocumentCard(fileName: widget.fileName, onOpen: _openSubmissionFile),
        const SizedBox(height: 12),
        _gradingCard(),
        const SizedBox(height: 12),
        _actionButtons(context),
      ],
    ),
  );

  Widget _gradingCard() => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      boxShadow: const [BoxShadow(color: Color(0x09000000), blurRadius: 8)],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.fact_check, color: _green, size: 23),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Penilaian Guru',
                style: TextStyle(
                  color: _ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFE7EEFF),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                'KKM: 75',
                style: TextStyle(
                  color: _muted,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFE8F5EE),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'NILAI ANGKA AKHIR',
                    style: TextStyle(
                      color: _green,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: .5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 82,
                        child: TextField(
                          controller: _scoreController,
                          onChanged: (_) => setState(() {}),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'^\d{0,3}([.,]\d{0,2})?'),
                            ),
                          ],
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _green,
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                          ),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Colors.white,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 4,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        '/ 100',
                        style: TextStyle(
                          color: _green,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Predikat Capaian',
                    style: TextStyle(color: _muted, fontSize: 10),
                  ),
                  const SizedBox(height: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _green,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _predicate,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _score >= 75 ? 'Di atas KKM' : 'Belum mencapai KKM',
                    style: TextStyle(
                      color: _score >= 75
                          ? const Color(0xFF059669)
                          : const Color(0xFFE11D48),
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Catatan Evaluasi Guru untuk Siswa',
                style: TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
            TextButton(
              onPressed: () => _feedbackController.clear(),
              child: const Text('Hapus'),
            ),
          ],
        ),
        const Text(
          'Catatan ini akan disampaikan kepada siswa.',
          style: TextStyle(color: _muted, fontSize: 10),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _FeedbackChip(
                label: 'Sangat Baik ✨',
                color: const Color(0xFFE8F5EE),
                textColor: _green,
                onTap: () => _addFeedback('Sangat baik, pertahankan!'),
              ),
              const SizedBox(width: 6),
              _FeedbackChip(
                label: 'Lengkap & Tepat 🎯',
                color: const Color(0xFFE7EEFF),
                textColor: _ink,
                onTap: () => _addFeedback('Jawaban lengkap dan tepat.'),
              ),
              const SizedBox(width: 6),
              _FeedbackChip(
                label: 'Perlu Dirapikan 📝',
                color: const Color(0xFFFEF3C7),
                textColor: const Color(0xFF855300),
                onTap: () => _addFeedback('Silakan rapikan kembali tugasnya.'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _feedbackController,
          maxLines: 4,
          decoration: InputDecoration(
            hintText: 'Tulis catatan evaluasi untuk siswa...',
            filled: true,
            fillColor: _surface,
            contentPadding: const EdgeInsets.all(12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _actionButtons(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FilledButton.icon(
        onPressed: _scoreController.text.isEmpty || _saving
            ? null
            : () => _saveGrade(requestRevision: false),
        icon: const Icon(Icons.check_circle),
        label: const Text('Simpan & Kirim Nilai ke Siswa'),
        style: FilledButton.styleFrom(
          backgroundColor: _green,
          minimumSize: const Size.fromHeight(50),
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      const SizedBox(height: 8),
      if (widget.submissionId == null)
        FilledButton(
          onPressed: () => _showSavedMessage(
            context,
            'Sambungkan kiriman dengan backend untuk melanjutkan koreksi.',
          ),
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFFEA619),
            foregroundColor: const Color(0xFF2A1700),
          ),
          child: const Text('Lanjut ke Siswa Berikutnya'),
        ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: _saving ? null : () => _saveGrade(requestRevision: true),
        icon: const Icon(Icons.replay),
        label: const Text('Minta Siswa Memperbaiki / Revisi Berkas'),
        style: OutlinedButton.styleFrom(
          foregroundColor: _muted,
          backgroundColor: Colors.white,
          minimumSize: const Size.fromHeight(46),
          side: BorderSide.none,
        ),
      ),
    ],
  );

  void _addFeedback(String text) {
    final current = _feedbackController.text.trim();
    _feedbackController.text = current.isEmpty ? text : '$current $text';
    _feedbackController.selection = TextSelection.collapsed(
      offset: _feedbackController.text.length,
    );
    setState(() {});
  }

  void _showSavedMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _saveGrade({required bool requestRevision}) async {
    final id = widget.submissionId;
    if (id == null) {
      _showSavedMessage(context, 'Kiriman ini belum terhubung ke backend.');
      return;
    }
    final score = _enteredScore;
    if (!requestRevision && (score == null || score < 0 || score > 100)) {
      _showSavedMessage(context, 'Nilai harus antara 0 dan 100.');
      return;
    }
    setState(() => _saving = true);
    try {
      await PortalRepository().gradeSubmission(
        submissionId: id,
        score: score ?? 0,
        feedback: _feedbackController.text,
        requestRevision: requestRevision,
      );
      if (!mounted) return;
      _showSavedMessage(
        context,
        requestRevision
            ? 'Permintaan revisi dikirim kepada siswa.'
            : 'Nilai berhasil dikirim kepada siswa.',
      );
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        _showSavedMessage(
          context,
          'Perubahan belum tersimpan: ${errorText(error)}',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _SubmissionStatusBanner extends StatelessWidget {
  const _SubmissionStatusBanner({
    required this.isLate,
    required this.submittedAt,
    required this.detail,
  });
  final bool isLate;
  final DateTime? submittedAt;
  final String detail;
  @override
  Widget build(BuildContext context) {
    final color = isLate ? const Color(0xFF855300) : _green;
    final background = isLate
        ? const Color(0xFFFEF3C7)
        : const Color(0xFFE8F5EE);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.assignment_turned_in, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  submittedAt == null
                      ? 'Waktu pengumpulan tidak tercatat'
                      : 'Dikumpulkan: ${dateTimeLabel(submittedAt!)}',
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (detail.isNotEmpty)
                  Text(
                    detail,
                    style: const TextStyle(color: _muted, fontSize: 10),
                  ),
              ],
            ),
          ),
          Text(
            isLate ? 'SUSULAN' : 'TEPAT WAKTU',
            style: TextStyle(
              color: color,
              fontSize: 9,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _StudentCard extends StatelessWidget {
  const _StudentCard({required this.name, required this.identityNumber});
  final String name;
  final String? identityNumber;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        CircleAvatar(
          radius: 24,
          backgroundColor: _green,
          child: Text(
            name.characters.first.toUpperCase(),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (identityNumber != null)
                Text(
                  'NISN: $identityNumber',
                  style: const TextStyle(color: _muted, fontSize: 11),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({required this.fileName, required this.onOpen});
  final String fileName;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) {
    final isPdf = fileName.toLowerCase().endsWith('.pdf');
    final fileType = isPdf ? 'PDF' : 'Gambar';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isPdf ? Icons.picture_as_pdf : Icons.image_outlined,
                color: isPdf ? const Color(0xFFE11D48) : _green,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Berkas Tugas Siswa',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                fileType,
                style: const TextStyle(color: _muted, fontSize: 10),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F3FF),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              children: [
                Icon(
                  isPdf ? Icons.description : Icons.image_outlined,
                  color: isPdf ? const Color(0xFFBA1A1A) : _green,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ),
                const Icon(
                  Icons.check_circle,
                  color: Color(0xFF059669),
                  size: 18,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F8F5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Berkas disimpan secara privat. Buka tautan sementara untuk melihat atau mengunduh berkas.',
              style: TextStyle(color: _muted, fontSize: 11, height: 1.4),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.download, size: 17),
                  label: const Text('Buka tautan berkas'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _ink,
                    backgroundColor: const Color(0xFFE7EEFF),
                    side: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onOpen,
                  icon: const Icon(Icons.open_in_full, size: 17),
                  label: const Text('Buka Dokumen'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _green,
                    backgroundColor: const Color(0xFFE8F5EE),
                    side: BorderSide.none,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FeedbackChip extends StatelessWidget {
  const _FeedbackChip({
    required this.label,
    required this.color,
    required this.textColor,
    required this.onTap,
  });
  final String label;
  final Color color, textColor;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ActionChip(
    label: Text(
      label,
      style: TextStyle(
        color: textColor,
        fontSize: 10,
        fontWeight: FontWeight.w700,
      ),
    ),
    backgroundColor: color,
    side: BorderSide.none,
    onPressed: onTap,
  );
}
