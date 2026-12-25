import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:rybbit_unofficial/features/auth/data/auth_repository.dart';

class MockDio extends Mock implements Dio {}

DioException _rejected(String key, int status) {
  final options = RequestOptions(
    path: '/api/organizations',
    headers: {'Authorization': 'Bearer $key'},
  );
  return DioException(
    requestOptions: options,
    response: Response(statusCode: status, requestOptions: options),
    type: DioExceptionType.badResponse,
  );
}

void main() {
  late MockDio dio;

  setUp(() => dio = MockDio());

  test('401 for an organization key is reported as such', () async {
    when(() => dio.get('/api/organizations'))
        .thenThrow(_rejected('rb_org_example', 401));

    expect(AuthRepository(dio).verifyApiKey(),
        throwsA(isA<OrgApiKeyRejectedException>()));
  });

  test('401 for a personal key stays an invalid key', () async {
    when(() => dio.get('/api/organizations'))
        .thenThrow(_rejected('rb_example', 401));

    expect(await AuthRepository(dio).verifyApiKey(), isNull);
  });

  test('403 for an organization key stays an invalid key', () async {
    when(() => dio.get('/api/organizations'))
        .thenThrow(_rejected('rb_org_example', 403));

    expect(await AuthRepository(dio).verifyApiKey(), isNull);
  });
}
