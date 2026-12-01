import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'ai/deepseek_service.dart';
import 'core/app_state.dart';
import 'core/constants.dart';
import 'data/database.dart';
import 'notifications/notification_service.dart';
import 'security/auth_service.dart';
import 'security/session_service.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';

class BubbleWhaleApp extends StatelessWidget {
  const BubbleWhaleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
        Provider(create: (_) => AppDatabase()),
        Provider(create: (_) => AuthService()),
        Provider<DeepSeekService>(
          create: (_) => DeepSeekService(),
          dispose: (_, service) => service.dispose(),
        ),
        ProxyProvider<AppState, SessionService>(
          // 复用同一个实例，避免 AppState 每次 notify 都重建会话服务。
          update: (_, appState, previous) =>
              previous ?? SessionService(onTimeout: () => appState.setAuthenticated(false)),
          updateShouldNotify: (_, __) => false,
          dispose: (_, service) => service.dispose(),
        ),
      ],
      child: MaterialApp(
        title: AppStrings.appName,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.blue,
            brightness: Brightness.light,
          ),
          scaffoldBackgroundColor: AppColors.background,
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xCCEAF6FF),
            foregroundColor: AppColors.navy,
            elevation: 0,
            centerTitle: true,
            titleTextStyle: TextStyle(
              color: AppColors.navy,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          cardTheme: CardThemeData(
            color: AppColors.surface,
            elevation: 1,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.divider),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.divider),
            ),
          ),
        ),
        home: const AuthGate(),
      ),
    );
  }
}

/// 根据登录状态与会话超时切换登录页 / 主页。
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final SessionService _session;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _session = context.read<SessionService>();
    NotificationService.onNotificationTap = _session.noteNotificationTap;
    _session.start();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final results = await Future.wait<bool>([
      context.read<AuthService>().ensureInitialized().then((_) => true),
      _session.restore(),
    ]);
    if (!mounted) return;
    if (results[1] && !context.read<AppState>().authenticated) {
      // 通知唤起或进程重建，但仍在 7 天免登录窗口内：直接回到主页。
      context.read<AppState>().setAuthenticated(true);
    }
    setState(() => _ready = true);
  }

  @override
  void dispose() {
    NotificationService.onNotificationTap = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Consumer<AppState>(
      builder: (context, state, _) {
        if (!state.authenticated) {
          return LoginScreen(
            onAuthenticated: (mustChange) {
              _session.unlock();
              state.setAuthenticated(true, mustChangePassword: mustChange);
            },
          );
        }
        return HomeScreen(
          onLock: () {
            _session.lockNow();
            state.setAuthenticated(false);
          },
        );
      },
    );
  }
}
