import 'package:apk_sd_muh_tamantirto/data/date_label.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('date picker never starts before its first date', () {
    final today = DateTime(2026, 12, 28);
    expect(datePickerInitial(DateTime(2026, 12, 1), today), today);
    expect(
      datePickerInitial(DateTime(2027, 1, 2), today),
      DateTime(2027, 1, 2),
    );
  });

  test('labels are readable and tolerate missing values', () {
    expect(dateTimeLabel(DateTime(2026, 1, 5, 7, 3)), '05/01/2026, 07.03');
    expect(dateTimeLabelOf(null), isNull);
  });
}
