import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rybbit_unofficial/core/theme/app_theme.dart';
import 'package:rybbit_unofficial/l10n/app_localizations.dart';
import 'package:rybbit_unofficial/shared/widgets/time_series_chart.dart';

import 'painted_paths.dart';

const _spike = <double>[0, 0, 0, 100, 0, 0, 0];

Future<void> _pumpChart(
  WidgetTester tester, {
  required List<double> values,
  List<double>? previousValues,
}) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.darkTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(
      body: TimeSeriesChart(
        values: values,
        labels: [for (var i = 0; i < values.length; i++) 'p$i'],
        previousValues: previousValues,
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Height of the plot, without the 28 px reserved for the x axis labels.
double _plotHeight(WidgetTester tester) =>
    tester.getSize(find.byType(LineChart)).height - 28;

void main() {
  testWidgets('line with a single spike never dips below zero',
      (tester) async {
    await _pumpChart(tester, values: _spike);

    expect(lowestPaintedPoint(tester),
        lessThanOrEqualTo(_plotHeight(tester) + 0.5));
  });

  testWidgets('previous period line with a single spike never dips below zero',
      (tester) async {
    await _pumpChart(tester,
        values: List.filled(_spike.length, 50), previousValues: _spike);

    expect(lowestPaintedPoint(tester),
        lessThanOrEqualTo(_plotHeight(tester) + 0.5));
  });

  for (final peak in <double>[3, 100, 4321]) {
    testWidgets('every y label sits on a grid line for a peak of $peak',
        (tester) async {
      await _pumpChart(tester, values: [0, peak / 2, peak]);

      final chartTop = tester.getTopLeft(find.byType(LineChart)).dy;
      final gridLines = [
        for (final path in paintedPaths(tester))
          if (path.getBounds().height == 0) path.getBounds().top,
      ];
      final labels = find.descendant(
        of: find.byType(LineChart),
        matching: find.byWidgetPredicate(
            (w) => w is Text && !w.data!.startsWith('p')),
      );
      final labelCentres = [
        for (var i = 0; i < labels.evaluate().length; i++)
          tester.getCenter(labels.at(i)).dy - chartTop,
      ];

      expect(labelCentres, isNotEmpty);
      for (final centre in labelCentres) {
        expect(gridLines, contains(closeTo(centre, 1)),
            reason: 'label at y=$centre, grid lines at $gridLines');
      }
      expect(gridLines.length, labelCentres.length);
    });
  }
}
