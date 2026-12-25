import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'package:rybbit_flutter_sdk/rybbit_flutter_sdk.dart';
// The SDK's public library has no call that drops its queue, and leaves out
// the types its own tests use to replace the network, the device lookup and
// the on-disk queue.
// ignore_for_file: implementation_imports
import 'package:rybbit_flutter_sdk/src/services/device_info.dart';
import 'package:rybbit_flutter_sdk/src/services/http_client.dart';
import 'package:rybbit_flutter_sdk/src/services/offline_store.dart';

import '../storage/storage_service.dart';

/// Rybbit instance this app reports its own usage to. Unrelated to the server
/// the user connects to — that one belongs to them and never receives our
/// telemetry.
const _analyticsHost = 'https://tel.nks-hub.cz';
const _analyticsSiteId = '3e8bc21a64e9';

/// SharedPreferences key backing [analyticsEnabledProvider].
const analyticsEnabledKey = 'analytics_enabled';

/// Usage reporting is on unless the user turns it off in Settings.
class AnalyticsEnabledNotifier extends Notifier<bool> {
  // Starting and stopping both touch the SDK's files, so a quick off and on
  // again runs them one after the other.
  Future<void> _switching = Future<void>.value();

  @override
  bool build() =>
      ref.read(storageServiceProvider).readSetting(analyticsEnabledKey,
          defaultValue: true) as bool;

  Future<void> set(bool enabled) async {
    if (enabled == state) return;
    state = enabled;
    await ref
        .read(storageServiceProvider)
        .saveSetting(analyticsEnabledKey, enabled);
    Future<void> next() => enabled ? initAnalytics() : stopAnalytics();
    _switching = _switching.then((_) => next(), onError: (Object _) => next());
    await _switching;
  }
}

final analyticsEnabledProvider =
    NotifierProvider<AnalyticsEnabledNotifier, bool>(
        AnalyticsEnabledNotifier.new);

/// Starts usage reporting. Touches the network, so callers should not await it
/// on the startup path — every [AppAnalytics] call is a no-op until it lands.
///
/// The parameters stand in for the server, the device lookup and the on-disk
/// queue in tests.
Future<void> initAnalytics({
  RybbitTransport? transport,
  DeviceInfoProvider? deviceInfoProvider,
  OfflineEventStore? offlineStore,
}) async {
  if (Rybbit.isInitialized) return;
  final gate = _DiscardableTransport(
    transport ?? (RybbitHttpClient(host: _analyticsHost)..debug = kDebugMode),
  );
  // Set before the SDK is ready, so that turning reporting off while it
  // still starts up closes this gate too.
  _transport = gate;
  try {
    await Rybbit.init(
      host: _analyticsHost,
      siteId: _analyticsSiteId,
      autoTrackLifecycle: true,
      // Crashes go to Sentry. An error's text is free-form and can name the
      // user's server, which usage statistics must never carry.
      autoTrackErrors: false,
      debug: kDebugMode,
      transport: gate,
      deviceInfoProvider: deviceInfoProvider,
      offlineStore: offlineStore,
    );
  } catch (e) {
    // Analytics must never be the reason the app fails to start.
    debugPrint('Rybbit analytics not available: $e');
  }
}

/// Stops usage reporting and removes what it kept on the device: the events
/// not sent yet and the anonymous id. Turning reporting back on then starts
/// an identity that cannot be linked to the old one.
///
/// [storagePath] is where the SDK keeps its Hive boxes; it defaults to the
/// directory the SDK itself uses.
Future<void> stopAnalytics({String? storagePath}) async {
  final gate = _transport;
  _transport = null;
  gate?.discard();
  // reset() sends what is queued before it lets go; with the gate closed
  // that reaches no server and is not written to disk either.
  await Rybbit.reset();
  gate?.close();

  final path = storagePath ?? (await getApplicationDocumentsDirectory()).path;
  for (final box in _sdkBoxes) {
    await Hive.deleteBoxFromDisk(box, path: path);
  }
}

/// The anonymous id and the events waiting for a connection.
const _sdkBoxes = ['rybbit_identity', 'rybbit_offline_events'];

_DiscardableTransport? _transport;

/// Passes everything on until [discard] is called. After that it reports each
/// event as sent without sending it, which makes the SDK drop the event
/// instead of keeping it for a retry.
class _DiscardableTransport implements RybbitTransport {
  _DiscardableTransport(this._server);

  final RybbitTransport _server;
  bool _discarding = false;

  void discard() => _discarding = true;

  void close() {
    final server = _server;
    if (server is RybbitHttpClient) server.close();
  }

  @override
  Future<bool> sendEvent(TrackPayload payload) async =>
      _discarding || await _server.sendEvent(payload);

  @override
  Future<bool> sendIdentify(IdentifyPayload payload) async =>
      _discarding || await _server.sendIdentify(payload);

  @override
  Future<bool> hasSiteIcon(String siteId) => _server.hasSiteIcon(siteId);

  @override
  Future<bool> uploadSiteIcon(String siteId, String base64Png) =>
      _server.uploadSiteIcon(siteId, base64Png);
}

/// Usage events sent to our own Rybbit instance.
///
/// Deliberately anonymous: this app is a client for servers we do not own, so
/// nothing identifying the user or their instance — no account id, e-mail,
/// server URL, site domain or site id — is ever sent. `identify()` is
/// therefore not used at all, unlike in our first-party apps.
class AppAnalytics {
  const AppAnalytics._();

  static void _send(String name, [Map<String, dynamic>? properties]) {
    if (!Rybbit.isInitialized) return;
    Rybbit.instance.event(name, properties: properties ?? const {});
  }

  /// [connection] is `cloud` or `self_hosted`; [method] is `password` or
  /// `api_key`. Which flavour of Rybbit people connect to is the one thing
  /// worth counting here — the address they connect to is not.
  static void loginSucceeded({
    required String connection,
    required String method,
  }) =>
      _send('login', {'connection': connection, 'method': method});

  static void loginFailed(String reason) => _send('login_failed', {
        'reason': reason,
      });

  static void logout() => _send('logout');

  /// Counts which analytics screens actually get used, so dead ones can go.
  static void featureOpened(String feature) =>
      _send('feature_opened', {'feature': feature});
}
