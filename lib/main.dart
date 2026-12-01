import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/constants/supabase_constants.dart';
import 'core/di/service_locator.dart';
import 'core/theme/app_theme.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/shared/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: SupabaseConstants.supabaseUrl,
    publishableKey: SupabaseConstants.supabaseAnonKey,
  );

  ServiceLocator.instance.setup();

  runApp(const KosMateApp());
}

class KosMateApp extends StatefulWidget {
  const KosMateApp({super.key});

  @override
  State<KosMateApp> createState() => _KosMateAppState();
}

class _KosMateAppState extends State<KosMateApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<AuthState>? _authSubscription;
  bool _pendingRecoveryNavigation = false;

  @override
  void initState() {
    super.initState();
    _authSubscription = Supabase.instance.client.auth.onAuthStateChange.listen((
      state,
    ) {
      if (state.event == AuthChangeEvent.passwordRecovery) {
        _pendingRecoveryNavigation = true;
        if (mounted) setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_pendingRecoveryNavigation) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_pendingRecoveryNavigation) return;
        final navigator = _navigatorKey.currentState;
        if (navigator == null) {
          setState(() {});
          return;
        }

        _pendingRecoveryNavigation = false;
        navigator.pushAndRemoveUntil<void>(
          MaterialPageRoute<void>(builder: (_) => const ResetPasswordScreen()),
          (_) => false,
        );
      });
    }

    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'KosMate',
      debugShowCheckedModeBanner: false,
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      theme: AppTheme.lightTheme,
      home: const SplashScreen(),
    );
  }
}
