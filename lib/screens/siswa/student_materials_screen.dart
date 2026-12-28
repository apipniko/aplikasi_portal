import 'package:flutter/material.dart';

import '../../data/date_label.dart';
import '../../data/error_text.dart';
import '../../data/portal_repository.dart';
import '../../data/submission_status.dart';
import '../../data/material_teacher_name.dart';

import 'material_detail_screen.dart';
import 'pending_assignments_screen.dart';

const _page = Color(0xFFF7F8F5);
const _ink = Color(0xFF111C2D);
const _green = Color(0xFF08492A);
const _primary = Color(0xFF0D6E3F);
const _blue = Color(0xFF004C76);
const _brown = Color(0xFF855300);

class StudentMaterialsScreen extends StatefulWidget {
  const StudentMaterialsScreen({super.key});

  @override
  State<StudentMaterialsScreen> createState() => _StudentMaterialsScreenState();
}

class _StudentMaterialsScreenState extends State<StudentMaterialsScreen> {
  bool showMaterials = true;
  String search = '';
  final searchController = TextEditingController();
  late Future<List<Map<String, dynamic>>> materialsFuture;
  late Future<List<Map<String, dynamic>>> assignmentsFuture;
  late Future<Map<String, dynamic>> contextFuture;

  bool _matches(String subject, String text) {
    final query = search.trim().toLowerCase();
    return query.isEmpty || '$subject $text'.toLowerCase().contains(query);
  }

  @override
  void initState() {
    super.initState();
    if (PortalRepository.hasActiveSession) _reload();
  }

  void _reload() {
    materialsFuture = PortalRepository().studentMaterials();
    assignmentsFuture = PortalRepository().studentAssignments();
    contextFuture = PortalRepository().studentScheduleContext();
  }

  String _categoryFor(String subject) {
    final normalized = subject.toLowerCase();
    if (normalized.contains('ipas') || normalized.contains('sains')) {
      return 'ipas';
    }
    if (normalized.contains('mat')) {
      return 'matematika';
    }
    if (normalized.contains('indonesia')) {
      return 'indonesia';
    }
    if (normalized.contains('islam') ||
        normalized.contains('muhammadiyah') ||
        normalized.contains('kmd')) {
      return 'islam';
    }
    return 'all';
  }

  IconData _iconFor(String subject) {
    final category = _categoryFor(subject);
    return switch (category) {
      'ipas' => Icons.water_drop,
      'matematika' => Icons.calculate,
      'indonesia' => Icons.history_edu,
      'islam' => Icons.mosque,
      _ => Icons.menu_book,
    };
  }

  Color _colorFor(String subject) {
    return switch (_categoryFor(subject)) {
      'ipas' => _blue,
      'matematika' => _brown,
      'indonesia' => const Color(0xFFE11D48),
      _ => _primary,
    };
  }

