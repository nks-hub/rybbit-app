import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rybbit_unofficial/core/storage/storage_service.dart';
import 'package:rybbit_unofficial/features/users/data/models.dart';
import 'package:rybbit_unofficial/features/users/data/users_repository.dart';
import 'package:rybbit_unofficial/features/users/presentation/user_detail_screen.dart';
import 'package:rybbit_unofficial/l10n/app_localizations.dart';

import '../../../mocks/mock_storage_service.dart';

class _Users extends Mock implements UsersRepository {}

void main() {
  testWidgets('last seen is shown on the clock of the phone', (tester) async {
    final seen = DateTime(2026, 1, 5, 14, 33);
    // Server timestamps are UTC without a zone suffix.
    final stamp =
        seen.toUtc().toIso8601String().substring(0, 19).replaceFirst('T', ' ');
    final users = _Users();
    when(() => users.getUserDetail(any(), any())).thenAnswer(
      (_) async => UserDetail(userId: 'u1', sessionCount: 3, lastSeen: stamp),
    );
    final storage = MockStorageService();
    when(() => storage.readSetting(any(),
        defaultValue: any(named: 'defaultValue'))).thenReturn(null);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        usersRepositoryProvider.overrideWithValue(users),
        storageServiceProvider.overrideWithValue(storage),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: UserDetailScreen(siteId: '1', userId: 'u1'),
      ),
    ));
    await tester.pumpAndSettle();

    expect(
      find.text('Last seen: ${DateFormat.yMMMd('en').add_Hm().format(seen)}'),
      findsOneWidget,
    );
  });
}
