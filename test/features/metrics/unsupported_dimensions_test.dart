import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rybbit_unofficial/core/config/app_config.dart';
import 'package:rybbit_unofficial/core/network/cache_interceptor.dart';
import 'package:rybbit_unofficial/core/state/current_site_provider.dart';
import 'package:rybbit_unofficial/core/state/filter_controller.dart';
import 'package:rybbit_unofficial/core/storage/storage_service.dart';
import 'package:rybbit_unofficial/features/analytics/data/analytics_repository.dart';
import 'package:rybbit_unofficial/features/analytics/presentation/analytics_screen.dart';
import 'package:rybbit_unofficial/features/metrics/application/optional_dimensions.dart';
import 'package:rybbit_unofficial/features/metrics/application/metrics_controller.dart';
import 'package:rybbit_unofficial/features/metrics/presentation/metrics_screen.dart';
import 'package:rybbit_unofficial/l10n/app_localizations.dart';
import 'package:rybbit_unofficial/shared/models/filter.dart';
import 'package:rybbit_unofficial/shared/models/metric.dart';
import 'package:rybbit_unofficial/shared/models/overview.dart';
import 'package:rybbit_unofficial/shared/widgets/filter_bar.dart';

import '../../mocks/mock_storage_service.dart';

class MockRepo extends Mock implements AnalyticsRepository {}

const _appFilter = Filter(
    parameter: FilterParameter.appVersion,
    type: FilterType.equals,
    value: ['1.0.0']);
const _countryFilter = Filter(
    parameter: FilterParameter.country,
    type: FilterType.equals,
    value: ['CZ']);

DioException _status(int code) => DioException(
      requestOptions: RequestOptions(path: ''),
      response: Response(statusCode: code, requestOptions: RequestOptions(path: '')),
      type: DioExceptionType.badResponse,
    );

