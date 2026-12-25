import '../../../shared/utils/json_strings.dart';

class ErrorNameItem {
  final String value;
  final String errorName;
  final int count;
  final int sessionCount;
  final double percentage;

  const ErrorNameItem({
    required this.value,
    required this.errorName,
    required this.count,
    required this.sessionCount,
    required this.percentage,
  });

  factory ErrorNameItem.fromJson(Map<String, dynamic> json) {
    return ErrorNameItem(
      value: asString(json['value']),
      errorName: asString(json['errorName']),
      count: (json['count'] as num?)?.toInt() ?? 0,
      sessionCount: (json['sessionCount'] as num?)?.toInt() ?? 0,
      percentage: (json['percentage'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class ErrorEventItem {
  final String timestamp;
  final String? sessionId;
  final String? pathname;
  final String? hostname;
  final String? pageTitle;
  final String? browser;
  final String? browserVersion;
  final String? operatingSystem;
  final String? deviceType;
  final String? country;
  final String? city;
  final String message;
  final String? stack;

  const ErrorEventItem({
    required this.timestamp,
    this.sessionId,
    this.pathname,
    this.hostname,
    this.pageTitle,
    this.browser,
    this.browserVersion,
    this.operatingSystem,
    this.deviceType,
    this.country,
    this.city,
    required this.message,
    this.stack,
  });

  factory ErrorEventItem.fromJson(Map<String, dynamic> json) {
    return ErrorEventItem(
      timestamp: asString(json['timestamp']),
      sessionId: asStringOrNull(json['session_id']),
      pathname: asStringOrNull(json['pathname']),
      hostname: asStringOrNull(json['hostname']),
      pageTitle: asStringOrNull(json['page_title']),
      browser: asStringOrNull(json['browser']),
      browserVersion: asStringOrNull(json['browser_version']),
      operatingSystem: asStringOrNull(json['operating_system']),
      deviceType: asStringOrNull(json['device_type']),
      country: asStringOrNull(json['country']),
      city: asStringOrNull(json['city']),
      message: asString(json['message']),
      stack: asStringOrNull(json['stack']),
    );
  }
}
