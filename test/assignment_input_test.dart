import 'package:flutter_test/flutter_test.dart';
import 'package:apk_sd_muh_tamantirto/data/assignment_input.dart';

void main() {
  test('accepts complete assignment input within weight bounds', () {
    expect(
      isValidAssignmentInput(
        subject: 'Matematika',
        title: 'Kuis 1',
        instructions: 'Kerjakan soal.',
        weight: 100,
      ),
      isTrue,
    );
  });

  test('rejects empty fields and out-of-range weight', () {
    expect(
      isValidAssignmentInput(
        subject: '',
        title: 'T',
        instructions: 'I',
        weight: 1,
      ),
      isFalse,
    );
    expect(
      isValidAssignmentInput(
        subject: 'S',
        title: '',
        instructions: 'I',
        weight: 1,
      ),
      isFalse,
    );
    expect(
      isValidAssignmentInput(
        subject: 'S',
        title: 'T',
        instructions: '',
        weight: 1,
      ),
      isFalse,
    );
    expect(
      isValidAssignmentInput(
        subject: 'S',
        title: 'T',
        instructions: 'I',
        weight: -1,
      ),
      isFalse,
    );
    expect(
      isValidAssignmentInput(
        subject: 'S',
        title: 'T',
        instructions: 'I',
        weight: 101,
      ),
      isFalse,
    );
  });
}
