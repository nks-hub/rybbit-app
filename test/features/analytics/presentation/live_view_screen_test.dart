import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
String _ago(Duration age) => DateTime.now()
    .toUtc()
    .subtract(age)
    .toIso8601String()
    .substring(0, 19)
    .replaceFirst('T', ' ');

void main() {
  testWidgets('shows only events inside the live window', (tester) async {
    final analytics = MockAnalyticsRepo();
    final events = MockEventsRepo();
    final storage = MockStorageService();
    when(() => storage.readSetting(any(),
        defaultValue: any(named: 'defaultValue'))).thenReturn(null);
    when(() => analytics.getLiveUserCount(any())).thenAnswer((_) async => 0);
    when(() => analytics.getOverview(any(), any()))
        .thenAnswer((_) async => const Overview());
    when(() => events.getRawEvents(any(), any())).thenAnswer(
      (_) async => RawEventsResponse(data: [
        RawEvent(
            timestamp: _ago(const Duration(minutes: 1)), pathname: '/fresh'),
        RawEvent(timestamp: _ago(const Duration(days: 2)), pathname: '/stale'),
      ]),
    );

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

    expect(find.text('/fresh'), findsWidgets);
    expect(find.text('/stale'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });
}
