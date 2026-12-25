import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rybbit_unofficial/core/sentry/sentry_config.dart';
import 'package:sentry_dio/sentry_dio.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../../mocks/counting_adapter.dart';

void main() {
  tearDown(Sentry.close);

  test('an event sent after a request does not carry the server address',
      () async {
    final events = <SentryEvent>[];
    await Sentry.init((options) {
      options.dsn = 'https://key@sentry.example.com/1';
      applySentryPrivacy(options);
      options.beforeSend = (event, hint) {
        events.add(event);
        return null;
      };
    });
    final dio = Dio(BaseOptions(baseUrl: 'https://stats.example.org'))
      ..httpClientAdapter = CountingAdapter();
    dio.addSentry(captureFailedRequests: false);

    await dio.get<dynamic>('/api/sites/21/overview');
    await Sentry.captureMessage('unrelated failure');

    expect(events, hasLength(1));
    expect(
      jsonEncode(events.single.toJson()),
      isNot(contains('stats.example.org')),
    );
  });
}
