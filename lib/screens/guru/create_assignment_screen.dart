import 'package:flutter/material.dart';

import '../../data/date_label.dart';
import '../../data/error_text.dart';
import '../../data/submission_format.dart';
import '../../widgets/subject_field.dart';
import '../../data/portal_repository.dart';
import '../../data/assignment_edit.dart';

const _green = Color(0xFF0D6E3F);
const _ink = Color(0xFF111C2D);
const _muted = Color(0xFF64748B);

class CreateAssignmentScreen extends StatefulWidget {
  const CreateAssignmentScreen({super.key, this.assignment});

  final Map<String, dynamic>? assignment;

  @override
  State<CreateAssignmentScreen> createState() => _CreateAssignmentScreenState();
}

class _CreateAssignmentScreenState extends State<CreateAssignmentScreen> {
  String subject = '';
  int category = 0;
  bool allowLate = true;
  int weight = 20;
  bool saving = false;
  bool publishAssignment = true;
  String? selectedClassroomId;
  DateTime? dueDate = DateTime.now().add(const Duration(days: 7));
  late final Future<List<Map<String, dynamic>>> classroomsFuture;
  Map<String, List<String>> subjectsByClass = const {};
  final titleController = TextEditingController();
  final instructionsController = TextEditingController();
  Set<String> selectedFormats = submissionFormats.keys.toSet();

  final categories = const [
    'Tugas Formatif',
    'Latihan LKPD',
    'Proyek Mandiri',
    'Kuis Pemahaman',
  ];

