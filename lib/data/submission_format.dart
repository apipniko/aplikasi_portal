/// Nilai harus sama dengan batasan `assignments_submission_formats_valid`.
const submissionFormats = {
  'foto': 'Foto',
  'dokumen': 'PDF / Word',
  'audio': 'Rekaman suara',
  'teks': 'Teks jawaban',
};

const _extensions = {
  'foto': ['jpg', 'jpeg', 'png'],
  'dokumen': ['pdf', 'doc', 'docx'],
  'audio': ['mp3', 'm4a'],
};

Set<String> submissionFormatsOf(Map<String, dynamic> assignment) {
  final values = assignment['submission_formats'];
  final formats = values is List
      ? values.map((value) => '$value').where(submissionFormats.containsKey)
      : const <String>[];
  return formats.isEmpty ? submissionFormats.keys.toSet() : formats.toSet();
}

List<String> submissionExtensions(Set<String> formats) => [
  for (final entry in _extensions.entries)
    if (formats.contains(entry.key)) ...entry.value,
];
