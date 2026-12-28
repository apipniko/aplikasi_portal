import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../data/error_text.dart';
import '../../data/portal_repository.dart';
import '../../data/schedule_format.dart';
import '../../data/schedule_pdf.dart';

const _page = Color(0xFFF7F8F5);
const _ink = Color(0xFF111C2D);
const _green = Color(0xFF08492A);
const _primary = Color(0xFF0D6E3F);
const _blue = Color(0xFF004C76);
const _gold = Color(0xFFFBBF24);
const _brown = Color(0xFF855300);
const _unknownRoom = 'Ruang belum ditentukan';

class StudentScheduleScreen extends StatefulWidget {
  const StudentScheduleScreen({super.key});

  @override
  State<StudentScheduleScreen> createState() => _StudentScheduleScreenState();
}

class _StudentScheduleScreenState extends State<StudentScheduleScreen> {
  String selectedDay = portalWeekdayName(DateTime.now().weekday);
  List<({String day, _ScheduleSession session})>? _remoteSchedule;
  bool _loadingSchedule = false;
  String? _scheduleError;
  bool _savingPdf = false;
  Map<String, dynamic>? _scheduleContext;

  static const days = portalWeekdays;

  @override
  void initState() {
    super.initState();
    if (PortalRepository.hasActiveSession) _loadSchedule();
  }

