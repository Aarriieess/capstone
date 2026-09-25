import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import '../config/api_config.dart';
import '../models/detection.dart';
import 'token_storage.dart';

class DetectionService {
  final TokenStorage _tokenStorage;
  final http.Client _client;

  DetectionService({
    TokenStorage? tokenStorage,
    http.Client? client,
  })  : _tokenStorage = tokenStorage ?? TokenStorage(),
        _client = client ?? http.Client();

  Future<DetectionResponse> detectIngredients(XFile imageFile) async {
    final token = await _tokenStorage.getAccessToken();
    if (token == null) {
      throw Exception('Authentication required. Please log in.');
    }

    final uri = Uri.parse('${ApiConfig.baseUrl}/detection/detect');
    final request = http.MultipartRequest('POST', uri);

    request.headers['Authorization'] = 'Bearer $token';

    final bytes = await imageFile.readAsBytes();
    final lowerName = imageFile.name.toLowerCase();
    MediaType contentType = MediaType('image', 'jpeg');
    if (lowerName.endsWith('.png')) {
      contentType = MediaType('image', 'png');
    } else if (lowerName.endsWith('.webp')) {
      contentType = MediaType('image', 'webp');
    }

    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: imageFile.name,
        contentType: contentType,
      ),
    );

    final streamedResponse = await _client.send(request).timeout(
      const Duration(seconds: 15),
      onTimeout: () => throw Exception('Image scan timed out. Ensure the backend server is reachable.'),
    );
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return DetectionResponse.fromJson(data);
    } else {
      String errorMessage = 'Detection failed (${response.statusCode}).';
      try {
        final errorData = jsonDecode(response.body);
        if (errorData is Map && errorData.containsKey('detail')) {
          errorMessage = errorData['detail'].toString();
        }
      } catch (_) {
        // Fallback to default message
      }
      throw Exception(errorMessage);
    }
  }
}
