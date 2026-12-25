import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rybbit_unofficial/core/storage/storage_service.dart';
import 'package:rybbit_unofficial/core/theme/app_colors.dart';
import 'package:rybbit_unofficial/features/analytics/application/analytics_controller.dart';
import 'package:rybbit_unofficial/features/analytics/presentation/analytics_screen.dart';
import 'package:rybbit_unofficial/l10n/app_localizations.dart';
import 'package:rybbit_unofficial/shared/models/overview.dart';
import 'package:rybbit_unofficial/shared/widgets/stat_card.dart';
import 'package:mocktail/mocktail.dart';

import '../../../mocks/mock_storage_service.dart';

class _FixedAnalytics extends AnalyticsController {
  _FixedAnalytics(this.fixed);

  final AnalyticsState fixed;

  @override
  Future<AnalyticsState> build() async => fixed;
}

Future<void> _pump(
  WidgetTester tester, {
  required Overview current,
  required Overview previous,
}) async {
  final storage = MockStorageService();
  when(() => storage.readSetting(any(),
      defaultValue: any(named: 'defaultValue'))).thenReturn(null);
  final state =
      AnalyticsState(overview: current, previousOverview: previous);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      storageServiceProvider.overrideWithValue(storage),
      analyticsControllerProvider('1')
          .overrideWith(() => _FixedAnalytics(state)),
    ],
    child: const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AnalyticsScreen(siteId: '1'),
    ),
  ));
  await tester.pumpAndSettle();
}

Icon _trend(WidgetTester tester, String title) {
  final card = find.widgetWithText(StatCard, title);
  return tester.widget<Icon>(
      find.descendant(of: card, matching: find.byType(Icon)));
}

void main() {
  testWidgets('rising bounce rate is red with an upward arrow',
      (tester) async {
    await _pump(
      tester,
      current: const Overview(users: 20, bounceRate: 60),
      previous: const Overview(users: 10, bounceRate: 40),
    );

    expect(_trend(tester, 'Bounce Rate').icon, Icons.trending_up);
    expect(_trend(tester, 'Bounce Rate').color, AppColors.error);
    expect(_trend(tester, 'Users').color, AppColors.success);
  });

  testWidgets('falling bounce rate is green with a downward arrow',
      (tester) async {
    await _pump(
      tester,
      current: const Overview(users: 10, bounceRate: 40),
      previous: const Overview(users: 20, bounceRate: 60),
    );

    expect(_trend(tester, 'Bounce Rate').icon, Icons.trending_down);
    expect(_trend(tester, 'Bounce Rate').color, AppColors.success);
    expect(_trend(tester, 'Users').color, AppColors.error);
  });
}
