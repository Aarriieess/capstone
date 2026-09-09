import 'package:flutter/material.dart';

import 'config/api_config.dart';

void main() {
  runApp(const SakaLutoApp());
}

class SakaLutoApp extends StatelessWidget {
  const SakaLutoApp({super.key});

  static const homeRoute = '/';
  static const appInfoRoute = '/app-info';

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SakaLuto',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      initialRoute: homeRoute,
      routes: {
        homeRoute: (_) => const HomePage(),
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
      appBar: AppBar(title: const Text('SakaLuto')),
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
