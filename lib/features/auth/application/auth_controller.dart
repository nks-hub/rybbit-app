import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/analytics/analytics.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/cache_interceptor.dart';
import '../../../core/network/dio_provider.dart';
import '../../../core/state/current_site_provider.dart';
import '../../../core/state/filter_controller.dart';
import '../../../core/storage/storage_service.dart';
import '../../dashboard/application/sites_controller.dart';
import '../../metrics/application/optional_dimensions.dart';
import '../data/auth_repository.dart';
import '../../../shared/models/user.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState {
  final AuthStatus status;
  final User? user;
  final String? error;
  final bool isLoading;

  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.error,
    this.isLoading = false,
  });

  AuthState copyWith({
    AuthStatus? status,
    User? user,
    String? error,
    bool? isLoading,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      error: error,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class AuthController extends Notifier<AuthState> {
  static const connectionFailedError = 'err:connection_failed';
  static const invalidApiKeyError = 'err:invalid_api_key';
  static const connectionFailedApiKeyError = 'err:connection_failed_api_key';
  static const unexpectedError = 'err:unexpected';
  static const orgApiKeyRejectedError = 'err:org_api_key_rejected';
  static const rateLimitedErrorPrefix = 'rateLimited:';

  int _failedAttempts = 0;
  DateTime? _lockoutUntil;

  /// Error text from a JSON error body. A proxy or a wrong server URL often
  /// answers with an HTML or plain-text body, which carries no usable message.
  static String? _serverMessage(DioException e) {
    final data = e.response?.data;
    if (data is! Map) return null;
    return (data['message'] ?? data['error'])?.toString();
  }

  @override
  AuthState build() {
    return const AuthState();
  }

  Future<void> login(
    String serverUrl,
    String email,
    String password,
  ) async {
    if (_lockoutUntil != null && DateTime.now().isBefore(_lockoutUntil!)) {
      final remaining = _lockoutUntil!.difference(DateTime.now()).inSeconds;
      state = state.copyWith(
        error: '$rateLimitedErrorPrefix$remaining',
        isLoading: false,
      );
      return;
    }

    state = state.copyWith(isLoading: true, error: null);

    try {
      ref.read(appConfigNotifierProvider.notifier).setConfig(
            serverUrl: serverUrl,
          );
      // Invalidate derived providers so they pick up the new config synchronously
      ref.invalidate(dioProvider);
      ref.invalidate(authRepositoryProvider);

      final repo = ref.read(authRepositoryProvider);
      final result = await repo.login(email, password);

      // Store server URL and email for UX convenience (pre-fill login form)
      // Do NOT store password - session persistence is handled by PersistCookieJar
      final storage = ref.read(storageServiceProvider);
      await storage.saveSecure('server_url', serverUrl);
      await storage.saveSecure('last_email', email);
      await storage.deleteSecure('api_key');
      await storage.saveSetting(
          'auth_timestamp', DateTime.now().millisecondsSinceEpoch);

      // Reset rate limiting on successful login
      _failedAttempts = 0;
      _lockoutUntil = null;

      // Session cookie is automatically persisted by PersistCookieJar
      final userMap = result['user'] as Map<String, dynamic>? ?? result;

      _forgetPreviousAccount();
      state = AuthState(
        status: AuthStatus.authenticated,
        user: User.fromJson(userMap),
      );
      AppAnalytics.loginSucceeded(
        connection: _connectionKind(serverUrl),
        method: 'password',
      );
    } on DioException catch (e) {
      AppAnalytics.loginFailed('server_rejected');
      _failedAttempts++;
      if (_failedAttempts >= 3) {
        _lockoutUntil = DateTime.now()
            .add(Duration(seconds: 30 * (_failedAttempts - 2)));
      }
      final message = _serverMessage(e) ?? connectionFailedError;
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        isLoading: false,
        error: message,
      );
    } catch (e) {
      _failedAttempts++;
      if (_failedAttempts >= 3) {
        _lockoutUntil = DateTime.now()
            .add(Duration(seconds: 30 * (_failedAttempts - 2)));
      }
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        isLoading: false,
        error: unexpectedError,
      );
    }
  }

  Future<void> loginWithApiKey(String serverUrl, String apiKey) async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      ref.read(appConfigNotifierProvider.notifier).setConfig(
            serverUrl: serverUrl,
            apiKey: apiKey,
          );
      // Invalidate derived providers so they pick up the new config synchronously
      ref.invalidate(dioProvider);
      ref.invalidate(authRepositoryProvider);

      final repo = ref.read(authRepositoryProvider);
      final userMap = await repo.verifyApiKey();

      if (userMap == null) {
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          isLoading: false,
          error: invalidApiKeyError,
        );
        return;
      }

      final storage = ref.read(storageServiceProvider);
      await storage.saveSecure('server_url', serverUrl);
      await storage.saveSecure('api_key', apiKey);
      await storage.saveSetting(
          'auth_timestamp', DateTime.now().millisecondsSinceEpoch);

      _forgetPreviousAccount();
      state = AuthState(
        status: AuthStatus.authenticated,
        user: User.fromJson(userMap),
      );
      AppAnalytics.loginSucceeded(
        connection: _connectionKind(serverUrl),
        method: 'api_key',
      );
    } on OrgApiKeyRejectedException {
      AppAnalytics.loginFailed('server_rejected');
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        isLoading: false,
        error: orgApiKeyRejectedError,
      );
    } on DioException catch (e) {
      AppAnalytics.loginFailed('server_rejected');
      final message = _serverMessage(e) ?? connectionFailedApiKeyError;
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        isLoading: false,
        error: message,
      );
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        isLoading: false,
        error: unexpectedError,
      );
    }
  }

  Future<void> checkSession() async {
    final storage = ref.read(storageServiceProvider);
    final serverUrl = await storage.readSecure('server_url');
    final apiKey = await storage.readSecure('api_key');

    if (serverUrl == null || serverUrl.isEmpty) {
      state = const AuthState(status: AuthStatus.unauthenticated);
      return;
    }

    // Check credential expiry (30-day maximum session age)
    final authTimestamp = storage.readSetting('auth_timestamp') as int?;
    if (authTimestamp != null) {
      final authDate = DateTime.fromMillisecondsSinceEpoch(authTimestamp);
      if (DateTime.now().difference(authDate).inDays > 30) {
        await _clearAuth();
        state = const AuthState(status: AuthStatus.unauthenticated);
        return;
      }
    }

    ref.read(appConfigNotifierProvider.notifier).setConfig(
          serverUrl: serverUrl,
          apiKey: apiKey,
        );
    // Invalidate derived providers so they pick up the restored config synchronously
    ref.invalidate(dioProvider);
    ref.invalidate(authRepositoryProvider);

    try {
      final repo = ref.read(authRepositoryProvider);

      if (apiKey != null && apiKey.isNotEmpty) {
        final userMap = await repo.verifyApiKey();
        if (userMap != null) {
          state = AuthState(
            status: AuthStatus.authenticated,
            user: User.fromJson(userMap),
          );
          return;
        }
      } else {
        final session = await repo.getSession();
        if (session != null) {
          final userMap = session['user'] as Map<String, dynamic>? ?? session;
          state = AuthState(
            status: AuthStatus.authenticated,
            user: User.fromJson(userMap),
          );
          return;
        }
      }
    } catch (_) {
      // Session check failed
    }

    // Session expired or cookie lost - user must log in again
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  Future<void> logout() async {
    try {
      final repo = ref.read(authRepositoryProvider);
      await repo.logout();
    } catch (_) {
      // Logout even if API call fails
    }

    await _clearAuth();
    state = const AuthState(status: AuthStatus.unauthenticated);
    AppAnalytics.logout();
  }

  /// Whether the user connects to Rybbit Cloud or runs their own server. Only
  /// the flavour is reported — never the address itself.
  static String _connectionKind(String serverUrl) =>
      Uri.tryParse(serverUrl)?.host.endsWith('rybbit.io') ?? false
          ? 'cloud'
          : 'self_hosted';

  /// Drops what the last sign-in left in memory and in settings. Site ids
  /// repeat between servers, so the kept site would open somebody else's
  /// data and apply filters that match nothing there.
  void _forgetPreviousAccount() {
    ref.invalidate(sitesControllerProvider);
    ref.read(currentSiteIdProvider.notifier).set(null);
    ref.read(currentSiteDomainProvider.notifier).set(null);
    ref.read(filterControllerProvider.notifier).clearFilters();
  }

  Future<void> _clearAuth() async {
    final storage = ref.read(storageServiceProvider);
    await storage.deleteSecure('api_key');
    await storage.deleteSetting('auth_timestamp');
    // The sign-out request can fail, and then the server session is still
    // valid: without this the next start would sign back in with the cookie.
    await ref.read(cookieJarProvider).deleteAll();
    // Cached answers are keyed by URL only, so they would also satisfy the
    // API key check of whoever signs in next.
    ref.read(cacheInterceptorProvider).invalidate();
    ref.invalidate(missingDimensionsProvider);
    _failedAttempts = 0;
    _lockoutUntil = null;
    ref.read(appConfigNotifierProvider.notifier).clear();
  }
}

final authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);
