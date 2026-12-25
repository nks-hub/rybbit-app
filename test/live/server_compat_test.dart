// Runs the app's repositories against real Rybbit servers.
//
// Skipped unless RYBBIT_COMPAT_TARGETS names a JSON file with a list of
// servers to check:
//
//   [{"label": "v2.8.0", "baseUrl": "http://127.0.0.1:33280", "version": "2.8.0",
//     "email": "...", "password": "...", "orgId": "...", "siteId": "1",
//     "userKey": "...", "orgKey": "rb_org_...", "stock": true, "readOnly": false}]
//
// `stock` marks a server without the app-version and device-model dimensions,
// `readOnly` keeps the run to GET requests.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:rybbit_unofficial/core/network/auth_interceptor.dart';
import 'package:rybbit_unofficial/core/network/dio_provider.dart';
import 'package:rybbit_unofficial/features/analytics/data/analytics_repository.dart';
import 'package:rybbit_unofficial/features/auth/data/auth_repository.dart';
import 'package:rybbit_unofficial/features/dashboard/data/sites_repository.dart';
import 'package:rybbit_unofficial/features/errors/data/errors_repository.dart';
import 'package:rybbit_unofficial/features/events/data/events_repository.dart';
import 'package:rybbit_unofficial/features/funnels/data/funnels_repository.dart';
import 'package:rybbit_unofficial/features/goals/data/goals_repository.dart';
import 'package:rybbit_unofficial/features/metrics/application/optional_dimensions.dart';
import 'package:rybbit_unofficial/features/metrics/presentation/metrics_screen.dart';
import 'package:rybbit_unofficial/features/organizations/data/organizations_repository.dart';
import 'package:rybbit_unofficial/features/performance/data/performance_repository.dart';
import 'package:rybbit_unofficial/features/session_replay/data/replay_repository.dart';
import 'package:rybbit_unofficial/features/sessions/data/sessions_repository.dart';
import 'package:rybbit_unofficial/features/sites/data/site_config_repository.dart';
import 'package:rybbit_unofficial/features/users/data/users_repository.dart';

/// Replays session cookies even when the server marks them Secure, so a
/// production build can be reached over a plain-HTTP tunnel.
class _SessionCookies extends Interceptor {
  final _cookies = <String, String>{};

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (_cookies.isNotEmpty) {
      options.headers['Cookie'] =
          _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
    }
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    for (final line in response.headers['set-cookie'] ?? const <String>[]) {
      final pair = line.split(';').first;
      final split = pair.indexOf('=');
      if (split > 0) {
        _cookies[pair.substring(0, split).trim()] =
            pair.substring(split + 1).trim();
      }
    }
    handler.next(response);
  }
}

Dio _dio(String baseUrl, {String? apiKey}) {
  final dio = Dio(apiOptions(baseUrl));
  dio.interceptors.addAll([
    _SessionCookies(),
    AuthInterceptor()..apiKey = apiKey,
  ]);
  return dio;
}

/// True when [version] is at least [major].[minor].
bool _atLeast(String? version, int major, int minor) {
  final parts = (version ?? '').split('.').map(int.tryParse).toList();
  if (parts.length < 2 || parts[0] == null || parts[1] == null) return true;
  return parts[0]! > major || (parts[0] == major && parts[1]! >= minor);
}

