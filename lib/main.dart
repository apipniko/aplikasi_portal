import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'screens/change_password_screen.dart';
import 'screens/login_screen.dart';
import 'screens/portal_routes.dart';
import 'screens/siswa/student_dashboard_screen.dart';
import 'screens/siswa/student_schedule_screen.dart';
import 'screens/siswa/student_materials_screen.dart';
import 'screens/siswa/student_profile_screen.dart';
import 'screens/siswa/student_grades_screen.dart';
import 'screens/announcements_screen.dart';
import 'screens/guru/teacher_dashboard_screen.dart';
import 'screens/guru/teacher_schedule_screen.dart';
import 'screens/guru/teacher_materials_screen.dart';
import 'screens/guru/teacher_gradebook_screen.dart';
import 'widgets/notebook.dart';
import 'data/error_text.dart';
import 'data/portal_repository.dart';
import 'data/apk_update_service.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
);
const demoMode = bool.fromEnvironment('DEMO_MODE', defaultValue: false);
bool get backendConfigured =>
    supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (backendConfigured) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
  }
  runApp(const MadaniApp());
}

class MadaniApp extends StatelessWidget {
  const MadaniApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Madani Belajar',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'Andika',
      scaffoldBackgroundColor: const Color(0xFFEDF2F6),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF0B6B3A),
        primary: Notebook.green,
        surface: const Color(0xFFEDF2F6),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: const BorderSide(color: Color(0xFFC9D8E5)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: Color(0xFFC9D8E5)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: Color(0xFFC9D8E5)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(6),
          borderSide: const BorderSide(color: Color(0xFF0B6B3A), width: 1.5),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: Notebook.paper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(8)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? Notebook.green
                : Notebook.pencil,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: 'Andika',
            fontSize: 12,
            color: states.contains(WidgetState.selected)
                ? Notebook.green
                : Notebook.pencil,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w400,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
      ),
    ),
    home: const _StartGate(),
  );
}

Widget _loginPage() =>
    const _UpdateShell(child: LoginScreen(onLogin: loginToPortal));

/// Melanjutkan sesi yang tersimpan tanpa meminta login ulang.
class _StartGate extends StatefulWidget {
  const _StartGate();
  @override
  State<_StartGate> createState() => _StartGateState();
}

class _StartGateState extends State<_StartGate> {
  Future<String?>? _role;

  @override
  void initState() {
    super.initState();
    if (backendConfigured && PortalRepository.hasActiveSession) {
      _role = _restore();
    }
  }

  Future<String?> _restore() async {
    try {
      final profile = await PortalRepository().currentProfile();
      final role = portalRoleLabel(profile['role'] as String?);
      if (profile['status'] == 'aktif' && role != null) return role;
    } on AuthRetryableFetchException {
      rethrow;
    } on AuthException {
      // Sesi sudah tidak berlaku; pengguna perlu masuk kembali.
    } on PostgrestException catch (error) {
      // PGRST116: profil tidak lagi dapat dibaca oleh akun ini.
      if (error.code != 'PGRST116') rethrow;
    }
    await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final role = _role;
    if (role == null) return _loginPage();
    return FutureBuilder<String?>(
      future: role,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      errorText(snapshot.error),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => setState(() {
                        _role = _restore();
                      }),
                      child: const Text('Coba lagi'),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _role = null),
                      child: const Text('Masuk dengan akun lain'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        final restored = snapshot.data;
        return restored == null ? _loginPage() : PortalHome(role: restored);
      },
    );
  }
}

String? portalRoleLabel(String? role) => switch (role) {
  'guru' => 'Guru',
  'siswa' => 'Siswa',
  _ => null,
};

