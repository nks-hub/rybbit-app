import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rybbit_unofficial/features/goals/data/goals_repository.dart';
import 'package:rybbit_unofficial/features/goals/presentation/goals_screen.dart';
import 'package:rybbit_unofficial/l10n/app_localizations.dart';
import 'package:rybbit_unofficial/shared/models/goal.dart';

class MockRepo extends Mock implements GoalsRepository {}

void main() {
  late MockRepo repo;

  Future<void> openForm(WidgetTester tester, Map<String, dynamic> json) async {
    repo = MockRepo();
    when(() => repo.getGoals(any(), params: any(named: 'params')))
        .thenAnswer((_) async => [Goal.fromJson(json)]);
    when(() => repo.updateGoal(any(), any(), any()))
        .thenAnswer((_) async => Goal.fromJson({'goalId': 1}));
    await tester.pumpWidget(ProviderScope(
      overrides: [goalsRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: GoalsScreen(siteId: '1'),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
  }

  Map<String, dynamic> savedBody() => verify(
          () => repo.updateGoal('1', 1, captureAny()))
      .captured
      .single as Map<String, dynamic>;

  testWidgets('editing keeps config the form does not show', (tester) async {
    await openForm(tester, {
      'goalId': 1,
      'name': 'Purchase',
      'goalType': 'event',
      'config': {
        'eventName': 'purchase',
        'eventPropertyKey': 'plan',
        'eventPropertyValue': 2,
        'propertyFilters': [
          {'key': 'currency', 'value': 'EUR'},
        ],
        'valuePattern': 'x*',
      },
    });

    await tester.enterText(
        find.widgetWithText(TextField, 'purchase'), 'order');
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(savedBody()['config'], {
      'eventName': 'order',
      'eventPropertyKey': 'plan',
      'eventPropertyValue': 2,
      'propertyFilters': [
        {'key': 'currency', 'value': 'EUR'},
      ],
      'valuePattern': 'x*',
    });
  });

  testWidgets('changing the type does not carry over the old config',
      (tester) async {
    await openForm(tester, {
      'goalId': 1,
      'name': 'Signup',
      'goalType': 'path',
      'config': {
        'pathPattern': '/signup',
        'propertyFilters': [
          {'key': 'ref', 'value': 'ad'},
        ],
      },
    });

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Event').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'signup');
    await tester.tap(find.text('Update'));
    await tester.pumpAndSettle();

    expect(savedBody()['config'], {'eventName': 'signup'});
  });

  testWidgets('a goal of an unknown type is read-only', (tester) async {
    await openForm(tester, {
      'goalId': 1,
      'name': 'Buy button',
      'goalType': 'button_click',
      'config': {'valuePattern': 'Buy*'},
    });

    expect(tester.takeException(), isNull);
    expect(find.text('Update'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('This goal type can only be edited in the Rybbit dashboard'),
        findsOneWidget);
    expect(find.text('valuePattern: Buy*'), findsOneWidget);
  });
}
