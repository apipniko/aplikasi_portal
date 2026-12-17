bool isValidAssignmentInput({
  required String subject,
  required String title,
  required String instructions,
  required int weight,
}) =>
    subject.trim().isNotEmpty &&
    title.trim().isNotEmpty &&
    instructions.trim().isNotEmpty &&
    weight >= 0 &&
    weight <= 100;
