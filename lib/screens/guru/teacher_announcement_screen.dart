import 'package:flutter/material.dart';

import '../../data/date_label.dart';
import '../../data/error_text.dart';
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
  late Future<List<Map<String, dynamic>>> _published;
  String? _editingId;
  String? _classroomId;
  DateTime? _expiresAt;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _classrooms = PortalRepository().teacherClassrooms();
    _published = PortalRepository().ownAnnouncements();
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

  void _reload() => setState(() {
    _published = PortalRepository().ownAnnouncements();
  });

  void _clearForm() => setState(() {
    _editingId = null;
    _title.clear();
    _body.clear();
    _classroomId = null;
    _expiresAt = null;
  });

  void _edit(Map<String, dynamic> row) => setState(() {
    _editingId = row['id'] as String;
    _title.text = row['title'] as String;
    _body.text = row['body'] as String;
    _classroomId = row['audience_classroom_id'] as String?;
    _expiresAt = DateTime.tryParse('${row['expires_at']}')?.toLocal();
  });

  Future<void> _delete(Map<String, dynamic> row) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus pengumuman?'),
        content: Text('"${row['title']}" tidak akan tampil lagi bagi siswa.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await PortalRepository().deleteAnnouncement(row['id'] as String);
      if (!mounted) return;
      if (_editingId == row['id']) _clearForm();
      _reload();
      _message('Pengumuman dihapus.');
    } catch (error) {
      _message('Pengumuman belum terhapus: ${errorText(error)}');
    }
  }

  Widget _publishedList() => FutureBuilder<List<Map<String, dynamic>>>(
    future: _published,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      if (snapshot.hasError) {
        return ListTile(
          title: Text(errorText(snapshot.error)),
          trailing: IconButton(
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        );
      }
      final rows = snapshot.data!;
      if (rows.isEmpty) return const Text('Belum ada pengumuman Anda.');
      return Column(
        children: [
          for (final row in rows)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(row['title'] as String),
                subtitle: Text(switch (row['classrooms']) {
                  {'grade': final grade, 'section': final section} =>
                    'Kelas $grade$section',
                  _ => 'Rombel',
                }),
                trailing: PopupMenuButton<String>(
                  tooltip: 'Kelola pengumuman',
                  onSelected: (action) =>
                      action == 'edit' ? _edit(row) : _delete(row),
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(value: 'delete', child: Text('Hapus')),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );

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
      final editingId = _editingId;
      if (editingId == null) {
        await PortalRepository().publishAnnouncement(
          title: _title.text,
          body: _body.text,
          classroomId: _classroomId!,
          expiresAt: _expiresAt,
        );
      } else {
        await PortalRepository().updateAnnouncement(
          announcementId: editingId,
          title: _title.text,
          body: _body.text,
          classroomId: _classroomId!,
          expiresAt: _expiresAt,
        );
      }
      if (!mounted) return;
      _message(
        editingId == null
            ? 'Pengumuman berhasil diterbitkan.'
            : 'Perubahan pengumuman disimpan.',
      );
      _clearForm();
      _reload();
    } catch (error) {
      _message('Pengumuman belum tersimpan: ${errorText(error)}');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pengumuman Kelas')),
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
              return Text(
                'Daftar rombel gagal dimuat: ${errorText(snapshot.error)}',
              );
            }
            final rows = snapshot.data ?? [];
            if (rows.isEmpty) {
              return const Text('Akun ini belum ditugaskan ke rombel.');
            }
            return DropdownButtonFormField<String>(
              key: ValueKey(_editingId),
              initialValue: rows.any((row) => row['id'] == _classroomId)
                  ? _classroomId
                  : null,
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
            final today = DateUtils.dateOnly(DateTime.now());
            final picked = await showDatePicker(
              context: context,
              initialDate: datePickerInitial(
                _expiresAt ?? today.add(const Duration(days: 30)),
                today,
              ),
              firstDate: today,
              lastDate: today.add(const Duration(days: 365)),
            );
            if (picked != null && mounted) {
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
          label: Text(
            _saving
                ? 'Menyimpan...'
                : _editingId == null
                ? 'Terbitkan Pengumuman'
                : 'Simpan Perubahan',
          ),
        ),
        if (_editingId != null)
          TextButton(
            onPressed: _saving ? null : _clearForm,
            child: const Text('Batal mengedit'),
          ),
        const SizedBox(height: 24),
        const Text(
          'Pengumuman Anda',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        _publishedList(),
      ],
    ),
  );
}
