import '../../../shared/utils/json_strings.dart';

class UserListItem {
  final String userId;
  final String? identifiedUserId;
  final int sessionCount;
  final String? lastSeen;
  final Map<String, dynamic>? traits;
  final String? deviceModel;
  final String? appVersion;

  const UserListItem({
    required this.userId,
    this.identifiedUserId,
    required this.sessionCount,
    this.lastSeen,
    this.traits,
    this.deviceModel,
    this.appVersion,
  });

  factory UserListItem.fromJson(Map<String, dynamic> json) {
    return UserListItem(
      userId: asStringOrNull(json['user_id']) ?? asString(json['userId']),
      identifiedUserId: asStringOrNull(json['identified_user_id']) ??
          asStringOrNull(json['identifiedUserId']),
      sessionCount: (json['sessions'] as num?)?.toInt() ??
          (json['session_count'] as num?)?.toInt() ??
          (json['sessionCount'] as num?)?.toInt() ??
          0,
      lastSeen:
          asStringOrNull(json['last_seen']) ?? asStringOrNull(json['lastSeen']),
      traits: json['traits'] as Map<String, dynamic>?,
      deviceModel: asStringOrNull(json['device_model']),
      appVersion: asStringOrNull(json['app_version']),
    );
  }
}

class UserDetail {
  final String userId;
  final String? identifiedUserId;
  final int sessionCount;
  final String? lastSeen;
  final Map<String, dynamic> traits;
  final String? deviceModel;
  final String? appVersion;

  const UserDetail({
    required this.userId,
    this.identifiedUserId,
    required this.sessionCount,
    this.lastSeen,
    this.traits = const {},
    this.deviceModel,
    this.appVersion,
  });

  factory UserDetail.fromJson(Map<String, dynamic> json) {
    return UserDetail(
      userId: asStringOrNull(json['user_id']) ?? asString(json['userId']),
      identifiedUserId: asStringOrNull(json['identified_user_id']) ??
          asStringOrNull(json['identifiedUserId']),
      sessionCount: (json['sessions'] as num?)?.toInt() ??
          (json['session_count'] as num?)?.toInt() ??
          (json['sessionCount'] as num?)?.toInt() ??
          0,
      lastSeen:
          asStringOrNull(json['last_seen']) ?? asStringOrNull(json['lastSeen']),
      traits: json['traits'] as Map<String, dynamic>? ?? {},
      deviceModel: asStringOrNull(json['device_model']),
      appVersion: asStringOrNull(json['app_version']),
    );
  }
}

class UsersPageResponse {
  final List<UserListItem> users;
  final int totalCount;
  final int page;
  final int pageSize;

  const UsersPageResponse({
    this.users = const [],
    this.totalCount = 0,
    this.page = 1,
    this.pageSize = 20,
  });
}

class TraitKey {
  final String key;
  final int userCount;

  const TraitKey({required this.key, required this.userCount});

  factory TraitKey.fromJson(Map<String, dynamic> json) {
    return TraitKey(
      key: asString(json['key']),
      userCount: (json['userCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class TraitValue {
  final String value;
  final int userCount;

  const TraitValue({required this.value, required this.userCount});

  factory TraitValue.fromJson(Map<String, dynamic> json) {
    return TraitValue(
      value: asString(json['value']),
      userCount: (json['userCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class TraitValuesResponse {
  final List<TraitValue> values;
  final int total;
  final bool hasMore;

  const TraitValuesResponse({
    this.values = const [],
    this.total = 0,
    this.hasMore = false,
  });

  factory TraitValuesResponse.fromJson(Map<String, dynamic> json) {
    final list = json['values'] as List? ?? [];
    return TraitValuesResponse(
      values: list
          .map((e) => TraitValue.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: (json['total'] as num?)?.toInt() ?? 0,
      hasMore: json['hasMore'] as bool? ?? false,
    );
  }
}
