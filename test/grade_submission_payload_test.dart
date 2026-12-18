import 'package:flutter_test/flutter_test.dart';
import 'package:apk_sd_muh_tamantirto/data/grade_submission_payload.dart';

void main() {
  test(
    'revision request preserves current score and changes only feedback/status',
    () {
      expect(
        gradeSubmissionPayload(
          score: 82,
          feedback: 'Perjelas kesimpulan',
          requestRevision: true,
        ),
        {'feedback': 'Perjelas kesimpulan', 'status': 'perlu_revisi'},
      );
    },
  );

  test('grading payload records score, feedback and graded status', () {
    expect(
      gradeSubmissionPayload(
        score: 82,
        feedback: 'Bagus',
        requestRevision: false,
      ),
      {'score': 82, 'feedback': 'Bagus', 'status': 'dinilai'},
    );
  });
}
