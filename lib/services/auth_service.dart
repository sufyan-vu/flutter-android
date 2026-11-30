import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'api_service.dart';
import 'fcm_service.dart';

class AuthService {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  static const String _tokenKey = 'hospital_auth_token';

  static Future<String> login(String email, String password) async {
    final response = await ApiService.post(
      '/login',
      body: {'email': email, 'password': password},
    );

    final data = response['data'] is Map
        ? Map<String, dynamic>.from(response['data'])
        : response;

    final token =
        response['token'] ??
        response['access_token'] ??
        data['token'] ??
        data['access_token'];

    if (token == null || token.toString().isEmpty) {
      throw Exception(
        'Login succeeded but the API did not return an authentication token.',
      );
    }

    final accessToken = token.toString();

    await _storage.write(key: _tokenKey, value: accessToken);

    await FcmService.instance.initialize(accessToken);

    return accessToken;
  }

  static Future<Map<String, dynamic>> getUser() async {
    final token = await getToken();

    if (token == null) {
      throw Exception('You are not logged in.');
    }

    final response = await ApiService.get('/user', token: token);

    final data = response['data'] is Map
        ? Map<String, dynamic>.from(response['data'])
        : response;

    final user = data['user'] ?? data;

    return Map<String, dynamic>.from(user);
  }

  static bool hasPermission(
    Map<String, dynamic> user,
    String permission, {
    int? departmentId,
  }) {
    final permissions = user['permissions'];

    if (permissions is! List) return false;

    return permissions.any((item) {
      if (item is! Map) return false;

      if (item['name'] != permission) return false;

      final assignedDepartmentId = item['department_id'] == null
          ? null
          : int.tryParse(item['department_id'].toString());

      if (departmentId == null) return true;

      return assignedDepartmentId == null ||
          assignedDepartmentId == departmentId;
    });
  }

  static Future<String?> getToken() async {
    return await _storage.read(key: _tokenKey);
  }

  static Future<String> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final token = await getToken();

    if (token == null) {
      throw Exception('You are not logged in.');
    }

    final response = await ApiService.post(
      '/change-password',
      token: token,
      body: {
        'current_password': currentPassword,
        'new_password': newPassword,
        'new_password_confirmation': newPassword,
      },
    );

    final data = response['data'] is Map
        ? Map<String, dynamic>.from(response['data'])
        : response;

    return (data['message'] ??
            response['message'] ??
            'Password changed successfully.')
        .toString();
  }

  static Future<void> logout() async {
    final token = await getToken();

    try {
      if (token != null) {
        await FcmService.instance.unregisterDevice();

        final installationId = await FcmService.instance.getInstallationId();

        await ApiService.post(
          '/logout',
          token: token,
          body: {'installation_id': installationId},
        );
      }
    } finally {
      await _storage.delete(key: _tokenKey);
    }
  }

  static Future<Map<String, dynamic>?> restoreSession() async {
    final token = await getToken();

    if (token == null) return null;

    try {
      final user = await getUser();

      // Restore Firebase registration for an existing login session.
      await FcmService.instance.initialize(token);

      return user;
    } catch (e) {
      await _storage.delete(key: _tokenKey);
      return null;
    }
  }
}
