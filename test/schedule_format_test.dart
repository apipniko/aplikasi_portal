import 'package:flutter_test/flutter_test.dart';
import 'package:apk_sd_muh_tamantirto/data/schedule_format.dart';

void main() {
  test('maps all school days including Saturday', () {
    expect(portalWeekdayName(1), 'Senin');
    expect(portalWeekdayName(5), 'Jumat');
    expect(portalWeekdayName(6), 'Sabtu');
  });

  test('falls back for invalid weekday', () {
    expect(portalWeekdayName(0), 'Senin');
    expect(portalWeekdayName(7), 'Senin');
  });
}
