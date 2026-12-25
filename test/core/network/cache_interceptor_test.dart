import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rybbit_unofficial/core/network/cache_interceptor.dart';

import '../../mocks/counting_adapter.dart';

// Minimal handler that records resolve/next calls.
class _TrackingHandler extends ResponseInterceptorHandler {
  Response<dynamic>? resolved;
  Response<dynamic>? nexted;

  @override
  void resolve(Response response, [bool callFollowingResponseInterceptor = false]) {
    resolved = response;
  }

  @override
  void next(Response response) {
    nexted = response;
  }
}

class _TrackingRequestHandler extends RequestInterceptorHandler {
  RequestOptions? nexted;
  Response<dynamic>? resolved;

  @override
  void next(RequestOptions options) {
    nexted = options;
  }

  @override
  void resolve(Response response, [bool callFollowingResponseInterceptor = false]) {
    resolved = response;
  }
}

/// A proxy that gives up on every write: the server may have stored it.
class _FailingWrites extends CountingAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'GET') {
      return super.fetch(options, requestStream, cancelFuture);
    }
    return ResponseBody.fromString('', 502);
  }
}

RequestOptions _getOptions(String path,
    {Map<String, dynamic>? queryParameters}) {
  return RequestOptions(
    path: path,
    method: 'GET',
    queryParameters: queryParameters ?? {},
  );
}

Response<T> _response<T>(T data, RequestOptions options, {int statusCode = 200}) {
  return Response<T>(
    data: data,
    statusCode: statusCode,
    requestOptions: options,
  );
}

