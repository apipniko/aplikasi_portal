String materialTeacherName(Map<String, dynamic> material) {
  final teacher = material['teacher'];
  if (teacher is Map) {
    final name = teacher['full_name'];
    if (name is String && name.trim().isNotEmpty) return name.trim();
  }
  return 'Guru pengampu';
}
