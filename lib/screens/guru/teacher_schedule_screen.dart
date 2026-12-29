import 'package:flutter/material.dart';

import '../../widgets/subject_color.dart';
import '../../data/portal_repository.dart';
import '../../data/schedule_format.dart';
import '../../data/schedule_pdf.dart';
import '../../widgets/schedule_pdf_button.dart';

const _green = Color(0xFF0D6E3F);
const _ink = Color(0xFF111C2D);
const _muted = Color(0xFF64748B);

class TeacherScheduleScreen extends StatefulWidget {
  const TeacherScheduleScreen({super.key});
  @override
  State<TeacherScheduleScreen> createState() => _TeacherScheduleScreenState();
}

class _TeacherScheduleScreenState extends State<TeacherScheduleScreen> {
  int selectedDay = (DateTime.now().weekday - 1).clamp(0, 4);
  Future<List<Map<String, dynamic>>>? scheduleFuture;
  static const days = portalWeekdays;

  @override
  void initState() {
    super.initState();
    if (PortalRepository.hasActiveSession) {
      scheduleFuture = PortalRepository().teacherSchedule();
    }
  }

  String _time(dynamic value) {
    final parts = value.toString().split(':');
    return parts.length < 2 ? value.toString() : '${parts[0]}.${parts[1]}';
  }

  String _className(dynamic classroom) {
    if (classroom is! Map || classroom['grade'] == null) return 'Kelas';
    return 'Kelas ${classroom['grade']}${classroom['section'] ?? ''}';
  }

