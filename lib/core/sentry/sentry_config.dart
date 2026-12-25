import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

/// Sentry DSN injected at build time via --dart-define=SENTRY_DSN=...
/// If not provided, Sentry is disabled (no-op).
const _sentryDsn = String.fromEnvironment('SENTRY_DSN');

/// Keeps what identifies the user or their Rybbit server out of Sentry events.
void applySentryPrivacy(SentryOptions options) {
  options.sendDefaultPii = false;
  // The Dio integration would attach every request as a breadcrumb, with
  // the server address, site id and filters in its URL.
  options.recordHttpBreadcrumbs = false;
  options.beforeSend = (event, hint) => _withoutServerAddress(event);
}

/// A failed request names the server twice: the Dio integration attaches the
/// request URL to the event, and the socket error repeats the host name.
SentryEvent _withoutServerAddress(SentryEvent event) {
  final exceptions = event.exceptions ?? const <SentryException>[];
  final hosts = {
    for (final exception in exceptions)
      if (exception.throwable case DioException(:final requestOptions))
        requestOptions.uri.host,
  }..remove('');
  if (hosts.isEmpty) return event;

  event.request = null;
  for (final exception in exceptions) {
    exception.value = hosts.fold(
      exception.value,
      (text, host) => text?.replaceAll(host, '[server]'),
    );
  }
  return event;
}

class SentryConfig {
  static Future<void> init(FutureOr<void> Function() appRunner) async {
    if (_sentryDsn.isEmpty) {
      // No DSN configured - run app without Sentry
      appRunner();
      return;
    }

    final packageInfo = await PackageInfo.fromPlatform();
    final version = '${packageInfo.version}+${packageInfo.buildNumber}';

    await SentryFlutter.init(
      (options) {
        options.dsn = _sentryDsn;
        options.tracesSampleRate = kDebugMode ? 1.0 : 0.2;
        options.release = version;
        options.environment = kDebugMode ? 'debug' : 'production';
        options.attachScreenshot = kDebugMode;
        options.attachViewHierarchy = kDebugMode;
        applySentryPrivacy(options);
      },
      appRunner: appRunner,
    );
  }
}
