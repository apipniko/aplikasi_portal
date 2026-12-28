double? weightedAverage(Iterable<Map<String, dynamic>> grades) {
  var total = 0.0;
  var totalWeight = 0.0;
  var sum = 0.0;
  var count = 0;
  for (final grade in grades) {
    final score = (grade['score'] as num).toDouble();
    final weight = (grade['weight'] as num?)?.toDouble() ?? 20;
    total += score * weight;
    totalWeight += weight;
    sum += score;
    count++;
  }
  if (count == 0) return null;
  return totalWeight == 0 ? sum / count : total / totalWeight;
}

String achievementLabel(double? average) => switch (average) {
  null => 'Belum ada nilai',
  >= 90 => 'Sangat Baik',
  >= 80 => 'Baik',
  >= 75 => 'Cukup',
  _ => 'Perlu Bimbingan',
};

String formatScore(num score) => score == score.roundToDouble()
    ? score.toStringAsFixed(0)
    : score.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