  Widget _remoteSchedule() {
    final future = scheduleFuture;
    if (future == null) return const SizedBox.shrink();
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return _ScheduleNotice(
            message: 'Jadwal belum dapat dimuat.',
            onRetry: () => setState(() {
              scheduleFuture = PortalRepository().teacherSchedule();
            }),
          );
        }
        final rows =
            (snapshot.data ?? [])
                .where(
                  (row) => (row['weekday'] as num).toInt() == selectedDay + 1,
                )
                .toList()
              ..sort(
                (a, b) => (a['starts_at'] as String).compareTo(
                  b['starts_at'] as String,
                ),
              );
        if (rows.isEmpty) {
          return const _ScheduleNotice(
            message: 'Belum ada jadwal mengajar pada hari ini.',
          );
        }
        return Column(
          children: [
            for (final row in rows) ...[
              _SessionCard(
                time:
                    '${_time(row['starts_at'])} - ${_time(row['ends_at'])} WIB',
                session: row['subject_name'] == 'Istirahat'
                    ? 'Istirahat'
                    : 'Sesi',
                title: row['subject_name'] as String,
                detail:
                    '${_className(row['classrooms'])} · ${_roomName(row['rooms'])}',
                status: row['subject_name'] == 'Istirahat'
                    ? 'Waktu istirahat'
                    : 'Terjadwal',
                color: subjectColor(row['subject_name'] as String),
              ),
              const SizedBox(height: 8),
            ],
          ],
        );
      },
    );
  }

  Future<SchedulePdfData> _pdfData(List<Map<String, dynamic>> rows) async {
    final (profile, term) = await (
      PortalRepository().currentProfile(),
      PortalRepository().currentTerm(),
    ).wait;
    final year = term?['academic_years'];
    final name = profile['full_name'] as String? ?? '';
    final sorted =
        [
          for (final row in rows)
            if ((row['weekday'] as num) >= 1 &&
                (row['weekday'] as num) <= days.length)
              row,
        ]..sort((a, b) {
          final day = (a['weekday'] as num).compareTo(b['weekday'] as num);
          return day != 0
              ? day
              : (a['starts_at'] as String).compareTo(b['starts_at'] as String);
        });
    return (
      fileName: schedulePdfFileName('Mengajar $name'),
      title: 'Jadwal Mengajar $name'.trim(),
      details: [
        [
          if (year is Map) 'Tahun ajaran ${year['name']}',
          if (term != null) 'Semester ${term['period']}',
        ].join(' - '),
      ],
      detailLabel: 'Kelas',
      rows: [
        for (final row in sorted)
          SchedulePdfRow(
            day: days[(row['weekday'] as num).toInt() - 1],
            time: '${_time(row['starts_at'])} - ${_time(row['ends_at'])}',
            subject: row['subject_name'] as String,
            detail: _className(row['classrooms']),
            room: (row['rooms'] as Map?)?['name'] as String? ?? '',
          ),
      ],
    );
  }

  String _roomName(dynamic room) => room is Map && room['name'] != null
      ? room['name'] as String
      : 'Ruang belum ditentukan';

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
    children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF0F3FF),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _StatusBadge(
                    scheduleFuture == null
                        ? 'Jadwal Contoh'
                        : 'Jadwal dari data sekolah',
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Jadwal & Agenda Guru',
                    style: TextStyle(
                      color: _ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    scheduleFuture == null
                        ? 'Contoh tampilan jadwal'
                        : 'Jadwal kelas yang ditugaskan kepada Anda',
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            _IconTile(Icons.calendar_month),
          ],
        ),
      ),
      const SizedBox(height: 16),
      const Text(
        'Pilih Hari',
        style: TextStyle(color: _ink, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      Material(
        color: Colors.transparent,
        child: Container(
          height: 58,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFFEDEFEB),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: const Color(0xFFE1E5E0)),
          ),
          child: Row(
            children: [
              for (var index = 0; index < days.length; index++)
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => selectedDay = index),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selectedDay == index
                            ? Colors.white
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: selectedDay == index
                            ? const [
                                BoxShadow(
                                  color: Color(0x12000000),
                                  blurRadius: 4,
                                  offset: Offset(0, 1),
                                ),
                              ]
                            : null,
                      ),
                      child: Text(
                        days[index],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selectedDay == index ? _green : _muted,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 16),
      Text(
        'Jadwal Mengajar ${days[selectedDay]}',
        style: const TextStyle(color: _ink, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 8),
      if (scheduleFuture == null) ...[
        const _SessionCard(
          time: '07.30 - 09.00 WIB',
          session: 'Sesi 1',
          title: 'Kemuhammadiyahan',
          detail: 'Kelas 4A • Ruang K-202',
          status: 'Modul Bab 4 Siap',
          color: _green,
        ),
        const SizedBox(height: 8),
        const _SessionCard(
          time: '09.30 - 10.15 WIB',
          session: 'Sesi 2 • Ibadah',
          title: 'Bimbingan Adab & Sholat Dhuha',
          detail: 'Musholla Utama',
          status: 'Pembiasaan karakter islami',
          color: Color(0xFFFBBF24),
        ),
        const SizedBox(height: 8),
        const _SessionCard(
          time: '10.30 - 11.45 WIB',
          session: 'Sesi 3',
          title: 'Kemuhammadiyahan',
          detail: 'Kelas 4B • Ruang K-203',
          status: 'Bahan Ajar Terhubung',
          color: _green,
        ),
      ] else
        _remoteSchedule(),
      const SizedBox(height: 16),
      if (scheduleFuture == null) ...[
        const Text(
          'Rencana Agenda Mendatang',
          style: TextStyle(color: _ink, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const _AgendaCard(
          date: '10\nMar',
          title: 'Persiapan PTS Genap',
          detail: 'Penyusunan kisi-kisi dan naskah soal Kemuhammadiyahan.',
        ),
        const SizedBox(height: 8),
        const _AgendaCard(
          date: '🌙',
          title: 'Pendampingan Baitul Arqam Ramadhan',
          detail: 'Tadarus dan halaqah santri kelas 4A.',
        ),
        const SizedBox(height: 12),
      ],
      FutureBuilder<List<Map<String, dynamic>>>(
        future: scheduleFuture,
        builder: (context, snapshot) {
          final rows = snapshot.data ?? const [];
          if (rows.isEmpty) return const SizedBox.shrink();
          return SchedulePdfButton(load: () => _pdfData(rows));
        },
      ),
    ],
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFE8F5EE),
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      text,
      style: const TextStyle(
        color: _green,
        fontSize: 11,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class _IconTile extends StatelessWidget {
  const _IconTile(this.icon);
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    decoration: BoxDecoration(
      color: _green,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, color: Colors.white),
  );
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.time,
    required this.session,
    required this.title,
    required this.detail,
    required this.status,
    required this.color,
  });

  final String time, session, title, detail, status;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final parts = time.replaceFirst(' WIB', '').split(' - ');
    final start = parts.isNotEmpty ? parts.first : time;
    final end = parts.length > 1 ? parts.last : '';
    final isBreak = session == 'Istirahat';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        color: isBreak ? const Color(0xFFFFF8E7) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isBreak ? const Color(0xFFF0D99B) : const Color(0xFFE3E8E3),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 76,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  start,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  end,
                  style: const TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            width: 3,
            height: 42,
            decoration: BoxDecoration(
              color: isBreak ? const Color(0xFFFBBF24) : color,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isBreak ? 'Waktu istirahat' : detail,
                  style: const TextStyle(color: Colors.black54, fontSize: 11),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (isBreak)
            const Icon(
              Icons.free_breakfast_outlined,
              color: Color(0xFF855300),
              size: 19,
            ),
        ],
      ),
    );
  }
}

class _AgendaCard extends StatelessWidget {
  const _AgendaCard({
    required this.date,
    required this.title,
    required this.detail,
  });
  final String date, title, detail;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFFEF3C7),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            date,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF855300),
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _ink,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(detail, style: const TextStyle(color: _muted, fontSize: 12)),
            ],
          ),
        ),
      ],
    ),
  );
}

class _ScheduleNotice extends StatelessWidget {
  const _ScheduleNotice({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const Icon(Icons.info_outline, color: _green),
        const SizedBox(width: 8),
        Expanded(child: Text(message, style: const TextStyle(fontSize: 12))),
        if (onRetry != null)
          IconButton(onPressed: onRetry, icon: const Icon(Icons.refresh)),
      ],
    ),
  );
}
