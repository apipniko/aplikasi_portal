Map<String, dynamic> assignmentEditPayload({
  required String subject,
  required String title,
  required String instructions,
  required String category,
  required int weight,
  required bool allowLate,
  required DateTime? dueAt,
  required String status,
}) => {
  'subject_name': subject.trim(),
  'title': title.trim(),
  'instructions': instructions.trim(),
  'category': category,
  'weight': weight,
  'allow_late': allowLate,
  'due_at': dueAt?.toUtc().toIso8601String(),
  'status': status,
};
