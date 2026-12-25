import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rybbit_unofficial/core/storage/storage_service.dart';
import 'package:rybbit_unofficial/features/analytics/data/analytics_repository.dart';
import 'package:rybbit_unofficial/features/analytics/presentation/heatmap_screen.dart';
import 'package:rybbit_unofficial/features/analytics/presentation/live_view_screen.dart';
import 'package:rybbit_unofficial/features/analytics/presentation/retention_screen.dart';
import 'package:rybbit_unofficial/features/events/data/events_repository.dart';
import 'package:rybbit_unofficial/l10n/app_localizations.dart';
import 'package:rybbit_unofficial/shared/models/event.dart';
import 'package:rybbit_unofficial/shared/models/overview.dart';
import 'package:rybbit_unofficial/shared/models/retention.dart';

import '../../../mocks/mock_storage_service.dart';

class _Analytics extends Mock implements AnalyticsRepository {}

class _Events extends Mock implements EventsRepository {}

/// The server checks `time_zone` with `Intl.DateTimeFormat` and answers 400
/// to anything else, "UTC+01:00" included.
final _acceptedByServer =
    anyOf('UTC', matches(RegExp(r'^Etc/GMT[+-]\d{1,2}$')));

Future<void> _show(
  WidgetTester tester,
  Widget screen, {
  required _Analytics analytics,
  _Events? events,
}) async {
  final storage = MockStorageService();
  when(() => storage.readSetting(any(),
      defaultValue: any(named: 'defaultValue'))).thenReturn(null);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      analyticsRepositoryProvider.overrideWithValue(analytics),
      if (events != null) eventsRepositoryProvider.overrideWithValue(events),
      storageServiceProvider.overrideWithValue(storage),
    ],
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: screen,
    ),
  ));
  await tester.pump();
  await tester.pump();
}

String? _timeZoneOf(List<dynamic> captured) =>
    (captured.single as Map<String, String>)['time_zone'];

void main() {
  testWidgets('live view asks in a time zone the server accepts',
      (tester) async {
    final analytics = _Analytics();
    final events = _Events();
    when(() => analytics.getLiveUserCount(any())).thenAnswer((_) async => 0);
    when(() => analytics.getOverview(any(), any()))
        .thenAnswer((_) async => const Overview());
    when(() => events.getRawEvents(any(), any()))
        .thenAnswer((_) async => const RawEventsResponse(data: []));

    await _show(tester, const LiveViewScreen(siteId: '1'),
        analytics: analytics, events: events);

    expect(
      _timeZoneOf(
          verify(() => analytics.getOverview('1', captureAny())).captured),
      _acceptedByServer,
    );
    expect(
      _timeZoneOf(
          verify(() => events.getRawEvents('1', captureAny())).captured),
      _acceptedByServer,
    );

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('heatmap asks in a time zone the server accepts',
      (tester) async {
    final analytics = _Analytics();
    when(() => analytics.getOverviewBucketed(any(), any()))
        .thenAnswer((_) async => const <OverviewBucket>[]);

    await _show(tester, const HeatmapScreen(siteId: '1'), analytics: analytics);

    expect(
      _timeZoneOf(verify(() => analytics.getOverviewBucketed('1', captureAny()))
          .captured),
      _acceptedByServer,
    );
  });

  testWidgets('retention asks in a time zone the server accepts',
      (tester) async {
    final analytics = _Analytics();
    when(() => analytics.getRetention(any(), any())).thenAnswer(
      (_) async => const RetentionData(
          cohorts: {}, maxPeriods: 0, mode: 'week', range: 90),
    );

    await _show(tester, const RetentionScreen(siteId: '1'),
        analytics: analytics);

    expect(
      _timeZoneOf(
          verify(() => analytics.getRetention('1', captureAny())).captured),
      _acceptedByServer,
    );
  });
}
