import 'package:flutter_test/flutter_test.dart';
import 'package:rybbit_unofficial/features/errors/data/models.dart';
import 'package:rybbit_unofficial/features/events/data/models.dart';
import 'package:rybbit_unofficial/features/funnels/data/models.dart';
import 'package:rybbit_unofficial/features/performance/data/models.dart';
import 'package:rybbit_unofficial/features/session_replay/data/models.dart';
import 'package:rybbit_unofficial/features/sessions/data/models.dart';
import 'package:rybbit_unofficial/features/users/data/models.dart';
import 'package:rybbit_unofficial/shared/models/event.dart';
import 'package:rybbit_unofficial/shared/models/metric.dart';
import 'package:rybbit_unofficial/shared/models/session_location.dart';

// The server turns numeric-looking ClickHouse strings into JSON numbers.
void main() {
  test('metric value, title and pathname', () {
    final item = MetricItem.fromJson({'value': 2024, 'title': 404, 'pathname': 1});
    expect(item.value, '2024');
    expect(item.title, '404');
    expect(item.pathname, '1');
  });

  test('error name and event', () {
    final name = ErrorNameItem.fromJson({'value': 500, 'errorName': 7});
    expect(name.value, '500');
    expect(name.errorName, '7');

    final event = ErrorEventItem.fromJson({
      'timestamp': '2026-01-01 10:00:00',
      'pathname': 1,
      'hostname': 2,
      'page_title': 2024,
      'browser': 3,
      'browser_version': 17.4,
      'operating_system': 4,
      'device_type': 5,
      'country': 6,
      'city': 8,
      'message': 404,
      'stack': 0,
    });
    expect(event.browserVersion, '17.4');
    expect(event.pageTitle, '2024');
    expect(event.message, '404');
    expect(event.stack, '0');
  });

  test('raw event, event names, buckets and outbound links', () {
    final event = RawEvent.fromJson({
      'event_name': 404,
      'pathname': 1,
      'querystring': 2,
      'hostname': 3,
      'page_title': 2024,
      'referrer': 4,
      'browser': 5,
      'operating_system': 6,
      'country': 7,
      'city': 8,
      'device_type': 9,
      'app_version': 1.2,
      'device_model': 2201,
    });
    expect(event.eventName, '404');
    expect(event.appVersion, '1.2');
    expect(event.deviceModel, '2201');
    expect(event.pageTitle, '2024');
    expect(EventName.fromJson({'eventName': 404}).eventName, '404');
    expect(EventBucketItem.fromJson({'event_name': 404}).eventName, '404');
    expect(OutboundLink.fromJson({'url': 1}).url, '1');
  });

  test('session event', () {
    final event = SessionEvent.fromJson({
      'timestamp': '2026-01-01 10:00:00',
      'pathname': 1,
      'querystring': 2,
      'hostname': 3,
      'page_title': 2024,
      'referrer': 4,
      'type': 'custom_event',
      'event_name': 404,
    });
    expect(event.eventName, '404');
    expect(event.pageTitle, '2024');
  });

  test('users and trait values', () {
    final json = {
      'user_id': 'u1',
      'last_seen': '2026-01-01',
      'app_version': 2.1,
      'device_model': 14,
    };
    expect(UserListItem.fromJson(json).appVersion, '2.1');
    expect(UserListItem.fromJson(json).deviceModel, '14');
    expect(UserDetail.fromJson(json).appVersion, '2.1');
    expect(UserDetail.fromJson(json).deviceModel, '14');
    expect(TraitKey.fromJson({'key': 1}).key, '1');
    expect(TraitValue.fromJson({'value': 42}).value, '42');
  });

  test('replay, location, funnel step and performance dimension', () {
    final replay = ReplaySession.fromJson(
        {'session_id': 's', 'country': 1, 'browser': 2, 'operating_system': 3});
    expect(replay.browser, '2');
    expect(SessionLocation.fromJson({'city': 1, 'country': 2}).city, '1');
    expect(FunnelStep.fromJson({'step_name': 2024}).name, '2024');
    expect(
      PerformanceDimensionItem.fromJson(
          {'browser_version': 17.4}, 'browser_version').dimensionValue,
      '17.4',
    );
  });
}
