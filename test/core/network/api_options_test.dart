import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rybbit_unofficial/core/network/dio_provider.dart';
import 'package:rybbit_unofficial/features/goals/data/goals_repository.dart';

class _RecordingAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode({'goalId': 7, 'name': 'Signup', 'goalType': 'path'}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late _RecordingAdapter adapter;
  late GoalsRepository goals;

  setUp(() {
    adapter = _RecordingAdapter();
    final dio = Dio(apiOptions('https://rybbit.example.com'))
      ..httpClientAdapter = adapter;
    goals = GoalsRepository(dio);
  });

  // Fastify answers 400 to an empty body declared as JSON.
  test('a request without a body declares no content type', () async {
    await goals.deleteGoal('1', 7);

    final request = adapter.requests.single;
    expect(request.method, 'DELETE');
    expect(request.headers.keys.map((k) => k.toLowerCase()),
        isNot(contains('content-type')));
  });

  test('a request with a body is sent as JSON', () async {
    await goals.createGoal('1', {'name': 'Signup', 'goalType': 'path'});

    final request = adapter.requests.single;
    expect(request.headers[Headers.contentTypeHeader], Headers.jsonContentType);
    expect(request.headers['Origin'], 'https://rybbit.example.com');
  });
}