void main() {
  late CacheInterceptor interceptor;

  setUp(() {
    interceptor = CacheInterceptor();
  });

  group('CacheInterceptor.onRequest', () {
    test('non-GET request passes through without cache lookup', () {
      final options = RequestOptions(path: '/api/data', method: 'POST');
      final handler = _TrackingRequestHandler();

      interceptor.onRequest(options, handler);

      expect(handler.nexted, same(options));
      expect(handler.resolved, isNull);
    });

    test('GET with no cached entry calls handler.next', () {
      final options = _getOptions('/api/data');
      final handler = _TrackingRequestHandler();

      interceptor.onRequest(options, handler);

      expect(handler.nexted, same(options));
      expect(handler.resolved, isNull);
    });

    test('GET returns cached response when entry is fresh', () {
      final options = _getOptions('/api/data');

      // Populate cache via onResponse
      final responseHandler = _TrackingHandler();
      interceptor.onResponse(_response({'key': 'value'}, options), responseHandler);

      // Now request the same URL
      final requestHandler = _TrackingRequestHandler();
      interceptor.onRequest(options, requestHandler);

      expect(requestHandler.resolved, isNotNull);
      expect(requestHandler.resolved!.data, {'key': 'value'});
      expect(requestHandler.resolved!.statusCode, 200);
      expect(requestHandler.nexted, isNull);
    });

    test('different query params produce different cache keys', () {
      final optionsA = _getOptions('/api', queryParameters: {'page': '1'});
      final optionsB = _getOptions('/api', queryParameters: {'page': '2'});

      interceptor.onResponse(_response('page1', optionsA), _TrackingHandler());

      final handlerB = _TrackingRequestHandler();
      interceptor.onRequest(optionsB, handlerB);

      expect(handlerB.resolved, isNull);
      expect(handlerB.nexted, same(optionsB));
    });
  });

  group('CacheInterceptor.onResponse', () {
    test('GET 200 response is stored in cache', () {
      final options = _getOptions('/api/items');
      final handler = _TrackingHandler();

      interceptor.onResponse(_response(['item1'], options), handler);

      expect(handler.nexted, isNotNull);

      // Verify cached by requesting same URL
      final reqHandler = _TrackingRequestHandler();
      interceptor.onRequest(options, reqHandler);
      expect(reqHandler.resolved, isNotNull);
      expect(reqHandler.resolved!.data, ['item1']);
    });

    test('non-200 GET response is not cached', () {
      final options = _getOptions('/api/items');
      final responseHandler = _TrackingHandler();

      interceptor.onResponse(
        _response(null, options, statusCode: 204),
        responseHandler,
      );

      final reqHandler = _TrackingRequestHandler();
      interceptor.onRequest(options, reqHandler);

      expect(reqHandler.resolved, isNull);
      expect(reqHandler.nexted, same(options));
    });

    test('POST response is not cached', () {
      final options = RequestOptions(path: '/api/items', method: 'POST');
      final responseHandler = _TrackingHandler();

      interceptor.onResponse(_response({'ok': true}, options), responseHandler);

      // GET to same path should not find anything
      final getOptions = _getOptions('/api/items');
      final reqHandler = _TrackingRequestHandler();
      interceptor.onRequest(getOptions, reqHandler);

      expect(reqHandler.resolved, isNull);
    });
  });

  group('CacheInterceptor after a write', () {
    test('a POST response drops the cached GET responses', () {
      final list = _getOptions('/api/sites/1/goals');
      interceptor.onResponse(_response(<dynamic>[], list), _TrackingHandler());

      final write = RequestOptions(path: '/api/sites/1/goals', method: 'POST');
      final writeHandler = _TrackingHandler();
      interceptor.onResponse(
        _response({'goalId': 1}, write, statusCode: 201),
        writeHandler,
      );

      expect(writeHandler.nexted, isNotNull);
      final reqHandler = _TrackingRequestHandler();
      interceptor.onRequest(list, reqHandler);
      expect(reqHandler.resolved, isNull);
      expect(reqHandler.nexted, same(list));
    });

    test('a GET repeated after a DELETE reaches the server again', () async {
      final adapter = CountingAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://rybbit.example.com'))
        ..httpClientAdapter = adapter
        ..interceptors.add(interceptor);

      await dio.get('/api/sites/1/goals');
      await dio.get('/api/sites/1/goals');
      expect(adapter.gets, 1);

      await dio.delete('/api/sites/1/goals/7');
      final after = await dio.get('/api/sites/1/goals');

      expect(adapter.gets, 2);
      expect(after.data, {'gets': 2});
    });

    test('a GET repeated after a write the server failed reaches it again',
        () async {
      final adapter = _FailingWrites();
      final dio = Dio(BaseOptions(baseUrl: 'https://rybbit.example.com'))
        ..httpClientAdapter = adapter
        ..interceptors.add(interceptor);

      await dio.get('/api/sites/1/config');
      await expectLater(
        dio.put('/api/sites/1/config'),
        throwsA(isA<DioException>()),
      );
      await dio.get('/api/sites/1/config');

      expect(adapter.gets, 2);
    });

    test('a funnel report keeps the cached GET responses', () async {
      final adapter = CountingAdapter();
      final dio = Dio(BaseOptions(baseUrl: 'https://rybbit.example.com'))
        ..httpClientAdapter = adapter
        ..interceptors.add(interceptor);

      await dio.get('/api/sites/1/goals');
      await dio.post('/api/sites/1/funnels/analyze');
      await dio.get('/api/sites/1/goals');

      expect(adapter.gets, 1);
    });
  });

  group('CacheInterceptor with questions about now', () {
    late CountingAdapter adapter;
    late Dio dio;

    setUp(() {
      adapter = CountingAdapter();
      dio = Dio(BaseOptions(baseUrl: 'https://rybbit.example.com'))
        ..httpClientAdapter = adapter
        ..interceptors.add(interceptor);
    });

    test('a repeated live user count reaches the server again', () async {
      await dio.get('/api/sites/1/live-user-count');
      final second = await dio.get('/api/sites/1/live-user-count');

      expect(second.data, {'gets': 2});
    });

    test('a repeated request for the last minutes reaches the server again',
        () async {
      const lastFiveMinutes = {
        'past_minutes_start': '5',
        'past_minutes_end': '0',
      };
      await dio.get('/api/sites/1/events', queryParameters: lastFiveMinutes);
      final second = await dio.get('/api/sites/1/events',
          queryParameters: lastFiveMinutes);

      expect(second.data, {'gets': 2});
    });

    test('a repeated request for fixed dates is answered from the cache',
        () async {
      const oneDay = {'start_date': '2026-03-01', 'end_date': '2026-03-01'};
      await dio.get('/api/sites/1/overview', queryParameters: oneDay);
      final second =
          await dio.get('/api/sites/1/overview', queryParameters: oneDay);

      expect(second.data, {'gets': 1});
    });
  });

  group('CacheInterceptor.invalidate', () {
    test('clears all cached entries', () {
      final options = _getOptions('/api/data');
      interceptor.onResponse(_response('cached', options), _TrackingHandler());

      interceptor.invalidate();

      final handler = _TrackingRequestHandler();
      interceptor.onRequest(options, handler);

      expect(handler.resolved, isNull);
      expect(handler.nexted, same(options));
    });
  });

  group('CacheInterceptor eviction', () {
    test('cache does not grow beyond 100 entries', () {
      for (var i = 0; i <= 100; i++) {
        final opts = _getOptions('/api/item/$i');
        interceptor.onResponse(_response(i, opts), _TrackingHandler());
      }

      // Entry 0 should have been evicted; entry 100 should still be cached.
      final evicted = _TrackingRequestHandler();
      interceptor.onRequest(_getOptions('/api/item/0'), evicted);
      expect(evicted.resolved, isNull);

      final present = _TrackingRequestHandler();
      interceptor.onRequest(_getOptions('/api/item/100'), present);
      expect(present.resolved, isNotNull);
    });
  });
}
