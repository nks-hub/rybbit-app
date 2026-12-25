import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';

/// Metric dimensions that only some Rybbit servers have.
enum OptionalDimensions {
  /// Sent by the mobile SDKs. Stock Rybbit has neither.
  app({'app_version', 'device_model'}),

  /// IP intelligence. Rybbit had it from 2.2 to 2.5.
  network({
    'vpn',
    'crawler',
    'datacenter',
    'company',
    'company_type',
    'company_domain',
    'asn_org',
    'asn_type',
    'asn_domain',
  });

  const OptionalDimensions(this.parameters);

  final Set<String> parameters;

  static OptionalDimensions? of(String parameter) {
    for (final group in values) {
      if (group.parameters.contains(parameter)) return group;
    }
    return null;
  }
}

typedef MissingDimensions = ({String baseUrl, OptionalDimensions group});

/// Dimension groups that servers were found to reject, kept for the lifetime
/// of the app.
class MissingDimensionsNotifier extends Notifier<Set<MissingDimensions>> {
  @override
  Set<MissingDimensions> build() => const {};

  void add(String baseUrl, OptionalDimensions group) =>
      state = {...state, (baseUrl: baseUrl, group: group)};
}

final missingDimensionsProvider =
    NotifierProvider<MissingDimensionsNotifier, Set<MissingDimensions>>(
        MissingDimensionsNotifier.new);

/// Dimension groups the current server lacks.
final unsupportedDimensionsProvider = Provider<Set<OptionalDimensions>>((ref) {
  final baseUrl = ref.watch(appConfigNotifierProvider).baseUrl;
  return {
    for (final missing in ref.watch(missingDimensionsProvider))
      if (missing.baseUrl == baseUrl) missing.group,
  };
});

final appDimensionsSupportedProvider = Provider<bool>((ref) =>
    !ref.watch(unsupportedDimensionsProvider).contains(OptionalDimensions.app));
