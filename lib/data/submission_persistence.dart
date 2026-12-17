Future<void> persistSubmission({
  required Future<void> Function() save,
  Future<void> Function()? rollbackUpload,
}) async {
  try {
    await save();
  } catch (_) {
    if (rollbackUpload != null) {
      try {
        await rollbackUpload();
      } catch (_) {
        // Keep the persistence error; orphan cleanup can be retried later.
      }
    }
    rethrow;
  }
}
