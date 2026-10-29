import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'auth_service.dart';
import 'token_storage.dart';

class UserPreferencesData {
  final List<String> allergy;
  final List<String> dietaryPattern;
  final String? nutritionGoal;
  final bool hasPreferencesSet;

  UserPreferencesData({
    required this.allergy,
    required this.dietaryPattern,
    this.nutritionGoal,
    this.hasPreferencesSet = false,
  });

  factory UserPreferencesData.fromJson(Map<String, dynamic> json) {
    final hasSet = json['allergy'] != null ||
        json['dietary_pattern'] != null ||
        json['nutrition_goal'] != null;

    return UserPreferencesData(
      allergy: (json['allergy'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      dietaryPattern: (json['dietary_pattern'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      nutritionGoal: json['nutrition_goal'] as String?,
      hasPreferencesSet: hasSet,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'allergy': allergy,
      'dietary_pattern': dietaryPattern,
      'nutrition_goal': nutritionGoal,
    };
  }
}

class PreferencesService {
  final TokenStorage _tokenStorage;
  final http.Client _client;
  final AuthService _authService;

  PreferencesService({
    TokenStorage? tokenStorage,
    http.Client? client,
    AuthService? authService,
  })  : _tokenStorage = tokenStorage ?? TokenStorage(),
        _client = client ?? http.Client(),
        _authService = authService ??
            AuthService(
              tokenStorage: tokenStorage,
              client: client,
            );

  Future<http.Response> _sendAuthorized(
    Future<http.Response> Function(String token) requestFn,
  ) async {
    var token = await _tokenStorage.getAccessToken();
    if (token == null) {
      throw Exception('Authentication required. Please log in.');
    }

    var response = await requestFn(token);
    if (response.statusCode == 401) {
      final refreshed = await _authService.refreshToken();
      if (refreshed) {
        token = await _tokenStorage.getAccessToken();
        if (token != null) {
          response = await requestFn(token);
        }
      }
    }
    return response;
  }

  /// Fetches the current user's preferences from the backend.
  Future<UserPreferencesData> getPreferences() async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/me/preferences');

    final response = await _sendAuthorized(
      (token) => _client
          .get(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          )
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () => throw Exception('Connection timed out. Ensure the backend server is running.'),
          ),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return UserPreferencesData.fromJson(data);
    } else {
      String errorMessage = 'Failed to load preferences (${response.statusCode}).';
      try {
        final errorData = jsonDecode(response.body);
        if (errorData is Map && errorData.containsKey('detail')) {
          errorMessage = errorData['detail'].toString();
        }
      } catch (_) {}
      throw Exception(errorMessage);
    }
  }

  /// Updates the current user's preferences on the backend.
  Future<UserPreferencesData> updatePreferences({
    required List<String> allergy,
    required List<String> dietaryPattern,
    String? nutritionGoal,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/me/preferences');

    final response = await _sendAuthorized(
      (token) => _client
          .put(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'allergy': allergy,
              'dietary_pattern': dietaryPattern,
              'nutrition_goal': nutritionGoal,
            }),
          )
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () => throw Exception('Connection timed out. Ensure the backend server is running.'),
          ),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return UserPreferencesData.fromJson(data);
    } else {
      String errorMessage = 'Failed to update preferences (${response.statusCode}).';
      try {
        final errorData = jsonDecode(response.body);
        if (errorData is Map && errorData.containsKey('detail')) {
          errorMessage = errorData['detail'].toString();
        }
      } catch (_) {}
      throw Exception(errorMessage);
    }
  }
}
