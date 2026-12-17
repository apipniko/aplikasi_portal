import 'package:flutter_test/flutter_test.dart';
import 'package:apk_sd_muh_tamantirto/data/submission_file.dart';

void main() {
  test('submission files must fit the 20 MiB application limit', () {
    expect(isValidSubmissionFileSize(20 * 1024 * 1024), isTrue);
    expect(isValidSubmissionFileSize(20 * 1024 * 1024 + 1), isFalse);
    expect(isValidSubmissionFileSize(0), isFalse);
  });
}
