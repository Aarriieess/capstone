import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'token_storage.dart';

class AuthException implements Exception {
  final String message;
  final int? statusCode;
  final dynamic detail;

  AuthException(this.message, {this.statusCode, this.detail});

  @override
  String toString() => message;
}

class AuthService {
  final TokenStorage _tokenStorage;
  final http.Client _client;
  static Future<bool>? _refreshInFlight;

  AuthService({
    TokenStorage? tokenStorage,
    http.Client? client,
  })  : _tokenStorage = tokenStorage ?? TokenStorage(),
        _client = client ?? http.Client();

  Future<void> register(
    String email,
    String password, {
    required String displayName,
  }) async {
    final response = await _client
        .post(
          Uri.parse('${ApiConfig.baseUrl}/auth/register'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email,
            'password': password,
            'display_name': displayName,
          }),
        )
        .timeout(
          const Duration(seconds: 10),
          onTimeout: () => throw AuthException(
            'Connection timed out. Please check your network or server connection.',
          ),
        );

    if (response.statusCode == 201) {
      await _tokenStorage.saveDisplayName(displayName);
      return;
    }

    if (response.statusCode != 201) {
      dynamic detail;
      String message = 'Registration failed.';
      try {
        final errorData = jsonDecode(response.body);
        detail = errorData['detail'];
        if (detail is List) {
          final errorMessages = <String>[];
          for (final err in detail) {
            if (err is Map) {
              final locList = err['loc'] as List?;
              final field = locList != null && locList.isNotEmpty ? locList.last.toString() : null;
              final msg = err['msg']?.toString() ?? 'Invalid value';
              if (field != null && field != 'body') {
                final readableField = field == 'display_name'
                    ? 'Display Name'
                    : field == 'email'
                        ? 'Email'
                        : field == 'password'
                            ? 'Password'
                            : field.replaceAll('_', ' ');
                errorMessages.add('$readableField: $msg');
              } else {
                errorMessages.add(msg);
              }
            } else {
              errorMessages.add(err.toString());
            }
          }
          message = errorMessages.isNotEmpty ? errorMessages.join('\n') : 'Validation failed.';
        } else if (detail is String) {
          if (detail.toLowerCase().contains('already registered')) {
            message = 'This email is already registered. Please log in or use a different email.';
          } else {
            message = detail;
          }
        }
      } catch (_) {
        message = 'Registration failed (${response.statusCode}).';
      }
      throw AuthException(message, statusCode: response.statusCode, detail: detail);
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
      final accessToken = data['access_token'] as String;
      await _tokenStorage.saveTokens(
        accessToken: accessToken,
        refreshToken: data['refresh_token'],
      );
      await fetchAndSaveCurrentUser(accessToken: accessToken);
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

  Future<bool> refreshToken() {
    if (_refreshInFlight != null) {
      return _refreshInFlight!;
    }
    _refreshInFlight = _performRefresh().whenComplete(() {
      _refreshInFlight = null;
    });
    return _refreshInFlight!;
  }

  Future<bool> _performRefresh() async {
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

  Future<String?> fetchAndSaveCurrentUser({String? accessToken}) async {
    final token = accessToken ?? await _tokenStorage.getAccessToken();
    if (token == null) return null;

    try {
      final response = await _client.get(
        Uri.parse('${ApiConfig.baseUrl}/auth/me'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final name = data['display_name'] as String?;
        if (name != null && name.isNotEmpty) {
          await _tokenStorage.saveDisplayName(name);
          return name;
        }
      }
    } catch (_) {
      // Fallback gracefully on network timeout or connection error
    }
    return null;
  }

  Future<String?> getDisplayName() async {
    final cached = await _tokenStorage.getDisplayName();
    if (cached != null && cached.isNotEmpty) {
      return cached;
    }
    return await fetchAndSaveCurrentUser();
  }

  Future<void> verifyEmail(String email, String code) async {
    final response = await _client
        .post(
          Uri.parse('${ApiConfig.baseUrl}/auth/verify-email'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'email': email.trim().toLowerCase(),
            'code': code.trim(),
          }),
        )
        .timeout(
          const Duration(seconds: 10),
          onTimeout: () => throw Exception('Connection timed out. Please check your network.'),
        );

    if (response.statusCode != 200) {
      String message = 'Verification failed.';
      try {
        final data = jsonDecode(response.body);
        if (data is Map && data['detail'] != null) {
          message = data['detail'].toString();
        }
      } catch (_) {}
      throw AuthException(message, statusCode: response.statusCode);
    }
  }

  Future<void> resendVerification(String email) async {
    final response = await _client
        .post(
          Uri.parse('${ApiConfig.baseUrl}/auth/resend-verification'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email.trim().toLowerCase()}),
        )
        .timeout(
          const Duration(seconds: 10),
          onTimeout: () => throw Exception('Connection timed out. Please check your network.'),
        );

    if (response.statusCode != 200) {
      String message = 'Could not resend code.';
      try {
        final data = jsonDecode(response.body);
        if (data is Map && data['detail'] != null) {
          message = data['detail'].toString();
        }
      } catch (_) {}
      throw AuthException(message, statusCode: response.statusCode);
    }
  }

  Future<void> deleteAccount() async {
    var token = await _tokenStorage.getAccessToken();
    if (token == null) {
      throw Exception('Authentication required.');
    }

    var response = await _client.delete(
      Uri.parse('${ApiConfig.baseUrl}/auth/me'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 10));

    if (response.statusCode == 401) {
      final refreshed = await refreshToken();
      if (refreshed) {
        token = await _tokenStorage.getAccessToken();
        if (token != null) {
          response = await _client.delete(
            Uri.parse('${ApiConfig.baseUrl}/auth/me'),
            headers: {'Authorization': 'Bearer $token'},
          ).timeout(const Duration(seconds: 10));
        }
      }
    }

    if (response.statusCode == 204) {
      await _tokenStorage.clearTokens();
      return;
    }
    throw Exception('Failed to delete account (${response.statusCode}).');
  }
}
