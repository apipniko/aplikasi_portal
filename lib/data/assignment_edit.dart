Map<String, dynamic> assignmentEditValues(Map<String, dynamic> assignment) => {
  'title': assignment['title'] as String? ?? '',
  'instructions': assignment['instructions'] as String? ?? '',
  'classroom_id': assignment['classroom_id'] as String?,
  'subject_name': assignment['subject_name'] as String? ?? '',
  'weight': (assignment['weight'] as num?)?.toInt() ?? 20,
  'allow_late': assignment['allow_late'] == true,
  'status': assignment['status'] as String? ?? 'draft',
  'category': assignment['category'] as String? ?? 'Tugas Formatif',
  'due_at': DateTime.tryParse(assignment['due_at']?.toString() ?? ''),
};