  String _formatName(String filePath) {
    if (filePath.isEmpty) return 'Teks';
    final name = filePath.split('/').last;
    final dot = name.lastIndexOf('.');
    return dot < 0 ? 'Berkas' : name.substring(dot + 1).toUpperCase();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!PortalRepository.hasActiveSession) {
      return const Scaffold(
        body: Center(
          child: Text('Masuk sebagai siswa untuk melihat materi dan tugas.'),
        ),
      );
    }
    return Scaffold(
      backgroundColor: _page,
      body: Column(
        children: [
          const _MaterialsHeader(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              children: [
                _ConnectedContextBanner(contextFuture: contextFuture),
                const SizedBox(height: 12),
                _TabSelector(
                  showMaterials: showMaterials,
                  onMaterials: () => setState(() => showMaterials = true),
                  onTasks: () => setState(() => showMaterials = false),
                ),
                const SizedBox(height: 12),
                _SearchField(
                  controller: searchController,
                  onChanged: (value) => setState(() => search = value),
                  onClear: () {
                    searchController.clear();
                    setState(() => search = '');
                  },
                ),
                const SizedBox(height: 12),
                if (showMaterials) ...[
                  if (PortalRepository.hasActiveSession)
                    FutureBuilder<List<Map<String, dynamic>>>(
                      future: materialsFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 22),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        if (snapshot.hasError) {
                          return _BackendNotice(
                            text:
                                'Materi belum dapat dimuat: ${errorText(snapshot.error)}',
                            onRetry: () => setState(_reload),
                          );
                        }
                        final rows = snapshot.data ?? [];
                        final items = rows
                            .map((row) {
                              final subject =
                                  row['subject_name'] as String? ?? 'Materi';
                              final title = row['title'] as String? ?? 'Materi';
                              final path = row['file_path'] as String? ?? '';
                              return _MaterialItem(
                                category: _categoryFor(subject),
                                subject: subject,
                                format: _formatName(path),
                                title: title,
                                teacher: materialTeacherName(row),
                                status: 'Tersedia',
                                statusIcon: Icons.check_circle,
                                action: 'Buka Materi',
                                actionIcon: Icons.arrow_forward,
                                icon: _iconFor(subject),
                                iconColor: _colorFor(subject),
                                iconBackground: const Color(0xFFE8F5EE),
                                searchText:
                                    '$title $subject ${row['description'] ?? ''}',
                                filePath: path,
                                publishedLabel: dateTimeLabelOf(
                                  row['published_at'],
                                ),
                                description:
                                    row['description'] as String? ?? '',
                              );
                            })
                            .where((item) {
                              return _matches(item.subject, item.searchText);
                            })
                            .toList();
                        if (items.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.all(18),
                            child: Center(
                              child: Text(
                                search.isEmpty
                                    ? 'Belum ada materi untuk rombel ini.'
                                    : 'Tidak ada materi yang cocok.',
                              ),
                            ),
                          );
                        }
                        return Column(
                          children: [
                            for (var i = 0; i < items.length; i++) ...[
                              _MaterialCard(
                                item: items[i],
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) => MaterialDetailScreen(
                                      title: items[i].title,
                                      subject: items[i].subject,
                                      teacher: items[i].teacher,
                                      format: items[i].format,
                                      publishedLabel: items[i].publishedLabel,
                                      description: items[i].description,
                                      fileUrl:
                                          items[i].filePath == null ||
                                              items[i].filePath!.isEmpty
                                          ? null
                                          : () => PortalRepository()
                                                .signedMaterialUrl(
                                                  items[i].filePath!,
                                                ),
                                      subjectIcon: items[i].icon,
                                    ),
                                  ),
                                ),
                              ),
                              if (i < items.length - 1)
                                const SizedBox(height: 10),
                            ],
                          ],
                        );
                      },
                    ),
                ] else ...[
                  if (PortalRepository.hasActiveSession)
                    FutureBuilder<List<Map<String, dynamic>>>(
                      future: assignmentsFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 22),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        if (snapshot.hasError) {
                          return _BackendNotice(
                            text:
                                'Tugas belum dapat dimuat: ${errorText(snapshot.error)}',
                            onRetry: () => setState(_reload),
                          );
                        }
                        final rows = (snapshot.data ?? [])
                            .where(
                              (row) => _matches(
                                row['subject_name'] as String? ?? '',
                                '${row['title']} ${row['instructions']}',
                              ),
                            )
                            .toList();
                        if (rows.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.all(18),
                            child: Center(
                              child: Text(
                                search.isEmpty
                                    ? 'Belum ada tugas aktif.'
                                    : 'Tidak ada tugas yang cocok.',
                              ),
                            ),
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final row in rows) ...[
                              _BackendAssignmentCard(
                                row: row,
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        PendingAssignmentsScreen.fromRow(
                                          row,
                                          onSubmitted: () async {
                                            if (mounted) setState(_reload);
                                          },
                                        ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                          ],
                        );
                      },
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String? _submissionStatus(dynamic submissions) {
  if (submissions is! List || submissions.isEmpty) return null;
  final first = submissions.first;
  return first is Map ? first['status'] as String? : null;
}

class _BackendNotice extends StatelessWidget {
  const _BackendNotice({required this.text, required this.onRetry});
  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Text(text, style: const TextStyle(fontSize: 12)),
      trailing: IconButton(onPressed: onRetry, icon: const Icon(Icons.refresh)),
    ),
  );
}

class _BackendAssignmentCard extends StatelessWidget {
  const _BackendAssignmentCard({required this.row, required this.onPressed});
  final Map<String, dynamic> row;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final title = row['title'] as String? ?? 'Penugasan';
    final subject = row['subject_name'] as String? ?? 'Mata Pelajaran';
    final instructions = row['instructions'] as String? ?? '';
    final submissions = row['submissions'];
    final status = _submissionStatus(submissions);
    final statusLabel = submissionStatusLabel(status);
    final buttonLabel = switch (status) {
      _ when row['status'] == 'ditutup' => 'Lihat tugas (ditutup)',
      'perlu_revisi' => 'Perbaiki jawaban',
      'terkirim' || 'dinilai' => 'Lihat jawaban dan umpan balik',
      'draf' => 'Lanjutkan draf',
      _ => 'Kumpulkan tugas',
    };
    final submitted = status != null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              subject,
              style: const TextStyle(
                color: _primary,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: const TextStyle(
                color: _ink,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(instructions, maxLines: 3, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            Text(
              'Tenggat: ${dateTimeLabelOf(row['due_at']) ?? 'Tanpa tenggat'} · $statusLabel',
              style: const TextStyle(fontSize: 11),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: onPressed,
              icon: Icon(
                status == 'perlu_revisi' || status == 'draf'
                    ? Icons.edit
                    : submitted
                    ? Icons.visibility_outlined
                    : Icons.upload_file,
              ),
              label: Text(buttonLabel),
            ),
          ],
        ),
      ),
    );
  }
}

