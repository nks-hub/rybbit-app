import '../../../shared/utils/json_strings.dart';

class EventBucketItem {
  final String time;
  final String eventName;
  final int eventCount;

  const EventBucketItem({
    required this.time,
    required this.eventName,
    required this.eventCount,
  });

  factory EventBucketItem.fromJson(Map<String, dynamic> json) {
    return EventBucketItem(
      time: asString(json['time']),
      eventName: asStringOrNull(json['eventName']) ??
          asString(json['event_name']),
      eventCount: (json['eventCount'] as num?)?.toInt() ??
          (json['event_count'] as num?)?.toInt() ??
          0,
    );
  }
}

class EventProperty {
  final String propertyKey;
  final String propertyValue;
  final int count;

  const EventProperty({
    required this.propertyKey,
    required this.propertyValue,
    required this.count,
  });

  factory EventProperty.fromJson(Map<String, dynamic> json) {
    return EventProperty(
      propertyKey:
          (json['propertyKey'] ?? json['property_key'])?.toString() ?? '',
      // Custom event properties keep their JSON type: numbers and booleans too.
      propertyValue:
          (json['propertyValue'] ?? json['property_value'])?.toString() ?? '',
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }
}

class OutboundLink {
  final String url;
  final int count;
  final String? lastClicked;

  const OutboundLink({
    required this.url,
    required this.count,
    this.lastClicked,
  });

  factory OutboundLink.fromJson(Map<String, dynamic> json) {
    return OutboundLink(
      url: asString(json['url']),
      count: (json['count'] as num?)?.toInt() ?? 0,
      lastClicked: asStringOrNull(json['lastClicked']) ??
          asStringOrNull(json['last_clicked']),
    );
  }
}
