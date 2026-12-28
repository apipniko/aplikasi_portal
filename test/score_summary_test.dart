import 'package:apk_sd_muh_tamantirto/data/score_summary.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('average uses assignment weights', () {
    expect(weightedAverage(const []), isNull);
    expect(
      weightedAverage(const [
        {'score': 100, 'weight': 75},
        {'score': 60, 'weight': 25},
      ]),
      90,
    );
  });

  test('average falls back to equal weights', () {
    expect(
      weightedAverage(const [
        {'score': 80},
        {'score': 90},
      ]),
      85,
    );
    expect(
      weightedAverage(const [
        {'score': 80, 'weight': 0},
        {'score': 90, 'weight': 0},
      ]),
      85,
    );
  });

  test('labels follow the average', () {
    expect(achievementLabel(null), 'Belum ada nilai');
    expect(achievementLabel(90), 'Sangat Baik');
    expect(achievementLabel(89.9), 'Baik');
    expect(achievementLabel(75), 'Cukup');
    expect(achievementLabel(40), 'Perlu Bimbingan');
  });

  test('scores keep their decimals', () {
    expect(formatScore(90), '90');
    expect(formatScore(87.5), '87.5');
    expect(formatScore(87.25), '87.25');
  });
}
