import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rybbit_unofficial/core/network/cache_interceptor.dart';
import 'package:rybbit_unofficial/shared/widgets/uncached_refresh_indicator.dart';

import '../../mocks/counting_adapter.dart';

void main() {
  testWidgets('pulling down asks the server again, not the response cache',
      (tester) async {
    final adapter = CountingAdapter();
    final dio = Provider<Dio>(
      (ref) => Dio(BaseOptions(baseUrl: 'https://rybbit.example.com'))
        ..httpClientAdapter = adapter
        ..interceptors.add(ref.watch(cacheInterceptorProvider)),
    );
    final goals = FutureProvider<Object?>(
      (ref) async => (await ref.watch(dio).get('/api/sites/1/goals')).data,
    );

    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) => UncachedRefreshIndicator(
              onRefresh: () async => ref.invalidate(goals),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [Text('${ref.watch(goals).value}')],
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('{gets: 1}'), findsOneWidget);

    await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();

    expect(find.text('{gets: 2}'), findsOneWidget);
  });
}
