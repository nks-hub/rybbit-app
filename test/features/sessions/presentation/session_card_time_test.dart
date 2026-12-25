import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rybbit_unofficial/core/storage/storage_service.dart';
import 'package:rybbit_unofficial/features/sessions/presentation/widgets/session_card.dart';
import 'package:rybbit_unofficial/l10n/app_localizations.dart';
import 'package:rybbit_unofficial/shared/models/session.dart';

import '../../../mocks/mock_storage_service.dart';

/// Server timestamps are UTC without a zone suffix.
String _ago(Duration age) => DateTime.now()
    .toUtc()
    .subtract(age)
    .toIso8601String()
    .substring(0, 19)
    .replaceFirst('T', ' ');

void main() {
  testWidgets('a session started five minutes ago says 5m in any time zone',
      (tester) async {
    final storage = MockStorageService();
    when(() => storage.readSetting(any(),
        defaultValue: any(named: 'defaultValue'))).thenReturn(null);

    await tester.pumpWidget(ProviderScope(
      overrides: [storageServiceProvider.overrideWithValue(storage)],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SessionCard(
            siteId: '1',
            session: AnalyticsSession(
              sessionId: 's1',
              sessionStart: _ago(const Duration(minutes: 5, seconds: 20)),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();

    expect(find.text('5m'), findsOneWidget);
  });
}
