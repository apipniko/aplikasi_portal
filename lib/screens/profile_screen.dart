import 'package:flutter/material.dart';

import '../data/portal_repository.dart';
import '../widgets/notebook.dart';
import 'change_password_screen.dart';

const _green = Color(0xFF0B6B3A);
const _ink = Color(0xFF17264A);
const _muted = Color(0xFF56627A);
const _red = Color(0xFFB3261E);

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.isTeacher,
    required this.onLogout,
    this.onCheckUpdate,
  });

  final bool isTeacher;
  final VoidCallback onLogout;

  /// Null bila aplikasi dibuat tanpa alamat pembaruan.
  final VoidCallback? onCheckUpdate;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<Map<String, dynamic>>? _future;

  @override
  void initState() {
    super.initState();
    if (PortalRepository.hasActiveSession) _load();
  }

  void _load() => _future = widget.isTeacher
      ? PortalRepository().teacherProfile()
      : PortalRepository().studentScheduleContext();

  static String _className(Map<dynamic, dynamic> classroom) =>
      'Kelas ${classroom['grade']}${classroom['section'] ?? ''}';

  List<(String, String?)> _studentRows(Map<String, dynamic> data) {
    final classroom = data['classroom'], homeroom = data['homeroom_teacher'];
    return [
      ('Kelas', classroom is Map ? _className(classroom) : 'Belum ditetapkan'),
      ('Wali kelas', homeroom is Map ? homeroom['full_name'] as String? : null),
    ];
  }

  List<(String, String?)> _teacherRows(Map<String, dynamic> data) {
    final classrooms = data['classrooms'] as List<Map<String, dynamic>>;
    final id = (data['profile'] as Map)['id'];
    String join(Iterable<Map<String, dynamic>> items) =>
        (items.map(_className).toList()..sort()).join(', ');
    return [
      ('Mengajar', join(classrooms)),
      (
        'Wali kelas',
        join(classrooms.where((row) => row['homeroom_teacher_id'] == id)),
      ),
    ];
  }

  Widget _details(BuildContext context, AsyncSnapshot<dynamic> snapshot) {
    if (_future == null) {
      return const _Panel(child: Text('Masuk untuk melihat profil.'));
    }
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const _Panel(child: Center(child: CircularProgressIndicator()));
    }
    if (snapshot.hasError) {
      return _Panel(
        child: Row(
          children: [
            const Expanded(
              child: Text('Profil belum dapat dimuat. Periksa koneksi Anda.'),
            ),
            IconButton(
              tooltip: 'Muat ulang',
              onPressed: () => setState(_load),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      );
    }
    final data = snapshot.data as Map<String, dynamic>;
    final profile = data['profile'] as Map<String, dynamic>;
    final term = data['term'];
    final year = term is Map ? term['academic_years'] : null;
    final name = (profile['full_name'] as String? ?? '').trim();
    final role = widget.isTeacher ? 'Guru' : 'Siswa';
    final rows = widget.isTeacher ? _teacherRows(data) : _studentRows(data);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageTitle(name.isEmpty ? role : name, note: role),
        const SizedBox(height: 10),
        ColoredBox(
          color: Notebook.paper,
          child: Column(
            children: [
              _InfoRow(
                widget.isTeacher ? 'NIP / NBM' : 'NISN',
                profile['identity_number'] as String?,
              ),
              for (final (label, value) in rows) _InfoRow(label, value),
              _InfoRow(
                'Tahun ajaran',
                year is Map ? year['name'] as String? : null,
              ),
              _InfoRow(
                'Semester',
                term is Map ? term['period'] as String? : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(bottom: 24),
    children: [
      FutureBuilder<Map<String, dynamic>>(future: _future, builder: _details),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Column(
          children: [
            if (_future != null) ...[
              OutlinedButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ChangePasswordScreen(isTeacher: widget.isTeacher),
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _green,
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.lock_reset),
                label: const Text('Ganti PIN / Kata Sandi'),
              ),
              const SizedBox(height: 12),
            ],
            if (widget.onCheckUpdate != null)
              OutlinedButton.icon(
                onPressed: widget.onCheckUpdate,
                style: OutlinedButton.styleFrom(
                  foregroundColor: _green,
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.system_update_alt),
                label: const Text('Periksa pembaruan'),
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: widget.onLogout,
              style: OutlinedButton.styleFrom(
                foregroundColor: _red,
                side: const BorderSide(color: _red),
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.logout),
              label: const Text('Keluar akun'),
            ),
          ],
        ),
      ),
    ],
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    color: Notebook.paper,
    child: child,
  );
}

class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value);
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
    decoration: const BoxDecoration(
      border: Border(bottom: BorderSide(color: Notebook.rule)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: const TextStyle(color: _muted, fontSize: 15),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 3,
          child: Text(
            (value ?? '').trim().isEmpty ? '-' : value!,
            textAlign: TextAlign.end,
            style: const TextStyle(
              color: _ink,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}