void main() {
  final targetsPath = Platform.environment['RYBBIT_COMPAT_TARGETS'];
  if (targetsPath == null || targetsPath.isEmpty) {
    test('server compatibility', () {},
        skip: 'set RYBBIT_COMPAT_TARGETS to run against real servers');
    return;
  }

  final targets = (jsonDecode(File(targetsPath).readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();
  final day = DateFormat('yyyy-MM-dd');
  final now = DateTime.now().toUtc();
  final range = {
    'start_date': day.format(now.subtract(const Duration(days: 1))),
    'end_date': day.format(now),
    'time_zone': 'UTC',
  };
  final bucketed = {...range, 'bucket': 'hour'};
  const recent = {
    'past_minutes_start': '30',
    'past_minutes_end': '0',
    'time_zone': 'UTC',
  };

  for (final target in targets) {
    final label = target['label'] as String;
    final baseUrl = target['baseUrl'] as String;
    final version = target['version'] as String?;
    final siteId = target['siteId'] as String;
    final stock = target['stock'] == true;
    final readOnly = target['readOnly'] == true;
    final seeded = !readOnly;
    final email = target['email'] as String?;
    final userKey = target['userKey'] as String?;
    final orgKey = target['orgKey'] as String?;

    group('$label ($baseUrl)', () {
      // One client for the whole group, like the app keeps one per server.
      late final Dio dio = email != null
          ? _dio(baseUrl)
          : _dio(baseUrl, apiKey: userKey ?? orgKey);

      setUpAll(() async {
        if (email == null) return;
        final user = await AuthRepository(dio)
            .login(email, target['password'] as String);
        expect(user['user'], isA<Map>());
      });

      if (email != null) {
        test('session is restored from the cookie', () async {
          final session = await AuthRepository(dio).getSession();
          expect(session?['user'], isA<Map>());
        });
      }

      test('organizations list the site', () async {
        final repo = SitesRepository(dio);
        final orgs = await repo.getOrganizations();
        final sites = repo.parseSitesFromOrganizations(orgs);
        expect(sites.map((s) => s.siteId.toString()), contains(siteId));
        expect(repo.parseOrgNames(orgs).values, everyElement(isNotEmpty));
        final orgId = target['orgId'] as String? ?? orgs.first['id'] as String;
        final orgSites = await repo.getOrgSites(orgId);
        expect(orgSites['sites'], isA<List>());
        expect(await repo.getSiteType(siteId), isIn(['web', 'mobile']));
      });

      test('organization members carry a name and an e-mail', () async {
        final repo = OrganizationsRepository(dio);
        final orgs = await repo.getOrganizations();
        expect(orgs, isNotEmpty);
        final orgId = target['orgId'] as String? ?? orgs.first.id;
        final members = await repo.getMembers(orgId);
        expect(members, isNotEmpty);
        expect(members.first.email, isNotEmpty);
        expect(members.first.name, isNotEmpty);
      });

      test('overview and its time series', () async {
        final repo = AnalyticsRepository(dio);
        final overview = await repo.getOverview(siteId, range);
        final buckets = await repo.getOverviewBucketed(siteId, bucketed);
        expect(overview.pageviews, greaterThan(0));
        expect(buckets, isNotEmpty);
        if (seeded) expect(overview.pageviews, 15);
        await repo.getOverview(siteId, recent);
        expect(await repo.getLiveUserCount(siteId), greaterThanOrEqualTo(0));
      });

      test('every metric dimension parses', () async {
        final repo = AnalyticsRepository(dio);
        final values = <String, List<String>>{};
        for (final type in MetricType.values) {
          if (OptionalDimensions.of(type.parameter) != null) continue;
          final response = await repo.getMetric(siteId, type.parameter, range);
          values[type.parameter] = [for (final i in response.data) i.value];
        }
        expect(values['pathname'], isNotEmpty);
        if (seeded) {
          expect(values['pathname'], containsAll(['/', '/2026', '/404']));
          expect(values['page_title'], containsAll(['2026', '404']));
          // Servers up to 2.8 turn "17.40" into the number 17.4.
          expect(values['page_title'], anyElement(startsWith('17.4')));
          expect(values['browser_version'], isNotEmpty);
          expect(values['operating_system_version'], isNotEmpty);
        }
      });

      // The app hides a dimension group when the server answers 400 or 500.
      test('optional dimensions are served or rejected with 400 or 500',
          () async {
        final repo = AnalyticsRepository(dio);
        final served = <OptionalDimensions>{};
        for (final group in OptionalDimensions.values) {
          for (final parameter in group.parameters) {
            try {
              await repo.getMetric(siteId, parameter, range);
              served.add(group);
            } on DioException catch (e) {
              expect(e.response?.statusCode, isIn([400, 500]),
                  reason: parameter);
            }
          }
        }
        expect(served.contains(OptionalDimensions.app), !stock);
        expect(served.contains(OptionalDimensions.network),
            !_atLeast(version, 2, 6));
      });

      test('retention, journeys and session locations', () async {
        final repo = AnalyticsRepository(dio);
        await repo.getRetention(siteId, {
          'mode': 'week',
          'range': '90',
          'time_zone': 'UTC',
        });
        await repo.getJourneys(siteId, {
          ...range,
          'steps': '3',
          'limit': '50',
        });
        await repo.getSessionLocations(siteId, range);
      });

      test('sessions and a session detail', () async {
        final repo = SessionsRepository(dio);
        final sessions = await repo.getSessions(siteId, params: range);
        expect(sessions, isNotEmpty);
        final detail =
            await repo.getSessionDetail(siteId, sessions.first.sessionId);
        expect(detail.session.sessionId, sessions.first.sessionId);
        expect(detail.events, isNotEmpty);
      });

      test('users, a user detail and traits', () async {
        final repo = UsersRepository(dio);
        final page = await repo.getUsers(siteId, params: range);
        expect(page.users, isNotEmpty);
        final detail = await repo.getUserDetail(siteId, page.users.first.userId);
        expect(detail.userId, isNotEmpty);
        final keys = await repo.getTraitKeys(siteId);
        if (keys.isNotEmpty) await repo.getTraitValues(siteId, keys.first.key);
      });

      test('events', () async {
        final repo = EventsRepository(dio);
        final names = await repo.getEventNames(siteId, range);
        final log = await repo.getRawEvents(siteId, {...range, 'page_size': '20'});
        expect(log.data, isNotEmpty);
        await repo.getRawEvents(siteId, {...recent, 'page_size': '20'});
        await repo.getEventsBucketed(siteId, bucketed);
        final links = await repo.getOutboundLinks(siteId, range);
        if (names.isNotEmpty) {
          await repo.getEventProperties(siteId, names.first.eventName, range);
        }
        if (seeded) {
          expect(names.map((n) => n.eventName), containsAll(['signup', '404']));
          final properties = await repo.getEventProperties(siteId, 'signup', range);
          expect(properties.map((p) => p.propertyKey), contains('price'));
          expect(links.map((l) => l.url), contains('https://docs.example.org/guide'));
        }
      });

      test('errors', () async {
        final repo = ErrorsRepository(dio);
        final names = await repo.getErrorNames(siteId, range);
        if (seeded) expect(names, isNotEmpty);
        if (names.isNotEmpty) {
          final events = await repo.getErrorEvents(
            siteId,
            errorMessage: names.first.value,
            params: range,
          );
          expect(events, isNotEmpty);
        }
      });

      test('performance', () async {
        final repo = PerformanceRepository(dio);
        await repo.getOverview(siteId, range);
        await repo.getByDimension(siteId, 'pathname', range);
        await repo.getTimeSeries(siteId, 'lcp', bucketed);
      });

      test('replays and site configuration', () async {
        await ReplayRepository(dio).getReplayList(siteId);
        final config = await SiteConfigRepository(dio).getSiteConfig(siteId);
        expect(config.site.domain, isNotEmpty);
      });

      test('goals', () async {
        final repo = GoalsRepository(dio);
        await repo.getGoals(siteId, params: range);
        if (readOnly) return;
        final created = await repo.createGoal(siteId, {
          'name': 'Pricing visit',
          'goalType': 'path',
          'config': {'pathPattern': '/pricing'},
        });
        try {
          await repo.updateGoal(siteId, created.goalId, {
            'name': 'Pricing page',
            'goalType': 'path',
            'config': {'pathPattern': '/pricing'},
          });
          final goals = await repo.getGoals(siteId, params: range);
          final updated = goals.firstWhere((g) => g.goalId == created.goalId);
          expect(updated.name, 'Pricing page');
          expect(updated.pathPattern, '/pricing');
          expect(updated.totalConversions, greaterThan(0));
        } finally {
          await repo.deleteGoal(siteId, created.goalId);
        }
        final left = await repo.getGoals(siteId, params: range);
        expect(left.map((g) => g.goalId), isNot(contains(created.goalId)));
      });

      test('funnels', () async {
        final repo = FunnelsRepository(dio);
        await repo.getFunnels(siteId);
        const steps = [
          {'type': 'page', 'value': '/', 'name': 'Home'},
          {'type': 'page', 'value': '/pricing', 'name': 'Pricing'},
        ];
        final analysis = await repo.analyzeFunnel(siteId, steps, range);
        expect(analysis.steps, hasLength(2));
        if (seeded) expect(analysis.totalVisitors, greaterThan(0));
        if (readOnly) return;
        // The app only lists and deletes funnels, so this one is made by hand.
        await dio.post('/api/sites/$siteId/funnels',
            data: {'name': 'Compat funnel', 'steps': steps});
        final saved = (await repo.getFunnels(siteId))
            .firstWhere((f) => f.name == 'Compat funnel');
        expect(saved.steps, hasLength(2));
        await repo.deleteFunnel(siteId, saved.funnelId);
        final left = await repo.getFunnels(siteId);
        expect(left.map((f) => f.funnelId), isNot(contains(saved.funnelId)));
      });

      if (userKey != null) {
        test('a personal API key signs in', () async {
          final keyed = _dio(baseUrl, apiKey: userKey);
          expect(await AuthRepository(keyed).verifyApiKey(), isNotNull);
          final overview = await AnalyticsRepository(keyed).getOverview(siteId, range);
          expect(overview.pageviews, greaterThan(0));
        });
      }

      if (orgKey != null) {
        test('an organization API key', () async {
          final auth = AuthRepository(_dio(baseUrl, apiKey: orgKey));
          if (_atLeast(version, 2, 9)) {
            expect(await auth.verifyApiKey(), isNotNull);
          } else {
            await expectLater(
              auth.verifyApiKey(),
              throwsA(isA<OrgApiKeyRejectedException>()),
            );
          }
        });
      }

      test('a wrong API key is refused without an exception', () async {
        final auth = AuthRepository(_dio(baseUrl, apiKey: 'not-a-real-key'));
        expect(await auth.verifyApiKey(), isNull);
      });
    });
  }
}
