import 'package:flutter_test/flutter_test.dart';
import 'package:apk_sd_muh_tamantirto/data/schedule_format.dart';

void main() {
  test('maps school days Monday through Friday', () {
    expect(portalWeekdayName(1), 'Senin');
    expect(portalWeekdayName(5), 'Jumat');
  });

  test('does not treat Saturday, Sunday, or invalid values as school days', () {
    expect(portalWeekdayName(6), 'Senin');
    expect(portalWeekdayName(7), 'Senin');
    expect(portalWeekdayName(0), 'Senin');
  });
}
