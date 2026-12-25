import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:rybbit_flutter_sdk/rybbit_flutter_sdk.dart';
// The fakes below implement SDK types that its public library leaves out.
// ignore_for_file: implementation_imports
import 'package:rybbit_flutter_sdk/src/services/device_info.dart';
import 'package:rybbit_flutter_sdk/src/services/http_client.dart';
import 'package:rybbit_flutter_sdk/src/services/offline_store.dart';
import 'package:rybbit_unofficial/core/analytics/analytics.dart';

/// Stands in for the analytics server and records what reaches it.
class _RecordingServer implements RybbitTransport {
  final sent = <TrackPayload>[];

  @override
  Future<bool> sendEvent(TrackPayload payload) async {
    sent.add(payload);
    return true;
  }

  @override
  Future<bool> sendIdentify(IdentifyPayload payload) async => true;

  @override
  Future<bool> hasSiteIcon(String siteId) async => true;

  @override
  Future<bool> uploadSiteIcon(String siteId, String base64Png) async => true;
}

class _FixedDevice implements DeviceInfoProvider {
  @override
  Future<DeviceData> collect() async => const DeviceData(
        appName: 'app',
        packageName: 'com.example.app',
        appVersion: '1.0.0',
        sdkVersion: '0.3.0',
        platform: 'android',
        osVersion: '14',
        deviceModel: 'model',
        screenWidth: 1080,
        screenHeight: 1920,
        language: 'en',
      );
}

class _MemoryQueue implements OfflineEventStore {
  final events = <TrackPayload>[];

  @override
  Future<void> init() async {}

  @override
  Future<void> add(TrackPayload payload) async => events.add(payload);

  @override
  Future<List<OfflineEvent>> getAll() async => [
        for (final payload in events)
          OfflineEvent(payload: payload, timestamp: DateTime.now()),
      ];

  @override
  Future<void> remove(int index) async => events.removeAt(index);

  @override
  Future<void> clear() async => events.clear();

  @override
  Future<int> get count async => events.length;

  @override
  Future<void> close() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory storage;
  late _RecordingServer server;
  late _MemoryQueue queue;

  Future<void> start() => initAnalytics(
        transport: server,
        deviceInfoProvider: _FixedDevice(),
        offlineStore: queue,
      );

  setUp(() async {
    // The SDK listens for connectivity changes; the test host has no plugin.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
      const EventChannel('dev.fluttercommunity.plus/connectivity_status'),
      MockStreamHandler.inline(onListen: (arguments, events) {}),
    );
    storage = await Directory.systemTemp.createTemp('analytics_test');
    Hive.init(storage.path);
    server = _RecordingServer();
    queue = _MemoryQueue();
  });

  tearDown(() async {
    await stopAnalytics(storagePath: storage.path);
    await Hive.close();
    await storage.delete(recursive: true);
  });

  test('starting analytics leaves the uncaught error handlers alone',
      () async {
    final flutterHandler = FlutterError.onError;
    final platformHandler = PlatformDispatcher.instance.onError;

    await start();

    expect(Rybbit.isInitialized, isTrue);
    expect(FlutterError.onError, same(flutterHandler));
    expect(PlatformDispatcher.instance.onError, same(platformHandler));
  });

  test('events queued when analytics is turned off are neither sent nor kept',
      () async {
    await start();
    AppAnalytics.logout();

    await stopAnalytics(storagePath: storage.path);

    expect(server.sent, isEmpty);
    expect(queue.events, isEmpty);
  });

  test('turning analytics off deletes the anonymous id and the stored events',
      () async {
    final identity = File('${storage.path}/rybbit_identity.hive');
    final stored = File('${storage.path}/rybbit_offline_events.hive');
    final box = await Hive.openBox<String>('rybbit_offline_events');
    await box.put('0', '{}');
    await box.close();
    await start();
    expect(identity.existsSync(), isTrue);
    expect(stored.existsSync(), isTrue);

    await stopAnalytics(storagePath: storage.path);

    expect(identity.existsSync(), isFalse);
    expect(stored.existsSync(), isFalse);
  });

  test('turning analytics back on starts a different anonymous id', () async {
    await start();
    final before = Rybbit.instance.getAnonymousId();
    expect(before, isNotNull);

    await stopAnalytics(storagePath: storage.path);
    await start();

    expect(Rybbit.instance.getAnonymousId(), isNot(before));
  });
}
