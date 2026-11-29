import 'package:flutter/material.dart';

import '../../data/portal_repository.dart';

class TeacherAnnouncementScreen extends StatefulWidget {
  const TeacherAnnouncementScreen({super.key});

  @override
  State<TeacherAnnouncementScreen> createState() =>
      _TeacherAnnouncementScreenState();
}

class _TeacherAnnouncementScreenState extends State<TeacherAnnouncementScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  late final Future<List<Map<String, dynamic>>> _classrooms;
  String? _classroomId;
  DateTime? _expiresAt;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _classrooms = PortalRepository().teacherClassrooms();
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _message(String value) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(value)));
    }
  }

  Future<void> _publish() async {
    if (_classroomId == null) {
      _message('Pilih rombel terlebih dahulu.');
      return;
    }
    if (_title.text.trim().isEmpty || _body.text.trim().isEmpty) {
      _message('Judul dan isi pengumuman wajib diisi.');
      return;
    }
    setState(() => _saving = true);
    try {
      await PortalRepository().publishAnnouncement(
        title: _title.text,
        body: _body.text,
        classroomId: _classroomId!,
        expiresAt: _expiresAt,
      );
      if (!mounted) return;
      _message('Pengumuman berhasil diterbitkan.');
      Navigator.pop(context, true);
    } catch (error) {
      _message('Pengumuman belum tersimpan: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Buat Pengumuman')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Warta & Informasi Kelas',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        const Text(
          'Pengumuman akan langsung terlihat oleh siswa pada rombel yang dipilih.',
        ),
        const SizedBox(height: 16),
        FutureBuilder<List<Map<String, dynamic>>>(
          future: _classrooms,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const LinearProgressIndicator();
            }
            if (snapshot.hasError) {
              return Text('Daftar rombel gagal dimuat: ${snapshot.error}');
            }
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) {
              return const Text('Akun ini belum ditugaskan ke rombel.');
            }
            return DropdownButtonFormField<String>(
              initialValue: _classroomId,
              decoration: const InputDecoration(
                labelText: 'Rombel penerima',
                border: OutlineInputBorder(),
              ),
              items: rows
                  .map(
                    (row) => DropdownMenuItem<String>(
                      value: row['id'] as String,
                      child: Text(
                        'Kelas ${row['grade']}${row['section'] ?? ''}',
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) => setState(() => _classroomId = value),
            );
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _title,
          decoration: const InputDecoration(
            labelText: 'Judul',
            border: OutlineInputBorder(),
            hintText: 'Contoh: Perubahan jadwal belajar',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _body,
          minLines: 5,
          maxLines: 10,
          decoration: const InputDecoration(
            labelText: 'Isi pengumuman',
            border: OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate:
                  _expiresAt ?? DateTime.now().add(const Duration(days: 30)),
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 365)),
            );
            if (picked != null) {
              setState(
                () => _expiresAt = DateTime(
                  picked.year,
                  picked.month,
                  picked.day,
                  23,
                  59,
                ),
              );
            }
          },
          icon: const Icon(Icons.event),
          label: Text(
            _expiresAt == null
                ? 'Atur tanggal berakhir (opsional)'
                : 'Berakhir ${_expiresAt!.day}/${_expiresAt!.month}/${_expiresAt!.year}',
          ),
        ),
        if (_expiresAt != null)
          TextButton(
            onPressed: () => setState(() => _expiresAt = null),
            child: const Text('Hapus tanggal berakhir'),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _saving ? null : _publish,
          icon: const Icon(Icons.send),
          label: Text(_saving ? 'Menerbitkan...' : 'Terbitkan Pengumuman'),
        ),
      ],
    ),
  );
}
