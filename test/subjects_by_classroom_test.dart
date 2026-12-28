import 'package:apk_sd_muh_tamantirto/data/portal_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('groups unique subjects and skips breaks', () {
    expect(
      subjectsByClassroom(const [
        {'classroom_id': 'a', 'subject_name': 'PAI'},
        {'classroom_id': 'a', 'subject_name': ' pai '},
        {'classroom_id': 'a', 'subject_name': 'IPAS'},
        {'classroom_id': 'a', 'subject_name': 'Istirahat'},
        {'classroom_id': 'b', 'subject_name': 'PJOK'},
      ]),
      {
        'a': ['IPAS', 'PAI'],
        'b': ['PJOK'],
      },
    );
  });
}
