import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rybbit_unofficial/core/storage/storage_service.dart';
import 'package:rybbit_unofficial/features/analytics/data/analytics_repository.dart';
import 'package:rybbit_unofficial/features/dashboard/application/sparkline_provider.dart';
import 'package:rybbit_unofficial/features/dashboard/data/sites_repository.dart';
import 'package:rybbit_unofficial/features/dashboard/presentation/dashboard_screen.dart';
import 'package:rybbit_unofficial/features/dashboard/presentation/widgets/site_card.dart';
import 'package:rybbit_unofficial/l10n/app_localizations.dart';
import 'package:rybbit_unofficial/shared/models/overview.dart';
import 'package:rybbit_unofficial/shared/models/site.dart';

import '../../../mocks/mock_storage_service.dart';

class MockAnalyticsRepo extends Mock implements AnalyticsRepository {}

class MockSitesRepo extends Mock implements SitesRepository {}

final _sites = [
  for (var i = 1; i <= 12; i++)
    Site(
      id: '$i',
      siteId: i,
      name: 'site$i.test',
      domain: 'site$i.test',
      createdAt: '',
    ),
];

void main() {
  late MockAnalyticsRepo analytics;
  late MockSitesRepo sites;
  late Future<void> countsArrive;

  setUp(() {
    analytics = MockAnalyticsRepo();
    sites = MockSitesRepo();
    countsArrive = Future.value();

    when(() => sites.getOrganizations()).thenAnswer((_) async => []);
    when(() => sites.parseSitesFromOrganizations(any())).thenReturn(_sites);
    when(() => sites.parseOrgNames(any())).thenReturn({});
    when(() => analytics.getLiveUserCount(any())).thenAnswer((_) async => 0);
    when(() => analytics.getOverviewBucketed(any(), any()))
        .thenAnswer((_) async => []);
    // Visitor count equals the site id, so the last site in server order leads.
    when(() => analytics.getOverview(any(), any())).thenAnswer((call) async {
      await countsArrive;
      final siteId = call.positionalArguments.first as String;
      return Overview(users: int.parse(siteId));
    });
  });

  Future<ProviderContainer> pumpDashboard(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final storage = MockStorageService();
    when(() => storage.readSetting(any(),
        defaultValue: any(named: 'defaultValue'))).thenReturn(null);
    final container = ProviderContainer(overrides: [
      analyticsRepositoryProvider.overrideWithValue(analytics),
      sitesRepositoryProvider.overrideWithValue(sites),
      storageServiceProvider.overrideWithValue(storage),
    ]);
    addTearDown(container.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        // The square test font would overflow the sort menu at full size.
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          maxScaleFactor: 0.6,
          child: child!,
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const DashboardScreen(),
      ),
    ));
    await tester.pumpAndSettle();
    return container;
  }

  String topSite(WidgetTester tester) =>
      tester.widgetList<SiteCard>(find.byType(SiteCard)).first.site.domain;

  testWidgets(
      'visitors sort puts the busiest site first once counts arrive, '
      'even when that site started off screen', (tester) async {
    // Created in the test body so that pump() drives its callbacks.
    final counts = Completer<void>();
    countsArrive = counts.future;

    await pumpDashboard(tester);
    expect(topSite(tester), 'site1.test');
    expect(find.text('site12.test'), findsNothing);

    counts.complete();
    await tester.pumpAndSettle();

    expect(topSite(tester), 'site12.test');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('alphabetical sort does not keep counts of off-screen sites',
      (tester) async {
    final container = await pumpDashboard(tester);

    await tester.tap(find.byIcon(Icons.sort));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alphabetically'));
    await tester.pumpAndSettle();

    // Alphabetically site9 is last and far below the viewport.
    expect(find.text('site9.test'), findsNothing);
    expect(container.exists(todayUsersProvider('9')), isFalse);

    await tester.pumpWidget(const SizedBox());
  });
}
