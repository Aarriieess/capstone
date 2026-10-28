import 'package:flutter/material.dart';
import 'config/api_config.dart';
import 'screens/confirmation_screen.dart';
import 'screens/detection_screen.dart';
import 'screens/login_screen.dart';
import 'screens/preferences_screen.dart';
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
  static const detectionRoute = '/detection';
  static const preferencesRoute = '/preferences';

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
        detectionRoute: (_) => const DetectionScreen(),
        preferencesRoute: (_) => const PreferencesScreen(),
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
            icon: const Icon(Icons.tune),
            tooltip: 'Preferences',
            onPressed: () => Navigator.of(context).pushNamed(SakaLutoApp.preferencesRoute),
          ),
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
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.restaurant_menu, size: 72, color: Colors.green),
              const SizedBox(height: 16),
              const Text(
                'Welcome to SakaLuto',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Snap a photo of your fresh ingredients to get started.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('Scan Ingredients'),
                  onPressed: () => Navigator.of(context).pushNamed(SakaLutoApp.detectionRoute),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  icon: const Icon(Icons.edit_note_outlined),
                  label: const Text('Enter Ingredients by Hand'),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ConfirmationScreen(
                          initialDetections: [],
                          isManualEntry: true,
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.tune),
                  label: const Text('Dietary & Nutrition Preferences'),
                  onPressed: () => Navigator.of(context).pushNamed(SakaLutoApp.preferencesRoute),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () =>
                      Navigator.of(context).pushNamed(SakaLutoApp.appInfoRoute),
                  child: const Text('App Information'),
                ),
              ),
            ],
          ),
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
