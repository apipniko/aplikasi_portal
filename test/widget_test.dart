import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:apk_sd_muh_tamantirto/main.dart';
import 'package:apk_sd_muh_tamantirto/screens/announcements_screen.dart';
import 'package:apk_sd_muh_tamantirto/screens/guru/grade_submission_screen.dart';
import 'package:apk_sd_muh_tamantirto/screens/guru/teacher_materials_screen.dart';
import 'package:apk_sd_muh_tamantirto/screens/guru/teacher_dashboard_screen.dart';
import 'package:apk_sd_muh_tamantirto/screens/portal_routes.dart';
import 'package:apk_sd_muh_tamantirto/screens/siswa/pending_assignments_screen.dart';
import 'package:apk_sd_muh_tamantirto/screens/siswa/student_dashboard_screen.dart';

class _EmptyAsyncStorage extends GotrueAsyncStorage {
  const _EmptyAsyncStorage();
  @override
  Future<String?> getItem({required String key}) async => null;
  @override
  Future<void> setItem({required String key, required String value}) async {}
  @override
  Future<void> removeItem({required String key}) async {}
}

void main() {
  setUpAll(() async {
    await Supabase.initialize(
      url: 'http://127.0.0.1:54321',
      publishableKey: 'test-publishable-key',
      authOptions: FlutterAuthClientOptions(
        persistSession: false,
        pkceAsyncStorage: const _EmptyAsyncStorage(),
      ),
    );
  });

  testWidgets('login and student routes render safely without session', (
    tester,
  ) async {
    await tester.pumpWidget(const MadaniApp());
    expect(find.text('Nomor induk'), findsOneWidget);
    expect(find.text('PIN / Kata Sandi Masuk'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(0), '0123456789');
    await tester.enterText(find.byType(TextFormField).at(1), '123456');
    await tester.ensureVisible(find.text('Masuk ke Portal'));
    await tester.tap(find.text('Masuk ke Portal'));
    await tester.pumpAndSettle();
    expect(
      find.text('Backend belum dikonfigurasi untuk aplikasi ini.'),
      findsOneWidget,
    );
    expect(find.text('Kisah Keteladanan KH. Ahmad Dahlan'), findsNothing);
  });

  testWidgets('login fits a narrow phone with larger text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(const MadaniApp());
    await tester.pumpAndSettle();

    expect(find.text('Nomor induk'), findsOneWidget);
    expect(find.text('Masuk ke Portal'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Butuh Bantuan'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Butuh Bantuan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signed-out student dashboard hides sample school records', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: StudentDashboardScreen())),
    );
    expect(find.text('Masuk untuk melihat beranda siswa'), findsOneWidget);
    expect(find.text('Kisah Keteladanan KH. Ahmad Dahlan'), findsNothing);
    expect(find.text('Latihan Mandiri: Pecahan Campuran'), findsNothing);
    expect(
      find.text('Baitul Arqam Cilik & Pesantren Kilat 1446 H'),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('tab pages opened as routes have their own Scaffold', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PortalPage(
          title: 'Kelola Materi dan Tugas',
          child: TeacherMaterialsScreen(),
        ),
      ),
    );
    await tester.tap(find.text('Tugas Masuk'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('signed-out teacher dashboard shows no sample school data', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: TeacherDashboardScreen())),
    );
    expect(find.text('Masuk untuk melihat dashboard guru'), findsOneWidget);
    expect(find.text('Ustadzah Rahma, S.Pd.'), findsNothing);
    expect(find.text('Rerata Nilai 4A'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('signed-out teacher sees personalized data guidance', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: TeacherDashboardScreen())),
    );
    expect(
      find.text('Jadwal, kelas, dan tugas ditampilkan sesuai penugasan akun Anda.'),
      findsOneWidget,
    );
  });

  testWidgets('announcements fit a narrow phone with larger text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(const MaterialApp(home: AnnouncementsScreen()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('login landscape keeps the submit action reachable', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(568, 320);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(const MadaniApp());
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Masuk ke Portal'));
    expect(find.text('Masuk ke Portal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('teacher materials can show empty state without session', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: TeacherMaterialsScreen())),
    );
    await tester.tap(find.text('Tugas Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada kiriman pada status ini.'), findsOneWidget);
  });

  testWidgets('student dashboard fits a narrow phone with larger text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: StudentDashboardScreen())),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('grading predicate updates when teacher changes score', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const MaterialApp(home: GradeSubmissionScreen()));

    await tester.scrollUntilVisible(
      find.text('Perlu Bimbingan'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Perlu Bimbingan'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '95');
    await tester.pump();

    expect(find.text('Mumtaz (A)'), findsOneWidget);
    expect(find.text('Di atas KKM'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'submission detail requires a real assignment and active session',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: PendingAssignmentsScreen()),
      );
      expect(
        find.text('Pilih tugas yang diterbitkan guru terlebih dahulu.'),
        findsOneWidget,
      );
      expect(find.text('Kirim Jawaban Tugas Sekarang'), findsNothing);
    },
  );
}
