import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/app_provider.dart';
import 'services/ai_diagnosis_service.dart';
import 'services/supabase_service.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
import 'screens/splash_screen.dart';
import 'screens/role_selection_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/reset_password_screen.dart';
import 'screens/buyer/buyer_home_screen.dart';
import 'screens/seller/seller_main_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([
    AiDiagnosisService.loadKey(),
    SupabaseService.initialize(),
    NotificationService.initialize(),
  ]);
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppProvider(),
      child: const HandyProApp(),
    ),
  );
}

final _navKey = GlobalKey<NavigatorState>();

class HandyProApp extends StatefulWidget {
  const HandyProApp({super.key});

  @override
  State<HandyProApp> createState() => _HandyProAppState();
}

class _HandyProAppState extends State<HandyProApp> {
  StreamSubscription<void>? _recoverySub;

  @override
  void initState() {
    super.initState();
    _recoverySub = SupabaseService.passwordRecoveryStream.listen((_) {
      _navKey.currentState
          ?.pushNamedAndRemoveUntil('/reset-password', (_) => false);
    });
  }

  @override
  void dispose() {
    _recoverySub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<AppProvider>().themeMode;
    return MaterialApp(
      navigatorKey: _navKey,
      title: 'HandyPro',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      initialRoute: '/',
      routes: {
        '/': (_) => const SplashScreen(),
        '/role-selection': (_) => const RoleSelectionScreen(),
        '/login': (_) => const LoginScreen(),
        '/register': (_) => const RegisterScreen(),
        '/forgot-password': (_) => const ForgotPasswordScreen(),
        '/reset-password': (_) => const ResetPasswordScreen(),
        '/buyer-home': (_) => const BuyerMainScreen(),
        '/seller-home': (_) => const SellerMainScreen(),
      },
    );
  }
}
