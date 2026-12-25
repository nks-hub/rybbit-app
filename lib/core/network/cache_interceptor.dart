import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class CacheInterceptor extends Interceptor {
  final Map<String, _CacheEntry> _cache = {};
  static const int _maxEntries = 100;
  static const Duration _defaultTtl = Duration(minutes: 5);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!_isCacheable(options)) {
      handler.next(options);
      return;
    }

    final key = _cacheKey(options);
    final entry = _cache[key];

    if (entry != null && !entry.isExpired) {
      handler.resolve(Response(
        requestOptions: options,
        data: entry.data,
        statusCode: 200,
      ));
      return;
    }

    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final request = response.requestOptions;
    if (_isWrite(request)) {
      // A write can change what any cached read returns.
      _cache.clear();
    } else if (response.statusCode == 200 && _isCacheable(request)) {
      final key = _cacheKey(request);
      _cache[key] =
          _CacheEntry(data: response.data, expiry: DateTime.now().add(_defaultTtl));
      _evictOldest();
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    // A timeout or a proxy error says nothing about whether the server
    // stored the write.
    if (_isWrite(err.requestOptions)) _cache.clear();
    handler.next(err);
  }

  void invalidate() => _cache.clear();

  /// Every request that is not a GET, except the funnel report: it takes
  /// its steps in a POST body and changes nothing.
  bool _isWrite(RequestOptions options) =>
      options.method != 'GET' && !options.uri.path.endsWith('/funnels/analyze');

  /// Reads are cached, except those about the present moment: the live
  /// visitor count and any window counted back from now. A screen that
  /// polls them would show its first answer until the entry expires.
  bool _isCacheable(RequestOptions options) {
    if (options.method != 'GET') return false;
    final uri = options.uri;
    return !uri.path.endsWith('/live-user-count') &&
        !uri.queryParameters.containsKey('past_minutes_start');
  }

  String _cacheKey(RequestOptions options) => '${options.uri}';

  void _evictOldest() {
    if (_cache.length > _maxEntries) {
      _cache.remove(_cache.keys.first);
    }
  }
}

class _CacheEntry {
  final dynamic data;
  final DateTime expiry;

  _CacheEntry({required this.data, required this.expiry});

  bool get isExpired => DateTime.now().isAfter(expiry);
}

final cacheInterceptorProvider = Provider<CacheInterceptor>((ref) {
  return CacheInterceptor();
});
