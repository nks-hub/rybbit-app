import 'package:dio/dio.dart';

// Rybbit 2.7 renamed several routes. One Dio instance talks to one server, so
// remembering it here lasts as long as the server configuration does.
final _legacyServers = Expando<bool>();

/// GET [path] or the pre-2.7 [legacyPath], starting with the one that last
/// worked and trying the other when it returns 404.
Future<Response<dynamic>> getWithLegacyFallback(
  Dio dio,
  String path, {
  required String legacyPath,
  Map<String, dynamic>? queryParameters,
  CancelToken? cancelToken,
}) async {
  Future<Response<dynamic>> get(String target) => dio.get(
        target,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
      );

  final legacy = _legacyServers[dio] ?? false;
  final (first, second) = legacy ? (legacyPath, path) : (path, legacyPath);

  try {
    return await get(first);
  } on DioException catch (e) {
    if (e.response?.statusCode != 404) rethrow;
    final response = await get(second);
    // The generation that answered is the one the server speaks now: it can
    // be upgraded while the app is running.
    _legacyServers[dio] = !legacy;
    return response;
  }
}
