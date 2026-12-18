import 'package:flutter_test/flutter_test.dart';
import 'package:apk_sd_muh_tamantirto/data/assignment_edit.dart';
import 'package:apk_sd_muh_tamantirto/data/assignment_payload.dart';

void main() {
  test('loads existing assignment fields into edit values', () {
    final values = assignmentEditValues({
      'title': 'Kuis Bab 1',
      'instructions': 'Kerjakan soal',
      'classroom_id': 'class-1',
      'subject_name': 'Matematika',
      'weight': 25,
      'allow_late': true,
      'status': 'terbit',
      'category': 'Kuis Pemahaman',
      'due_at': '2026-12-30T16:59:00.000Z',
    });
    expect(values['title'], 'Kuis Bab 1');
    expect(values['classroom_id'], 'class-1');
    expect(values['weight'], 25);
    expect(values['status'], 'terbit');
    expect(values['due_at'], isA<DateTime>());
  });

  test('edit payload changes editable fields but not classroom or term', () {
    final payload = assignmentEditPayload(
      subject: 'Matematika',
      title: 'Kuis revisi',
      instructions: 'Petunjuk baru',
      category: 'Kuis Pemahaman',
      weight: 20,
      allowLate: true,
      dueAt: DateTime.utc(2026, 12, 30),
      status: 'terbit',
    );
    expect(payload['title'], 'Kuis revisi');
    expect(payload['status'], 'terbit');
    expect(payload.containsKey('classroom_id'), isFalse);
    expect(payload.containsKey('term_id'), isFalse);
    expect(payload.containsKey('teacher_id'), isFalse);
  });
}
