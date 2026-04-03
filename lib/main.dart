import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'core/constants/app_theme.dart';
import 'core/router/app_router.dart';
import 'core/services/config_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Preferred orientations
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Initialize Hive
  await Hive.initFlutter();

  // Initialize config service (loads stored credentials)
  final configService = ConfigService();
  await configService.init();

  // Try to initialize Supabase with stored or default config
  bool supabaseInitialized = false;
  if (configService.hasValidConfig) {
    try {
      await Supabase.initialize(
        url: configService.supabaseUrl!,
        anonKey: configService.supabaseAnonKey!,
      );
      supabaseInitialized = true;
    } catch (e) {
      debugPrint('Supabase auto-init failed: $e');
    }
  }

  runApp(
    ProviderScope(
      overrides: [
        configServiceProvider.overrideWithValue(configService),
        supabaseInitializedProvider.overrideWithValue(supabaseInitialized),
      ],
      child: const BonjourTeamApp(),
    ),
  );
}

final configServiceProvider = Provider<ConfigService>((ref) => ConfigService());
final supabaseInitializedProvider = Provider<bool>((ref) => false);

class BonjourTeamApp extends ConsumerWidget {
  const BonjourTeamApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Bonjour Team',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.light,
      routerConfig: router,
      supportedLocales: const [
        Locale('en'),
        Locale('ar'),
      ],
      builder: (context, child) {
        // Apply text scale constraints
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(
              MediaQuery.of(context).textScaler.scale(1.0).clamp(0.8, 1.3),
            ),
          ),
          child: child!,
        );
      },
    );
  }
}
