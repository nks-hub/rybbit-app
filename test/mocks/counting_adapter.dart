import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Answers every GET with the number of GETs seen so far.
class CountingAdapter implements HttpClientAdapter {
  int gets = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'GET') gets++;
    return ResponseBody.fromString(
      jsonEncode({'gets': gets}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
