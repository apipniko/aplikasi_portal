import 'package:flutter_test/flutter_test.dart';
import 'package:apk_sd_muh_tamantirto/data/submission_file.dart';
import 'package:apk_sd_muh_tamantirto/data/submission_answer.dart';

void main() {
  test('keeps the previous attachment unless a replacement is selected', () {
    expect(submissionFilePath('old.pdf', null), 'old.pdf');
    expect(submissionFilePath('old.pdf', 'new.pdf'), 'new.pdf');
    expect(submissionFilePath(null, null), isNull);
  });

  test('submission files must fit the 20 MiB application limit', () {
    expect(isValidSubmissionFileSize(20 * 1024 * 1024), isTrue);
    expect(isValidSubmissionFileSize(20 * 1024 * 1024 + 1), isFalse);
    expect(isValidSubmissionFileSize(0), isFalse);
  });
}
