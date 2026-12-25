import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';

/// Metric dimensions that stock Rybbit servers reject.
const appDimensionParameters = {'app_version', 'device_model'};

/// Base URLs of servers found to reject [appDimensionParameters], kept for the
/// lifetime of the app.
class ServersWithoutAppDimensions extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  void add(String baseUrl) => state = {...state, baseUrl};
}

final serversWithoutAppDimensionsProvider =
    NotifierProvider<ServersWithoutAppDimensions, Set<String>>(
        ServersWithoutAppDimensions.new);

final appDimensionsSupportedProvider = Provider<bool>((ref) {
  final baseUrl = ref.watch(appConfigNotifierProvider).baseUrl;
  return !ref.watch(serversWithoutAppDimensionsProvider).contains(baseUrl);
});
