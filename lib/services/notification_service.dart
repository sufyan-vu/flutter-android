import 'api_service.dart';
import 'auth_service.dart';

class NotificationService {
  static Future<Map<String, dynamic>> getNotifications() async {
    final token = await AuthService.getToken();

    if (token == null) {
      throw Exception('You are not logged in.');
    }

    final response = await ApiService.get('/notifications', token: token);

    final data = response['data'] is Map
        ? Map<String, dynamic>.from(response['data'])
        : response;

    final notifications = data['notifications'];

    return {
      'notifications': notifications is List
          ? notifications
                .map((item) => Map<String, dynamic>.from(item))
                .toList()
          : <Map<String, dynamic>>[],
      'unread_count':
          int.tryParse(data['unread_count']?.toString() ?? '0') ?? 0,
      'pagination': data['pagination'] is Map
          ? Map<String, dynamic>.from(data['pagination'])
          : <String, dynamic>{},
    };
  }

  static Future<void> markAsRead(String id) async {
    final token = await AuthService.getToken();

    if (token == null) {
      throw Exception('You are not logged in.');
    }

    await ApiService.patch('/notifications/$id/read', token: token);
  }

  static Future<void> markAllAsRead() async {
    final token = await AuthService.getToken();

    if (token == null) {
      throw Exception('You are not logged in.');
    }

    await ApiService.patch('/notifications/read-all', token: token);
  }
}
