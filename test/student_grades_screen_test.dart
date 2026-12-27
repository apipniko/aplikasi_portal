import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:apk_sd_muh_tamantirto/screens/siswa/student_grades_screen.dart';

void main() {
  testWidgets('published grades render in subject groups with real summary', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StudentGradesContent(
            rows: const [
              {
                'subject_name': 'Matematika',
                'assessment_name': 'DEMO: Kuis Bilangan',
                'score': 88,
                'published_at': '2026-12-27T07:55:29Z',
              },
              {
                'subject_name': 'IPAS',
                'assessment_name': 'DEMO: Pengamatan Lingkungan',
                'score': 92,
                'published_at': '2026-12-27T07:55:29Z',
              },
            ],
          ),
        ),
      ),
    );

    expect(find.text('Rata-rata'), findsOneWidget);
    expect(find.text('90.0'), findsOneWidget);
    expect(find.text('Tertinggi'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('DEMO: Kuis Bilangan'), findsOneWidget);
    expect(find.text('DEMO: Pengamatan Lingkungan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
