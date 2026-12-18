Map<String, dynamic> gradeSubmissionPayload({
  required num score,
  required String feedback,
  required bool requestRevision,
}) => {
  if (!requestRevision) 'score': score,
  'feedback': feedback.trim(),
  'status': requestRevision ? 'perlu_revisi' : 'dinilai',
};
