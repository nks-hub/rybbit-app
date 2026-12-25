import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rybbit_unofficial/features/dashboard/application/sparkline_provider.dart';
import 'package:rybbit_unofficial/features/dashboard/presentation/widgets/site_card.dart';
import 'package:rybbit_unofficial/l10n/app_localizations.dart';
import 'package:rybbit_unofficial/shared/models/site.dart';

import '../../../shared/widgets/painted_paths.dart';

void main() {
  testWidgets(
      'sparkline with a single spike never draws below its lowest value',
      (tester) async {
    const values = <double>[0, 0, 0, 100, 0, 0, 0];
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sparklineProvider.overrideWith((ref, siteId) async => values),
        todayUsersProvider.overrideWith((ref, siteId) async => 0),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SiteCard(
            site: const Site(
              id: '1',
              siteId: 1,
              name: 'a.test',
              domain: 'a.test',
              createdAt: '',
            ),
            liveCount: 0,
            onTap: () {},
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final height = tester.getSize(find.byType(LineChart)).height;
    // The y axis spans -10..110, so the value 0 sits 10/120 above the bottom.
    final floor = height * 110 / 120;

    expect(lowestPaintedPoint(tester), lessThanOrEqualTo(floor + 0.5));
  });
}
