import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rybbit_unofficial/core/storage/storage_service.dart';
import 'package:rybbit_unofficial/core/theme/app_theme.dart';
import 'package:rybbit_unofficial/features/analytics/data/analytics_repository.dart';
import 'package:rybbit_unofficial/features/analytics/presentation/journeys_screen.dart';
import 'package:rybbit_unofficial/l10n/app_localizations.dart';
import 'package:rybbit_unofficial/shared/models/journey.dart';

import '../../mocks/mock_storage_service.dart';

class MockAnalyticsRepo extends Mock implements AnalyticsRepository {}

/// WCAG 2.x contrast ratio between two opaque colours.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
}

final _themes = {
  'dark': AppTheme.darkTheme,
  'light': AppTheme.lightTheme,
};

void main() {
  for (final MapEntry(key: name, value: appTheme) in _themes.entries) {
    testWidgets('$name theme: journey percentage badge reaches 4.5:1',
        (tester) async {
      final repo = MockAnalyticsRepo();
      final storage = MockStorageService();
      when(() => storage.readSetting(any(),
          defaultValue: any(named: 'defaultValue'))).thenReturn(null);
      when(() => repo.getJourneys(any(), any())).thenAnswer((_) async =>
          const [JourneyPath(path: ['/', '/a'], count: 3, percentage: 42.5)]);

      await tester.pumpWidget(ProviderScope(
        overrides: [
          analyticsRepositoryProvider.overrideWithValue(repo),
          storageServiceProvider.overrideWithValue(storage),
        ],
        child: MaterialApp(
          theme: appTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const JourneysScreen(siteId: '1'),
        ),
      ));
      await tester.pumpAndSettle();

      final label = find.text('42.5%');
      final textColor = tester
          .widget<RichText>(
              find.descendant(of: label, matching: find.byType(RichText)))
          .text
          .style!
          .color!;
      final badge = tester.widget<Container>(
          find.ancestor(of: label, matching: find.byType(Container)).first);
      final background = (badge.decoration! as BoxDecoration).color!;

      expect(
        _contrast(Color.alphaBlend(textColor, background), background),
        greaterThanOrEqualTo(4.5),
      );
    });

    testWidgets('$name theme: selected filter chip tick reaches 3:1',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: appTheme,
        home: Scaffold(
          body: Center(
            child: FilterChip(
              label: const Text('All'),
              selected: true,
              onSelected: (_) {},
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();

      Color? tick;
      expect(
        find.byType(RawChip),
        paints
          ..everything((method, arguments) {
            if (method == #drawPath) {
              final paint = arguments[1] as Paint;
              if (paint.style == PaintingStyle.stroke) tick = paint.color;
            }
            return true;
          }),
      );
      final background = Color.alphaBlend(
        appTheme.chipTheme.selectedColor!,
        appTheme.scaffoldBackgroundColor,
      );

      expect(
        _contrast(Color.alphaBlend(tick!, background), background),
        greaterThanOrEqualTo(3),
      );
    });
  }
}
