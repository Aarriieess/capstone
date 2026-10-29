import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/ingredient.dart';
import 'auth_service.dart';
import 'token_storage.dart';

class QuickAddIngredients {
  final List<Ingredient> basics;
  final List<Ingredient> nonDetectable;
  final List<Ingredient> detectable;

  const QuickAddIngredients({
    required this.basics,
    required this.nonDetectable,
    this.detectable = const [],
  });

  factory QuickAddIngredients.fromJson(Map<String, dynamic> json) {
    final basicsList = (json['basics'] as List<dynamic>? ?? [])
        .map((e) => Ingredient.fromJson(e as Map<String, dynamic>))
        .toList();

    final nonDetList = (json['non_detectable'] as List<dynamic>? ?? [])
        .map((e) => Ingredient.fromJson(e as Map<String, dynamic>))
        .toList();

    final detList = (json['detectable'] as List<dynamic>? ?? [])
        .map((e) => Ingredient.fromJson(e as Map<String, dynamic>))
        .toList();

    return QuickAddIngredients(
      basics: basicsList,
      nonDetectable: nonDetList,
      detectable: detList,
    );
  }
}

class IngredientsService {
  final TokenStorage _tokenStorage;
  final http.Client _client;
  final AuthService _authService;

  IngredientsService({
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

  Future<List<Ingredient>> getIngredients({String? query}) async {
    final queryParameters = <String, String>{};
    if (query != null && query.trim().isNotEmpty) {
      queryParameters['q'] = query.trim();
    }

    final baseUri = Uri.parse('${ApiConfig.baseUrl}/ingredients');
    final uri = queryParameters.isNotEmpty
        ? baseUri.replace(queryParameters: queryParameters)
        : baseUri;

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
            onTimeout: () => throw Exception('Ingredients search timed out. Ensure backend is reachable.'),
          ),
    );

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body) as List<dynamic>;
      return data
          .map((item) => Ingredient.fromJson(item as Map<String, dynamic>))
          .toList();
    } else {
      String errorMessage = 'Failed to fetch ingredients (${response.statusCode}).';
      try {
        final errorData = jsonDecode(response.body);
        if (errorData is Map && errorData.containsKey('detail')) {
          errorMessage = errorData['detail'].toString();
        }
      } catch (_) {}
      throw Exception(errorMessage);
    }
  }

  /// Fetches quick-add ingredients (basics row, non-detectable core items, and optional detectable items).
  Future<QuickAddIngredients> getQuickAddIngredients({bool includeDetectable = false}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/ingredients/quick-add?include_detectable=$includeDetectable');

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
            onTimeout: () => throw Exception('Quick-add request timed out.'),
          ),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return QuickAddIngredients.fromJson(data);
    } else {
      String errorMessage = 'Failed to fetch quick-add ingredients (${response.statusCode}).';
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
