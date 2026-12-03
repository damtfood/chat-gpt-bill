import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/data/auth_providers.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/setup_page.dart';
import '../../features/auth/presentation/splash_page.dart';
import '../../features/dashboard/presentation/dashboard_page.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../security/permissions.dart';
import 'app_shell.dart';

const _publicRoutes = {'/splash', '/login', '/setup'};

/// Maps a route to the permission needed to open it.
const Map<String, String> _routePermissions = {
  '/dashboard': Perm.dashboardView,
  '/settings': Perm.settingsManage,
};

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen<AuthState>(authControllerProvider, (_, __) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, state) {
      final auth = ref.read(authControllerProvider);
      final location = state.matchedLocation;
      switch (auth.status) {
        case AuthStatus.unknown:
        case AuthStatus.error:
          return location == '/splash' ? null : '/splash';
        case AuthStatus.needsSetup:
          return location == '/setup' ? null : '/setup';
        case AuthStatus.loggedOut:
          return location == '/login' ? null : '/login';
        case AuthStatus.loggedIn:
          if (_publicRoutes.contains(location)) return '/dashboard';
          final needed = _routePermissions[location];
          if (needed != null && !(auth.user?.can(needed) ?? false)) {
            return '/dashboard';
          }
          return null;
      }
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, __) => const SplashPage()),
      GoRoute(path: '/setup', builder: (_, __) => const SetupPage()),
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      ShellRoute(
        builder: (context, state, child) =>
            AppShell(location: state.matchedLocation, child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (_, __) => const DashboardPage(),
          ),
          GoRoute(
            path: '/settings',
            builder: (_, __) => const SettingsPage(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
