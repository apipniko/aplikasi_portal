import 'package:flutter_test/flutter_test.dart';
import 'package:apk_sd_muh_tamantirto/data/grade_score.dart';

void main() {
  test('accepts scores from zero through one hundred', () {
    expect(isValidGradeScore(0), isTrue);
    expect(isValidGradeScore(100), isTrue);
    expect(isValidGradeScore(75.5), isTrue);
  });

  test('rejects scores outside the database constraint', () {
    expect(isValidGradeScore(-0.1), isFalse);
    expect(isValidGradeScore(100.1), isFalse);
    expect(isValidGradeScore(double.nan), isFalse);
    expect(isValidGradeScore(double.infinity), isFalse);
  });
}
