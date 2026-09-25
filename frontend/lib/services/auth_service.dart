import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'token_storage.dart';

class AuthService {
  final TokenStorage _tokenStorage;
  final http.Client _client;

  AuthService({
    TokenStorage? tokenStorage,
    http.Client? client,
  })  : _tokenStorage = tokenStorage ?? TokenStorage(),
        _client = client ?? http.Client();

  Future<void> register(String email, String password) async {
    final response = await _client
        .post(
          Uri.parse('${ApiConfig.baseUrl}/auth/register'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email, 'password': password}),
        )
        .timeout(
          const Duration(seconds: 10),
          onTimeout: () => throw Exception('Connection timed out. Please check your network or server connection.'),
        );

    if (response.statusCode != 201) {
      final errorData = jsonDecode(response.body);
      final message = errorData['detail'] ?? 'Registration failed.';
      throw Exception(message);
    }
  }

  Future<void> login(String email, String password) async {
    final response = await _client
        .post(
          Uri.parse('${ApiConfig.baseUrl}/auth/login'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email, 'password': password}),
        )
        .timeout(
          const Duration(seconds: 10),
          onTimeout: () => throw Exception('Connection timed out. Please check your network or server connection.'),
        );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      await _tokenStorage.saveTokens(
        accessToken: data['access_token'],
        refreshToken: data['refresh_token'],
      );
    } else {
      final errorData = jsonDecode(response.body);
      final message = errorData['detail'] ?? 'Login failed.';
      throw Exception(message);
    }
  }

  Future<void> logout() async {
    final refreshToken = await _tokenStorage.getRefreshToken();

    if (refreshToken != null) {
      try {
        await _client
            .post(
              Uri.parse('${ApiConfig.baseUrl}/auth/logout'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'refresh_token': refreshToken}),
            )
            .timeout(const Duration(seconds: 3));
      } catch (_) {
        // Network timeout or offline should not prevent local token clearing
      }
    }

    await _tokenStorage.clearTokens();
  }

  Future<bool> refreshToken() async {
    final refreshToken = await _tokenStorage.getRefreshToken();
    if (refreshToken == null) {
      return false;
    }

    final response = await _client.post(
      Uri.parse('${ApiConfig.baseUrl}/auth/refresh'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'refresh_token': refreshToken}),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      await _tokenStorage.saveTokens(
        accessToken: data['access_token'],
        refreshToken: data['refresh_token'],
      );
      return true;
    } else {
      await _tokenStorage.clearTokens();
      return false;
    }
  }

}
