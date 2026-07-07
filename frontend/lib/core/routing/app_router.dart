import 'package:cradle_aegis_ai/features/analytics/presentation/screens/telemetry_history_screen.dart';
import 'package:cradle_aegis_ai/features/dashboard/presentation/screens/live_monitor_screen.dart';
import 'package:cradle_aegis_ai/features/settings/presentation/screens/medical_config_screen.dart';
import 'package:cradle_aegis_ai/features/ward/presentation/screens/ward_dashboard_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        name: 'live',
        builder: (context, state) => const LiveMonitorScreen(),
      ),
      GoRoute(
        path: '/analytics',
        name: 'analytics',
        builder: (context, state) => const TelemetryHistoryScreen(),
      ),
      GoRoute(
        path: '/settings',
        name: 'settings',
        builder: (context, state) => const MedicalConfigScreen(),
      ),
      GoRoute(
        path: '/ward',
        name: 'ward',
        builder: (context, state) => const WardDashboardScreen(),
      ),
    ],
  );
});
