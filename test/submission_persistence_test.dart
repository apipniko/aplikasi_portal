import 'package:flutter_test/flutter_test.dart';
import 'package:apk_sd_muh_tamantirto/data/submission_persistence.dart';

void main() {
  test('failed database save removes newly uploaded file and rethrows error', () async {
    var rollbackCalled = false;
    final error = StateError('database unavailable');

    await expectLater(
      persistSubmission(
        save: () => Future<void>.error(error),
        rollbackUpload: () async => rollbackCalled = true,
      ),
      throwsA(same(error)),
    );

    expect(rollbackCalled, isTrue);
  });

  test('successful database save keeps uploaded file', () async {
    var rollbackCalled = false;

    await persistSubmission(
      save: () async {},
      rollbackUpload: () async => rollbackCalled = true,
    );

    expect(rollbackCalled, isFalse);
  });

  test('cleanup failure preserves original database error', () async {
    final databaseError = StateError('database unavailable');
    await expectLater(
      persistSubmission(
        save: () => Future<void>.error(databaseError),
        rollbackUpload: () => Future<void>.error(StateError('storage unavailable')),
      ),
      throwsA(same(databaseError)),
    );
  });
}
