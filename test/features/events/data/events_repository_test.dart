import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rybbit_unofficial/features/events/data/events_repository.dart';

class _Answering implements HttpClientAdapter {
  _Answering(this.headers);

  final Map<String, List<String>> headers;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode({'data': <Object>[]}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
        ...headers,
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

EventsRepository _repository(Map<String, List<String>> headers) {
  final dio = Dio(BaseOptions(baseUrl: 'https://rybbit.example'))
    ..httpClientAdapter = _Answering(headers);
  return EventsRepository(dio);
}

void main() {
  test('raw events carry the time on the server clock', () async {
    final repository = _repository({
      'date': ['Mon, 05 Jan 2026 14:33:57 GMT'],
    });

    final answer = await repository.getRawEvents('1', {});

    expect(answer.serverTime, DateTime.utc(2026, 1, 5, 14, 33, 57));
  });

  test('raw events without a Date header have no server time', () async {
    final answer = await _repository({}).getRawEvents('1', {});

    expect(answer.serverTime, isNull);
  });

  test('a Date header in another format is ignored', () async {
    final repository = _repository({
      'date': ['2026-01-05 14:33:57'],
    });

    final answer = await repository.getRawEvents('1', {});

    expect(answer.serverTime, isNull);
  });
}
