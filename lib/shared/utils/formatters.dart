/// Formats a number with compact K/M suffixes.
String formatNumber(num value) {
  if (value >= 1000000) {
    final m = value / 1000000;
    return m == m.truncateToDouble()
        ? '${m.truncate()}M'
        : '${m.toStringAsFixed(1)}M';
  }
  if (value >= 1000) {
    final k = value / 1000;
    return k == k.truncateToDouble()
        ? '${k.truncate()}K'
        : '${k.toStringAsFixed(1)}K';
  }
  return value is int ? value.toString() : value.toStringAsFixed(0);
}

/// The count that picks the plural form of a number shown by [formatNumber].
///
/// "1.2K" reads as a large round number whatever the exact value ends in:
/// Polish says "1002 sesje" but "1.0K sesji".
int pluralCountOf(int value) => value < 1000 ? value : 1000;

/// Reads a timestamp from the server as device local time.
///
/// ClickHouse answers in UTC without a zone suffix ("2026-01-05 14:33:57"),
/// which [DateTime.parse] alone takes for local time.
DateTime? parseServerTime(String? value) {
  final parsed = value == null ? null : DateTime.tryParse(value);
  if (parsed == null) return null;
  if (parsed.isUtc) return parsed.toLocal();
  return DateTime.utc(
    parsed.year,
    parsed.month,
    parsed.day,
    parsed.hour,
    parsed.minute,
    parsed.second,
    parsed.millisecond,
    parsed.microsecond,
  ).toLocal();
}

/// Formats duration in seconds to "Xm Ys" or "Xs".
String formatDuration(num seconds) {
  final totalSeconds = seconds.round();
  if (totalSeconds < 0) return '0s';
  if (totalSeconds < 60) return '${totalSeconds}s';

  final minutes = totalSeconds ~/ 60;
  final remaining = totalSeconds % 60;

  if (remaining == 0) return '${minutes}m';
  return '${minutes}m ${remaining}s';
}

/// Formats a number as percentage with one decimal place.
String formatPercentage(num value) {
  return '${value.toStringAsFixed(1)}%';
}

/// Formats a change percentage, clamped to ±999%.
String formatChangePercent(double value) {
  if (value > 999) return '+999%';
  if (value < -999) return '-999%';
  final sign = value > 0 ? '+' : '';
  return '$sign${value.toStringAsFixed(1)}%';
}

/// Maps ISO 3166-1 alpha-2 country codes to flag emojis.
String countryToFlag(String? countryCode) {
  if (countryCode == null || countryCode.length != 2) return '';
  final code = countryCode.toUpperCase();
  if (!RegExp(r'^[A-Z]{2}$').hasMatch(code)) return '';
  final firstChar = code.codeUnitAt(0) - 0x41 + 0x1F1E6;
  final secondChar = code.codeUnitAt(1) - 0x41 + 0x1F1E6;
  return String.fromCharCodes([firstChar, secondChar]);
}

/// Converts an error object to a user-friendly message.
String formatError(Object error) {
  final msg = error.toString().toLowerCase();
  if (msg.contains('timeout') || msg.contains('timed out')) {
    return 'Request timed out. Please try again.';
  }
  if (msg.contains('connection') ||
      msg.contains('socket') ||
      msg.contains('network')) {
    return 'Network error. Check your connection.';
  }
  if (msg.contains('401') || msg.contains('unauthorized')) {
    return 'Session expired. Please log in again.';
  }
  if (msg.contains('403') || msg.contains('forbidden')) {
    return 'Access denied.';
  }
  if (msg.contains('404') || msg.contains('not found')) {
    return 'Data not found.';
  }
  if (msg.contains('500') || msg.contains('internal server')) {
    return 'Server error. Please try again later.';
  }
  // Gateway errors (502/503/504) are common when the server is overloaded by a
  // heavy query — surface a clearer, actionable message than the generic one.
  if (msg.contains('502') ||
      msg.contains('503') ||
      msg.contains('504') ||
      msg.contains('bad gateway') ||
      msg.contains('gateway timeout') ||
      msg.contains('service unavailable')) {
    return 'Server is busy. This query may be too heavy — try a shorter date range or retry.';
  }
  return 'Failed to load data. Please try again.';
}
