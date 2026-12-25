import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rybbit_unofficial/features/analytics/data/analytics_repository.dart';
import 'package:rybbit_unofficial/features/errors/data/errors_repository.dart';
import 'package:rybbit_unofficial/features/events/data/events_repository.dart';

class MockDio extends Mock implements Dio {}

DioException _status(int code) => DioException(
      requestOptions: RequestOptions(path: ''),
      response: Response(statusCode: code, requestOptions: RequestOptions(path: '')),
      type: DioExceptionType.badResponse,
    );

void main() {
  late MockDio dio;

  setUp(() => dio = MockDio());

  void answer(String path, {int? status}) {
    final call = when(() => dio.get(
          path,
          queryParameters: any(named: 'queryParameters'),
          cancelToken: any(named: 'cancelToken'),
        ));
    if (status != null) {
      call.thenThrow(_status(status));
    } else {
      call.thenAnswer((_) async => Response(
            data: {'data': <dynamic>[]},
            statusCode: 200,
            requestOptions: RequestOptions(path: path),
          ));
    }
  }

  int calls(String path) => verify(() => dio.get(
        path,
        queryParameters: any(named: 'queryParameters'),
        cancelToken: any(named: 'cancelToken'),
      )).callCount;

  final cases = <String, (String, String, Future<void> Function(Dio))>{
    'overview series': (
      '/api/sites/1/overview/time-series',
      '/api/sites/1/overview-bucketed',
      (d) => AnalyticsRepository(d).getOverviewBucketed('1', {}),
    ),
    'session locations': (
      '/api/sites/1/sessions/locations',
      '/api/sites/1/session-locations',
      (d) => AnalyticsRepository(d).getSessionLocations('1', {}),
    ),
    'event series': (
      '/api/sites/1/events/time-series',
      '/api/sites/1/events/bucketed',
      (d) => EventsRepository(d).getEventsBucketed('1', {}),
    ),
    'error names': (
      '/api/sites/1/errors/names',
      '/api/sites/1/error-names',
      (d) => ErrorsRepository(d).getErrorNames('1', {}),
    ),
    'error events': (
      '/api/sites/1/errors/events',
      '/api/sites/1/error-events',
      (d) => ErrorsRepository(d).getErrorEvents('1', errorMessage: 'boom'),
    ),
  };

  cases.forEach((name, c) {
    final (current, legacy, run) = c;

    test('$name falls back to the legacy path on 404', () async {
      answer(current, status: 404);
      answer(legacy);

      await run(dio);
      await run(dio);

      expect(calls(current), 1);
      expect(calls(legacy), 2);
    });
  });

  test('a legacy server is remembered across routes', () async {
    answer('/api/sites/1/errors/names', status: 404);
    answer('/api/sites/1/error-names');
    answer('/api/sites/1/session-locations');

    await ErrorsRepository(dio).getErrorNames('1', {});
    await AnalyticsRepository(dio).getSessionLocations('1', {});

    expect(calls('/api/sites/1/session-locations'), 1);
  });

  test('a server upgraded while the app runs is asked on the current paths',
      () async {
    answer('/api/sites/1/errors/names', status: 404);
    answer('/api/sites/1/error-names');
    final errors = ErrorsRepository(dio);
    await errors.getErrorNames('1', {});

    answer('/api/sites/1/errors/names');
    answer('/api/sites/1/error-names', status: 404);
    answer('/api/sites/1/sessions/locations');
    await errors.getErrorNames('1', {});
    await AnalyticsRepository(dio).getSessionLocations('1', {});

    expect(calls('/api/sites/1/sessions/locations'), 1);
    verifyNever(() => dio.get(
          '/api/sites/1/session-locations',
          queryParameters: any(named: 'queryParameters'),
          cancelToken: any(named: 'cancelToken'),
        ));
  });

  test('404 on both paths is thrown and nothing is remembered', () async {
    answer('/api/sites/1/errors/names', status: 404);
    answer('/api/sites/1/error-names', status: 404);

    final repo = ErrorsRepository(dio);
    await expectLater(repo.getErrorNames('1', {}), throwsA(isA<DioException>()));
    await expectLater(repo.getErrorNames('1', {}), throwsA(isA<DioException>()));

    expect(calls('/api/sites/1/errors/names'), 2);
  });

  test('other errors are not retried', () async {
    answer('/api/sites/1/errors/names', status: 500);

    await expectLater(
      ErrorsRepository(dio).getErrorNames('1', {}),
      throwsA(isA<DioException>()),
    );
    expect(calls('/api/sites/1/errors/names'), 1);
  });
}
