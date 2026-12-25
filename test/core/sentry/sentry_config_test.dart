import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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

  test('a reported request failure does not carry the server address',
      () async {
    final events = <SentryEvent>[];
    await Sentry.init((options) {
      options.dsn = 'https://key@sentry.example.com/1';
      applySentryPrivacy(options);
      final scrub = options.beforeSend!;
      options.beforeSend = (event, hint) async {
        events.add((await scrub(event, hint))!);
        return null;
      };
    });
    final dio = Dio(BaseOptions(baseUrl: 'https://stats.example.org'))
      ..httpClientAdapter = _UnreachableServer();
    dio.addSentry(captureFailedRequests: false);

    try {
      await dio.get<dynamic>('/api/sites/21/overview');
      fail('the request should not succeed');
    } on DioException catch (error, stackTrace) {
      await Sentry.captureException(error, stackTrace: stackTrace);
    }

    expect(events, hasLength(1));
    final sent = jsonEncode(events.single.toJson());
    expect(sent, isNot(contains('stats.example.org')));
    expect(sent, contains('SocketException'));
  });
}

/// Fails the way dart:io does when the host cannot be resolved.
class _UnreachableServer implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      throw SocketException(
        "Failed host lookup: '${options.uri.host}'",
        address: InternetAddress(options.uri.host, type: InternetAddressType.unix),
      );

  @override
  void close({bool force = false}) {}
}
