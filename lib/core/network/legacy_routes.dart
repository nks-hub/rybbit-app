import 'package:dio/dio.dart';

// Rybbit 2.7 renamed several routes. One Dio instance talks to one server, so
// remembering it here lasts as long as the server configuration does.
final _legacyServers = Expando<bool>();

/// GET [path], falling back to the pre-2.7 [legacyPath] when it returns 404.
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

  if (_legacyServers[dio] ?? false) return get(legacyPath);

  try {
    return await get(path);
  } on DioException catch (e) {
    if (e.response?.statusCode != 404) rethrow;
    final response = await get(legacyPath);
    _legacyServers[dio] = true;
    return response;
  }
}
