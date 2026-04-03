import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../main.dart';
import '../providers/auth_provider.dart';
import '../../presentation/pages/setup/setup_page.dart';
import '../../presentation/pages/auth/login_page.dart';
import '../../presentation/pages/auth/forgot_password_page.dart';
import '../../presentation/pages/dashboard/dashboard_page.dart';
import '../../presentation/pages/products/products_list_page.dart';
import '../../presentation/pages/products/product_detail_page.dart';
import '../../presentation/pages/products/add_product_page.dart';
import '../../presentation/pages/locations/locations_page.dart';
import '../../presentation/pages/planogram/planograms_page.dart';
import '../../presentation/pages/planogram/planogram_detail_page.dart';
import '../../presentation/pages/employees/employees_page.dart';
import '../../presentation/pages/main/main_shell_page.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final authState = ref.watch(authStateProvider);
  final isSupabaseInitialized = ref.watch(supabaseInitializedProvider);

  return GoRouter(
    initialLocation: '/splash',
    debugLogDiagnostics: false,
    redirect: (context, state) {
      final isSetup = state.matchedLocation.startsWith('/setup');
      final isAuth = state.matchedLocation.startsWith('/auth');
      final isSplash = state.matchedLocation == '/splash';

      // Not configured yet
      if (!isSupabaseInitialized && !isSetup) {
        return '/setup';
      }

      final session = Supabase.instance.client.auth.currentSession;
      final isLoggedIn = session != null;

      if (isSplash) {
        return isLoggedIn ? '/dashboard' : '/auth/login';
      }

      if (!isLoggedIn && !isAuth) {
        return '/auth/login';
      }

      if (isLoggedIn && isAuth) {
        return '/dashboard';
      }

      return null;
    },
    routes: [
      // Splash
      GoRoute(
        path: '/splash',
        builder: (_, __) => const SplashScreen(),
      ),

      // Setup (first-time config)
      GoRoute(
        path: '/setup',
        builder: (_, __) => const SetupPage(),
      ),

      // Auth
      GoRoute(
        path: '/auth/login',
        builder: (_, __) => const LoginPage(),
      ),
      GoRoute(
        path: '/auth/forgot-password',
        builder: (_, __) => const ForgotPasswordPage(),
      ),

      // Main shell with bottom nav
      ShellRoute(
        builder: (context, state, child) => MainShellPage(child: child),
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (_, __) => const DashboardPage(),
          ),
          GoRoute(
            path: '/products',
            builder: (_, __) => const ProductsListPage(),
            routes: [
              GoRoute(
                path: 'add',
                builder: (_, __) => const AddProductPage(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) => ProductDetailPage(
                  productId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/locations',
            builder: (_, __) => const LocationsPage(),
          ),
          GoRoute(
            path: '/planograms',
            builder: (_, __) => const PlanogramsPage(),
            routes: [
              GoRoute(
                path: ':id',
                builder: (context, state) => PlanogramDetailPage(
                  planogramId: state.pathParameters['id']!,
                ),
              ),
            ],
          ),
          GoRoute(
            path: '/employees',
            builder: (_, __) => const EmployeesPage(),
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Text('Page not found: ${state.uri}'),
      ),
    ),
  );
});

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF0A1628),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _BonjourLogo(),
            SizedBox(height: 32),
            CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }
}

class _BonjourLogo extends StatelessWidget {
  const _BonjourLogo();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: const Color(0xFFE8303A),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(Icons.store_rounded, color: Colors.white, size: 44),
        ),
        const SizedBox(height: 16),
        const Text(
          'Bonjour Team',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: 0.5,
          ),
        ),
        const Text(
          'Retail Management',
          style: TextStyle(
            fontSize: 13,
            color: Color(0xFF9AA5BC),
            letterSpacing: 1.5,
          ),
        ),
      ],
    );
  }
}
