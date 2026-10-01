import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/recipe_match.dart';
import 'token_storage.dart';

class RecipeService {
  final TokenStorage _tokenStorage;
  final http.Client _client;

  RecipeService({
    TokenStorage? tokenStorage,
    http.Client? client,
  })  : _tokenStorage = tokenStorage ?? TokenStorage(),
        _client = client ?? http.Client();

  /// Sends confirmed ingredient IDs to the matching engine and returns ranked recipes.
  Future<RecipeMatchResponse> matchRecipes(List<int> ingredientIds) async {
    final token = await _tokenStorage.getAccessToken();
    if (token == null) {
      throw Exception('Authentication required. Please log in.');
    }

    final uri = Uri.parse('${ApiConfig.baseUrl}/recipes/match');

    final response = await _client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'ingredient_ids': ingredientIds}),
        )
        .timeout(
          const Duration(seconds: 10),
          onTimeout: () => throw Exception('Recipe search timed out. Ensure the backend server is reachable.'),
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
}
