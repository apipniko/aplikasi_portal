String dateTimeLabel(DateTime value) {
  String two(int part) => part.toString().padLeft(2, '0');
  return '${two(value.day)}/${two(value.month)}/${value.year}, ${two(value.hour)}.${two(value.minute)}';
}

String? dateTimeLabelOf(Object? value) {
  final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  return date == null ? null : dateTimeLabel(date);
}

/// Tanggal awal pemilih kalender tidak boleh lebih awal dari batas bawahnya.
DateTime datePickerInitial(DateTime preferred, DateTime firstDate) =>
    preferred.isBefore(firstDate) ? firstDate : preferred;
