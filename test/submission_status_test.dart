import 'package:flutter_test/flutter_test.dart';
import 'package:apk_sd_muh_tamantirto/data/submission_status.dart';

void main() {
  test('maps backend submission states to student labels', () {
    expect(submissionStatusLabel('draf'), 'Draf tersimpan');
    expect(submissionStatusLabel('terkirim'), 'Menunggu penilaian');
    expect(submissionStatusLabel('dinilai'), 'Sudah dinilai');
    expect(submissionStatusLabel('perlu_revisi'), 'Perlu diperbaiki');
    expect(submissionStatusLabel(null), 'Belum dikumpulkan');
  });
}