Future<void> loginToPortal(
  BuildContext context,
  String identity,
  String password,
) async {
  if (!backendConfigured) {
    if (demoMode) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => const PortalHome(role: 'Siswa'),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Backend belum dikonfigurasi untuk aplikasi ini.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
    return;
  }

  try {
    final client = Supabase.instance.client;
    final response = await client.functions.invoke(
      'identity-sign-in',
      body: {'identity_number': identity, 'password': password},
    );
    if (response.data is! Map) {
      throw const PortalException('Login belum dapat diproses. Coba lagi.');
    }

    final payload = Map<String, dynamic>.from(response.data as Map);
    final profile = Map<String, dynamic>.from(payload['profile'] as Map);
    final role = profile['role'] as String?;
    if (role == 'admin') {
      throw const PortalException('Admin masuk melalui halaman web /admin/.');
    }
    final resolvedRole = portalRoleLabel(role);
    if (resolvedRole == null) {
      throw const PortalException(
        'Peran akun tidak dikenali. Hubungi administrator.',
      );
    }

    await client.auth.setSession(payload['refresh_token'] as String);
    if (!context.mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => PortalHome(role: resolvedRole)),
    );
  } catch (error) {
    if (!context.mounted) return;
    // supabase_flutter melempar FunctionException untuk status selain 2xx.
    if (error is FunctionException && error.status == 401) {
      await showLoginCredentialError(context);
      return;
    }
    final details = error is FunctionException ? error.details : null;
    final message = details is Map && details['error'] is String
        ? details['error'] as String
        : error is PortalException
        ? error.message
        : 'Login belum dapat diproses. Periksa koneksi, lalu coba lagi.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }
}

Future<void> showLoginCredentialError(BuildContext context) => showDialog<void>(
  context: context,
  builder: (dialogContext) => AlertDialog(
    title: const Text('Login gagal'),
    content: const Text('NISN/NIP/NBM atau sandi salah'),
    actions: [
      FilledButton(
        onPressed: () => Navigator.pop(dialogContext),
        child: const Text('Coba lagi'),
      ),
    ],
  ),
);

class _UpdateShell extends StatefulWidget {
  const _UpdateShell({required this.child});
  final Widget child;
  @override
  State<_UpdateShell> createState() => _UpdateShellState();
}

class _UpdateShellState extends State<_UpdateShell> {
  bool checking = false;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: widget.child,
    floatingActionButton: apkUpdateManifestUrl.isEmpty
        ? null
        : FloatingActionButton.small(
            tooltip: 'Periksa pembaruan',
            onPressed: checking ? null : _check,
            child: checking
                ? const CircularProgressIndicator()
                : const Icon(Icons.system_update_alt),
          ),
  );
  Future<void> _check() async {
    setState(() => checking = true);
    await checkForAppUpdate(context);
    if (mounted) setState(() => checking = false);
  }
}

Future<void> checkForAppUpdate(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final info = await PackageInfo.fromPlatform();
    final current = int.tryParse(info.buildNumber) ?? 1;
    final update = await const ApkUpdateService().checkForUpdate(current);
    if (!context.mounted) return;
    if (update == null) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Aplikasi sudah versi terbaru.')),
      );
      return;
    }
    final install = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Pembaruan ${update.versionName} tersedia'),
        content: Text(update.notes),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Nanti'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Unduh & pasang'),
          ),
        ],
      ),
    );
    if (install == true) {
      await const ApkUpdateService().downloadAndInstall(
        update,
        currentVersionCode: current,
      );
    }
  } catch (error) {
    {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            error is FormatException ? 'Update gagal: ${error.message}' : 'Update gagal. Izinkan pemasangan dari aplikasi ini, lalu coba lagi.',
          ),
        ),
      );
    }
  }
}

class PortalHome extends StatefulWidget {
  const PortalHome({super.key, required this.role});
  final String role;
  @override
  State<PortalHome> createState() => _PortalHomeState();
}

