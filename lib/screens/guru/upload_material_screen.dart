import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import '../../data/error_text.dart';
import '../../widgets/subject_field.dart';
import '../../data/portal_repository.dart';

const _green = Color(0xFF0D6E3F);
const _ink = Color(0xFF111C2D);
const _muted = Color(0xFF64748B);

class UploadMaterialScreen extends StatefulWidget {
  const UploadMaterialScreen({super.key});
  @override
  State<UploadMaterialScreen> createState() => _UploadMaterialScreenState();
}

class _UploadMaterialScreenState extends State<UploadMaterialScreen> {
  String subject = '';
  PlatformFile? selectedFile;
  bool pickingFile = false;
  bool saving = false;
  bool publishMaterial = true;
  String? selectedClassroomId;
  late final Future<List<Map<String, dynamic>>> classroomsFuture;
  final titleController = TextEditingController();
  final chapterController = TextEditingController();
  final instructionsController = TextEditingController();
  Map<String, List<String>> subjectsByClass = const {};

  @override
  void initState() {
    super.initState();
    classroomsFuture = _loadClassrooms();
  }

  Future<List<Map<String, dynamic>>> _loadClassrooms() async {
    final repository = PortalRepository();
    final (classrooms, subjects) = await (
      repository.teacherClassrooms(),
      repository.teachingSubjects(),
    ).wait;
    subjectsByClass = subjects;
    return classrooms;
  }

  List<String> get _subjectOptions =>
      subjectsByClass[selectedClassroomId] ?? const [];

  @override
  void dispose() {
    titleController.dispose();
    chapterController.dispose();
    instructionsController.dispose();
    super.dispose();
  }

