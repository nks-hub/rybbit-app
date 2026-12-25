import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../storage/storage_service.dart';
import 'filter_controller.dart';

const _siteIdKey = 'current_site_id';
const _siteDomainKey = 'current_site_domain';
const _siteTypeKey = 'current_site_type';

class CurrentSiteIdNotifier extends Notifier<String?> {
  @override
  String? build() {
    return ref.read(storageServiceProvider).readSetting(_siteIdKey) as String?;
  }

  void set(String? siteId) {
    // Filter values belong to one site and may match nothing on another.
    if (siteId != state) {
      ref.read(filterControllerProvider.notifier).clearFilters();
    }
    state = siteId;
    final storage = ref.read(storageServiceProvider);
    if (siteId != null) {
      storage.saveSetting(_siteIdKey, siteId);
    } else {
      storage.deleteSetting(_siteIdKey);
    }
  }
}

class CurrentSiteDomainNotifier extends Notifier<String?> {
  @override
  String? build() {
    return ref.read(storageServiceProvider).readSetting(_siteDomainKey) as String?;
  }

  void set(String? domain) {
    state = domain;
    final storage = ref.read(storageServiceProvider);
    if (domain != null) {
      storage.saveSetting(_siteDomainKey, domain);
    } else {
      storage.deleteSetting(_siteDomainKey);
    }
  }
}

class CurrentSiteTypeNotifier extends Notifier<String> {
  @override
  String build() {
    return ref.read(storageServiceProvider).readSetting(_siteTypeKey) as String? ?? 'web';
  }

  void set(String type) {
    state = type;
    ref.read(storageServiceProvider).saveSetting(_siteTypeKey, type);
  }
}

/// Holds the currently selected site ID.
/// Persisted to local storage so it survives app restarts.
final currentSiteIdProvider =
    NotifierProvider<CurrentSiteIdNotifier, String?>(
        CurrentSiteIdNotifier.new);

/// Holds the currently selected site domain name for display purposes.
/// Persisted to local storage so it survives app restarts.
final currentSiteDomainProvider =
    NotifierProvider<CurrentSiteDomainNotifier, String?>(
        CurrentSiteDomainNotifier.new);

/// Holds the currently selected site type ('web' or 'mobile').
/// Persisted to local storage so it survives app restarts.
final currentSiteTypeProvider =
    NotifierProvider<CurrentSiteTypeNotifier, String>(
        CurrentSiteTypeNotifier.new);

/// Whether the current site is a mobile app (not web).
final currentSiteIsMobileProvider = Provider<bool>((ref) {
  final siteType = ref.watch(currentSiteTypeProvider);
  return siteType != 'web';
});
