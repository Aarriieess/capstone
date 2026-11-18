import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/recipe_catalog.dart';
import '../models/recipe_detail.dart';
import '../models/recipe_match.dart';
import 'auth_service.dart';
import 'token_storage.dart';

class RecipeService {
  final TokenStorage _tokenStorage;
  final http.Client _client;
  final AuthService _authService;

  RecipeService({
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

  /// Sends confirmed ingredient IDs and optional budget to the matching engine.
  Future<RecipeMatchResponse> matchRecipes(
    List<int> ingredientIds, {
    double? budget,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/recipes/match');
    final Map<String, dynamic> body = {
      'ingredient_ids': ingredientIds,
    };
    if (budget != null) {
      body['budget'] = budget;
    }

    final response = await _sendAuthorized(
      (token) => _client
          .post(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () => throw Exception('Recipe search timed out. Ensure backend is reachable.'),
          ),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return RecipeMatchResponse.fromJson(data);
    } else {
      String errorMessage = 'Failed to match recipes (${response.statusCode}).';
      try {
        final errorData = jsonDecode(response.body);
        if (errorData is Map && errorData.containsKey('detail')) {
          errorMessage = errorData['detail'].toString();
        }
      } catch (_) {}
      throw Exception(errorMessage);
    }
  }

  /// Fetches the safety-filtered recipe catalog (GET /recipes/catalog).
  Future<RecipeCatalogResponse> getCatalog({
    String? q,
    String? mealType,
    String? category,
    String? difficulty,
    String? nutritionTag,
    double? maxBudget,
    String sort = 'default',
  }) async {
    final params = <String, String>{};
    if (q != null && q.trim().isNotEmpty) params['q'] = q.trim();
    if (mealType != null && mealType.isNotEmpty) params['meal_type'] = mealType;
    if (category != null && category.isNotEmpty) params['category'] = category;
    if (difficulty != null && difficulty.isNotEmpty) {
      params['difficulty'] = difficulty;
    }
    if (nutritionTag != null && nutritionTag.isNotEmpty) params['nutrition_tag'] = nutritionTag;
    if (maxBudget != null && maxBudget > 0) params['max_budget'] = maxBudget.toString();
    if (sort.isNotEmpty) params['sort'] = sort;

    final uri = Uri.parse('${ApiConfig.baseUrl}/recipes/catalog').replace(
      queryParameters: params.isEmpty ? null : params,
    );

    final response = await _sendAuthorized(
      (token) => _client.get(
        uri,
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10)),
    );

    if (response.statusCode == 200) {
      return RecipeCatalogResponse.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }
    throw Exception('Failed to load recipe catalog (${response.statusCode}).');
  }

  /// Fetches initial preview details for a recipe (GET /recipes/{id}).
  Future<RecipeDetail> getRecipeDetails(
    int recipeId, {
    List<int> ingredientIds = const [],
    int? desiredServings,
  }) async {
    // Construct URI with repeating query parameters for ingredient_ids
    var uriString = '${ApiConfig.baseUrl}/recipes/$recipeId';
    final queryParts = <String>[];
    for (final id in ingredientIds) {
      queryParts.add('ingredient_ids=$id');
    }
    if (desiredServings != null) {
      queryParts.add('desired_servings=$desiredServings');
    }
    if (queryParts.isNotEmpty) {
      uriString += '?${queryParts.join('&')}';
    }

    final response = await _sendAuthorized(
      (token) => _client
          .get(
            Uri.parse(uriString),
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
          )
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () => throw Exception('Recipe preview request timed out.'),
          ),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return RecipeDetail.fromJson(data);
    } else {
      String errorMessage = 'Failed to load recipe details (${response.statusCode}).';
      try {
        final errorData = jsonDecode(response.body);
        if (errorData is Map && errorData.containsKey('detail')) {
          errorMessage = errorData['detail'].toString();
        }
      } catch (_) {}
      throw Exception(errorMessage);
    }
  }

  /// Adapts recipe servings, user substitutions, or triggers final Let's Cook (POST /recipes/{id}/adapt).
  Future<RecipeDetail> adaptRecipe(
    int recipeId, {
    required List<int> ingredientIds,
    int? desiredServings,
    Map<int, int> substitutions = const {},
    bool finalLetsCook = false,
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/recipes/$recipeId/adapt');
    final Map<String, dynamic> body = {
      'ingredient_ids': ingredientIds,
      'desired_servings': desiredServings,
      'substitutions': substitutions.map((k, v) => MapEntry(k.toString(), v)),
      'final': finalLetsCook,
    };

    final response = await _sendAuthorized(
      (token) => _client
          .post(
            uri,
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(body),
          )
          .timeout(
            const Duration(seconds: 10),
            onTimeout: () => throw Exception('Recipe adaptation request timed out.'),
          ),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return RecipeDetail.fromJson(data);
    } else {
      String errorMessage = 'Failed to adapt recipe (${response.statusCode}).';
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