  Future<void> _pickMaterialFile() async {
    setState(() => pickingFile = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const [
          'pdf',
          'ppt',
          'pptx',
          'doc',
          'docx',
          'mp4',
          'mp3',
          'm4a',
          'jpg',
          'png',
        ],
      );
      if (!mounted) return;
      if (files.isEmpty) return;

      final file = files.first;
      final size = await file.length();
      if (!mounted) return;
      if (size != null && size > 25 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ukuran berkas melebihi batas 25 MB.')),
        );
        return;
      }
      setState(() => selectedFile = file);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Berkas gagal dibuka: ${errorText(error)}')),
      );
    } finally {
      if (mounted) setState(() => pickingFile = false);
    }
  }

  Future<void> _saveMaterial() async {
    final file = selectedFile;
    if (selectedClassroomId == null) {
      _message('Pilih kelas yang akan menerima materi.');
      return;
    }
    if (subject.trim().isEmpty) {
      _message('Pilih mata pelajaran terlebih dahulu.');
      return;
    }
    if (titleController.text.trim().isEmpty) {
      _message('Judul materi wajib diisi.');
      return;
    }
    if (file == null) {
      _message('Pilih berkas materi terlebih dahulu.');
      return;
    }
    setState(() => saving = true);
    try {
      final bytes = await file.readAsBytes();
      if (bytes.length > 25 * 1024 * 1024) {
        throw ArgumentError('Ukuran berkas maksimal 25 MB.');
      }
      await PortalRepository().createMaterial(
        classroomId: selectedClassroomId!,
        subject: subject.trim(),
        title: titleController.text,
        description: [
          chapterController.text,
          instructionsController.text,
        ].where((value) => value.trim().isNotEmpty).join('\n\n'),
        fileBytes: bytes,
        fileName: file.name,
        contentType: _contentType(file.extension),
        publish: publishMaterial,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            publishMaterial
                ? 'Materi berhasil diterbitkan.'
                : 'Draf materi berhasil disimpan.',
          ),
        ),
      );
      Navigator.pop(context, true);
    } catch (error) {
      _message('Materi belum tersimpan: ${errorText(error)}');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  String _contentType(String? extension) => switch (extension?.toLowerCase()) {
    'pdf' => 'application/pdf',
    'ppt' => 'application/vnd.ms-powerpoint',
    'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'doc' => 'application/msword',
    'docx' =>
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'mp4' => 'video/mp4',
    'mp3' => 'audio/mpeg',
    'm4a' => 'audio/mp4',
    'jpg' || 'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    _ => 'application/octet-stream',
  };

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF7F8F5),
    appBar: AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        tooltip: 'Kembali',
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Unggah Materi',
            style: TextStyle(
              color: _ink,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            'Materi untuk kelas terpilih',
            style: TextStyle(
              color: _muted,
              fontSize: 11,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
      actions: [
        Container(
          margin: const EdgeInsets.only(right: 12),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            publishMaterial ? 'Siap Terbit' : 'Draf',
            style: const TextStyle(
              color: Color(0xFF855300),
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFE8F5EE), Color(0xFFF0F3FF)],
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.auto_stories, color: _green),
              SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Unggah materi pembelajaran',
                      style: TextStyle(
                        color: _green,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Unggah modul atau media ajar interaktif untuk mendukung pembelajaran ananda.',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _FormSection(
          number: '1',
          title: 'Informasi Mata Pelajaran',
          children: [
            FutureBuilder<List<Map<String, dynamic>>>(
              future: classroomsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LinearProgressIndicator();
                }
                if (snapshot.hasError) {
                  return const Text('Daftar kelas belum dapat dimuat.');
                }
                final classrooms = snapshot.data ?? [];
                if (classrooms.isEmpty) {
                  return const Text('Akun ini belum ditugaskan ke kelas.');
                }
                final picker = DropdownButtonFormField<String>(
                  initialValue: selectedClassroomId,
                  decoration: _fieldDecoration(Icons.groups),
                  hint: const Text('Pilih kelas'),
                  items: classrooms.map((classroom) {
                    final grade = classroom['grade'];
                    final section = classroom['section'] ?? '';
                    return DropdownMenuItem<String>(
                      value: classroom['id'] as String,
                      child: Text('Kelas $grade$section'),
                    );
                  }).toList(),
                  onChanged: (value) => setState(() {
                    selectedClassroomId = value;
                    final options = _subjectOptions;
                    if (!options.contains(subject)) {
                      subject = options.length == 1 ? options.single : '';
                    }
                  }),
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    picker,
                    const SizedBox(height: 12),
                    if (selectedClassroomId == null)
                      const Text(
                        'Pilih kelas untuk melihat mata pelajaran Anda.',
                        style: TextStyle(color: _muted, fontSize: 12),
                      )
                    else
                      SubjectField(
                        key: ValueKey(selectedClassroomId),
                        options: _subjectOptions,
                        value: subject,
                        decoration: _fieldDecoration(Icons.menu_book),
                        onChanged: (value) => setState(() => subject = value),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            const Text(
              'Bab / Tema Pokok Pembelajaran',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: chapterController,
              decoration: _fieldDecoration(Icons.topic),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _FormSection(
          number: '2',
          title: 'Rincian & Petunjuk Materi',
          children: [
            const Text(
              'Judul Lengkap Materi',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: titleController,
              decoration: _fieldDecoration(Icons.title),
            ),
            const SizedBox(height: 12),
            const Text(
              'Petunjuk Belajar Murid',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: instructionsController,
              maxLines: 5,
              decoration: _fieldDecoration(Icons.notes),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _FormSection(
          number: '3',
          title: 'Unggah Berkas & Dokumen',
          children: [
            InkWell(
              onTap: pickingFile ? null : _pickMaterialFile,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 22),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0F3FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFD8E3FB)),
                ),
                child: Column(
                  children: [
                    Icon(
                      selectedFile == null
                          ? Icons.cloud_upload_outlined
                          : Icons.description_outlined,
                      color: _green,
                      size: 34,
                    ),
                    SizedBox(height: 6),
                    Text(
                      pickingFile
                          ? 'Membuka pemilih berkas...'
                          : selectedFile == null
                          ? 'Pilih berkas materi'
                          : '${selectedFile!.name} · ${selectedFile!.extension?.toUpperCase() ?? 'BERKAS'}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'PDF, PPTX, DOC, atau MP4 • Maks. 25 MB',
                      style: TextStyle(color: _muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: SwitchListTile.adaptive(
            value: publishMaterial,
            onChanged: saving
                ? null
                : (value) => setState(() => publishMaterial = value),
            title: Text(
              publishMaterial ? 'Terbitkan untuk siswa' : 'Simpan sebagai draf',
            ),
            subtitle: Text(
              publishMaterial
                  ? 'Materi langsung muncul di akun siswa pada kelas terpilih.'
                  : 'Materi hanya terlihat oleh guru sampai diterbitkan.',
            ),
            activeThumbColor: _green,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: saving ? null : _saveMaterial,
          icon: const Icon(Icons.cloud_done),
          label: Text(
            saving
                ? 'Menyimpan materi...'
                : publishMaterial
                ? 'Simpan & Terbitkan Materi'
                : 'Simpan Draf Materi',
          ),
          style: FilledButton.styleFrom(
            backgroundColor: _green,
            minimumSize: const Size.fromHeight(52),
          ),
        ),
      ],
    ),
  );

  InputDecoration _fieldDecoration(IconData icon) => InputDecoration(
    prefixIcon: Icon(icon, color: _green, size: 20),
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide.none,
    ),
  );
}

class _FormSection extends StatelessWidget {
  const _FormSection({
    required this.number,
    required this.title,
    required this.children,
  });
  final String number, title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: _green,
              foregroundColor: Colors.white,
              child: Text(
                number,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        ...children,
      ],
    ),
  );
}