  Future<void> _loadSchedule() async {
    setState(() {
      _loadingSchedule = true;
      _scheduleError = null;
    });
    try {
      final rows = await PortalRepository().studentSchedule();
      final scheduleContext = await PortalRepository().studentScheduleContext();
      scheduleContext['room'] = rows
          .map((row) => row['rooms'])
          .whereType<Map>()
          .firstOrNull;
      final sessions = <({String day, _ScheduleSession session})>[];
      const weekdayNames = portalWeekdays;
      for (final row in rows) {
        final weekday = (row['weekday'] as num).toInt();
        if (weekday < 1 || weekday > weekdayNames.length) continue;
        final teacher = row['teacher'];
        final room = row['rooms'];
        sessions.add((
          day: weekdayNames[weekday - 1],
          session: _ScheduleSession(
            subject: row['subject_name'] as String,
            start: _formatTime(row['starts_at']),
            end: _formatTime(row['ends_at']),
            title: row['subject_name'] as String,
            description: 'Jadwal pelajaran',
            accent: _primary,
            tint: const Color(0xFFE8F5EE),
            icon: Icons.menu_book,
            location: room is Map && room['name'] != null
                ? room['name'] as String
                : _unknownRoom,
            teacher: teacher is Map ? teacher['full_name'] as String? : null,
          ),
        ));
      }
      sessions.sort((a, b) {
        final dayOrder = days.indexOf(a.day).compareTo(days.indexOf(b.day));
        if (dayOrder != 0) return dayOrder;
        return a.session.start.compareTo(b.session.start);
      });
      final visibleDays = sessions.map((item) => item.day).toSet();
      final preferredDay = visibleDays.contains(selectedDay)
          ? selectedDay
          : days.firstWhere(visibleDays.contains, orElse: () => selectedDay);
      if (mounted) {
        setState(() {
          _remoteSchedule = sessions;
          _scheduleContext = scheduleContext;
          selectedDay = preferredDay;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _scheduleError = errorText(error));
    } finally {
      if (mounted) setState(() => _loadingSchedule = false);
    }
  }

  String get _className {
    final classroom = _scheduleContext?['classroom'];
    return classroom is Map
        ? 'Kelas ${classroom['grade']}${classroom['section'] ?? ''}'
        : '';
  }

  Future<void> _downloadPdf() async {
    final sessions = _remoteSchedule;
    if (_savingPdf || sessions == null || sessions.isEmpty) return;
    setState(() => _savingPdf = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final term = _scheduleContext?['term'];
      final year = term is Map ? term['academic_years'] : null;
      final homeroom = _scheduleContext?['homeroom_teacher'];
      final saved = await FilePicker.saveFile(
        fileName: schedulePdfFileName(_className),
        mimeType: 'application/pdf',
        dialogTitle: 'Simpan jadwal pelajaran',
        bytes: buildSchedulePdf(
          title: 'Jadwal Pelajaran $_className'.trim(),
          details: [
            [
              if (year is Map) 'Tahun ajaran ${year['name']}',
              if (term is Map) 'Semester ${term['period']}',
              if (homeroom is Map) 'Wali kelas: ${homeroom['full_name']}',
            ].join(' - '),
          ],
          rows: [
            for (final item in sessions)
              SchedulePdfRow(
                day: item.day,
                time: '${item.session.start} - ${item.session.end}',
                subject: item.session.subject,
                teacher: item.session.teacher ?? '',
                room: item.session.location == _unknownRoom
                    ? ''
                    : item.session.location,
              ),
          ],
        ),
      );
      // Null berarti pengguna membatalkan dialog simpan.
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
      if (mounted) setState(() => _savingPdf = false);
    }
  }

  List<_ScheduleSession> _demoScheduleFor(String day) {
    if (day != 'Senin') return const [];
    return const [
      _ScheduleSession(
        subject: 'Al-Islam',
        start: '07.30',
        end: '08.15',
        title: 'Al-Islam & Kemuhammadiyahan',
        description: 'Pembelajaran kelas 4A',
        accent: _primary,
        tint: Color(0xFFE8F5EE),
        icon: Icons.menu_book,
      ),
      _ScheduleSession(
        subject: 'Matematika',
        start: '08.15',
        end: '09.00',
        title: 'Matematika',
        description: 'Pembelajaran kelas 4A',
        accent: _blue,
        tint: Color(0xFFE0F2FE),
        icon: Icons.calculate,
      ),
      _ScheduleSession(
        subject: 'IPAS',
        start: '09.30',
        end: '10.15',
        title: 'IPAS',
        description: 'Pembelajaran kelas 4A',
        accent: _brown,
        tint: Color(0xFFFEF3C7),
        icon: Icons.science,
      ),
    ];
  }

  String _formatTime(dynamic value) {
    final parts = value.toString().split(':');
    return parts.length < 2 ? value.toString() : '${parts[0]}.${parts[1]}';
  }

  @override
  Widget build(BuildContext context) {
    final schedule = PortalRepository.hasActiveSession
        ? (_remoteSchedule ??
                  const <({String day, _ScheduleSession session})>[])
              .where((item) => item.day == selectedDay)
              .map((item) => item.session)
              .toList()
        : _demoScheduleFor(selectedDay);

    return Scaffold(
      backgroundColor: _page,
      body: Column(
        children: [
          const _ScheduleHeader(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              children: [
                _ClassInfoCard(contextData: _scheduleContext),
                if (_remoteSchedule?.isNotEmpty ?? false) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _savingPdf ? null : _downloadPdf,
                      style: FilledButton.styleFrom(
                        backgroundColor: _primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                      icon: const Icon(Icons.download, size: 18),
                      label: Text(
                        _savingPdf ? 'Menyimpan…' : 'Unduh Jadwal PDF',
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                Container(
                  height: 58,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEDEFEB),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: const Color(0xFFE1E5E0)),
                  ),
                  child: Row(
                    children: [
                      for (final day in days)
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => setState(() => selectedDay = day),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: selectedDay == day
                                    ? Colors.white
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                boxShadow: selectedDay == day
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
                                day,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: selectedDay == day
                                      ? _primary
                                      : const Color(0xFF68716A),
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
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Jadwal Hari $selectedDay',
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Text(
                      '${schedule.length} pelajaran',
                      style: const TextStyle(
                        color: _primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_loadingSchedule)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_scheduleError != null)
                  _ScheduleMessage(
                    message: _scheduleError!,
                    onRetry: _loadSchedule,
                  )
                else if (schedule.isEmpty)
                  _ScheduleMessage(
                    message: 'Belum ada jadwal untuk hari $selectedDay.',
                  )
                else
                  ...schedule.map(
                    (session) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _LearningSession(session: session),
                    ),
                  ),
                const SizedBox(height: 12),
                const Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.info_outline, size: 15, color: Colors.black45),
                      SizedBox(width: 5),
                      Text(
                        'SD Muhammadiyah Tamantirto',
                        style: TextStyle(color: Colors.black45, fontSize: 10),
                      ),
                    ],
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

class _ScheduleHeader extends StatelessWidget {
  const _ScheduleHeader();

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
                  'Jadwal Pelajaran',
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

class _ClassInfoCard extends StatelessWidget {
  const _ClassInfoCard({this.contextData});
  final Map<String, dynamic>? contextData;

  @override
  Widget build(BuildContext context) {
    final classroom = contextData?['classroom'];
    final term = contextData?['term'];
    final year = term is Map ? term['academic_years'] : null;
    final room = contextData?['room'];
    final homeroom = contextData?['homeroom_teacher'];
    final className = classroom is Map
        ? 'Kelas ${classroom['grade']}${classroom['section'] ?? ''}'
        : 'Rombel belum ditetapkan';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        children: [
          Stack(
            children: [
              Positioned(
                right: -22,
                bottom: -22,
                child: Container(
                  width: 110,
                  height: 110,
                  decoration: const BoxDecoration(
                    color: Color(0x80E8F5EE),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      _SmallPill(
                        text: year is Map
                            ? 'Tahun Ajaran ${year['name']}'
                            : 'Tahun ajaran aktif',
                        background: Color(0xFFE8F5EE),
                        foreground: _primary,
                      ),
                      _SmallPill(
                        text:
                            'Semester ${term is Map ? term['period'] ?? 'aktif' : 'aktif'}',
                        background: Color(0xFFDEE8FF),
                        foreground: Color(0xFF3F4941),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Jadwal Belajar $className',
                              style: TextStyle(
                                color: _ink,
                                fontSize: 22,
                                height: 1.2,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            SizedBox(height: 5),
                            Row(
                              children: [
                                Icon(Icons.location_on, size: 16, color: _blue),
                                SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    'Rombel ${classroom is Map ? classroom['name'] ?? className : className} • ${room is Map ? room['name'] ?? 'Ruang belum ditentukan' : 'Ruang belum ditentukan'}',
                                    maxLines: 2,
                                    style: TextStyle(
                                      color: Colors.black54,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5EE),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.calendar_month,
                          color: _primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F3FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: _gold,
                  child: Text(
                    homeroom is Map && homeroom['full_name'] is String
                        ? (homeroom['full_name'] as String)
                              .split(' ')
                              .take(2)
                              .map((part) => part.isEmpty ? '' : part[0])
                              .join()
                              .toUpperCase()
                        : '—',
                    style: TextStyle(
                      color: _ink,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Wali Kelas',
                        style: TextStyle(color: Colors.black54, fontSize: 10),
                      ),
                      Text(
                        homeroom is Map
                            ? homeroom['full_name'] as String? ??
                                  'Belum ditetapkan'
                            : 'Belum ditetapkan',
                        style: TextStyle(
                          color: _ink,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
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

class _SmallPill extends StatelessWidget {
  const _SmallPill({
    required this.text,
    required this.background,
    required this.foreground,
  });

  final String text;
  final Color background, foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

BoxDecoration get _cardDecoration => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(14),
  boxShadow: const [
    BoxShadow(color: Color(0x0D000000), blurRadius: 8, offset: Offset(0, 2)),
  ],
);

class _ScheduleSession {
  const _ScheduleSession({
    required this.subject,
    required this.start,
    required this.end,
    required this.title,
    required this.description,
    required this.accent,
    required this.tint,
    required this.icon,
    this.location = 'Ruang Kelas 04',
    this.teacher,
  });

  final String subject, start, end, title, description, location;
  final String? teacher;
  final Color accent, tint;
  final IconData icon;
}

class _ScheduleMessage extends StatelessWidget {
  const _ScheduleMessage({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: _cardDecoration,
    child: Row(
      children: [
        const Icon(Icons.info_outline, color: _primary),
        const SizedBox(width: 10),
        Expanded(child: Text(message, style: const TextStyle(fontSize: 12))),
        if (onRetry != null)
          IconButton(
            tooltip: 'Coba lagi',
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, color: _primary),
          ),
      ],
    ),
  );
}

class _LearningSession extends StatelessWidget {
  const _LearningSession({required this.session});

  final _ScheduleSession session;

  @override
  Widget build(BuildContext context) {
    final isBreak = session.subject == 'Istirahat';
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
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 76,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.start,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  session.end,
                  style: const TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            width: 3,
            height: 42,
            decoration: BoxDecoration(
              color: isBreak ? _gold : session.accent,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.title,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isBreak
                      ? 'Waktu istirahat'
                      : [
                          session.location,
                          if (session.teacher != null) session.teacher!,
                        ].join(' · '),
                  style: const TextStyle(color: Colors.black54, fontSize: 11),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (isBreak)
            const Icon(Icons.free_breakfast_outlined, color: _brown, size: 19),
        ],
      ),
    );
  }
}
