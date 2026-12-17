String submissionStatusLabel(String? status) => switch (status) {
  'perlu_revisi' => 'Perlu diperbaiki',
  'terkirim' => 'Menunggu penilaian',
  'dinilai' => 'Sudah dinilai',
  'draf' => 'Draf tersimpan',
  _ => 'Belum dikumpulkan',
};
