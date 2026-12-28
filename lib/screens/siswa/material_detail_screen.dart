import 'package:flutter/material.dart';

import '../../widgets/open_file.dart';

const _page = Color(0xFFEDF2F6);
const _ink = Color(0xFF17264A);
const _primary = Color(0xFF0B6B3A);

class MaterialDetailScreen extends StatelessWidget {
  const MaterialDetailScreen({
    super.key,
    required this.title,
    required this.subject,
    required this.teacher,
    required this.format,
    this.publishedLabel,
    this.subjectIcon = Icons.auto_stories,
    this.description = '',
    this.fileUrl,
  });

  final String title, subject, teacher, format, description;
  final String? publishedLabel;
  final IconData subjectIcon;

  /// Meminta tautan sementara baru setiap kali berkas dibuka.
  final Future<String> Function()? fileUrl;

  @override
  Widget build(BuildContext context) {
    final openFile = fileUrl;
    return Scaffold(
      backgroundColor: _page,
      appBar: AppBar(title: const Text('Detail Materi')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(subjectIcon, color: _primary, size: 18),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          subject,
                          style: const TextStyle(
                            color: _primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 21,
                      height: 1.25,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    [teacher, ?publishedLabel].join(' • '),
                    style: const TextStyle(
                      color: Color(0xFF56627A),
                      fontSize: 14,
                    ),
                  ),
                  const Divider(height: 28, color: Color(0xFFC9D8E5)),
                  Text(
                    description.trim().isEmpty
                        ? 'Guru belum menambahkan deskripsi untuk materi ini.'
                        : description,
                    style: const TextStyle(color: _ink, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (openFile == null)
            const Text('Materi ini tidak memiliki berkas.')
          else
            FilledButton.icon(
              onPressed: () => openSignedFile(context, openFile),
              style: FilledButton.styleFrom(
                backgroundColor: _primary,
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.open_in_new, size: 20),
              label: Text('Buka Berkas $format'),
            ),
        ],
      ),
    );
  }
}