class _PortalHomeState extends State<PortalHome> {
  int selected = 0;
  bool _leaving = false;
  StreamSubscription<AuthState>? _authChanges;
  Future<Map<String, dynamic>>? _profile;
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  bool get isTeacher => widget.role == 'Guru';

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Keluar akun?'),
        content: const Text('Anda akan kembali ke halaman masuk.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (backendConfigured) {
      try {
        await Supabase.instance.client.auth.signOut();
      } catch (_) {
        // Sesi di perangkat tetap terhapus walau server tidak terjangkau.
      }
    }
    _showLogin();
  }

  void _showLogin() {
    if (!mounted || _leaving) return;
    _leaving = true;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => _loginPage()),
      (_) => false,
    );
  }

  @override
  void initState() {
    super.initState();
    if (!backendConfigured) return;
    if (isTeacher) _profile = PortalRepository().currentProfile();
    _authChanges = Supabase.instance.client.auth.onAuthStateChange.listen((
      change,
    ) {
      if (change.event == AuthChangeEvent.signedOut) _showLogin();
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _authChanges?.cancel();
    super.dispose();
  }

  List<Widget> get pages => isTeacher
      ? const [
          TeacherDashboardScreen(),
          TeacherMaterialsScreen(),
          TeacherGradebookScreen(),
          TeacherScheduleScreen(),
        ]
      : [
          const StudentDashboardScreen(),
          const StudentScheduleScreen(),
          const StudentMaterialsScreen(),
          const StudentGradesScreen(),
          const AnnouncementsScreen(),
          StudentProfileScreen(
            onLogout: _confirmLogout,
            onCheckUpdate: apkUpdateManifestUrl.isEmpty
                ? null
                : () => checkForAppUpdate(context),
          ),
        ];
  @override
  Widget build(BuildContext context) => Scaffold(
    key: _scaffoldKey,
    backgroundColor: const Color(0xFFEDF2F6),
    appBar: isTeacher
        ? _TeacherHeader(
            profile: _profile,
            onMenu: () => _scaffoldKey.currentState?.openDrawer(),
            onLogout: () => _confirmLogout(),
          )
        : null,
    // Halaman siswa tidak memakai AppBar, jadi bilah status perlu dihindari.
    body: SafeArea(top: !isTeacher, child: pages[selected]),
    drawer: !isTeacher
        ? null
        : Drawer(
            child: SafeArea(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  const DrawerHeader(
                    decoration: BoxDecoration(color: Color(0xFF0B6B3A)),
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      child: Text(
                        'Madani Belajar\nSD Muhammadiyah Tamantirto',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  for (final group in const ['Guru']) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 5),
                      child: Text(
                        group,
                        style: const TextStyle(
                          color: Color(0xFF0B6B3A),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    for (final route in portalRoutes.where(
                      (r) => r.group == group,
                    ))
                      ListTile(
                        title: Text(route.title),
                        leading: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute<void>(builder: (_) => route.page),
                          );
                        },
                      ),
                  ],
                  if (apkUpdateManifestUrl.isNotEmpty)
                    ListTile(
                      title: const Text('Periksa pembaruan'),
                      leading: const Icon(Icons.system_update_alt),
                      onTap: () {
                        Navigator.pop(context);
                        checkForAppUpdate(this.context);
                      },
                    ),
                  if (backendConfigured)
                    ListTile(
                      title: const Text('Ganti PIN / Kata Sandi'),
                      leading: const Icon(Icons.lock_reset),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                ChangePasswordScreen(isTeacher: isTeacher),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: selected,
      onDestinationSelected: (i) => setState(() => selected = i),
      backgroundColor: Colors.white,
      elevation: 0,
      indicatorColor: Colors.transparent,
      height: 68,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      destinations: isTeacher
          ? const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                label: 'Beranda',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                label: 'Materi & Tugas',
              ),
              NavigationDestination(
                icon: Icon(Icons.assignment_turned_in_outlined),
                label: 'Input Nilai',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_today_outlined),
                label: 'Jadwal',
              ),
            ]
          : const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                label: 'Beranda',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                label: 'Jadwal',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                label: 'Materi',
              ),
              NavigationDestination(
                icon: Icon(Icons.bar_chart_outlined),
                label: 'Nilai',
              ),
              NavigationDestination(
                icon: Icon(Icons.campaign_outlined),
                label: 'Info',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                label: 'Profil',
              ),
            ],
    ),
  );
}

class _TeacherHeader extends StatelessWidget implements PreferredSizeWidget {
  const _TeacherHeader({
    required this.profile,
    required this.onMenu,
    required this.onLogout,
  });
  final Future<Map<String, dynamic>>? profile;
  final VoidCallback onMenu;
  final VoidCallback onLogout;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: FutureBuilder<Map<String, dynamic>>(
      future: profile,
      builder: (context, snapshot) {
        final profile = snapshot.data;
        return Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: const BoxDecoration(color: Colors.white),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Menu',
                onPressed: onMenu,
                icon: Image.asset(
                  'assets/images/school_logo.png',
                  width: 42,
                  height: 42,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SD Muhammadiyah Tamantirto',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Color(0xFF0B6B3A),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${profile?['assignment_label'] as String? ?? 'Guru'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Color(0xFF56627A), fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Keluar akun',
                onPressed: onLogout,
                icon: const Icon(Icons.logout, color: Color(0xFF0B6B3A)),
              ),
            ],
          ),
        );
      },
    ),
  );
}
