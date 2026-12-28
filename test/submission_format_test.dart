import 'package:apk_sd_muh_tamantirto/data/submission_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('missing or unknown formats accept every format', () {
    expect(submissionFormatsOf(const {}), submissionFormats.keys.toSet());
    expect(
      submissionFormatsOf(const {
        'submission_formats': ['lain'],
      }),
      submissionFormats.keys.toSet(),
    );
  });

  test('extensions follow the chosen formats', () {
    final formats = submissionFormatsOf(const {
      'submission_formats': ['foto', 'teks'],
    });
    expect(formats, {'foto', 'teks'});
    expect(submissionExtensions(formats), ['jpg', 'jpeg', 'png']);
    expect(submissionExtensions({'teks'}), isEmpty);
  });
}
