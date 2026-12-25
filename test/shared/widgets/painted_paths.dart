import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every stroked path (lines, not area fills), in the chart's own coordinates.
List<Path> paintedPaths(WidgetTester tester) {
  final paths = <Path>[];
  expect(
    find.byType(LineChart),
    paints
      ..everything((method, arguments) {
        if (method == #drawPath &&
            (arguments[1] as Paint).style == PaintingStyle.stroke) {
          paths.add(arguments.first as Path);
        }
        return true;
      }),
  );
  return paths;
}

/// The largest y coordinate any painted path reaches.
double lowestPaintedPoint(WidgetTester tester) {
  var lowest = 0.0;
  for (final path in paintedPaths(tester)) {
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d <= metric.length; d += 0.5) {
        lowest = max(lowest, metric.getTangentForOffset(d)!.position.dy);
      }
    }
  }
  return lowest;
}