/// Answers every metric request with an empty list until [failing] is set.
class _Server implements HttpClientAdapter {
  bool failing = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async =>
      ResponseBody.fromString(
        jsonEncode(failing
            ? {'error': 'Failed to fetch'}
            : {
                'data': {'data': <Object>[], 'totalCount': 0},
              }),
        failing ? 500 : 200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}

MockStorageService _storage() {
  final storage = MockStorageService();
  when(() => storage.readSetting(any(), defaultValue: any(named: 'defaultValue')))
      .thenReturn(null);
  when(() => storage.readSetting('current_site_type')).thenReturn('mobile');
  when(() => storage.saveSetting(any(), any())).thenAnswer((_) async {});
  when(() => storage.deleteSetting(any())).thenAnswer((_) async {});
  return storage;
}

void main() {
  late MockRepo repo;

  setUp(() => repo = MockRepo());

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        analyticsRepositoryProvider.overrideWithValue(repo),
        storageServiceProvider.overrideWithValue(_storage()),
      ],
      retry: (_, _) => null,
    );
    addTearDown(c.dispose);
    return c;
  }

  void stubMetric(String parameter, {int? status}) {
    final call = when(() => repo.getMetric(any(), parameter, any(),
        cancelToken: any(named: 'cancelToken')));
    if (status != null) {
      call.thenAnswer((_) async => throw _status(status));
    } else {
      call.thenAnswer((_) async => const MetricResponse(data: []));
    }
  }

  // The server answers about browsers unless a test says otherwise.
  setUp(() => stubMetric('browser'));

  Future<MetricsState> load(ProviderContainer c, String parameter) {
    final provider = metricsControllerProvider(
        MetricsKey(siteId: '1', parameter: parameter));
    c.listen(provider, (_, _) {});
    return c.read(provider.future);
  }

  for (final status in [400, 500]) {
    test('$status on app_version marks the server and drops app filters',
        () async {
      stubMetric('app_version', status: status);
      final c = container();
      final filters = c.read(filterControllerProvider.notifier)
        ..addFilter(_appFilter)
        ..addFilter(_countryFilter);

      final state = await load(c, 'app_version');
      await Future<void>.delayed(Duration.zero);

      expect(state.unsupported, isTrue);
      expect(c.read(appDimensionsSupportedProvider), isFalse);
      expect(filters.state, [_countryFilter]);
    });
  }

  test('a server failing on every dimension keeps its app dimensions',
      () async {
    stubMetric('app_version', status: 500);
    stubMetric('browser', status: 500);
    final c = container();
    final filters = c.read(filterControllerProvider.notifier)
      ..addFilter(_appFilter);

    await expectLater(load(c, 'app_version'), throwsA(isA<DioException>()));
    expect(c.read(appDimensionsSupportedProvider), isTrue);
    expect(filters.state, [_appFilter]);
  });

  test('one failed answer about app_version does not hide the dimension',
      () async {
    var asked = 0;
    when(() => repo.getMetric(any(), 'app_version', any(),
            cancelToken: any(named: 'cancelToken')))
        .thenAnswer((_) async => asked++ == 0
            ? throw _status(500)
            : const MetricResponse(data: []));
    final c = container();

    final state = await load(c, 'app_version');

    expect(state.unsupported, isFalse);
    expect(c.read(appDimensionsSupportedProvider), isTrue);
  });

  test('a cached answer about browsers does not vouch for a failing server',
      () async {
    final server = _Server();
    final c = ProviderContainer(
      overrides: [
        analyticsRepositoryProvider.overrideWith((ref) => AnalyticsRepository(
            Dio(BaseOptions(baseUrl: 'https://rybbit.example.com'))
              ..httpClientAdapter = server
              ..interceptors.add(ref.watch(cacheInterceptorProvider)))),
        storageServiceProvider.overrideWithValue(_storage()),
      ],
      retry: (_, _) => null,
    );
    addTearDown(c.dispose);

    await load(c, 'browser');
    server.failing = true;

    await expectLater(load(c, 'app_version'), throwsA(isA<DioException>()));
    expect(c.read(appDimensionsSupportedProvider), isTrue);
  });

  test('support is remembered per server', () async {
    stubMetric('device_model', status: 500);
    final c = container();
    final config = c.read(appConfigNotifierProvider.notifier)
      ..setServerUrl('https://a.example.com');

    await load(c, 'device_model');
    config.setServerUrl('https://b.example.com');
    expect(c.read(appDimensionsSupportedProvider), isTrue);
    config.setServerUrl('https://a.example.com');
    expect(c.read(appDimensionsSupportedProvider), isFalse);
  });

  test('errors on other dimensions stay errors', () async {
    stubMetric('country', status: 500);
    final c = container();

    await expectLater(load(c, 'country'), throwsA(isA<DioException>()));
    expect(c.read(appDimensionsSupportedProvider), isTrue);
  });

  test('a rejected network dimension hides only the network group', () async {
    stubMetric('asn_org', status: 500);
    final c = container();
    final filters = c.read(filterControllerProvider.notifier)
      ..addFilter(_appFilter);

    final state = await load(c, 'asn_org');
    await Future<void>.delayed(Duration.zero);

    expect(state.unsupported, isTrue);
    expect(c.read(unsupportedDimensionsProvider), {OptionalDimensions.network});
    expect(c.read(appDimensionsSupportedProvider), isTrue);
    expect(filters.state, [_appFilter]);
    expect((await load(c, 'vpn')).unsupported, isTrue);
    verifyNever(() => repo.getMetric(any(), 'vpn', any(),
        cancelToken: any(named: 'cancelToken')));
  });

  test('every dimension is a server parameter or belongs to an optional group',
      () {
    // FilterParameter in Rybbit's shared/src/filters.ts, 2.6 to 2.10.
    const serverParameters = {
      'browser', 'operating_system', 'language', 'country', 'region', 'city',
      'device_type', 'referrer', 'hostname', 'pathname', 'page_title',
      'querystring', 'event_name', 'channel', 'utm_source', 'utm_medium',
      'utm_campaign', 'utm_term', 'utm_content', 'entry_page', 'exit_page',
      'dimensions', 'browser_version', 'operating_system_version', 'user_id',
      'lat', 'lon', 'timezone', 'tag',
    };
    final unknown = [
      for (final type in MetricType.values)
        if (!serverParameters.contains(type.parameter) &&
            OptionalDimensions.of(type.parameter) == null)
          type.parameter,
    ];
    expect(unknown, isEmpty);
  });

  test('switching site clears filters, re-selecting the same one keeps them', () {
    final c = container();
    final site = c.read(currentSiteIdProvider.notifier)..set('1');
    c.read(filterControllerProvider.notifier).addFilter(_countryFilter);

    site.set('1');
    expect(c.read(filterControllerProvider), [_countryFilter]);
    site.set('2');
    expect(c.read(filterControllerProvider), isEmpty);
  });

  Widget app(Widget home, ProviderContainer c) => UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      );

  testWidgets('metrics screen explains and hides unsupported dimensions',
      (tester) async {
    // The chip row builds only what fits: at the default 800 px it stops
    // long before the app dimensions at its end.
    tester.view.physicalSize = const Size(6000, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    stubMetric('app_version', status: 500);
    final c = container();

    await tester.pumpWidget(
        app(const MetricsScreen(siteId: '1', metricType: 'app_version'), c));
    await tester.pumpAndSettle();

    expect(find.text('Not supported by this server'), findsOneWidget);
    expect(find.byType(FilterChip), findsWidgets);
    final labels = tester
        .widgetList<FilterChip>(find.byType(FilterChip))
        .map((chip) => (chip.label as Text).data);
    expect(labels, contains('ASN Domain'));
    expect(labels, isNot(contains('App Version')));
    expect(labels, isNot(contains('Device Model')));
  });

  testWidgets('analytics screen hides the two links', (tester) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    when(() => repo.getOverview(any(), any(),
        cancelToken: any(named: 'cancelToken'))).thenAnswer((_) async => const Overview());
    when(() => repo.getOverviewBucketed(any(), any(),
        cancelToken: any(named: 'cancelToken'))).thenAnswer((_) async => []);
    when(() => repo.getLiveUserCount(any(),
        cancelToken: any(named: 'cancelToken'))).thenAnswer((_) async => 0);
    final c = container();

    await tester.pumpWidget(app(const AnalyticsScreen(siteId: '1'), c));
    await tester.pumpAndSettle();
    expect(find.text('App Versions'), findsOneWidget);

    c.read(missingDimensionsProvider.notifier).add('', OptionalDimensions.app);
    await tester.pumpAndSettle();
    expect(find.text('App Versions'), findsNothing);
  });

  testWidgets('filter dialog omits hidden parameters', (tester) async {
    await tester.pumpWidget(app(
      const AddFilterDialog(
        isMobile: true,
        hiddenParameters: {FilterParameter.appVersion, FilterParameter.deviceModel},
      ),
      container(),
    ));
    await tester.tap(find.byType(DropdownButtonFormField<FilterParameter>));
    await tester.pumpAndSettle();

    expect(find.text('App Version'), findsNothing);
    expect(find.text('Device Model'), findsNothing);
  });
}
