import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/app_state.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';
import 'services/voice_room_controller.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const BaatCheetApp());
}

class BaatCheetApp extends StatelessWidget {
  const BaatCheetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()..init()),
        ChangeNotifierProvider(create: (_) => VoiceRoomController()),
      ],
      child: MaterialApp(
        title: 'BaatCheet',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme(),
        home: const _RootGate(),
      ),
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (!app.initialized) {
      return const Scaffold(
        backgroundColor: AppTheme.stageDark,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.podcasts_rounded, color: AppTheme.accentGold, size: 54),
              SizedBox(height: 14),
              Text('BaatCheet • बातचीत', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
              SizedBox(height: 18),
              CircularProgressIndicator(color: AppTheme.primary),
            ],
          ),
        ),
      );
    }
    return app.isAuthenticated ? const HomeShell() : const AuthScreen();
  }
}
