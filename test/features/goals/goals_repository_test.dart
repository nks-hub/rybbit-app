import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rybbit_unofficial/features/goals/data/goals_repository.dart';

class MockDio extends Mock implements Dio {}

void main() {
  test('update sends goalId and siteId in the body for 2.6 servers', () async {
    final dio = MockDio();
    when(() => dio.put(any(), data: any(named: 'data'))).thenAnswer(
      (_) async => Response(
        data: {'success': true, 'goalId': 7},
        statusCode: 200,
        requestOptions: RequestOptions(path: ''),
      ),
    );
    final body = <String, dynamic>{
      'name': 'Signup',
      'goalType': 'path',
      'config': {'pathPattern': '/signup'},
    };

    await GoalsRepository(dio).updateGoal('3', 7, body);

    final sent = verify(() => dio.put('/api/sites/3/goals/7',
        data: captureAny(named: 'data'))).captured.single;
    expect(sent, {...body, 'goalId': 7, 'siteId': 3});
  });
}
