import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rybbit_unofficial/core/storage/storage_service.dart';
import 'package:rybbit_unofficial/features/analytics/data/analytics_repository.dart';
import 'package:rybbit_unofficial/features/analytics/presentation/live_view_screen.dart';
import 'package:rybbit_unofficial/features/events/data/events_repository.dart';
import 'package:rybbit_unofficial/l10n/app_localizations.dart';
import 'package:rybbit_unofficial/shared/models/event.dart';
import 'package:rybbit_unofficial/shared/models/overview.dart';

import '../../../mocks/mock_storage_service.dart';

class MockAnalyticsRepo extends Mock implements AnalyticsRepository {}

class MockEventsRepo extends Mock implements EventsRepository {}

/// Server timestamps are UTC without a zone suffix.
String _stamp(DateTime time) =>
    time.toUtc().toIso8601String().substring(0, 19).replaceFirst('T', ' ');

String _ago(Duration age) => _stamp(DateTime.now().subtract(age));

Future<void> _show(WidgetTester tester, RawEventsResponse answer) async {
  final analytics = MockAnalyticsRepo();
  final events = MockEventsRepo();
  final storage = MockStorageService();
  when(() => storage.readSetting(any(),
      defaultValue: any(named: 'defaultValue'))).thenReturn(null);
  when(() => analytics.getLiveUserCount(any())).thenAnswer((_) async => 0);
  when(() => analytics.getOverview(any(), any()))
      .thenAnswer((_) async => const Overview());
  when(() => events.getRawEvents(any(), any()))
      .thenAnswer((_) async => answer);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      analyticsRepositoryProvider.overrideWithValue(analytics),
      eventsRepositoryProvider.overrideWithValue(events),
      storageServiceProvider.overrideWithValue(storage),
    ],
    child: const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: LiveViewScreen(siteId: '1'),
    ),
  ));
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('shows only events inside the live window', (tester) async {
    await _show(
      tester,
      RawEventsResponse(data: [
        RawEvent(
            timestamp: _ago(const Duration(minutes: 1)), pathname: '/fresh'),
        RawEvent(timestamp: _ago(const Duration(days: 2)), pathname: '/stale'),
      ]),
    );

    expect(find.text('/fresh'), findsWidgets);
    expect(find.text('/stale'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('judges the live window by the server clock', (tester) async {
    // A phone running an hour fast against a server that has just answered.
    final serverNow = DateTime.now().subtract(const Duration(hours: 1));
    await _show(
      tester,
      RawEventsResponse(
        serverTime: serverNow,
        data: [
          RawEvent(
            timestamp: _stamp(serverNow.subtract(const Duration(minutes: 1))),
            pathname: '/fresh',
          ),
          RawEvent(
            timestamp: _stamp(serverNow.subtract(const Duration(minutes: 9))),
            pathname: '/stale',
          ),
        ],
      ),
    );

    expect(find.text('/fresh'), findsWidgets);
    expect(find.text('/stale'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an event dated without a time does not break the list',
      (tester) async {
    await _show(
      tester,
      RawEventsResponse(data: [
        const RawEvent(timestamp: '2026-01-05', pathname: '/date-only'),
        RawEvent(
            timestamp: _ago(const Duration(minutes: 1)), pathname: '/fresh'),
      ]),
    );

    expect(find.text('/fresh'), findsWidgets);
    expect(find.text('/date-only'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shows event times in the time zone of the phone',
      (tester) async {
    final happened = DateTime.now().subtract(const Duration(minutes: 2));
    await _show(
      tester,
      RawEventsResponse(data: [
        RawEvent(timestamp: _stamp(happened), pathname: '/fresh'),
      ]),
    );

    expect(find.text(DateFormat('HH:mm:ss').format(happened)), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
