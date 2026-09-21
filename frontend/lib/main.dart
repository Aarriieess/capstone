import 'package:flutter/material.dart';
import 'config/api_config.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'services/auth_service.dart';
import 'services/token_storage.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final tokenStorage = TokenStorage();
  final token = await tokenStorage.getAccessToken();
  final initialRoute = token != null ? SakaLutoApp.homeRoute : SakaLutoApp.loginRoute;

  runApp(SakaLutoApp(initialRoute: initialRoute));
}

class SakaLutoApp extends StatelessWidget {
  final String initialRoute;
  const SakaLutoApp({super.key, this.initialRoute = homeRoute});

  static const homeRoute = '/';
  static const loginRoute = '/login';
  static const registerRoute = '/register';
  static const appInfoRoute = '/app-info';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SakaLuto',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      initialRoute: initialRoute,
      routes: {
        homeRoute: (_) => const HomePage(),
        loginRoute: (_) => const LoginScreen(),
        registerRoute: (_) => const RegisterScreen(),
        appInfoRoute: (_) => const AppInfoPage(),
      },
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SakaLuto'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Log Out',
            onPressed: () async {
              await AuthService().logout();
              if (!context.mounted) return;
              Navigator.of(context).pushReplacementNamed(SakaLutoApp.loginRoute);
            },
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('SakaLuto foundation is ready.'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).pushNamed(SakaLutoApp.appInfoRoute),
              child: const Text('App information'),
            ),
          ],
        ),
      ),
    );
  }
}

class AppInfoPage extends StatelessWidget {
  const AppInfoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('App information')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Text('Configured API base URL: ${ApiConfig.baseUrl}'),
      ),
    );
  }
}
