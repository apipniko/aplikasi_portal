import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../data/error_text.dart';
import '../data/schedule_pdf.dart';

typedef SchedulePdfData = ({
  String fileName,
  String title,
  List<String> details,
  String detailLabel,
  List<SchedulePdfRow> rows,
});

/// Tombol unduh jadwal yang dipakai halaman siswa dan guru.
class SchedulePdfButton extends StatefulWidget {
  const SchedulePdfButton({super.key, required this.load});

  final Future<SchedulePdfData> Function() load;

  @override
  State<SchedulePdfButton> createState() => _SchedulePdfButtonState();
}

class _SchedulePdfButtonState extends State<SchedulePdfButton> {
  bool _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final data = await widget.load();
      final saved = await FilePicker.saveFile(
        fileName: data.fileName,
        mimeType: 'application/pdf',
        dialogTitle: 'Simpan jadwal',
        bytes: buildSchedulePdf(
          title: data.title,
          details: data.details,
          detailLabel: data.detailLabel,
          rows: data.rows,
        ),
      );
      // Null berarti dialog simpan dibatalkan; di web peramban yang memberi tahu.
      if (saved != null) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Jadwal PDF berhasil disimpan.')),
        );
      }
    } catch (error) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Jadwal PDF gagal disimpan: ${errorText(error)}'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: _saving ? null : _save,
    style: FilledButton.styleFrom(
      backgroundColor: const Color(0xFF0B6B3A),
      minimumSize: const Size.fromHeight(48),
    ),
    icon: const Icon(Icons.download),
    label: Text(_saving ? 'Menyimpan…' : 'Unduh Jadwal PDF'),
  );
}
