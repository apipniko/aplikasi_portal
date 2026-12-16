import 'package:flutter/material.dart';

import '../../data/portal_repository.dart';

const _page = Color(0xFFF7F8F5);
const _ink = Color(0xFF111C2D);
const _green = Color(0xFF08492A);
const _primary = Color(0xFF0D6E3F);
const _blue = Color(0xFF004C76);
const _gold = Color(0xFFFBBF24);
const _brown = Color(0xFF855300);

class StudentScheduleScreen extends StatefulWidget {
  const StudentScheduleScreen({super.key});

  @override
  State<StudentScheduleScreen> createState() => _StudentScheduleScreenState();
}

class _StudentScheduleScreenState extends State<StudentScheduleScreen> {
  String selectedDay = _weekdayFor(DateTime.now().weekday);
  List<({String day, _ScheduleSession session})>? _remoteSchedule;
  bool _loadingSchedule = false;
  String? _scheduleError;
  Map<String, dynamic>? _scheduleContext;

  static const days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'];

  static String _weekdayFor(int weekday) =>
      weekday >= 1 && weekday <= days.length ? days[weekday - 1] : 'Senin';

  @override
  void initState() {
    super.initState();
    if (PortalRepository.hasActiveSession) _loadSchedule();
  }

  Future<void> _loadSchedule() async {
    setState(() => _loadingSchedule = true);
    try {
      final rows = await PortalRepository().studentSchedule();
      final scheduleContext = await PortalRepository().studentScheduleContext();
      scheduleContext['room'] = rows
          .map((row) => row['rooms'])
          .whereType<Map>()
          .firstOrNull;
      final sessions = <({String day, _ScheduleSession session})>[];
      const weekdayNames = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'];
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
                : 'Ruang belum ditentukan',
            teacher: teacher is Map ? teacher['full_name'] as String? : null,
          ),
        ));
      }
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
      if (mounted) setState(() => _scheduleError = error.toString());
    } finally {
      if (mounted) setState(() => _loadingSchedule = false);
    }
  }

  String _formatTime(dynamic value) {
    final parts = value.toString().split(':');
    return parts.length < 2 ? value.toString() : '${parts[0]}.${parts[1]}';
  }

  @override
  Widget build(BuildContext context) {
    final schedule =
        (_remoteSchedule ?? const <({String day, _ScheduleSession session})>[])
            .where((item) => item.day == selectedDay)
            .map((item) => item.session)
            .toList();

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
                SizedBox(
                  height: 40,
                  child: FilledButton.icon(
                    onPressed: null,
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    icon: const Icon(Icons.download, size: 17),
                    label: const Text(
                      'Unduhan PDF belum tersedia',
                      style: TextStyle(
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

class _SchoolTimeBanner extends StatelessWidget {
  const _SchoolTimeBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        children: [
          SizedBox(
            width: 36,
            height: 36,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Color(0x66FBBF24),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.notifications_active, size: 20, color: _brown),
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'WAKTU UTAMA SEKOLAH',
                  style: TextStyle(
                    color: _brown,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  'Bel Masuk: 07.15 WIB • Shalat Dzuhur: 11.45 WIB',
                  style: TextStyle(
                    color: _brown,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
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
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE3E8E3)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0B000000),
            blurRadius: 9,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: session.tint,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'MATA PELAJARAN',
              style: TextStyle(
                color: session.accent,
                fontSize: 10,
                fontWeight: FontWeight.w900,
                letterSpacing: .5,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            session.title,
            style: const TextStyle(
              color: _ink,
              fontSize: 20,
              height: 1.25,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.meeting_room_outlined, size: 15, color: _blue),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  session.location,
                  style: const TextStyle(color: Colors.black54, fontSize: 11),
                ),
              ),
              if (session.teacher != null) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 7),
                  child: Icon(Icons.circle, size: 4, color: Colors.black26),
                ),
                Flexible(
                  child: Text(
                    session.teacher!,
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: Colors.black54, fontSize: 10),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F6F5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE7E9E7)),
            ),
            child: Row(
              children: [
                Text(
                  session.start,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Divider(height: 1, color: Color(0xFFD5D9D5)),
                  ),
                ),
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFE0E4E0)),
                  ),
                  child: const Icon(
                    Icons.arrow_forward,
                    size: 18,
                    color: _primary,
                  ),
                ),
                const Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: Divider(height: 1, color: Color(0xFFD5D9D5)),
                  ),
                ),
                Text(
                  session.end,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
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

class _SuppliesCard extends StatelessWidget {
  const _SuppliesCard();

  @override
  Widget build(BuildContext context) {
    const supplies = [
      (Icons.menu_book, _primary, 'Buku Tulis Qur’an', 'Tajwid & Hafalan'),
      (Icons.science, _blue, 'IPAS Merdeka Bab 5', 'Modul & Alat Tulis'),
      (
        Icons.accessibility_new,
        _brown,
        'Alat Shalat / Mukena',
        'Dzuhur & Dhuha',
      ),
      (Icons.water_drop, _blue, 'Tumbler Air Minum', 'Bawa dari rumah'),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              SizedBox(
                width: 32,
                height: 32,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xFFE8F5EE),
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                  ),
                  child: Icon(Icons.backpack, color: _primary, size: 20),
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Perlengkapan Hari Ini',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                'Wajib Dibawa',
                style: TextStyle(color: Colors.black54, fontSize: 10),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 2.2,
            children: [
              for (final item in supplies)
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F3FF),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(item.$1, size: 19, color: item.$2),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.$3,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: _ink,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              item.$4,
                              style: const TextStyle(
                                color: Colors.black54,
                                fontSize: 9,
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
        ],
      ),
    );
  }
}