  @override
  void initState() {
    super.initState();
    final assignment = widget.assignment;
    if (assignment != null) {
      final values = assignmentEditValues(assignment);
      titleController.text = values['title'] as String;
      instructionsController.text = values['instructions'] as String;
      selectedClassroomId = values['classroom_id'] as String?;
      subject = values['subject_name'] as String;
      weight = values['weight'] as int;
      allowLate = values['allow_late'] as bool;
      publishAssignment = values['status'] == 'terbit';
      final dueAt = values['due_at'] as DateTime?;
      dueDate = dueAt?.toLocal();
      selectedFormats = submissionFormatsOf(assignment);
      final categoryIndex = categories.indexOf(values['category'] as String);
      if (categoryIndex >= 0) category = categoryIndex;
    }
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

  void _selectClassroom(String? value) => setState(() {
    selectedClassroomId = value;
    final options = _subjectOptions;
    if (!options.contains(subject)) {
      subject = options.length == 1 ? options.single : '';
    }
  });

  @override
  void dispose() {
    titleController.dispose();
    instructionsController.dispose();
    super.dispose();
  }

  Future<void> _chooseDueDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final value = await showDatePicker(
      context: context,
      initialDate: datePickerInitial(dueDate ?? today, today),
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (value != null) setState(() => dueDate = value);
  }

  Future<void> _publishAssignment() async {
    if (selectedClassroomId == null) {
      _message('Pilih rombel terlebih dahulu.');
      return;
    }
    if (subject.trim().isEmpty) {
      _message('Pilih mata pelajaran terlebih dahulu.');
      return;
    }
    if (selectedFormats.isEmpty) {
      _message('Pilih minimal satu format kiriman siswa.');
      return;
    }
    if (titleController.text.trim().isEmpty) {
      _message('Judul penugasan wajib diisi.');
      return;
    }
    if (instructionsController.text.trim().isEmpty) {
      _message('Petunjuk penugasan wajib diisi.');
      return;
    }
    if (widget.assignment != null &&
        widget.assignment!['status'] == 'ditutup') {
      _message('Tugas yang ditutup tidak dapat diedit.');
      return;
    }
    setState(() => saving = true);
    try {
      final repository = PortalRepository();
      final assignmentId = widget.assignment?['id'] as String?;
      if (widget.assignment != null && assignmentId == null) {
        throw ArgumentError('ID tugas tidak tersedia untuk edit.');
      }
      if (assignmentId == null) {
        await repository.createAssignment(
          classroomId: selectedClassroomId!,
          subject: subject,
          title: titleController.text,
          instructions: instructionsController.text,
          category: categories[category],
          weight: weight,
          allowLate: allowLate,
          formats: selectedFormats,
          dueAt: _dueAt,
          publish: publishAssignment,
        );
      } else {
        await repository.updateAssignment(
          assignmentId: assignmentId,
          classroomId: selectedClassroomId!,
          subject: subject,
          title: titleController.text,
          instructions: instructionsController.text,
          category: categories[category],
          weight: weight,
          allowLate: allowLate,
          formats: selectedFormats,
          dueAt: _dueAt,
          status: publishAssignment ? 'terbit' : 'draft',
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.assignment == null
                ? (publishAssignment
                      ? 'Penugasan berhasil diterbitkan.'
                      : 'Draf penugasan berhasil disimpan.')
                : 'Perubahan tugas berhasil disimpan.',
          ),
        ),
      );
      Navigator.pop(context, true);
    } catch (error) {
      _message('Penugasan belum tersimpan: ${errorText(error)}');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  DateTime? get _dueAt {
    final date = dueDate;
    return date == null
        ? null
        : DateTime(date.year, date.month, date.day, 23, 59);
  }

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
        onPressed: () => Navigator.pop(context),
        tooltip: 'Kembali',
        icon: const Icon(Icons.arrow_back),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.assignment == null
                ? 'Buat Penugasan Baru'
                : 'Edit Penugasan',
            style: TextStyle(
              color: _ink,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            widget.assignment == null
                ? 'Pilih rombel dan lengkapi detail penugasan'
                : 'Perbarui detail penugasan',
            style: TextStyle(color: _muted, fontSize: 11),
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
            publishAssignment ? 'Siap Terbit' : 'Draf',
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
              colors: [Color(0xFFE8F5EE), Color(0xFFE0F2FE)],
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
                      'Susun penugasan untuk siswa',
                      style: TextStyle(
                        color: _green,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Susun penugasan bermakna yang memotivasi ananda berakhlak mulia.',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _AssignmentSection(
          number: '1',
          title: 'Target Pembelajaran',
          children: [
            FutureBuilder<List<Map<String, dynamic>>>(
              future: classroomsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const LinearProgressIndicator();
                }
                if (snapshot.hasError) {
                  return const Text('Daftar rombel belum dapat dimuat.');
                }
                final classrooms = snapshot.data ?? [];
                if (classrooms.isEmpty) {
                  return const Text('Akun ini belum ditugaskan ke rombel.');
                }
                final picker = DropdownButtonFormField<String>(
                  initialValue:
                      classrooms.any((row) => row['id'] == selectedClassroomId)
                      ? selectedClassroomId
                      : null,
                  decoration: _fieldDecoration(Icons.groups),
                  hint: const Text('Pilih rombel'),
                  items: classrooms
                      .map(
                        (classroom) => DropdownMenuItem<String>(
                          value: classroom['id'] as String,
                          child: Text(
                            'Kelas ${classroom['grade']}${classroom['section'] ?? ''}',
                          ),
                        ),
                      )
                      .toList(),
                  // RLS mengunci tugas pada rombel asalnya.
                  onChanged: widget.assignment == null
                      ? _selectClassroom
                      : null,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    picker,
                    const SizedBox(height: 12),
                    const Text(
                      'Mata Pelajaran',
                      style: TextStyle(
                        color: _ink,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (selectedClassroomId == null)
                      const Text(
                        'Pilih rombel untuk melihat mata pelajaran Anda.',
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
              'Tugas berlaku untuk seluruh siswa di rombel ini.',
              style: TextStyle(color: _muted, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _AssignmentSection(
          number: '2',
          title: 'Rincian & Instruksi Tugas',
          children: [
            const Text(
              'Judul Penugasan',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: titleController,
              decoration: _fieldDecoration(Icons.edit_note),
            ),
            const SizedBox(height: 12),
            const Text(
              'Kategori Penugasan',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                // Tinggi mengikuti ukuran huruf agar isi kartu tidak terpotong.
                mainAxisExtent: MediaQuery.textScalerOf(context).scale(48),
              ),
              children: [
                _CategoryButton(
                  0,
                  category,
                  Icons.assignment,
                  'Tugas Formatif',
                  (value) => setState(() => category = value),
                ),
                _CategoryButton(
                  1,
                  category,
                  Icons.description,
                  'Latihan LKPD',
                  (value) => setState(() => category = value),
                ),
                _CategoryButton(
                  2,
                  category,
                  Icons.palette,
                  'Proyek Mandiri',
                  (value) => setState(() => category = value),
                ),
                _CategoryButton(
                  3,
                  category,
                  Icons.quiz,
                  'Kuis Pemahaman',
                  (value) => setState(() => category = value),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Petunjuk untuk Siswa',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: instructionsController,
              maxLines: 6,
              decoration: _fieldDecoration(Icons.notes),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _AssignmentSection(
          number: '3',
          title: 'Jadwal & Tenggat Waktu',
          children: [
            const Text(
              'Batas Akhir Pengumpulan',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  flex: 7,
                  child: InkWell(
                    onTap: _chooseDueDate,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F3FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.event,
                            color: Color(0xFF855300),
                            size: 20,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              dueDate == null
                                  ? 'Tanpa tenggat'
                                  : '${dueDate!.day}/${dueDate!.month}/${dueDate!.year}',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 5,
                  child: Container(
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0F3FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: dueDate == null
                        ? const Text('—', style: TextStyle(fontSize: 11))
                        : TextButton(
                            onPressed: () => setState(() => dueDate = null),
                            child: const Text(
                              '23.59 · Hapus',
                              style: TextStyle(fontSize: 11),
                            ),
                          ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                tileColor: const Color(0xFFF0F3FF),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                title: const Text(
                  'Izinkan Pengumpulan Terlambat',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                subtitle: const Text(
                  'Tetap memberikan tanda dispensasi waktu',
                  style: TextStyle(fontSize: 10),
                ),
                value: allowLate,
                onChanged: (value) => setState(() => allowLate = value),
                activeThumbColor: _green,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _AssignmentSection(
          number: '4',
          title: 'Metode & Bobot Penilaian',
          children: [
            const Text(
              'Format Kiriman Siswa',
              style: TextStyle(
                color: _ink,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final format in submissionFormats.entries)
                  FilterChip(
                    label: Text(format.value),
                    selected: selectedFormats.contains(format.key),
                    onSelected: (selected) => setState(
                      () => selected
                          ? selectedFormats.add(format.key)
                          : selectedFormats.remove(format.key),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Bobot Nilai',
                    style: TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5EE),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$weight%',
                    style: const TextStyle(
                      color: _green,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            Slider(
              value: weight.toDouble(),
              min: 0,
              max: 100,
              divisions: 20,
              activeColor: _green,
              onChanged: (value) => setState(() => weight = value.round()),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: SwitchListTile.adaptive(
            value: publishAssignment,
            onChanged: saving
                ? null
                : (value) => setState(() => publishAssignment = value),
            title: Text(
              publishAssignment
                  ? 'Terbitkan untuk siswa'
                  : 'Simpan sebagai draf',
            ),
            subtitle: Text(
              publishAssignment
                  ? 'Tugas langsung muncul di akun siswa.'
                  : 'Tugas hanya terlihat oleh guru sampai diterbitkan.',
            ),
            activeThumbColor: _green,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: saving ? null : _publishAssignment,
          icon: const Icon(Icons.send),
          label: Text(
            saving
                ? 'Menyimpan penugasan...'
                : publishAssignment
                ? 'Terbitkan Penugasan'
                : 'Simpan Draf Penugasan',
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
    fillColor: const Color(0xFFF0F3FF),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide.none,
    ),
  );
}

class _AssignmentSection extends StatelessWidget {
  const _AssignmentSection({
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
              backgroundColor: const Color(0xFFE8F5EE),
              foregroundColor: _green,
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

class _CategoryButton extends StatelessWidget {
  const _CategoryButton(
    this.value,
    this.selected,
    this.icon,
    this.label,
    this.onSelected,
  );
  final int value, selected;
  final IconData icon;
  final String label;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) {
    final active = value == selected;
    return InkWell(
      onTap: () => onSelected(value),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? _green : const Color(0xFFF0F3FF),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: active ? Colors.white : _muted),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : _muted,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
