import '../services/api_service.dart';
import '../services/auth_service.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';

class InventoryService {
  static Future<String> _token() async {
    final token = await AuthService.getToken();

    if (token == null) {
      throw Exception('You are not logged in.');
    }

    return token;
  }

  // Get individually tracked inventory catalogue items.
  static Future<List<Map<String, dynamic>>> getItems({
    String search = '',
  }) async {
    final token = await _token();

    final endpoint = search.trim().isEmpty
        ? '/inventory/lookups/items'
        : '/inventory/lookups/items?search=${Uri.encodeQueryComponent(search)}';

    final response = await ApiService.get(endpoint, token: token);

    final data = response['data'] as List? ?? [];

    return data.map((item) => Map<String, dynamic>.from(item)).toList();
  }

  // Register an individual asset.
  static Future<Map<String, dynamic>> registerAsset({
    required int inventoryItemId,
    required int departmentId,
    required int locationId,
    required String condition,
    required String status,
    String? serialNumber,
    String? purchaseDate,
    String? warrantyExpiry,
    String? notes,
  }) async {
    final token = await _token();

    final body = <String, dynamic>{
      'inventory_item_id': inventoryItemId,
      'department_id': departmentId,
      'location_id': locationId,
      'condition': condition,
      'status': status,
    };

    if (serialNumber?.trim().isNotEmpty == true) {
      body['serial_number'] = serialNumber!.trim();
    }

    if (purchaseDate?.isNotEmpty == true) {
      body['purchase_date'] = purchaseDate;
    }

    if (warrantyExpiry?.isNotEmpty == true) {
      body['warranty_expiry'] = warrantyExpiry;
    }

    if (notes?.trim().isNotEmpty == true) {
      body['notes'] = notes!.trim();
    }

    final response = await ApiService.post(
      '/inventory/assets',
      body: body,
      token: token,
    );

    return Map<String, dynamic>.from(response['data'] ?? response);
  }

  static Future<Map<String, dynamic>> uploadAssetPhotos({
    required int assetId,
    required List<String> imagePaths,
    String? caption,
  }) async {
    final token = await _token();

    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/inventory/assets/$assetId/photos',
    );

    final request = http.MultipartRequest('POST', uri);

    request.headers['Accept'] = 'application/json';
    request.headers['Authorization'] = 'Bearer $token';

    if (caption != null && caption.trim().isNotEmpty) {
      request.fields['caption'] = caption.trim();
    }

    for (final path in imagePaths) {
      request.files.add(await http.MultipartFile.fromPath('photos[]', path));
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    final data = jsonDecode(response.body);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(data['message'] ?? 'Failed to upload asset photographs.');
    }

    return Map<String, dynamic>.from(data);
  }

  static Future<List<Map<String, dynamic>>> getAssetPhotos(int assetId) async {
    final token = await _token();

    final uri = Uri.parse(
      '${ApiConfig.baseUrl}/inventory/assets/$assetId/photos',
    );

    final response = await http.get(
      uri,
      headers: {'Accept': 'application/json', 'Authorization': 'Bearer $token'},
    );

    final data = jsonDecode(response.body);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        data['message'] ?? 'Failed to retrieve asset photographs.',
      );
    }

    return List<Map<String, dynamic>>.from(data['data']);
  }
}
