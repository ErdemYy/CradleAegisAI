import 'package:cradle_aegis_ai/core/routing/app_router.dart';
import 'package:cradle_aegis_ai/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  runApp(const ProviderScope(child: CradleAegisApp()));
}

class CradleAegisApp extends ConsumerWidget {
  const CradleAegisApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'CradleAegis AI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkMedical,
      routerConfig: router,
    );
  }
}
