import '../utils/json_strings.dart';

class EventName {
  final String eventName;
  final int count;

  const EventName({
    this.eventName = '',
    this.count = 0,
  });

  factory EventName.fromJson(Map<String, dynamic> json) {
    return EventName(
      eventName: asStringOrNull(json['eventName']) ??
          asString(json['event_name']),
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Raw event from the /events endpoint.
class RawEvent {
  final String timestamp;
  final String eventName;
  final String? properties;
  final String? sessionId;
  final String? userId;
  final String? identifiedUserId;
  final String? pathname;
  final String? querystring;
  final String? hostname;
  final String? pageTitle;
  final String? referrer;
  final String? browser;
  final String? operatingSystem;
  final String? country;
  final String? city;
  final String? deviceType;
  final String type;
  final String? appVersion;
  final String? deviceModel;

  const RawEvent({
    required this.timestamp,
    this.eventName = '',
    this.properties,
    this.sessionId,
    this.userId,
    this.identifiedUserId,
    this.pathname,
    this.querystring,
    this.hostname,
    this.pageTitle,
    this.referrer,
    this.browser,
    this.operatingSystem,
    this.country,
    this.city,
    this.deviceType,
    this.type = 'pageview',
    this.appVersion,
    this.deviceModel,
  });

  factory RawEvent.fromJson(Map<String, dynamic> json) {
    return RawEvent(
      timestamp: asString(json['timestamp']),
      eventName: asStringOrNull(json['event_name']) ??
          asString(json['eventName']),
      properties: asStringOrNull(json['properties']),
      sessionId: asStringOrNull(json['session_id']),
      userId: asStringOrNull(json['user_id']),
      identifiedUserId: asStringOrNull(json['identified_user_id']),
      pathname: asStringOrNull(json['pathname']),
      querystring: asStringOrNull(json['querystring']),
      hostname: asStringOrNull(json['hostname']),
      pageTitle: asStringOrNull(json['page_title']),
      referrer: asStringOrNull(json['referrer']),
      browser: asStringOrNull(json['browser']),
      operatingSystem: asStringOrNull(json['operating_system']),
      country: asStringOrNull(json['country']),
      city: asStringOrNull(json['city']),
      deviceType: asStringOrNull(json['device_type']),
      type: asStringOrNull(json['type']) ?? 'pageview',
      appVersion: asStringOrNull(json['app_version']),
      deviceModel: asStringOrNull(json['device_model']),
    );
  }

  /// Display label for the event type.
  String get displayType {
    if (type == 'custom_event' && eventName.isNotEmpty) return eventName;
    return switch (type) {
      'pageview' => pathname ?? 'Pageview',
      'custom_event' => eventName.isEmpty ? 'Custom Event' : eventName,
      'outbound' => 'Outbound Link',
      'button_click' => 'Button Click',
      'form_submit' => 'Form Submit',
      'input_change' => 'Input Change',
      'copy' => 'Copy',
      _ => type,
    };
  }
}

/// Cursor info for paginated event responses.
class EventCursor {
  final bool hasMore;
  final String? oldestTimestamp;

  const EventCursor({this.hasMore = false, this.oldestTimestamp});

  factory EventCursor.fromJson(Map<String, dynamic> json) {
    return EventCursor(
      hasMore: json['hasMore'] as bool? ?? false,
      oldestTimestamp: asStringOrNull(json['oldestTimestamp']),
    );
  }
}

/// Response from the raw events endpoint.
class RawEventsResponse {
  final List<RawEvent> data;
  final EventCursor? cursor;

  /// When the server answered, by its own clock. Event timestamps come from
  /// that clock too, so their age is measured against it, not the phone's.
  final DateTime? serverTime;

  const RawEventsResponse({required this.data, this.cursor, this.serverTime});

  factory RawEventsResponse.fromJson(
    Map<String, dynamic> json, {
    DateTime? serverTime,
  }) {
    final dataList = (json['data'] as List?)
            ?.map((e) => RawEvent.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    final cursorJson = json['cursor'] as Map<String, dynamic>?;
    return RawEventsResponse(
      data: dataList,
      cursor: cursorJson != null ? EventCursor.fromJson(cursorJson) : null,
      serverTime: serverTime,
    );
  }
}
