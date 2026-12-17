import 'package:flutter_test/flutter_test.dart';
import 'package:apk_sd_muh_tamantirto/data/material_teacher_name.dart';

void main() {
  test('uses linked teacher profile name', () {
    expect(
      materialTeacherName({'teacher': {'full_name': '  Guru Contoh  '}}),
      'Guru Contoh',
    );
  });

  test('uses neutral fallback when teacher profile is unavailable', () {
    expect(materialTeacherName({'teacher': null}), 'Guru pengampu');
  });
}
