enum ExpiryStatus { unknown, expired, dueSoon, safe }

class ExpiryAssessment {
  const ExpiryAssessment(this.status, this.daysRemaining);
  final ExpiryStatus status;
  final int? daysRemaining;
}

/// Evaluates a calendar date without time-zone or rollover ambiguity.
ExpiryAssessment assessExpiry(
  String? rawDate, {
  required DateTime today,
  int warningDays = 7,
}) {
  if (warningDays < 0) {
    throw ArgumentError.value(warningDays, 'warningDays', 'Negatif olamaz.');
  }
  if (rawDate == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(rawDate)) {
    return const ExpiryAssessment(ExpiryStatus.unknown, null);
  }
  final year = int.parse(rawDate.substring(0, 4));
  final month = int.parse(rawDate.substring(5, 7));
  final day = int.parse(rawDate.substring(8, 10));
  final date = DateTime.utc(year, month, day);
  if (date.year != year || date.month != month || date.day != day) {
    return const ExpiryAssessment(ExpiryStatus.unknown, null);
  }
  final currentDay = DateTime.utc(today.year, today.month, today.day);
  final days = date.difference(currentDay).inDays;
  if (days < 0) return ExpiryAssessment(ExpiryStatus.expired, days);
  if (days <= warningDays) return ExpiryAssessment(ExpiryStatus.dueSoon, days);
  return ExpiryAssessment(ExpiryStatus.safe, days);
}