class _MaterialsHeader extends StatelessWidget {
  const _MaterialsHeader();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Color(0xF2F7F8F5),
        boxShadow: [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 8,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            child: Image.asset(
              'assets/images/school_logo.png',
              width: 38,
              height: 38,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Materi dan Tugas',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 2),
                Row(
                  children: [
                    SizedBox(
                      width: 6,
                      height: 6,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: _green,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    SizedBox(width: 5),
                    Text(
                      'SD Muh Tamantirto',
                      style: TextStyle(
                        color: Colors.black54,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFE0F2FE),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'Siswa',
              style: TextStyle(
                color: _blue,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: _primary,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person, color: Colors.white, size: 18),
          ),
        ],
      ),
    );
  }
}

/* Demo-only context banner retained for the prototype design. */
// Demo-only prototype banner; the connected view uses _ConnectedContextBanner.
class _ConnectedContextBanner extends StatelessWidget {
  const _ConnectedContextBanner({required this.contextFuture});
  final Future<Map<String, dynamic>> contextFuture;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: contextFuture,
      builder: (context, snapshot) {
        final contextData = snapshot.data;
        final profile = contextData?['profile'];
        final classroom = contextData?['classroom'];
        final term = contextData?['term'];
        final year = term is Map ? term['academic_years'] : null;
        final placement = classroom is Map
            ? 'Kelas ${classroom['grade']}${classroom['section'] ?? ''}'
            : profile is Map
            ? profile['assignment_label'] as String? ??
                  'Rombel belum ditetapkan'
            : 'Memuat rombel…';
        final termLabel = term is Map
            ? 'Semester ${term['period'] ?? ''}${year is Map ? ' · ${year['name'] ?? ''}' : ''}'
            : 'Semester aktif';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFDEE8FF),
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                'Terhubung ke data sekolah',
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Materi & Tugas',
              style: TextStyle(
                color: _ink,
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              '$placement · $termLabel',
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ],
        );
      },
    );
  }
}

class _TabSelector extends StatelessWidget {
  const _TabSelector({
    required this.showMaterials,
    required this.onMaterials,
    required this.onTasks,
  });

  final bool showMaterials;
  final VoidCallback onMaterials, onTasks;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE7EEFF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabButton(
              active: showMaterials,
              icon: Icons.library_books,
              text: 'Modul Ajar',
              onTap: onMaterials,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _TabButton(
              active: !showMaterials,
              icon: Icons.assignment_late,
              text: 'Tugas Siswa',
              onTap: onTasks,
            ),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.active,
    required this.icon,
    required this.text,
    required this.onTap,
  });

  final bool active;
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? _primary : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          boxShadow: active
              ? const [
                  BoxShadow(
                    color: Color(0x1A000000),
                    blurRadius: 5,
                    offset: Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: active ? Colors.white : Colors.black54),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: active ? Colors.white : Colors.black54,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/* Demo-only metric strip retained for the prototype design. */
// Demo-only prototype metrics; connected totals come from backend queries.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      style: const TextStyle(color: _ink, fontSize: 13),
      decoration: InputDecoration(
        hintText: 'Cari topik pembelajaran atau tugas...',
        hintStyle: const TextStyle(color: Colors.black38, fontSize: 12),
        prefixIcon: const Icon(Icons.search, size: 20, color: Colors.black45),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                onPressed: onClear,
                icon: const Icon(Icons.cancel, size: 18, color: Colors.black45),
              ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

class _MaterialItem {
  const _MaterialItem({
    required this.category,
    required this.subject,
    required this.format,
    required this.title,
    required this.teacher,
    required this.status,
    required this.statusIcon,
    required this.action,
    required this.actionIcon,
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.searchText,
    this.filePath,
    this.publishedLabel,
    this.description = '',
  });

  final String category, subject, format, title, teacher, status, action;
  final String searchText;
  final String? filePath, publishedLabel;
  final String description;
  final IconData statusIcon, actionIcon, icon;
  final Color iconColor, iconBackground;
}

BoxDecoration get _cardDecoration => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(14),
  boxShadow: const [
    BoxShadow(color: Color(0x0D000000), blurRadius: 8, offset: Offset(0, 2)),
  ],
);

class _MaterialCard extends StatelessWidget {
  const _MaterialCard({required this.item, required this.onPressed});

  final _MaterialItem item;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: item.iconBackground,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(item.icon, color: item.iconColor, size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: item.iconBackground,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            item.subject,
                            style: TextStyle(
                              color: item.iconColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE7EEFF),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            item.format,
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Text(
                      item.title,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 15,
                        height: 1.25,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Icon(Icons.person, size: 14, color: item.iconColor),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            item.teacher,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(top: 10),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFE7EEFF))),
            ),
            child: Row(
              children: [
                Icon(item.statusIcon, size: 16, color: item.iconColor),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    item.status,
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                SizedBox(
                  height: 44,
                  child: FilledButton.icon(
                    onPressed: onPressed,
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    icon: Icon(item.actionIcon, size: 17),
                    iconAlignment: IconAlignment.end,
                    label: Text(
                      item.action,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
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
