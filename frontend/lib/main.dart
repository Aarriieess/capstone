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
      title: 'SangkApp',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1B5E20),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          centerTitle: false,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE0E0E0)),
          ),
          margin: EdgeInsets.zero,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(64, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(64, 48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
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

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String? _displayName;

  @override
  void initState() {
    super.initState();
    _loadDisplayName();
  }

  Future<void> _loadDisplayName() async {
    final name = await AuthService().getDisplayName();
    if (mounted && name != null && name.isNotEmpty) {
      setState(() => _displayName = name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final greeting = _displayName != null && _displayName!.isNotEmpty
        ? 'Kumusta, $_displayName!'
        : 'Welcome to SangkApp';

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('SangkApp', style: TextStyle(fontWeight: FontWeight.bold)),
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
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.restaurant_menu,
                  size: 64,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  greeting,
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'Discover Filipino recipes based on the ingredients you have.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.camera_alt_outlined),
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
                const SizedBox(height: 16),
                TextButton.icon(
                  onPressed: () =>
                      Navigator.of(context).pushNamed(SakaLutoApp.appInfoRoute),
                  icon: const Icon(Icons.info_outline, size: 16),
                  label: const Text('App Information'),
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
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
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('App information'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Text('Configured API base URL: ${ApiConfig.baseUrl}'),
      ),
    );
  }
}
