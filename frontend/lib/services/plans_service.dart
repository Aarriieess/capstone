import 'dart:convert';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/plans.dart';
import 'auth_service.dart';
import 'token_storage.dart';

class PlansService {
  final TokenStorage _tokenStorage;
  final http.Client _client;
  final AuthService _authService;

  PlansService({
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

  Future<List<UserRecipePlanModel>> listPlans({String? status}) async {
    var uriString = '${ApiConfig.baseUrl}/me/plans';
    if (status != null && status.isNotEmpty) {
      uriString += '?status=${Uri.encodeQueryComponent(status)}';
    }
    final response = await _sendAuthorized(
      (token) => _client.get(
        Uri.parse(uriString),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10)),
    );

    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List<dynamic>;
      return list
          .map((e) => UserRecipePlanModel.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    throw Exception('Failed to load plans (${response.statusCode}).');
  }

  Future<UserRecipePlanModel> createPlan({
    required int recipeId,
    required String status,
    int? desiredServings,
    Map<int, int> selectedSubstitutions = const {},
    List<int> availableIngredientIds = const [],
  }) async {
    final subsPayload = <String, int>{};
    selectedSubstitutions.forEach((k, v) {
      subsPayload[k.toString()] = v;
    });

    final body = <String, dynamic>{
      'recipe_id': recipeId,
      'status': status,
      'selected_substitutions': subsPayload,
      'available_ingredient_ids': availableIngredientIds,
    };
    if (desiredServings != null) {
      body['desired_servings'] = desiredServings;
    }

    final response = await _sendAuthorized(
      (token) => _client.post(
        Uri.parse('${ApiConfig.baseUrl}/me/plans'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 10)),
    );

    if (response.statusCode == 201) {
      return UserRecipePlanModel.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }
    throw Exception('Failed to save recipe plan (${response.statusCode}).');
  }

  Future<UserRecipePlanModel> completePlan(int planId) async {
    final response = await _sendAuthorized(
      (token) => _client.post(
        Uri.parse('${ApiConfig.baseUrl}/me/plans/$planId/complete'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10)),
    );

    if (response.statusCode == 200) {
      return UserRecipePlanModel.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }
    throw Exception('Failed to complete plan (${response.statusCode}).');
  }

  Future<void> deletePlan(int planId) async {
    final response = await _sendAuthorized(
      (token) => _client.delete(
        Uri.parse('${ApiConfig.baseUrl}/me/plans/$planId'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10)),
    );

    if (response.statusCode != 204) {
      throw Exception('Failed to delete plan (${response.statusCode}).');
    }
  }

  Future<List<MarketListItemModel>> listMarketItems() async {
    final response = await _sendAuthorized(
      (token) => _client.get(
        Uri.parse('${ApiConfig.baseUrl}/me/market-list'),
        headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 10)),
    );

    if (response.statusCode == 200) {
      final list = jsonDecode(response.body) as List<dynamic>;
      return list
          .map((e) => MarketListItemModel.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    throw Exception('Failed to load market list (${response.statusCode}).');
  }

  Future<MarketListItemModel> toggleMarketItem(int itemId, bool isChecked) async {
    final response = await _sendAuthorized(
      (token) => _client.patch(
        Uri.parse('${ApiConfig.baseUrl}/me/market-list/$itemId'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'is_checked': isChecked}),
      ).timeout(const Duration(seconds: 10)),
    );

    if (response.statusCode == 200) {
      return MarketListItemModel.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
    }
    throw Exception('Failed to update item (${response.statusCode}).');
  }
}

