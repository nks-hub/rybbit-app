import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_dio/sentry_dio.dart';

import '../config/app_config.dart';
import 'auth_interceptor.dart';
import 'cache_interceptor.dart';

/// Cookie jar provider - overridden in main.dart with PersistCookieJar.
final cookieJarProvider = Provider<CookieJar>((ref) => CookieJar());

final authInterceptorProvider = Provider<AuthInterceptor>((ref) {
  final config = ref.watch(appConfigNotifierProvider);
  final interceptor = AuthInterceptor();
  interceptor.apiKey = config.apiKey;
  return interceptor;
});

/// Request defaults for every call to a Rybbit server.
///
/// No content type is set here: Dio adds the JSON one to requests that carry
/// a body, and the server answers 400 to an empty body declared as JSON.
BaseOptions apiOptions(String baseUrl) => BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 15),
      // Heavy analytics queries (funnel analysis, journeys, retention,
      // sessions) on high-traffic sites can take well over 15s to compute
      // server-side. Allow ample time so large sites don't time out.
      receiveTimeout: const Duration(seconds: 60),
      headers: {
        'Accept': 'application/json',
        if (baseUrl.isNotEmpty) 'Origin': baseUrl,
      },
    );

final dioProvider = Provider<Dio>((ref) {
  final config = ref.watch(appConfigNotifierProvider);
  final authInterceptor = ref.watch(authInterceptorProvider);
  final cookieJar = ref.watch(cookieJarProvider);
  final cacheInterceptor = ref.watch(cacheInterceptorProvider);

  final dio = Dio(apiOptions(config.baseUrl));

  dio.interceptors.addAll([
    cacheInterceptor,
    CookieManager(cookieJar),
    authInterceptor,
  ]);

  dio.addSentry(captureFailedRequests: false);

  return dio;
});
