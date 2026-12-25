import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/cache_interceptor.dart';

/// Pull-to-refresh that asks the server again. Reloading a provider alone
/// would replay the cached answers the screen was built from, for as long
/// as the cache keeps them.
class UncachedRefreshIndicator extends ConsumerWidget {
  const UncachedRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final RefreshCallback onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RefreshIndicator(
        onRefresh: () {
          ref.read(cacheInterceptorProvider).invalidate();
          return onRefresh();
        },
        child: child,
      );
}
