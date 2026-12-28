import 'package:flutter/material.dart';

import '../../data/error_text.dart';
import '../../data/portal_repository.dart';
import '../../data/schedule_format.dart';
import '../../data/schedule_pdf.dart';
import '../../widgets/notebook.dart';
import '../../widgets/schedule_pdf_button.dart';

const _page = Color(0xFFEDF2F6);
const _ink = Color(0xFF17264A);
const _primary = Color(0xFF0B6B3A);
const _blue = Color(0xFF004C76);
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

  String? get _homeroomNote {
    final homeroom = _scheduleContext?['homeroom_teacher'];
    return homeroom is Map ? 'Wali kelas ${homeroom['full_name']}' : null;
  }

  Future<SchedulePdfData> _pdfData() async {
    final term = _scheduleContext?['term'];
    final year = term is Map ? term['academic_years'] : null;
    final homeroom = _scheduleContext?['homeroom_teacher'];
    return (
      fileName: schedulePdfFileName(_className),
      title: 'Jadwal Pelajaran $_className'.trim(),
      details: [
        [
          if (year is Map) 'Tahun ajaran ${year['name']}',
          if (term is Map) 'Semester ${term['period']}',
          if (homeroom is Map) 'Wali kelas: ${homeroom['full_name']}',
        ].join(' - '),
      ],
      detailLabel: 'Guru',
      rows: [
        for (final item
            in _remoteSchedule ??
                const <({String day, _ScheduleSession session})>[])
          SchedulePdfRow(
            day: item.day,
            time: '${item.session.start} - ${item.session.end}',
            subject: item.session.subject,
            detail: item.session.teacher ?? '',
            room: item.session.location == _unknownRoom
                ? ''
                : item.session.location,
          ),
      ],
    );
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
        tint: Color(0xFFE6EEF5),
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
          PageTitle(
            _className.isEmpty ? 'Jadwal pelajaran' : 'Jadwal $_className',
            note: _homeroomNote,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
              children: [
                if (_remoteSchedule?.isNotEmpty ?? false) ...[
                  SchedulePdfButton(load: _pdfData),
                ],
                const SizedBox(height: 18),
                Container(
                  height: 58,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0E8EF),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFC9D8E5)),
                  ),
                  child: Row(
                    children: [
                      for (final day in days)
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => setState(() => selectedDay = day),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: selectedDay == day
                                    ? Colors.white
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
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
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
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
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${schedule.length} pelajaran',
                      style: const TextStyle(
                        color: _primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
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
                  NotebookSheet(
                    rows: [
                      for (final session in schedule)
                        NotebookRow(
                          lead: session.start,
                          leadNote: session.end,
                          title: session.title,
                          note: session.subject == 'Istirahat'
                              ? null
                              : [?session.teacher, session.location].join(', '),
                          subject: session.subject,
                          quiet: session.subject == 'Istirahat',
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

BoxDecoration get _cardDecoration =>
    BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6));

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
        Expanded(child: Text(message, style: const TextStyle(fontSize: 14))),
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
